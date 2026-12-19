# BlockTok: Storing known accounts

**Status:** Catalog capture shipped publicly in 1.3.5 (ARM64 build 286) and remains on in 1.4.0. A user-selectable bulk block feature based on the manifest is planned, not shipped. Catalog capture and private upload are on by default. Apps issues short-lived, exact-build grants with rate limits and an operator off switch. The grant is not device attestation or proof of an individual classification. No TikTok login or developer API is used.

Build a **private manifest of TikTok creator usernames** verified as TikTok Shop (including commerce LIVE) or Short Drama mini-series. The manifest is a built-in part of BlockTok, not a setting or a Deep diagnostics feature. This phase ends at capture, classification, delivery, and storage. **Consuming the manifest to auto-block accounts is out of scope**; existing automatic blocking based on encountered content is unchanged.

### Integration boundary: no TikTok API dependency

Do not add TikTok developer APIs, Login Kit, OAuth, app registration or domain verification, TikTok-issued credentials, remote account lookups, or direct calls to unofficial TikTok endpoints for this project. BlockTok classifies the content it can already observe on the device and records only blocks confirmed by the existing in-app behavior. This decision does not change how existing controls work or prevent the TikTok app from making its ordinary requests.

The only new network contract in this plan is **BlockTok ↔ Apps**, operated independently of TikTok: signed version policy, authorized private intake, and later, if approved, catalog delivery. Apps enrollment and upload credentials must be issued by Apps, not linked to a TikTok login or identity. The existing staged signing work remains applicable.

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

The BlockTok admin panel controls the **server-side processing schedule**, not the app's 45-second launch trigger. Show current cadence, next/last run, raw backlog age/count, processed/duplicate/quarantined counts, per-row username counts and byte sizes, and errors. Allow an authorized run-now operation that uses the same lock and pipeline. Process an inbox snapshot only; newly received files wait for the next run.

1. Lease a single processor and read complete raw submissions **one file at a time**. Stream or spill intermediate data to private object storage if memory is limited. Checkpoint the inbox window so a restart doesn't require starting the entire run over. Validate schema, types, reason, and timestamps.
2. Normalize and consolidate by **username across all files, types, and months**. Keep the oldest valid discovery timestamp and the type supported by that winning observation. Use a stable order for exact-timestamp repeats; conflicting equal-strength categories go to private review rather than producing two entries. A manual block by itself is not evidence.
3. Read existing D1 month/type rows once as a set for the run, including each row's count and all rows that are closed to appends. Page in bulk if necessary. Build a run-local membership map by parsing exact tokens, not substring matches; no per-username query. If a username already exists, do not append it again. Keep the existing row for same-month or later reports. A genuinely earlier month is a correction: atomically move the name once from the old bucket to the earlier, evidence-supported bucket; do not create a duplicate. The D1 row stores month precision only. Raw files already preserve exact dates; keep a private compact reconciliation checkpoint for accepted earliest timestamps if raw retention would otherwise erase evidence needed for later corrections.
4. Group final additions by UTC year/month and type. Order each group's new tokens by discovery timestamp, then username. Apply the row-selection rules below, using the projected counts if a row has already been changed in the same run. Append to the existing `usernames` string without replacing it with the latest dataset. Add only the number of tokens actually appended to `countOfUsernames`; duplicates and quarantined records do not increase it. An earlier-month correction updates the source and destination strings and counts together; it does not trigger rebalancing. Write only changed rows in a transactional D1 batch, not one write per account or received JSON. A run with no additions or corrections performs zero manifest writes.
5. Only after a successful commit and saved processing checkpoint, mark those raw objects processed. Retain according to the private retention policy and expire staging/processed objects separately. If D1 succeeds but the worker exits before acknowledging processing, rerun idempotently against current rows. If the write fails, leave the input replayable. Do not run overlapping writers; guard writes and checkpoint recovery against a lost lease.

### Canonical D1 table

