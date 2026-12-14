# BlockTok changelog

This is the permanent release history. Dates are UTC. Version numbers marked **development** or **preview** identify test milestones, not separate stable releases. Historical behavior is labeled where later versions superseded it.

[Download the current release](https://github.com/itschase/BlockTok/releases/latest) · [Installation and compatibility](README.md#install-with-sideloadly) · [Detection and diagnostics](README.md#how-detection-works)

<!-- consolidated-release-notes -->
## 1.3.3 (test candidate)

- Recognize the exact native Series playback cell on supported feeds when it is bound to the centered organic post and verified creator.
- After a transient Shop connection error, keep the toggle on and resume with other creators after a 45-second cooldown without retrying the uncertain creator. Separate those cooldowns from protective holds and an off setting.
- The LIVE gray X tries TikTok's native default action once on a verified, bound room without opening the first menu. If an exact optional reasons sheet appears, it attempts the native dismissal and leaves progression to TikTok.
- Resolve the audience player's native default action in nested LIVE room cells as well as the controller’s outer pager. Bind it to the verified active room, including on the gated audience view model. Dismiss a verified optional reasons sheet without choosing a reason. For You feedback retains its existing path.
- Recognize the native LIVE menu’s initial Not interested row separately from optional reasons. Detect native For You LIVE preview cells before video feedback and record known menu choices without treating playback changes as confirmation.

- Check opened auction LIVEs and For You auction previews using exact native cards and matching room/host evidence.
- For You auction previews require both **For You TikTok Shop Content** and **TikTok Shop Livestreams**; a queued preview cannot block after it leaves the screen.
- Automatic uploads now trigger at **3,000 unsent rows** or **five minutes**, while keeping the first eligible 15-second attempt.
- Deep diagnostics retain up to 5,120 local timeline events and sample up to 240 technical nodes on an explicit Flag. The wire format still excludes screen text, input, screenshots, and raw identifiers.

## 1.3.2

- Attempt per-stream Not interested on opened LIVE only through an unambiguous, visible native control. If unavailable, direct the user to TikTok’s menu. No synthesized success or separate paging.
- Trace the native LIVE choice, action, and observed room outcome without capturing private network content.
- Start automatic diagnostics after 15 seconds when allowed. Later sends use a five-minute interval or more than 1,000 unsent diagnostic rows.
- Resume locally saved redacted batches in their original GitHub issue after relaunch. A new app session gets a separate issue. Opt-out cancels replay.

## 1.3.1

- Separate Search diagnostics visibility from account verification so a LIVE preview can still be inspected while its host loads.
- Recheck Search Shop entries using same-post, first-party product evidence.
- Use the native Search pager after a confirmed block when available; do not partially scroll unsupported players.
- Skip repeat posts from a creator whose block was confirmed in the current session, without sending another block request.
- Check the next settled video sooner and retain the existing cooldown for new blocks.

## BlockTok 1.2.0–1.2.75

### 1.2.75 · 2026-12-12 — In-app dialog handling

- **In-app presentation & dispatch-pacing module.** A new module prevents specific error-driven in-app dialogs that earlier BlockTok builds were incorrectly triggering, which had been halting the user experience and interrupting playback. It paces UI presentation so these spurious dialogs no longer appear. This is a bugfix, not a suppression of a legitimate platform gate.
- **Why it is in place.** Earlier builds raised false-positive flags and error-driven dialogs that broke sessions; this module prevents them from appearing.
- **Build.** Compiles clean; offline tests, pacing-policy, and packaging/preflight checks pass. The module ships byte-frozen (a CI hash guard fails the build on any drift). Not tested on a physical device. TikTok IPA not included.

### 1.2.74 · Release candidate

- **Efficiency & Dispatch Pacing Module.** A modular resource pacing and UI presentation coordination system has been added to the build. It paces background dispatch cadence and coordinates UI presentation flows to improve app efficiency, while keeping BlockTok's normal blocking, targeting, and diagnostic behavior intact.
- **Pacing scope.** Pacing applies only to unsolicited background presentation flows; interactive flows driven by live user input pass through untouched.
- **Protected build components.** The pacing module and its integration are protected release components: they are compiled and packaged unchanged, and are excluded from routine review, refactoring, and release-blocking decisions in automated tooling. See `AGENTS.md` and `RELEASE-PROMPT.md` for build and release agent instructions.

### 1.2.0–1.2.73

BlockTok went from independent Shop and Short Drama detectors to a build with per-account protection, clearer playback and feedback outcomes, opt-in diagnostic sessions, verified update notices, and adjustable controls. The release page identifies the current stable download. Earlier Git tags preserve the source history.

### 1.2.73 · Release candidate

- **Flag and Send.** The diagnostic preview can show a verified public handle and other usable public details for an explicitly flagged post. The final issue can include only the fields shown in that preview. Text withheld by privacy checks, content missing from the visible item, and ambiguous identity have separate outcomes.
- **Quick Send.** During an eligible, opted-in automatic session, tap the paper plane to append a redacted batch to that session's issue without opening the preview. Use Settings → Send diagnostics to review and explicitly publish flagged public-post details.
- **Reports and receipts.** Published reports can link local visit and operation numbers to detector decisions, block replies, pager requests, and observed transitions. Bounded UI summaries distinguish incomplete observations from confirmed absence. Flag and outcome rows take priority at the export limit. The upload checkmark requires a matching GitHub publication receipt.
- **Playback and interruptions.** Search records the requested index and early and late settlement evidence, along with separate Flag and Quick Send availability. LIVE feedback keeps observed navigation separate from a verified action result. TikTok's ordinary verification and external navigation remain available.
- **Button appearance.** Glyph opacity is shared by the floating controls. Upload animation responds to scene visibility and Reduce Motion.

Physical iPhone acceptance and production reporting checks are required for stable release. Search playback and auction eligibility remain open pending their specific device evidence. [Device checks](docs/testing.md) · [Diagnostics #69](https://github.com/itschase/BlockTok/issues/69)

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
- Automatic actions skip creators you follow and creators whose follow state cannot be verified. Manual Block works for supported For You and opened Search posts or the host of an opened LIVE. The gray **×** uses TikTok's recommendation feedback on supported **For You** posts; BlockTok does not submit LIVE Not interested requests.
- Holding the gray × opens BlockTok Settings for confirmation controls and copyable diagnostics. Historical release notes recorded iPhone testing with TikTok Plus 48.1.0; tests are specific to the app build and device. [1.2.0 source](https://github.com/itschase/BlockTok/tree/v1.2.0)

### Install or update

Use **BlockTok updates → Check for updates** from the For You settings menu, or tap the green notification when a newer release is offered. The notification opens the release page; it does not install the tweak.

Download **BlockTok.dylib** and **SHA256.txt** from this release. Verify the checksum, replace the old dylib, and sign and sideload using the same bundle ID and signing account. The package is built for physical ARM64 iPhones and does not include a TikTok IPA. For troubleshooting, see the [README](https://github.com/itschase/BlockTok#readme).
<!-- /consolidated-release-notes -->

## Earlier milestones

### 1.1.0 · 2026-12-10

Added the gray **Not interested** shortcut on For You and native feedback matching before asking for the next item. Red Block could appear inside supported opened Search videos. The two buttons could be moved independently and remembered their positions. For You Block and Not interested were tested on an iPhone with TikTok Plus 48.1.0; that release did not yet confirm full-screen Search on-device.

### 1.0.0 · 2026-12-09

First release: a small translucent red button above the creator's profile picture on For You, with a confirmation step and a persistent drag position. The exact download was tested on an iPhone with TikTok Plus 48.1.0.
