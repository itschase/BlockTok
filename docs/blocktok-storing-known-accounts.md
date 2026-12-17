# BlockTok: Storing known accounts

**Status:** Implementation plan for review. No collection, receiver, or database changes ship with this document.

Build a **private manifest of TikTok creator usernames** verified as TikTok Shop (including commerce LIVE) or Short Drama mini-series. The manifest is a built-in part of BlockTok, not a setting or a Deep diagnostics feature. This phase ends at capture, classification, delivery, and storage. **Consuming the manifest to auto-block accounts is out of scope**; existing automatic blocking based on encountered content is unchanged.

## 1. Capture and verify the account

| Path | What happens |
| --- | --- |
| Confirmed automatic block | Use the content, creator binding, and category that qualified the block. Queue the verified public username, type, and discovery timestamp. A block request being sent or a feed advancing does not count as confirmation. |
| Confirmed manual block | Before the visible item goes away, keep a small local snapshot of the target and the evidence already available for that item. After confirmation, run the same Shop and Series evidence rules against that snapshot, enriched only by matching evidence already captured for the same item/creator. This works even if the user has swiped away. |
| Missing or conflicting evidence | Keep the attempt unclassified. Do not infer eligibility from the fact that the user blocked the account, a LIVE ring, a profile alone, or the new item now on screen. Do not submit unclassified attempts to the manifest. If matching evidence is still arriving, keep the candidate pending locally for a bounded period and then close it as inconclusive. |
| Failed or canceled block | Do not record a successful block or submit it to the manifest. Deep diagnostics can explain the failure. |

### Backtracking after a manual block

1. Inventory the manual BlockTok button and supported native TikTok block entry points. Find where each supplies the target and where it confirms the result; document surfaces where that cannot be observed reliably.
2. On initiation, bind an operation ID to the verified target, item or room context, time, and qualifying evidence already seen. Keep only the lightweight evidence needed to resolve the classification, not full payloads or screenshots. The item currently displayed is not a substitute for that captured context.
3. On completion, join to the original operation. Compare the original item against the existing Shop and mini-series rules, regardless of the current viewport and regardless of Deep diagnostics. Use on-device identities for correlation where necessary; do not transmit them. Don't open a profile, scroll the user backward, or retrieve unrelated content to resolve a candidate.
4. Persist a classified record immediately. Persist a minimal pending candidate when enough verified context exists to resume safely after restart; if that context cannot be recovered, leave it inconclusive. Classification must be best-effort without delaying the block or scrolling.

Use the actual public **username**, not the display name. Remove a leading `@`, normalize case consistently, and validate the handle against the supported username syntax; reject delimiter characters and empty or ambiguous handles. This is a **username** index, not a permanent account-ID index. Renames and handle reuse are limitations; do not silently infer that two handles are the same account. `discoveredAt` is when the qualifying item was originally observed on-device (or when qualification was first established if the observation time is unavailable), not when the receiver, scheduled job, or database saw it. Use UTC throughout and preserve the timestamp across retries.

## 2. Separate collection from Deep diagnostics

- Classification, the durable username queue, and manifest delivery run with Deep diagnostics **off or on**. There is no user-facing manifest opt-in/out toggle in this plan.
- With Deep diagnostics **on**, show the verified public creator username, action origin, type (`shop`, `series`, or unclassified), evidence/reason code, and whether the block and classification were confirmed. Add those details to the deep diagnostic payload **when it is uploaded to an authenticated private destination**.
- Keep the existing public GitHub diagnostic projection redacted and its existing controls unchanged. If a diagnostic is forwarded publicly, strip the username there as well as in error messages and any public previews. Never attach the manifest, raw JSON, or an unredacted deep payload to a public issue.
- Disclose required private manifest delivery in the product and privacy documentation before releasing it. The manifest pipeline must not send the reporting user's TikTok identity, device identifiers, authentication data, block history outside these categories, or private content. Restrict access to admins and the processing service; define retention for raw submissions and restricted diagnostics before enabling collection.

## 3. Queue, version policy, and launch delivery

### Device storage and timing