| Column | Type | Meaning |
| --- | --- | --- |
| `key` | `INTEGER PRIMARY KEY AUTOINCREMENT` | Generated numeric row key. |
| `type` | `TEXT NOT NULL` | Exactly `shop` or `series`. |
| `date` | `TEXT NOT NULL` | UTC discovery month in `YYYY-MM` form, e.g. `2026-07`. No day. |
| `usernames` | `TEXT NOT NULL` | Single-quoted tokens separated by semicolons, e.g. `'username';'username1';'username3'`. No leading `@`; no trailing separator. |
| `countOfUsernames` | `INTEGER NOT NULL DEFAULT 0` | Number of username tokens stored in this row. Update the count and the list together. |

Validate the month and token syntax. Use a **non-unique** index on `(type, date, countOfUsernames, key)`; do not enforce `UNIQUE(type, date)`. A type/month group can span multiple rows, but never creates a row just because a new file or device batch arrived. The two accounts in the example envelope land in distinct `shop / 2026-06` and `series / 2026-07` groups even if both files arrive in July. Use parameterized writes, not interpolated username text in SQL.

### Row selection and rollover

- Only rows in the same type and UTC discovery month are candidates. Skip rows whose **current count is 10,000 or more**. Among eligible rows, pick the lowest `countOfUsernames`, breaking ties by the smallest numeric `key`. If no row is eligible, create one with a logical starting count of zero and write the initial tokens and their count in the same insert. Do not insert empty rows for a no-op.
- **10,000 is a threshold checked before an append, not a hard maximum after it.** Append the prepared group's new tokens together if they fit the byte budget. A row can cross the threshold on that write; it is then skipped for future appends. For example, 9,998 plus 5 becomes 10,003, and the next append targets another eligible row or creates one if necessary.
- Keep full rows and existing sibling rows as-is. Do not split, merge, trim, or rebalance them just because their counts exceed 10,000 or multiple rows are below it. Always include every row in membership and deduplication checks. Update the serialized list and count atomically under the processor's single-writer guard so a retry cannot count the same tokens twice.

| Existing counts for March 2026 Shop | New unique usernames | Result |
| --- | ---: | --- |
| None | 5 | Insert one row with count 5. |
| 10 | 5 | Append to the existing row; its count becomes 15. |
| 10,011; 7,038; 9,410 | 5 | Skip 10,011; append to 7,038, making it 7,043. Leave the other rows unchanged. |
| 10,000; 10,011 | 5 | Skip both rows and insert a new row with count 5. |

