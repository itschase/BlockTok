# BlockTok

**Block a creator or mark a post Not interested without opening their profile.** BlockTok adds shortcuts to TikTok on iPhone and can automatically block creators posting TikTok Shop content or native Short Drama.

[**Download for iPhone**](https://github.com/itschase/BlockTok/releases/latest) · [Install](#install-with-sideloadly) · [How detection works](#how-detection-works) · [Report a missed block](#report-a-missed-block)

<img src="docs/blocktok-banner.png" width="100%" alt="BlockTok’s Block and Not interested shortcuts over TikTok’s For You feed" />

## What it does

| Feature | Where it works | What triggers it |
| --- | --- | --- |
| **For You TikTok Shop Content** | For You videos and photo posts | A native TikTok Shop product signal tied to the post on screen. You don’t need to tap the orange cart. |
| **TikTok Shop Livestreams** | Inside an opened LIVE | Native commerce evidence tied to that room and host. BlockTok can ask TikTok to advance to the next room. |
| **Short Drama TV & Movie Clips** | For You, opened Search playback, and supported creator profiles you open | TikTok’s Short Drama creator category or native episode evidence. This includes some recycled clips and AI-generated mini-dramas, often called *AI slop*. It is not a general AI-content detector. |

**Auto-blocking blocks accounts, not just individual posts.** It skips creators you follow and creators whose follow status can’t be verified. The three switches are independent. They start on for a verified signed-in account with no saved choice; a saved Off stays off.

### On-screen controls

| Control | Action |
| --- | --- |
| **Red Block** | Blocks the visible creator on For You or in opened Search playback, or the host inside an opened LIVE. Confirmation is on by default. |
| **Gray × Not interested** | Sends TikTok’s native recommendation feedback on For You without opening Share or blocking the creator. It requests the next post only after matching native feedback confirmation. |
| **Orange Flag** | Records why an on-screen post may have been missed, then uses the normal manual Block action. Turn on **Show Flag button** under Diagnostics and errors. Available with Deep Diagnostics in For You and opened Search playback. |
| **Quick Send (paper plane)** | During an eligible, opted-in session, appends a redacted batch without opening a dialog. Otherwise opens the manual preview. |

Hold **×** on For You for about five seconds to open **BlockTok Settings**. Drag the red and gray buttons independently; Flag and Quick Send are hidden by default and have their own switches under **Diagnostics and errors**. If both are visible, drag them as a pair without moving either quick-action button. VoiceOver provides settings and placement-reset actions. The upload indicator stays still when Reduce Motion is on.

**Button opacity:** In BlockTok Settings, use the 40–90% sliders to adjust the borderless Block, Not interested, Flag, and Quick Send backgrounds independently. The separate **Icon opacity** slider controls all four center symbols together, from 30% to 70% (50% by default). Quick Send respects both settings when it turns yellow or green.

### Diagnostic upload status

The blue paper airplane turns into a yellow, softly pulsing upload button with a centered spinner for at least 15 seconds. A green checkmark lasts seven seconds only after BlockTok receives a matching GitHub publication receipt. The timing is visual: uploads start immediately, and unconfirmed uploads do not show success.

**From 1.2.7:** Automatic diagnostics need both your opt-in and a fresh allowance for your exact build from the BlockTok server. If the server disables the build or cannot confirm the policy, automatic reporting stops; manually previewed reports remain available. Newer releases for your channel can show a green update notice for 15 seconds once the For You screen is ready. The notice does not install anything.

### Release history

See the [changelog](CHANGELOG.md) for the complete 1.2 release history, historical timing, technical changes, and validation notes.

## Install with Sideloadly

BlockTok is a **dylib**, not an app or a TikTok download. You need [Sideloadly](https://sideloadly.io/), an iPhone, an Apple Account, and a compatible TikTok IPA you’re authorized to modify. The current automatic detectors target **TikTok 48.1.0 on iPhone**.

1. Download **BlockTok.dylib** and **SHA256.txt** from the [latest stable release](https://github.com/itschase/BlockTok/releases/latest). Connect and unlock your iPhone, then load your IPA in Sideloadly.
2. In **Advanced Options**, enable **Inject dylibs/frameworks**, add the file using **+dylib/deb**, and use **Apple ID Sideload** with **Cydia Substrate** enabled. Include only one BlockTok dylib.
3. Select **Start**. Open the sideloaded TikTok, go to For You, and hold **×** to review the automatic modes.

<details>
<summary>Side-by-side installs, updates, and setup screenshot</summary>

To keep the App Store copy, turn off **Use automatic bundle ID** and append **.blocktok** to the bundle ID shown for your IPA. When replacing an existing BlockTok install, keep its bundle ID and signing account and replace the old dylib entry.

<img src="docs/sideload-preview.webp" width="602" alt="Sideloadly with a TikTok IPA and BlockTok.dylib selected" />

On Windows, run `Get-FileHash .\BlockTok.dylib -Algorithm SHA256` from the download folder. Compare the hash to **SHA256.txt** before sideloading.

</details>

## Update notifications

When you open or return to TikTok, BlockTok can check for a newer release once the **For You** feed is ready. If it finds an update for your release channel, it shows a **green notice for 15 seconds**. Tap it to open that version's GitHub release page. Foreground notices are on by default; you can turn them off without disabling manual checks.

| If you want to… | What to do |
| --- | --- |
| **Check manually** | On For You, press and hold the gray **×**. Open **BlockTok updates** and tap **Check for updates**. This works with foreground notices turned off. |
| **Find the stable download** | Open [Latest stable release](https://github.com/itschase/BlockTok/releases/latest). Stable builds don't advertise numbered previews. |
| **Install the update** | On your computer, download **BlockTok.dylib** and **SHA256.txt** and verify the checksum. In Sideloadly, replace the old dylib entry, keep the same bundle ID and signing account, and sideload again. Include only one BlockTok dylib. |

The notice does not download or install anything on your iPhone. If you missed it, use **Check for updates** or visit GitHub on your computer.

## Compatibility and troubleshooting

Older TikTok builds may still show manual controls without supporting automation. Region, account eligibility, TikTok experiments, and other injected tweaks can change what is visible or supported. A build passing CI doesn’t prove it works on your particular phone.

- **Missing buttons?** Open the sideloaded copy and confirm you injected only one BlockTok dylib. For LIVE, open a room; a feed tile isn’t an active LIVE.
- **Not sure who was blocked?** Open TikTok’s **Settings and privacy → Privacy → Blocked accounts**. Verify the account there before retrying. You can undo a block from that list.
- **TikTok asks for verification?** Complete it using TikTok’s normal flow. If the prompt doesn’t work in the modified copy, use the official unmodified app. Don’t repeatedly trigger native actions or share a verification link.

## How detection works

At a high level: **observe the current surface → match native evidence → verify the target → send a native action → record the reply**. A change in the visible post, room, account, or focus can invalidate a pending action.

### For You Shop: match the product to the post

BlockTok watches for native commerce data and the product renderer, including the compact link used for the orange cart. Detection can happen during setup or presentation, before you interact with the link. A qualifying product signal must bind to the exact current post and author. A prepared card for the next video, an affiliate or generic link, a product title, a Featured Shop Creator profile badge, or an ambiguous paid placement is not enough on its own.

The detector rechecks as playback settles or commerce evidence arrives late. A verified candidate may still wait behind a native request or cooldown; a match doesn’t mean a block has already been sent. Shop can keep checking consecutive posts and doesn’t share Short Drama’s eight-attempt cap.

### Short Drama: use native categories and episode evidence

TikTok’s populated **Short Drama** creator category can qualify independent of an on-screen button. Native episode controls and PineDrama banners can also qualify when their evidence is tied to the exact post and creator. BlockTok does not open profiles to classify posts, read screenshots, transcribe videos, or treat captions, hashtags, bios, and handles as classification signals.

Search detection runs on the centered item in **opened video playback**, not the search text, results grid, or a neighboring result. Short Drama on an eligible profile runs only on a profile you intentionally opened. Short Drama has a session attempt limit, so long sessions don’t imply unlimited automatic blocks.

### LIVE Shop: identify the room and host, not a tile

BlockTok looks for a matching room and owner before acting. It can recognize native room commerce data, a shopping bag or showcase, or qualifying Shopping Ranking evidence tied to that room. Generic ranking text, a guest, and a preview tile don’t identify the target.

A new host normally gets a **10-second** load window. After four consecutive confirmed automatic blocks, the window can extend to **16 seconds**. A new room starts a fresh check; there’s no shared eight-host cutoff. BlockTok defers automatic LIVE actions when playback is not focused or is covered. On return, it checks the currently visible room again.

### Block requests, pager responses, and feedback

Before sending an automatic request, BlockTok rechecks the signed-in account, enabled mode, visible post or room, exact target, and follow state. In supported flows it can request the next item after the block request starts, without waiting for the reply, as long as it is still on the original item. If not already advanced, it can try after confirmation while the original item is still eligible. A pager accepting an advance, an item disappearing, and a successful block are **three separate outcomes**. An uncertain request is not counted as success and doesn’t automatically replay against the same LIVE host.

The gray **×** uses the recommendation-feedback path, not the account-block path. If a matching reply can’t be verified, the shortcut doesn’t claim success or advance on that basis. BlockTok doesn’t submit LIVE Not interested feedback.

<details>
<summary>Source map and what the tests cover</summary>

| File | What to look for |
| --- | --- |
| [BlockTok.m](BlockTok.m) | Surface and identity checks, commerce and drama evidence, native action results, paging, overlays, and interruption observations. |
| [BlockTokReports.h](BlockTokReports.h) | Redacted event projection, report previews, public diagnostic requests, and session batching. |
| [BlockTokSessionPolicy.h](BlockTokSessionPolicy.h) | Timing gates and which server receipts qualify as acknowledgments. |
| [BlockTokUpdates.h](BlockTokUpdates.h) | Update-channel selection, release metadata, and notice behavior. |
| [BlockTokPlacement.h](BlockTokPlacement.h) | Safe-area bounds, drag placement, and positioning the diagnostic controls. |

[GitHub Actions](https://github.com/itschase/BlockTok/actions/workflows/build.yml) builds an ARM64 dylib for physical iPhones, packages it with **SHA256.txt**, and runs offline checks for identity, native replies, paging, placement, reports and update policy. It doesn’t sign an IPA, launch TikTok, or verify a real account action. Use the [device acceptance checklist](docs/testing.md) for hardware and account-level tests.

</details>

## Report a missed block

1. On For You, hold **×** for about five seconds and check that **Deep diagnostics** is on. Local diagnostics are on by default unless you turned them off.
2. Turn on **Show Flag button** under **Diagnostics and errors**. On a missed Shop or Short Drama post, tap the **orange flag** while the post is still visible, before opening the product link or swiping. The flag records the pre-block state, then follows your normal manual confirmation setting.
3. Choose **Send diagnostics** in Settings, review the public preview, and send. The preview lists any verified public creator handle, display name, category, caption, or product label captured for the Flag. Fields that could not be verified or passed through the privacy filter are shown as unavailable or withheld. For a LIVE interruption, return to For You and send from the **same app session** so the lead-up is still in the timeline. Include the screen and what you expected if you add context to the issue.

| Symptom | Useful evidence |
| --- | --- |
| A Shop or Short Drama post slipped through | Flag the post. This distinguishes no native signal, a matched candidate waiting to send, a protected creator, and an unconfirmed request. |
| LIVE didn't advance, Safari opened, or a gray cover appeared | Record whether it happened entering a room, swiping, or after an action; note whether playback came back when you returned. Don’t paste the address from Safari. |
| Not interested didn’t work | Say whether you used the gray **×** or TikTok’s menu. A tap or swipe alone doesn’t confirm that TikTok accepted the feedback. |
| A diagnostic didn't upload | Note whether it was a manual send or an automatic session, the build, and any displayed error. Copy the timeline before reinstalling if you need to keep it. |

### Automatic session uploads

Automatic uploads are **opt-in** and create one public GitHub issue for the active diagnostic session. Choose **Not now** to keep logs local, or change **Automatic uploads** in BlockTok Settings. Accepting automatic uploads turns on Deep Diagnostics. Use the separate controls if you also want Flag or Quick Send on screen.

During an eligible automatic session, **Quick Send** requests an append to the session issue without opening a dialog. It waits for any pending batch and the applicable retry time. Automatic batches share the redacted timeline. Use **Settings → Send diagnostics** to preview and publish the public fields captured by an explicit Flag.

In **1.2.71**, the first automatic upload is attempted after about **15 seconds** while active. Routine batches run about every **two minutes**. A recorded interruption or app backgrounding can request an earlier checkpoint, with incident attempts spaced by at least **30 seconds**. These are timing targets, not delivery guarantees: iOS may suspend the app and the server can ask it to retry later. A force-quit isn’t guaranteed to flush the buffer.

<details>
<summary>How batches, acknowledgments, and redaction work</summary>

The client turns eligible local events into a bounded, versioned report before sending them. Schema 3 records relative time, category, outcome, local visit and operation numbers, and structured details. Rows can link a detector decision, request, native reply, pager request, and later playback observation. The structural summary reports changes to visible classes and controls within a capture budget. The counts show where rows were skipped, trimmed, or coalesced.

The first acknowledged batch opens an issue. Later batches append to it. The receiver splits long reports across the issue body and comments in order. The green check appears after GitHub publication is confirmed for the matching batch. Retries reuse the same batch, and events recorded during a send stay available for the next one.

The redacted timeline contains versions, UI structure, focus and playback observations, decision labels, route categories, and technical timing. Public post fields appear only in a reviewed manual Flag report. The client filters unsupported or sensitive text before display and the receiver checks each field again. **Stop automatic uploads** prevents future automatic batches. Previously published issues remain on GitHub.

**Copy diagnostics** is a separate local troubleshooting action. To confirm publication, use Send or Quick Send and verify the resulting issue or session comment.

</details>

## Why I built it

My For You feed was flooded with Shop posts and accounts posting movie and TV clips. Sometimes **Not interested** wasn’t available. I’d open the profile, block the account, and return to a feed that had refreshed. I wanted the button right on For You.

[BSD Zero Clause license](LICENSE). Unofficial and unaffiliated with TikTok or Apple.