- Keep pending qualified records in an app-private durable queue, separate from diagnostics and its 15-second / 5-minute schedules. Enqueue before dispatch and reopen the queue after process death. A failed or interrupted request never removes a record.
- On a fresh app process launch, schedule one manifest send opportunity at **45 seconds after app load**. At that point take a fixed snapshot of pending records and send it in the background, without blocking app startup, feed interaction, or existing diagnostics. Foregrounding the same process is not a fresh launch; if suspended before the timer fires, service the missed opportunity when execution resumes without creating a second launch send.
- Records collected after the snapshot, including after a successful upload, wait until the **next launch plus 45 seconds**. If delivery fails, retain all unacknowledged records and keep accumulating discoveries. The next launch resumes them. Retries/resumptions of parts during the existing send opportunity must be bounded and must not trigger a second snapshot.
- Use a random batch ID, stable retry identifiers, and a digest per immutable JSON part. Remove only records covered by the matching durable receipt. Loss of a receipt is safe: retrying the same committed bytes returns the same receipt. On a mismatched receipt, schema failure, endpoint outage, or process termination, preserve the pending data for recovery.

### Version-check response

Extend the existing version-check response with a **separate, versioned manifest policy**. It supplies the receiver route, supported payload version, permitted evidence/reason policy version, and upload-part sizing. It may also describe private diagnostic routing and field policy. The 45-second launch behavior and classification independence are defaults required by this design, not a UI choice. Version this contract separately from public diagnostics and leave older builds working unchanged.

Treat this response as configuration, not executable instructions. Authenticate the configuration, require HTTPS and an approved Apps origin, reject redirects to other destinations, and do not accept arbitrary selectors, code, or extra upload fields from it. Cache the last known valid policy and keep the queue intact if configuration is missing, stale, or incompatible; if no safe policy can deliver, wait for the next eligible launch. Changes in classification policy should carry a revision so the receiver can interpret older queued records correctly.

### Example receiver envelope

```json
{
  "schemaVersion": 1,
  "policyVersion": 1,
  "batchId": "example-random-batch-id",
  "part": 1,
  "parts": 1,
  "records": [
    {
      "username": "example_creator_a",
      "type": "shop",
      "discoveredAt": "2026-06-30T23:58:00Z",
      "source": "manual",
      "reasonCode": "native_shop_binding"
    },
    {
      "username": "example_creator_b",
      "type": "series",
      "discoveredAt": "2026-07-01T00:02:00Z",
      "source": "auto",
      "reasonCode": "native_series_binding"
    }
  ]
}
```

Names and reason codes above are illustrative. Keep the accepted reason codes in a closed schema that corresponds to actual detector evidence. Manifest rows contain only the normalized usernames and their month/category grouping, not the reason code or reporting source.

## 4. Dedicated receiver in the Apps platform