**Separate byte guard:** [D1 limits](https://developers.cloudflare.com/d1/platform/limits/) cap a string or table row at **2,000,000 bytes**. Measure the serialized UTF-8 list before writes, with a working list budget of **1,800,000 bytes** to leave room for row overhead and headroom. For perspective, 10,000 usernames of 24 ASCII bytes each take **269,999 bytes** including quotes and semicolons; 24 bytes is a sizing example, not a username limit. If the lowest-count row cannot fit the prepared append, try other eligible rows in the same order. If none can fit it, use a fresh row; split the additions into deterministic byte-safe chunks only if needed. If a write cannot proceed safely, keep affected input replayable and surface the error privately. Never truncate or mark unwritten records as processed. Resumable uploads address request size, not this row-size limit.

## 6. Implementation and acceptance

| Stage | Done when |
| --- | --- |
| Inventory and classification | Tests cover existing auto qualification and manual backtracking from feed, search, and supported LIVE surfaces. Swiping before the callback cannot attribute the next creator. An ambiguous creator, inconclusive classification, or failed block never enters the manifest. Same eligible set with Deep diagnostics on or off. |
| Local queue and version policy | Relaunch, force-close, offline at 45 seconds, missing policy, denied/failed upload, and lost receipt tests preserve data. The first eligible snapshot starts at 45 seconds, no periodic send runs afterward, and new records wait until the next eligible launch. A large backlog can resume only unacknowledged parts, with no truncation. |
| Receiver and privacy | Accepted JSON is durable before acknowledgment, a retry doesn't create duplicate raw objects, and no intake path writes D1. Restricted Deep uploads can include the classified username and reason; public diagnostics cannot. Older clients and existing diagnostic uploads are unaffected. |
| Scheduled processing | Reverse-order dates, duplicate case variants, cross-month inputs, duplicate reports across categories, repeated raw receipts, mid-write crashes, and invalid rows produce correct deterministic results. One bulk existing-row read pass, writes proportional to changed rows, and zero writes on a no-op rerun. Test lowest-count selection and ties, exactly 10,000, a single append crossing the threshold, existing over-threshold and sibling rows left in place, and deduplication against skipped rows. Verify count/list consistency across retries and earlier-month corrections. Byte rollover is lossless and unwritten input stays replayable. |
| Review | Demonstrate the complete flow with synthetic accounts through a private environment. Confirm the D1 schema and exact serialization, Apps admin controls, public redaction, and product disclosure. Prove nothing reads the manifest to drive blocking in this phase. |

### Private intake review

In Apps, open [BlockTok → Receivers](https://apps.itschase.workers.dev/admin/blocktok?tab=receivers) and find **Creator intake inbox**. It lists retained R2 batches before the daily catalog job: received time, part coverage, total submitted records, and Shop and Series counts. The inbox sorts all retained batches newest first by the server’s first receipt of a part and displays eight batches per page. Previous and Next keep the same browsing cutoff; Refresh returns to page 1 and includes newly received batches. The listing reads bounded R2 metadata without writing to D1 or opening raw files for ordering. Counts are observations, not globally unique names or guaranteed D1 additions. Incomplete batches are shown separately and aren’t cataloged until complete; the completed label comes from the post-commit R2 marker, not a guess based on upload time.

**View usernames** opens a batch. Each received part can be expanded to show its records and offers **View raw JSON** and **Download JSON** for the original bytes. Only the signed-in Apps administrator can access these read-only routes. New uploads store only counts alongside the original object in R2; the owner viewer reads R2, never writes D1, does not start the processor, and does not alter device capture or the scheduled job. Pilot raw files expire after seven days. R2 pagination and explicitly partial summaries keep large or old batches browsable without implying that missing counts are zero.

### Browsing the stored manifest

In [BlockTok → Manifest](https://apps.itschase.workers.dev/admin/blocktok?tab=manifest), the signed-in Apps owner can browse the committed D1 catalog. This view is separate from the raw R2 inbox and does not count pending records. It shows total saved usernames, category totals, and paged discovery-month groups. Open a group to browse the exact saved handles, or search by exact username across the catalog. Search is case-insensitive and accepts a leading @.

The viewer is read-only. It does not write to D1, trigger processing, or serve the catalog publicly. It pages the existing packed rows and does not add another per-username table. If a new run changes the catalog during username pagination, the viewer asks the owner to restart that group to avoid mixing revisions.

### Processing status and manual runs

In **BlockTok → Receivers → Catalog processing**, the owner can see the next scheduled run (04:15 UTC daily, shown in browser-local time), the current phase, and the last finished run. The summary distinguishes received observations in processed complete batches, new usernames, duplicates within the submission or already known, old discovery-month corrections, conflicting handles, and deferred batches. Deferred is a batch count, not an estimated number of records. For older receipts without observation counters, the dashboard does not guess.

**Run now** requires the signed-in owner, the Apps origin for the mutation, and an explicit confirmation. It queues a private job on the same Durable Object as the cron, using its own immutable cutoff and receipt key so it never seals the daily window early. Another manual request is rejected while a run or scheduled slot is queued, and rapid repeat requests are throttled. An arriving daily slot remains queued if a manual job is already running. The same R2 checkpoint, D1 revision fence, and atomic receipt protect both run types; upload intake and retention are unchanged.

### Implementation checkpoint

- **Implemented locally in Apps** (based on `production/apps`, local commit `ed483ab`): the packed-table SQL migration, deterministic dataset preparation for evidence-approved records, paged historical membership pass, the 10,000-name pre-append rollover, byte guard, earlier-month moves, and a revision check in the same transaction as changed rows. Duplicate-only runs write nothing; empty prepared input does not query D1. No one-username-per-row table is added.
- **Private intake component, not mounted:** an authenticated receiver boundary with a supplied evidence-code policy; validates a strict JSON payload and SHA-256 of the exact bytes, conditionally creates the private inbox object, and issues a receipt only after a durable write or an exact replay. The request carries its digest in `X-BlockTok-Part-SHA256`. A conflicting part gets no receipt. Malformed, unauthorized, or over-size parts receive an error and must remain queued on the device. The pilot handler uses a bounded 256 KiB default per JSON part; that is a transport limit, not a backlog cap. An intake receipt is not independent proof that the creator is eligible for the catalog.
- **Verified locally:** 14 catalog tests, including an in-memory SQLite execution of the migration and guarded transaction, plus an in-memory R2 interface fixture for intake receipts. The Workers binding, deployed Cloudflare behavior, and device flow are not yet verified.
- **Local staging** (Apps local commit `794230d`): separate Worker configuration with dedicated local R2, D1 and a Durable Object coordinating scheduled and authenticated run-now entry points. Ingress and run-now use separate keys. Only synthetic `fixture_` records are accepted. A daily snapshot lists complete logical batches at its cutoff and pins their part digests. Incomplete or conflicting part-count groups stay out of D1. The D1 catalog updates and run receipt are atomic; after commit, a retry repairs R2 processed markers from that receipt without applying changes twice. Raw objects are retained.
- **Staging verification:** the isolated Wrangler bundle dry-run, 40 Node regression tests, and three local Cloudflare-runtime integration tests passed. These exercised private route authorization, identical multipart retries, one incomplete batch deferred to another window, globally duplicate sightings, failure before commit with a cold restart, and loss of R2 markers after D1 commit. The configured daily cron was not exercised by a hosted scheduler. No Apps production configuration was changed.
- **Large-backlog rehearsal** (Apps local commit `f69d6bf`): a frozen date window prepares complete batches in steps of up to 32 parts or 2 MiB of raw input. Each step verifies part digests and evidence rules, stores compact observations as a checksummed immutable R2 spill, and advances a conditional checkpoint. Run-now returns pending when more work remains; the local Durable Object alarm resumes the same window. All observations are merged before the catalog transaction; no partial logical batch can change D1. The final receipt still commits with the catalog, and R2 processed markers can finish in bounded follow-up steps.
- **Verification and bounds:** 40 Node regression tests and six local Cloudflare-runtime integration tests passed. A 201-part synthetic upload over 8 MiB survived a cold restart and added 202 unique accounts, with one conflicting account excluded. Replay did not add duplicates; a lost checkpoint reused the same spill; the local alarm finished a pending run. This is not hosted capacity testing. The staging runner retains guards of 20,000 listed objects, 512 spills, and a 300,000-distinct-candidate final merge; guard failures leave input recoverable. Hosted runtime budgets, inbox cleanup/retention, and operator quarantine still need validation.
- **iOS upload path implemented locally** (BlockTok local commit `9ba9683`): qualifying, confirmed Shop and Series blocks can enqueue from the original operation, independently of Deep diagnostics. The first implementation includes the BlockTok quick-block paths, verified profile Series auto-block, and best-effort manual classification from pre-send proof or fresh evidence already cached for the original item and target before the callback. Arbitrary TikTok-native manual actions outside those paths are not instrumented. No reporter username, TikTok ID, or block progress is included.
- The device keeps pending entries in the protected app directory, excluded from backup. At a fresh launch plus 45 seconds, it freezes the eligible filenames once the app is active. It sends bounded JSON batches from that snapshot: each standalone envelope carries an immutable ID, saved exact bytes, and SHA-256. No new arrivals are pulled into the same launch snapshot. An accepted matching receipt is saved before deleting local entries. Missing/mismatched receipts preserve the original bytes and ID for a future launch. Requests use an ephemeral cookie-free session, reject redirects, and only target the approved HTTPS receiver.
- **Staging policy contract:** the version-check response may contain `manifestPolicy: {payload, signature}`, Base64-encoded exact UTF-8 policy bytes and an ASN.1 DER ECDSA P-256/SHA-256 signature of the context prefix (`BlockTok manifest policy v1` plus LF) and those bytes. The device verifies against a pinned public key; requires an exact version and preview, supported schema and policy versions, a Boolean enable flag, the exact allowed receiver, and a validity window no longer than 15 minutes. An enabled response needs a short-lived, separately authorized intake capability. Do not put signing keys or static service credentials in the app, or hand out intake capabilities from the public unauthenticated version check. Builds in this checkpoint default to disabled until the rollout gate and a trusted public key are configured. No credentials or private diagnostics are persisted with catalog records.
- **Signed bridge in isolated staging** (Apps local commit `8b51fa8`): a separately authenticated policy request for an approved version/build emits the Apple-compatible DER signature and a five-minute capability restricted to synthetic intake. Missing or wrong authorization, unsupported versions, altered capabilities, and expired grants are rejected. A valid grant accepted a synthetic record and an exact retry without touching D1 at intake; the private runner added the record once. Forty Node regressions and seven local Cloudflare-runtime tests passed. No signer, capability-issuer endpoint, or test credentials run in production.
- **Apple CI:** the [ARM64 iPhone SDK build and native policy tests](https://github.com/itschase/BlockTok/actions/runs/50138110823) passed on the dedicated CI branch. The [Worker-to-Apple signature-vector run](https://github.com/itschase/BlockTok/actions/runs/50138332847) passed the ARM64 compile, Apple verification of the Worker-generated signature, and packaging, and produced the `BlockTok-iOS` artifact. The artifact has live collection disabled; the CI branch is not a release.
- **1.3.5 testing:** [preview build 285](https://github.com/itschase/BlockTok/actions/runs/50140609813) passed the ARM64 iPhone build and packaging at `1d10c0b`. The downloaded dylib passed SHA-256 and packaging checks. Catalog uploads are disabled in this build; it is not a release or evidence of an on-device upload.
- **Apps console and hosted owner test:** [Receivers](https://apps.itschase.workers.dev/admin/blocktok?tab=receivers) distinguishes private creator intake from existing diagnostics. Apps `3fb9131` forwards `POST /api/blocktok/v1/manifest/parts` only to a dedicated service-bound receiver (`e7e24a9`) with its own private R2 inbox and D1 database. The authorized owner test network and exact build `1.3.5:286` are eligible for a five-minute signed upload grant during a time-limited test window. Earlier builds do not receive it. The network gate is a test-scoping measure, not an identity system or production enrollment design. The app has no catalog toggle; this test build captures confirmed qualifying blocks automatically and checks its durable queue 45 seconds after each fresh launch, independently of Deep Diagnostics. No TikTok API or account link is used.
- **Hosted verification:** [1.3.5 test build 286](https://github.com/itschase/BlockTok/actions/runs/50150384304) passed the Apple build; the downloaded ARM64 dylib passed checksum and packaging preflight and contains the pilot public key. A deliberately incomplete synthetic batch reached the hosted inbox: HTTP 201 on first receipt, 200 on the identical retry, and 401 without a grant. Because the fixture was incomplete, it was not added to D1. Raw and checkpoint objects have a seven-day expiration rule, with deduplication markers retained longer. None of this is evidence of a physical iPhone upload or permission to broaden collection.
- **Next:** Sideload build 286 on the authorized test network. Confirm a qualifying automatic block, launch again and verify its receipt around 45 seconds, repeat with Deep Diagnostics off, and verify an unrelated manual block is excluded. Then verify the scheduled catalog processing, hosted resource limits, permanent enrollment model, and product disclosure before any public rollout.

## 7. Future concept: catalog delivery and per-account progress

**Planning only.** Sections 1–6 remain the scope of the current implementation. This section does not authorize distributing the manifest, enabling catalog-driven blocking, collecting users' identities, or synchronizing their progress. It does not change intake, schema, raw submission retention, or existing BlockTok behavior. Review and approve the delivery and privacy contracts separately before building this phase.

### Publish small parts from the committed catalog

- Keep packed D1 rows as the authoritative storage. After a successful daily catalog commit, a separate, replayable publisher can combine the relevant rows into a month/type delivery view. The 10,000-name rollover is a D1 storage rule, not a file size or phone workload limit. Skip publishing when the committed catalog hasn't changed.
- Use a small, versioned `BlockTok-Username-Manifest.json` index with discovery month (`YYYY-MM`), type, counts, immutable part IDs, checksums, format version, and compressed/decompressed size information. Publish compressed JSON parts under year/month paths such as `2026/2026-12/`. Size parts separately for network and on-device memory; no whole-catalog download is required. “Part 1 of 3” is useful for display, not as a durable checkpoint.
- For the active UTC month, add immutable daily delta parts after D1 commits instead of rewriting a large file on every change. Publish the completed parts before updating the current index pointer; use a [conditional object write](https://developers.cloudflare.com/r2/api/s3/conditional-operations/) or equivalent version guard so an older publisher cannot replace a newer index. A failed publish leaves the previous complete version usable and must resume from the committed source revision without repeating D1 ingestion.
- At month rollover, archive the month's parts and start a new live sequence. Publish removals, category changes, and earlier-discovery corrections as identified revisions or explicit deltas, including for archived months. Don't renumber old parts. If parts are compacted later, preserve the old cursor mapping or give clients an explicit reconciliation path so they don't silently skip or replay a month.
- Use authorized retrieval. Keep raw evidence, reporter information, processing logs, and admin-only fields out of the delivery files. A name in any file delivered to a device is visible to that device's operator; private storage or expiring links do not make a redistributed full roster secret. Review permitted catalog scope and access before exposing any membership data.

### Resume within the correct account

- Treat the browsing account's progress as separate from the shared creator catalog and from diagnostic reports. For each locally verified account, record which catalog revision was seen, completed part IDs, durable progress inside incomplete parts, and gaps that still need resolution. A stable part ID plus position is only safe with immutable content. An index or file fetch is not proof of processing or of a successful action.
- Persist progress across app launches. Keep confirmed outcomes distinct from attempted, skipped, or unresolved items. An interrupted action may need reconciliation before retrying; never carry one account's success or unresolved work over to another. If the active account changes or cannot be verified, stop applying that account's work and resume only in the correct local namespace. Downloaded parts may be evicted after durable completion; retain enough local progress to avoid downloading or processing them again.
- Keep any per-account association on-device. A user-controlled local profile can preserve a checkpoint across renames, but a public handle is not proof of which account is active and must not recover a checkpoint automatically. If the active account changes or cannot be established from local state already available to BlockTok, pause any account-scoped actions. The user may explicitly select or reset the correct local profile; a selection alone does not authorize unattended account actions. Do not query TikTok, collect an API user ID, or associate eligibility or catalog submissions with the reporting account.
- Local-only mode sends no progress or reporter identity to Apps and cannot promise recovery after a reinstall or device switch. If recovery is added later, prefer a user-initiated encrypted export or private device pairing using a random BlockTok recovery ID unrelated to TikTok. Restore only on explicit user action; never infer the active account from a restored file. Keep usernames, TikTok IDs, credentials, detailed block history and analytics out of any sync service. Concurrent devices must preserve incomplete gaps rather than blindly selecting the highest position.

### Operating policy and release gates

- The version-check response may advertise an authenticated delivery policy: compatible catalog format, approved retrieval origin, and a live index check interval starting at once per day. Optional sync cadence is a separate setting for explicitly enabled sync. Remote timing or feature flags must not turn on identity sharing or progress sync without authorization. When policy or delivery is unavailable, retain local progress and retry on the next eligible check.
- Keep catalog size, download size, and on-device work separate. A catalog near one million entries is a storage and delivery stress case, not a target for a million actions. The first proposed use is local matching against accounts the user actually encounters, using only supported existing BlockTok in-app controls. Bulk or unseen-account blocking is not planned under this no-API design. Existing scope, pacing, followed-account protections, and confirmation checks remain in place.
- Before any rollout, use synthetic data to exercise unchanged days, missed daily checks, incomplete publication, corrupted parts, month rollover, historical corrections, eviction and resume, account switch and rename, offline use, reinstall with and without sync, and conflicting checkpoints from two devices. Measure download bytes, requests, parse time, and device storage. Separately verify that default delivery does not report user actions or identities and that current diagnostics and manifest ingestion remain unchanged.

Update this document in place as contracts and implementation decisions are verified. Record behavior changes and resolved questions here rather than retroactively presenting planned behavior as shipped.
