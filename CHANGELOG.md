# BlockTok changelog

[Download the latest release](https://github.com/itschase/BlockTok/releases/latest) · [Installation and compatibility](README.md#install-with-sideloadly) · [Detection and diagnostics](README.md#how-detection-works)

The most recent changelog entries are shown first. Older releases and development milestones are folded below.

<!-- consolidated-release-notes -->

## 1.4.0 · Private BlockTok manifest and confirmed diagnostic intake

### The Blacklist: about 2,000 accounts and growing

BlockTok has already cataloged about 2,000 qualifying accounts. The README badge shows the latest published total.

- **TikTok Shop and Short Drama mini-series.** When BlockTok confirms a qualifying automatic block, it queues the creator's public username and category for the private receiver. A manual block contributes only if BlockTok can verify the original item met the same criteria. The catalog retains the earliest qualifying discovery and deduplicates repeat reports.
- **Separate from diagnostics.** Catalog collection works by default and doesn't require Deep Diagnostics, TikTok login, or a TikTok developer API. The README blacklist badge shows only the total, not the usernames.
- **Coming later: an option to block all known unwanted accounts.** This release collects the manifest. It does **not** download the manifest or run bulk blocks from it. See [What's next](https://github.com/itschase/BlockTok#whats-next) and the [manifest specification](https://github.com/itschase/BlockTok/blob/main/docs/blocktok-storing-known-accounts.md).

### Diagnostics: green means the receiver saved your upload

- **Fixed the misleading red icon.** BlockTok now shows green when the receiver confirms it saved the exact batch. It doesn't wait for a GitHub issue, and it doesn't mark unconfirmed uploads as successful.
- The first saved report starts a **30-minute** posting window. Later batches from the same session can join without resetting the timer. In the refreshed build, newly public-authorized redacted logs that fit appear inline. Existing private reports and automatic upload timing are unchanged.
- Automatic diagnostics still require opt-in and an active request for the installed build.

## 1.3.5 · Private catalog for blocked Shop and Short Drama creators

**What it’s for:** BlockTok now helps build a deduplicated catalog of public creator handles it has already confirmed blocking for TikTok Shop or Short Drama. The catalog does not block anyone on its own and is not available as a public list.

- **On by default, separate from diagnostics.** A confirmed automatic block can qualify. A manual block qualifies only if BlockTok can verify Shop or Short Drama evidence from the original item. A manual block alone, scrolling past a post, or tapping Not interested does not qualify. Deep Diagnostics does not control catalog uploads.
- **What gets sent.** Qualifying records include the creator’s public username, category, discovery time, whether the block was automatic or manual, and a classification reason. They do not include the reporting user’s TikTok account, device ID, private content, or credentials. The app does not use a TikTok developer API for this feature.
- **When it uploads.** Records survive app restarts. A fresh launch checks the queue at about 45 seconds and sends pending records to the private Apps receiver. Failed uploads stay queued until acknowledged. Raw submissions expire after seven days; the private, deduplicated catalog is retained separately.
- **How the catalog is organized.** The private dashboard shows received records by category. The daily job deduplicates handles and retains the earliest qualifying discovery. A receipt means the upload arrived, not that every record is a new catalog entry.
- **Sideloading reminder.** On iOS 16 and later, turn on **Settings → Privacy & Security → Developer Mode**, restart, and confirm before opening the Sideloadly-signed app. See the [installation guide](https://github.com/itschase/BlockTok#install-with-sideloadly).

See the [creator catalog specification](https://github.com/itschase/BlockTok/blob/main/docs/blocktok-storing-known-accounts.md) for the exact rollout and storage behavior.

## 1.3.4 · First-tap Not interested in opened LIVE rooms

- Fixed a cold-start case where the gray **×** in an opened LIVE room did nothing until you first chose **Not interested** from TikTok's own menu. BlockTok can now find the feedback handler during normal LIVE setup, including in a nested player.
- Before sending, it checks that the handler belongs to the centered player and matches the current room and host. If that cannot be verified, BlockTok does not guess or force a skip. For You preview and regular post feedback are unchanged.
- Opt-in Deep Diagnostics now distinguishes a matching handler from a missing, stale, or ambiguous one without adding raw room or account IDs. A room change alone still does not confirm TikTok accepted the feedback.

### 1.3.4 follow-up build

- A creator’s LIVE ring no longer routes a positively verified recorded video or photo carousel to LIVE feedback. Actual LIVE previews still use the room action; ambiguous layouts are skipped.
- A centered For You LIVE preview can qualify through verified native Shop room data before a cart or auction card is drawn. Both Shop toggles and the existing creator, paid placement, follow-state, and send guards still apply. If neither the native room data nor a recognized card is available, BlockTok won’t guess. [Diagnostic #156](https://github.com/itschase/BlockTok/issues/156) documents the original misses, not validation of every auction layout.
- When you swipe quickly, BlockTok can finish a block for an already-verified recent recorded post after it leaves the screen. It doesn’t scroll back or act on a skipped post with no verified evidence, and it never applies a prior post’s navigation to the next post. LIVE previews remain tied to the current room.

The first-tap behavior was confirmed on an iPhone in preview 265 (TikTok 48.1.0). The [short test trace](https://github.com/itschase/BlockTok/issues/155) shows direct native dispatch and room changes; account-side acceptance remained unconfirmed in the trace. See [#142](https://github.com/itschase/BlockTok/issues/142) and [#154](https://github.com/itschase/BlockTok/pull/154).

## 1.3.3 · One-tap LIVE feedback, fewer Shop interruptions, and deeper diagnostics

### One-tap Not interested

- The gray **×** uses TikTok’s default Not interested action on supported For You LIVE previews and opened LIVE rooms, without needing to open the first menu. If TikTok presents a recognized optional reasons sheet, BlockTok tries to dismiss it without selecting a creator-wide or all-LIVE reason. TikTok handles the advance; BlockTok does not force a second swipe.
- Opened streams hosted in a nested LIVE player use the active room and its native audience action. The For You preview path is unchanged from the working test build. Ordinary posts, organic Shop posts, and photo carousels continue to use the post-feedback path.
- For You LIVE previews and opened rooms were reported working in the final test build. Availability still depends on TikTok exposing a native action for the current item.

### Shop and Short Drama

- Recognizes native auction cards in supported For You LIVE previews and opened rooms when the visible card matches the active room and host. For You auction previews require both Shop toggles. An offscreen auction preview is not queued for a later block.
- A transient connection error while blocking Shop content leaves the saved preference on. After a **45-second cooldown**, BlockTok can resume on other verified creators without retrying the creator whose earlier block was uncertain. Protective holds still apply to other unconfirmed or refused responses.
- Native Series playback cells can qualify for Short Drama when they are tied to the centered organic post and verified creator. A creator caption or generic overlay alone is not evidence.

### Diagnostics

- The first eligible automatic upload still starts after about **15 seconds**. Later batches are due after **five minutes** or **3,000 unsent rows**, whichever comes first. Reports remain opt-in and require an active request for the installed build.
- Deep Diagnostics retains up to **5,120** local timeline events and can sample up to **240** technical UI nodes when you flag something. Playback changes are recorded separately from proof that TikTok accepted a feedback action. Automatic reports exclude screenshots, raw screen text, and raw account or post IDs.

## 1.3.2 · Session recovery and experimental LIVE feedback

### Diagnostic uploads
- When an exact build is accepting automatic diagnostics and you've opted in, the first attempt is still after about **15 seconds**. Later batches are due after **five minutes** or when **more than 1,000 unsent rows** have accumulated. Explicit Quick Send is still available and respects retry limits.
- Redacted batches saved before the app closes resume in their original session's GitHub issue on a relaunch of the same build. If the older session never got an issue, recovery opens a separate one. A fresh session has its own issue. Retry receipts keep batches from being duplicated. A force-quit can interrupt the most recent local save.
- Automatic uploads remain opt-in and require an active request for the installed build. You can still review and send a manual report from **Send diagnostics**. Reports submitted to GitHub are public.

### Experimental LIVE Not interested
- The gray **×** on a supported opened LIVE tries TikTok's exact, visible **Not interested in this LIVE** control. If that control can't be verified, BlockTok points you to TikTok's own menu. It does not block the host, assert success, or force a page change.
- Deep diagnostics can link the native choice, a matching request or handler, and observed playback outcomes. A room change alone is not proof TikTok accepted the feedback. Coverage varies by LIVE layout and still needs on-device validation.

## 1.3.1 · Search controls, repeat-post skipping, and clearer receipts

### Search playback and controls

- **Block, Flag, and Quick Send stay accessible on supported Search playback surfaces**, including when scrolling from a regular result into a LIVE preview and back. Flag and Quick Send still follow your settings. A visible button no longer implies a creator has been verified.
- **Block and Flag use the post that's actually playing.** This fixes cases where a tap passed through or a Search Shop video was mistaken for a LIVE host. A verified creator can be identified directly from the playing result without opening their profile first. If TikTok hasn't exposed a reliable identity, BlockTok won't guess.
- **Search Shop detection checks the visible video for native product evidence.** It rechecks when the commerce card finishes loading late. A LIVE badge or nearby room hint alone no longer makes a regular Shop video count as a livestream.

### Blocking and next-video playback

- **Repeat posts from a creator already confirmed blocked in this session are skipped** in Search and For You without a second block request. The same guard applies to hosts in supported opened LIVE pagers.
- **Each settled video gets a fresh check.** BlockTok looks for the next settled item sooner after a confirmed block and uses TikTok's own pager. If Search accepts a page change but leaves the same verified video centered, BlockTok can make one guarded fallback attempt.
- **You can keep swiping.** A short queue can finish eligible Shop and Short Drama blocks for verified recorded posts you just passed. A reply for an earlier post won't advance the newer video you're watching. New block requests still use the existing cooldown and follow-status safeguards.
- **Block feedback names the creator and the reason** without adding a second @. If the confirmation belongs to a post you've already passed, the notice says so.
- **For You Shop keeps its saved setting.** If TikTok declines a block or doesn't confirm it, BlockTok can pause sends and show a resume option without switching off the preference. Changing diagnostic options does not change the Shop setting.

### Diagnostics and upload feedback

- **Flagged misses keep more useful context.** When enabled, diagnostics attach a bounded, redacted view of the visible playback structure and keep it linked to the flagged item through report trimming. These snapshots do not include screenshots, raw screen text, or raw account IDs.
- **Upload status is explicit.** Sending shows for at least five seconds before a successful upload can turn green. Green requires an actual receipt. A failed send shows a red × for five seconds, and Settings lets you copy the last rejected upload. Automatic uploads still require opt-in and an enabled build.
- **Improved upload compatibility and recovery.** Layout flags are sent in the format the receiver expects. If the receiver identifies specific incompatible rows, only those rows are adjusted for a retry. An uncertain response does not count as success.
- **LIVE feedback diagnostics distinguish a menu choice from a confirmed action.** This helps investigate TikTok's native Not interested choices; it does not add a universal one-tap LIVE shortcut or claim that every LIVE auction layout is recognized.

<details>
<summary>Older changelogs: 1.3.0 through 1.0.0</summary>

These notes describe the behavior and verification reported at the time. The [source tags](https://github.com/itschase/BlockTok/tags) preserve earlier code versions.

## 1.3.0 · Search Shop, LIVE controls, and diagnostics

- Restored the Block, Flag and Quick Send controls on opened LIVE streams. Flag and Quick Send still follow your diagnostics settings.
- Fixed automatic diagnostic uploads being rejected when local-only trace labels were included. Settings now shows whether GitHub acknowledged the upload.
- Auto-blocking for TikTok Shop in Search now requires a verified Shop signal on the video you’re watching. It rechecks the video before sending the block and advances only after confirmation.
- **Not interested** on For You LIVE cards now uses TikTok’s LIVE feedback action for that card. A creator’s LIVE badge on a regular video no longer makes BlockTok treat it as a LIVE card.
- Diagnostics now distinguish why a decision was made, whether an action was sent, and whether TikTok confirmed it.

Search Shop blocking and For You LIVE feedback were checked on an iPhone running TikTok 48.1.0. The stable arm64 build from main passed the build and packaging checks.

### 1.2.76 · Keep opted-in session uploads running

- A failed policy refresh no longer clears a still-valid session upload grant.
- An explicit server denial or user opt-out still stops automatic uploads.

### 1.2.75 · Presentation pacing and build verification

- Added in-app presentation and dispatch pacing to prevent specific false-positive dialogs from interrupting playback. The module is pinned byte-for-byte in CI.
- The arm64 build, automated tests, and packaging passed. This release was not tested on a physical iPhone.

### 1.2.74 · Stable arm64 build

- Preserved TikTok verification behavior from 1.2.73. The build, automated tests, and packaging passed. This release was not tested on a physical iPhone.

### 1.2.73 · Diagnostics and playback tracing

- **Flag and Send.** The diagnostic preview can show a verified public handle and other usable public details for an explicitly flagged post. The final issue can include only the fields shown in that preview. Text withheld by privacy checks, content missing from the visible item, and ambiguous identity have separate outcomes.
- **Quick Send.** During an eligible, opted-in automatic session, tap the paper plane to append a redacted batch to that session's issue without opening the preview. Use Settings → Send diagnostics to review and explicitly publish flagged public-post details.
- **Reports and receipts.** Published reports can link local visit and operation numbers to detector decisions, block replies, pager requests, and observed transitions. Bounded UI summaries distinguish incomplete observations from confirmed absence. Flag and outcome rows take priority at the export limit. The upload checkmark requires a matching GitHub publication receipt.
- **Playback and interruptions.** Search records the requested index and early and late settlement evidence, along with separate Flag and Quick Send availability. LIVE feedback keeps observed navigation separate from a verified action result. TikTok's ordinary verification and external navigation remain available.
- **Button appearance.** Glyph opacity is shared by the floating controls. Upload animation responds to scene visibility and Reduce Motion.

The ARM64 build and automated checks passed. The Flag-to-GitHub and same-session Quick Send flows have not yet been verified end to end on a physical iPhone. Search playback and LIVE auction detection remain open issues. [Device checks](https://github.com/itschase/BlockTok/blob/5a379299be3c794b139bb85e5fd03155257fc35d/docs/testing.md) · [Diagnostics #69](https://github.com/itschase/BlockTok/issues/69)

### 1.2.72 · 2026-12-12 — Adjustable, borderless controls

- **Block, Not interested, Flag, and Quick Send** have translucent, borderless backgrounds and independently adjustable center symbols. Background opacity and glyph opacity are independent.
- **Settings → Button opacity** adds four independently saved sliders from **40% to 90%**, with live samples. The revised 1.2.72 download adds a shared **Icon opacity** slider from **30% to 70%**, with a **50%** default. Quick Send uses both settings in the blue idle, yellow upload, and green confirmation states.
- The update does not change targeting, reporting consent, or upload timing. Opacity bounds, iPhone ARM64 compilation, and packaging passed automated checks; the final appearance requires an on-device check. [PR #57](https://github.com/itschase/BlockTok/pull/57)

### 1.2.71 · 2026-12-12 — Faster diagnostic batches and clearer receipts

- Opted-in automatic uploads now run about **every two minutes** while the app is active and the server allows the build. The initial attempt is still about **15 seconds** after automatic reporting becomes eligible. Earlier incident checkpoints, retries, and server backoff still apply.
- Quick Send shows a full yellow button with a centered spinner and a pulsing glow for at least **15 seconds**. The green checkmark lasts **seven seconds** and means the report was acknowledged, not merely queued locally. Failed and unconfirmed sends never show it. The visual minimum does not delay the network request, and **Reduce Motion** disables the animation.
- The build tested quick and slow acknowledgments, failures, overlapping upload states, and version comparison for the update notice. [PR #55](https://github.com/itschase/BlockTok/pull/55)

### 1.2.7 · 2026-12-12 — Settings, per-build policy, and update notices

- The original alert menu became a scrollable settings sheet with grouped **Blocking options**, **Diagnostics and errors**, and **Updates**. Settings use switches and short descriptions; copying, previewing/sending, and clearing diagnostics remain separate actions. Clearing local diagnostics does not delete anything already posted.
- **Deep Diagnostics**, **Show Flag button**, and **Show Quick Send button** are independent. The floating controls start hidden. If someone opts in to automatic uploads, BlockTok enables Deep Diagnostics without showing the buttons.
- On launch, the client checks a small HTTPS JSON policy for its exact installed version and build, without sending a TikTok account or device identifier. Automatic uploads require both a fresh server allowance and the user's opt-in. An eligible build can offer consent once per launch; an offline or disabled build does not prompt or upload automatically. Manual report preview and submission are separate. Stable uses build number `0`; numbered previews have their own entries.
- The same response can offer verified release metadata. The app checks the correct channel and version, with a direct official GitHub fallback for updates if necessary. A newer compatible release can show a green **15-second** notice on For You. The notice opens the official release page; it does not install the update.
- A server-confirmed receipt became a separate green checkmark state. In **1.2.7** the yellow progress minimum was **10 seconds**, later raised to 15 seconds. [PR #53](https://github.com/itschase/BlockTok/pull/53) · [Worker policy](https://github.com/itschase/itschase-apps#per-build-diagnostics-and-update-policy)

### 1.2.6 · 2026-12-12 — Interruption handling and upload reliability

- Improved handling of unsolicited browser handoffs and unexpected overlays during LIVE. The project distinguished a presentation, a request to open another app, the system accepting that request, and foreground recovery. Legitimate verification must still be completed normally in TikTok; this does not mean every interruption was eliminated.
- Automatic diagnostics started attempting the first batch at about **15 seconds**. The routine schedule was then **five minutes**, with earlier incident or background checkpoints spaced by at least **30 seconds**. Upper bounds and backoff remained in place; iOS suspension can still prevent or delay delivery.
- Upload diagnostics distinguish an attempted request, a response, and an acknowledged batch. Confirmed rows clear locally; a timeout or ambiguous receipt does not clear them. Events added during the request remain available for the next batch.
- Historical phone reports showed confirmed blocks and sessions without a recorded browser launch, but did not establish that all LIVE interruptions were gone. The final release was built for physical iPhone and passed CI; on-device behavior can differ. [PR #42](https://github.com/itschase/BlockTok/pull/42)

### 1.2.5 and Preview 12 · 2026-12-12 — Readable issues and less intrusive upload controls

- Changed routine opt-in uploads from the initial 30-second schedule to **five minutes**. Sessions reused one public issue, and acknowledged rows were cleared so later batches contained newer events. Long formatted reports were split for GitHub's limits with a wrapped layout.
- Made Flag and Send smaller and translucent, with a shared draggable position independent of Block and Not interested. Send displayed a refresh-style upload indicator, with a stationary state under Reduce Motion.
- Update checks led to the exact official release page rather than exporting or downloading the dylib within iOS. Replacing a signed tweak still takes place on a computer. Preview 12 tested these changes ahead of stable and did not take over the stable channel. Its download and temporary feed fallback are retired. [PR #37](https://github.com/itschase/BlockTok/pull/37)

### 1.2.4 · 2026-12-12 — Opt-in public session diagnostics

- Advanced diagnostics became local by default, with a separate consent prompt before automatic sharing. Turning uploads off did not turn local diagnostics off.
- The first opted-in session workflow opened one public GitHub issue per app session and initially appended new redacted events about **every 30 seconds** while active. Manual report sends remained separate. The diagnostic panel explained the orange missed-block marker and how to capture interruptions and missed Shop or Short Drama detections.
- The expanded timeline helped compare sequences around LIVE interruptions; at this point the release explicitly did not claim the Safari redirect was fixed. [1.2.4 source](https://github.com/itschase/BlockTok/tree/v1.2.4)

### 1.2.2–1.2.3 · Development builds — Direct filing, playback, and incident evidence

- Manual submissions gained an explicit public-sharing notice and direct Worker filing of complete redacted diagnostics into the BlockTok repo. Versioned issue titles and issue notifications replaced the older scheduled filing workflow for new submissions. The Worker appended long logs in chunks rather than pointing only to a temporary inbox. GitHub issue history and temporary server copies have different retention.
- Verified block requests and playback advancement became distinct stages. Where supported, the next item can load while the original block reply finishes. The client rechecks newly visible playback afterward and distinguishes a matched candidate, native send, reply, pager request, and actual item change. It does not treat an uncertain request or a swipe alone as success.
- Diagnostics added local operation labels, room and focus transitions, modal and cover observations, user-action timing, and narrowly scoped network outcomes for BlockTok-owned requests. The same report can show the lead-up and recovery without including raw TikTok traffic, complete URLs, or verification payloads. Overlapping or ambiguous events remain unattributed. [PR #32](https://github.com/itschase/BlockTok/pull/32)

### 1.2.1 · 2026-12-11 — Consecutive Shop detection and the missed-block workflow

- For You Shop keeps checking consecutive posts and rechecks after a confirmed block instead of stopping at a shared attempt cutoff. Later-arriving native commerce evidence can trigger another check against the post actually on screen.
- Short Drama recognizes additional native episode evidence in opened Search playback. Search evidence is bound to the centered post and creator. LIVE Shop rechecks the currently opened room after the app returns to the foreground without requiring a manual resume.
- The three automatic modes default to **On** for a verified signed-in account with no saved preference. An explicit **Off** stays off, and followed or unverified-follow-state creators are not automatically blocked.
- Deep Diagnostics introduced Flag for a missed detection: capture the pre-block context, then follow the normal manual block flow. Users could preview and explicitly send a redacted report. Earlier update work also included checksum verification and an export handoff; later releases use the official release page instead.
- The README gained a new banner, a walkthrough for missed blocks, and separate technical and installation guidance. [PR #9](https://github.com/itschase/BlockTok/pull/9)

### 1.2.0 · 2026-12-11 — Independent Shop and Short Drama modes

- **For You Shop:** Native commerce evidence must be tied to the visible video or photo post and its creator. A matching native product can qualify before the cart is tapped. A Shop badge on a profile, title text, or an ambiguous link does not qualify by itself.
- **LIVE Shop:** The opened room and its owner must match the Shop evidence. The detector checks each new host, including after an accepted advance. A feed tile or a guest is not the target.
- **Short Drama:** TikTok's creator category or a matching native episode signal can qualify on supported surfaces. This is not a general AI-content, keyword, caption, or video classifier.
- Automatic actions skip creators you follow and creators whose follow state cannot be verified. Manual Block works for supported For You and opened Search posts or the host of an opened LIVE. The gray **×** uses TikTok's recommendation feedback on supported **For You** posts; In 1.2.0, BlockTok did not submit LIVE Not interested requests; 1.3.0 adds that flow.
- Holding the gray × opens BlockTok Settings for confirmation controls and copyable diagnostics. Historical release notes recorded iPhone testing with TikTok Plus 48.1.0; tests are specific to the app build and device. [1.2.0 source](https://github.com/itschase/BlockTok/tree/v1.2.0)

### 1.1.0 · 2026-12-10

Added the gray **Not interested** shortcut on For You and native feedback matching before asking for the next item. Red Block could appear inside supported opened Search videos. The two buttons could be moved independently and remembered their positions. For You Block and Not interested were tested on an iPhone with TikTok Plus 48.1.0; that release did not yet confirm full-screen Search on-device.

### 1.0.0 · 2026-12-09

First release: a small translucent red button above the creator's profile picture on For You, with a confirmation step and a persistent drag position. The exact download was tested on an iPhone with TikTok Plus 48.1.0.

</details>

**Original release notes:** [1.3.4](https://github.com/itschase/BlockTok/blob/main/docs/release-history/v1.3.4.md) · [1.3.3](https://github.com/itschase/BlockTok/blob/main/docs/release-history/v1.3.3.md)