1. Add a versioned BlockTok receiver distinct from public diagnostic upload and version checking. Accept the device-generated JSON, authenticate the supported ingestion path, check the envelope and integrity, and persist the original accepted JSON privately in an object-store inbox (R2). There are **zero D1 operations on intake**. Return a matching receipt only after storage is durable. The raw inbox has no public listing or download URL.
2. Key objects idempotently by protocol batch and part. Same ID and digest: acknowledge the existing object. Same ID with different bytes: treat as a conflict, keep existing data, and do not acknowledge replacement. A receipt confirms storage, **not** inclusion in the manifest. Hold incomplete logical batches until all parts arrive.
3. Do not set a logical backlog size limit that drops valid records. HTTP and storage limits are real, so send oversized backlogs as resumable JSON parts under the request/body limits. A part that cannot be sent is reduced or split, never truncated. Stream requests where possible and keep valid queued records on throttling, quotas, and network errors. See [Workers request limits](https://developers.cloudflare.com/workers/platform/limits/#request-limits) and [R2 object uploads](https://developers.cloudflare.com/r2/objects/upload-objects/).
4. Validate again at processing time. A client claim is not independent proof of a creator category. Quarantine malformed, unsupported, clearly inconsistent, or suspicious data for private review rather than letting arbitrary submissions populate the catalog. Record receipt and processing counts without putting handles in operational logs. Do not log credentials or rejected bodies.

## 5. Scheduled processing and D1 format

The BlockTok admin panel controls the **server-side processing schedule**, not the app's 45-second launch trigger. Show current cadence, next/last run, raw backlog age/count, processed/duplicate/quarantined counts, row sizes, and errors. Allow an authorized run-now operation that uses the same lock and pipeline. Process an inbox snapshot only; newly received files wait for the next run.

1. Lease a single processor and read complete raw submissions **one file at a time**. Stream or spill intermediate data to private object storage if memory is limited. Checkpoint the inbox window so a restart doesn't require starting the entire run over. Validate schema, types, reason, and timestamps.
2. Normalize and consolidate by **username across all files, types, and months**. Keep the oldest valid discovery timestamp and the type supported by that winning observation. Use a stable order for exact-timestamp repeats; conflicting equal-strength categories go to private review rather than producing two entries. A manual block by itself is not evidence.
3. Read existing D1 month/type rows once as a set for the run, paging in bulk only if necessary. Build a run-local membership map by parsing exact tokens, not substring matches; no per-username query. If a username already exists, do not append it again. Keep the existing row for same-month or later reports. A genuinely earlier month is a correction: atomically move the name once from the old bucket to the earlier, evidence-supported bucket; do not create a duplicate. The D1 row stores month precision only. Raw files already preserve exact dates; keep a private compact reconciliation checkpoint for accepted earliest timestamps if raw retention would otherwise erase evidence needed for later corrections.
4. Group final additions by UTC year/month and type. For each affected bucket, append valid new tokens to the end of the existing `usernames` string in a deterministic order (discovery timestamp, then username), or create its row if none exists. Do not replace an existing list with just the latest dataset. An earlier-month correction is the exception that also removes a token from the old bucket. Bulk-write only changed buckets in a transactional D1 batch, not one write per account or received JSON. A run with no additions or corrections performs zero manifest writes.
5. Only after a successful commit and saved processing checkpoint, mark those raw objects processed. Retain according to the private retention policy and expire staging/processed objects separately. If D1 succeeds but the worker exits before acknowledging processing, rerun idempotently against current rows. If the write fails, leave the input replayable. Do not run overlapping writers; guard writes and checkpoint recovery against a lost lease.

### Canonical D1 table

| Column | Type | Meaning |
| --- | --- | --- |
| `key` | `INTEGER PRIMARY KEY AUTOINCREMENT` | Generated numeric row key. |
| `type` | `TEXT NOT NULL` | Exactly `shop` or `series`. |
| `date` | `TEXT NOT NULL` | UTC discovery month in `YYYY-MM` form, e.g. `2026-07`. No day. |
| `usernames` | `TEXT NOT NULL` | Single-quoted tokens separated by semicolons, e.g. `'username';'username1';'username3'`. No leading `@`; no trailing separator. |

Enforce `UNIQUE(type, date)` and validate the month and token syntax. This is **one row per type per month**, never one row per username or per upload. In the example above the two accounts land in distinct `shop / 2026-06` and `series / 2026-07` buckets even if both files are received in July. Use parameterized writes, not interpolated username text in SQL.

**Capacity boundary:** D1 limits a string or row to **2,000,000 bytes** ([D1 limits](https://developers.cloudflare.com/d1/platform/limits/)). Measure the projected UTF-8 row size with a safety margin before a write. If a bucket cannot fit, do not truncate, overwrite, or quietly create extra monthly rows. Preserve its raw input or consolidated pending data and surface a clear admin error for an explicit storage decision. Resumable upload solves the request-size problem, not the separate D1 row-size limit.

## 6. Implementation and acceptance

| Stage | Done when |
| --- | --- |
| Inventory and classification | Tests cover existing auto qualification and manual backtracking from feed, search, and supported LIVE surfaces. Swiping before the callback cannot attribute the next creator. An ambiguous creator, inconclusive classification, or failed block never enters the manifest. Same eligible set with Deep diagnostics on or off. |
| Local queue and version policy | Relaunch, force-close, offline at 45 seconds, missing policy, denied/failed upload, and lost receipt tests preserve data. The first eligible snapshot starts at 45 seconds, no periodic send runs afterward, and new records wait until the next eligible launch. A large backlog can resume only unacknowledged parts, with no truncation. |
| Receiver and privacy | Accepted JSON is durable before acknowledgment, a retry doesn't create duplicate raw objects, and no intake path writes D1. Restricted Deep uploads can include the classified username and reason; public diagnostics cannot. Older clients and existing diagnostic uploads are unaffected. |
| Scheduled processing | Reverse-order dates, duplicate case variants, cross-month inputs, duplicate reports across categories, repeated raw receipts, mid-write crashes, and invalid rows produce correct deterministic results. One existing-row read pass, writes proportional to changed buckets, and zero writes on a no-op rerun. Overflow is visible, recoverable, and never marked committed. |
| Review | Demonstrate the complete flow with synthetic accounts through a private environment. Confirm the D1 schema and exact serialization, Apps admin controls, public redaction, and product disclosure. Prove nothing reads the manifest to drive blocking in this phase. |

Update this document in place as contracts and implementation decisions are verified. Record behavior changes and resolved questions here rather than retroactively presenting planned behavior as shipped.
