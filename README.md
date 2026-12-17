# BlockTok

**Block a creator or tell TikTok you’re not interested without leaving the feed.** BlockTok is an unofficial iPhone dylib with in-feed shortcuts and optional account-level blocking for supported TikTok Shop posts, Shop LIVE rooms, and native Short Drama.

[![iOS ARM64 DYLIB](https://img.shields.io/badge/iOS-ARM64%20DYLIB-6D4292?style=for-the-badge&labelColor=24283B&logo=apple&logoColor=white)](#install-with-sideloadly)
[![Latest stable BlockTok release](https://img.shields.io/github/v/release/itschase/BlockTok?style=for-the-badge&label=Stable%20release&logo=github&logoColor=white&labelColor=24283B&color=315CA8)](https://github.com/itschase/BlockTok/releases/latest)
[![Tested with TikTok Plus 48.1.0](https://img.shields.io/badge/Tested%20with-TikTok%20Plus%2048.1.0-176B70?style=for-the-badge&logo=tiktok&logoColor=white&labelColor=24283B)](#compatibility-and-troubleshooting)
[![BSD Zero Clause license (0BSD)](https://img.shields.io/badge/License-0BSD-49566D?style=for-the-badge&labelColor=24283B)](LICENSE)
[![kofi: buy me a coffee](https://img.shields.io/badge/kofi-buy%20me%20a%20coffee-blue?style=for-the-badge)](https://ko-fi.com/itschase)

[**Download for iPhone**](https://github.com/itschase/BlockTok/releases/latest) · [Install with Sideloadly](#install-with-sideloadly) · [Update](#how-to-update) · [Diagnostics and privacy](#diagnostics-and-privacy) · [Report a missed block](#report-a-missed-block)

<img src="docs/blocktok-banner.png" width="100%" alt="BlockTok’s Block and Not interested shortcuts over TikTok’s For You feed" />



## What it does

| Feature | Where it works | What triggers it |
| --- | --- | --- |
| **For You TikTok Shop Content** | For You videos and photo posts, and supported opened Search videos | A native TikTok Shop product signal tied to the post on screen. You don’t need to tap the orange cart. |
| **TikTok Shop Livestreams** | Inside an opened LIVE | Native commerce evidence tied to that room and host. BlockTok can ask TikTok to advance to the next room. |
| **Short Drama TV & Movie Clips** | For You, opened Search playback, and supported creator profiles you open | TikTok’s Short Drama creator category or native episode evidence. This includes some recycled clips and AI-generated mini-dramas, often called *AI slop*. It is not a general AI-content detector. |

**Auto-blocking blocks accounts, not just individual posts.** It skips creators you follow and creators whose follow status can’t be verified. The three switches are independent. They start on for a verified signed-in account with no saved choice; a saved Off stays off.

### On-screen controls

| Control | Action |
| --- | --- |
| **Red Block** | Blocks the visible creator on For You or in opened Search playback, or the host inside an opened LIVE. Confirmation is on by default. |
| **Gray × Not interested** | Uses TikTok’s recommendation feedback on supported For You posts, LIVE previews, and opened LIVE rooms without blocking the creator. |
| **Orange Flag** | Marks the current item as a missed detection and records what BlockTok saw before attempting any eligible manual block. Get the [setup and reporting steps](#report-a-missed-block). |
| **Quick Send (paper plane)** | Requests a redacted batch during an eligible, opted-in session. Otherwise it opens a [report preview](#optional-flag-and-quick-send-buttons); it does not upload on tap. |

Hold **×** on For You for about five seconds to open **BlockTok Settings**. Drag the red and gray buttons independently; Flag and Quick Send are hidden by default and have their own switches under **Diagnostics and errors**. If both are visible, drag them as a pair without moving either quick-action button. VoiceOver provides settings and placement-reset actions. The upload indicator stays still when Reduce Motion is on.

**Button opacity:** In BlockTok Settings, use the 40–90% sliders to adjust the borderless Block, Not interested, Flag, and Quick Send backgrounds independently. The separate **Icon opacity** slider controls all four center symbols together, from 30% to 70% (50% by default). Quick Send respects both settings when it turns yellow or green.

**Update to 1.3.4** for the first-tap fix in opened LIVE rooms. On 1.3.3, if the gray × says the one-tap action is unavailable, open TikTok’s own LIVE menu and choose **Not interested** once. The gray × may then work for later rooms in that app session. This workaround is only for the gray ×, not the red Block button. See [#142](https://github.com/itschase/BlockTok/issues/142).

See the [changelog](CHANGELOG.md) for release history and validation notes.

## Install with Sideloadly

[![Install with Sideloadly](https://img.shields.io/badge/Install%20with-Sideloadly-315CA8?style=for-the-badge&labelColor=24283B)](https://sideloadly.io/)
[![iOS ARM64 DYLIB](https://img.shields.io/badge/iOS-ARM64%20DYLIB-6D4292?style=for-the-badge&labelColor=24283B&logo=apple&logoColor=white)](https://github.com/itschase/BlockTok/releases/latest)
[![Latest stable BlockTok release](https://img.shields.io/github/v/release/itschase/BlockTok?style=for-the-badge&label=Stable%20release&logo=github&logoColor=white&labelColor=24283B&color=315CA8)](https://github.com/itschase/BlockTok/releases/latest)

BlockTok is a **dylib**, not an app or a TikTok download. You need [Sideloadly](https://sideloadly.io/), an iPhone, an Apple Account, and a compatible TikTok IPA you’re authorized to modify. BlockTok was tested on iPhone with **TikTok Plus 48.1.0**, a pre-modified TikTok IPA. BlockTok does not distribute the IPA.

> [!IMPORTANT]
> **Developer Mode is required on iOS 16 or later** to open the copy installed with Sideloadly. On your iPhone, go to **Settings → Privacy & Security → Developer Mode** (under **Security**). Turn it on and tap **Restart**. After restarting, unlock your iPhone, confirm that you want to enable Developer Mode, and enter your passcode if prompted.
>
> If **Developer Mode** isn’t listed yet, connect and trust the computer, start the first install in Sideloadly, then check Settings again before opening the app. See [Apple’s Developer Mode guide](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device/).

1. Download **BlockTok.dylib** and **SHA256.txt** from the [latest stable release](https://github.com/itschase/BlockTok/releases/latest). Connect and unlock your iPhone, then load your IPA in Sideloadly.
2. In **Advanced Options**, enable **Inject dylibs/frameworks**, add the file using **+dylib/deb**, and use **Apple ID Sideload** with **Cydia Substrate** enabled. Include only one BlockTok dylib.
3. Select **Start**. Once the install completes and Developer Mode is enabled, open the sideloaded TikTok, go to For You, and hold **×** to review the automatic modes.

<details>
<summary>Keep the original TikTok installed (setup screenshot)</summary>

To keep the App Store copy, turn off **Use automatic bundle ID** in Sideloadly and append **.blocktok** to your IPA’s bundle ID (for example, `com.zhiliaoapp.musically.blocktok`). Choose that same custom ID each time you [update](#how-to-update) the modified copy.

<img src="docs/sideload-preview.webp" width="602" alt="Sideloadly with a TikTok IPA and BlockTok.dylib selected" />

On Windows, run `Get-FileHash .\BlockTok.dylib -Algorithm SHA256` from the download folder. Compare the hash to **SHA256.txt** before sideloading.

</details>

<a id="update-notifications"></a>

## How to update

When you open or return to TikTok, BlockTok can check for a newer release. Once **For You** is ready, a **green update banner** appears for 15 seconds if there is a newer release for your channel. Tap it to open that version’s GitHub release page. If you miss it or have turned off update banners, hold **×** for five seconds and choose **BlockTok updates → Check for updates**.

BlockTok can’t install an update inside a sideloaded app. Sorry for the extra step: you’ll need to replace the dylib in Sideloadly and sideload the TikTok IPA again.

1. Download **BlockTok.dylib** and **SHA256.txt** from the [latest stable release](https://github.com/itschase/BlockTok/releases/latest). Verify the downloaded file against the checksum.
2. Open your compatible TikTok IPA in Sideloadly. Replace the old dylib entry under **Advanced Options**. Include only one BlockTok dylib.
3. Use the **same bundle ID and signing account** as the existing BlockTok install. If you set up side-by-side TikTok copies, keep **Use automatic bundle ID** off and reuse the exact ID ending in **.blocktok**. Don’t append the suffix twice or switch back to the original TikTok bundle ID.
4. Sideload over your existing BlockTok copy without deleting it first. Your saved settings should carry over with the same app identity; deleting the app or installing under a different bundle ID can reset them.

BlockTok separately checks whether I’m requesting diagnostics for **your installed build**. An update notice does not enable uploads. If the request for an older build is turned off, that build stops sending automatic reports once it no longer has a valid allowance. A newer eligible build can ask you to opt in if automatic diagnostics aren’t already enabled.

## Compatibility and troubleshooting

**Tested on iPhone with TikTok Plus 48.1.0**, a pre-modified TikTok IPA. That is not a promise of compatibility with every IPA, future TikTok release, or iOS version. Older app versions may show manual controls without supporting automation. Region, account eligibility, TikTok experiments, and other tweaks can also change what works. CI verifies the build and offline tests, not playback on your phone.

- **Missing buttons?** Open the sideloaded copy and confirm you injected only one BlockTok dylib. For LIVE, open a room; a feed tile isn’t an active LIVE.
- **Not sure who was blocked?** Open TikTok’s **Settings and privacy → Privacy → Blocked accounts**. Verify the account there before retrying. You can undo a block from that list.
- **TikTok asks for verification?** Complete it using TikTok’s normal flow. If the prompt doesn’t work in the modified copy, use the official unmodified app. Don’t repeatedly trigger native actions or share a verification link.

## How detection works

At a high level: **observe the current surface → match native evidence → verify the target → send a native action → record the reply**. A change in the visible post, room, account, or focus can invalidate a pending action.

### For You Shop: match the product to the post

BlockTok watches for native commerce data and the product renderer, including the compact link used for the orange cart. Detection can happen during setup or presentation, before you interact with the link. A qualifying product signal must bind to the exact current post and author. A prepared card for the next video, an affiliate or generic link, a product title, a Featured Shop Creator profile badge, or an ambiguous paid placement is not enough on its own.

BlockTok used to depend more heavily on elements rendering while you were looking at a post. It now combines the native data TikTok provides with what was actually rendered. When you scroll quickly, BlockTok can briefly keep a verified recorded-post match and finish evaluating or dispatching it after you move on. It doesn’t scroll back, guess what was on an unseen post, or skip the new item because an earlier block completed. Cooldowns, follow protection, and target verification still apply. Shop doesn’t share Short Drama’s eight-attempt cap.

### Short Drama: use native categories and episode evidence

TikTok’s populated **Short Drama** creator category can qualify independent of an on-screen button. Native episode controls and PineDrama banners can also qualify when their evidence is tied to the exact post and creator. BlockTok does not open profiles to classify posts, read screenshots, transcribe videos, or treat captions, hashtags, bios, and handles as classification signals.

Search detection runs on the centered item in **opened video playback**, not the search text, results grid, or a neighboring result. Short Drama on an eligible profile runs only on a profile you intentionally opened. Short Drama has a session attempt limit, so long sessions don’t imply unlimited automatic blocks.

### LIVE Shop: identify the room and host, not a tile

BlockTok looks for a matching room and owner before acting. It can recognize native room commerce data, a shopping bag or showcase, or qualifying Shopping Ranking evidence tied to that room. Generic ranking text, a guest, and a preview tile don’t identify the target.

On a centered For You LIVE preview, both Shop toggles must be on. A matching native auction card or explicit Shop data bound to the same room and host can qualify, even if TikTok hasn’t drawn the cart yet. If TikTok exposes neither, BlockTok leaves it alone. LIVE previews are checked only while current; they don’t carry over into the recorded-post queue.

A new host normally gets a **10-second** load window. After four consecutive confirmed automatic blocks, the window can extend to **16 seconds**. A new room starts a fresh check; there’s no shared eight-host cutoff. BlockTok defers automatic LIVE actions when playback is not focused or is covered. On return, it checks the currently visible room again.

### Block requests, pager responses, and feedback

Before sending an automatic request, BlockTok rechecks the signed-in account, enabled mode, visible post or room, exact target, and follow state. In supported flows it can request the next item after the block request starts, without waiting for the reply, as long as it is still on the original item. If not already advanced, it can try after confirmation while the original item is still eligible. A pager accepting an advance, an item disappearing, and a successful block are **three separate outcomes**. An uncertain request is not counted as success and doesn’t automatically replay against the same LIVE host.

The gray **×** uses the recommendation-feedback path, not the account-block path. A LIVE ring around the creator’s avatar doesn’t turn a verified recorded video or photo carousel into a LIVE preview. If a matching reply can’t be verified, the shortcut doesn’t claim success or advance on that basis. On supported For You LIVE previews and opened LIVE rooms, the gray **×** can use TikTok’s default LIVE feedback action without opening the first menu. If a recognized optional reasons sheet appears, BlockTok tries to dismiss it without selecting a reason and lets TikTok handle the advance. An unverified room is left alone.

<details>
<summary>Source map and what the tests cover</summary>

| File | What to look for |
| --- | --- |
| [BlockTok.m](BlockTok.m) | Surface and identity checks, commerce and drama evidence, native action results, paging, overlays, and interruption observations. |
| [BlockTokReports.h](BlockTokReports.h) | Redacted event projection, report previews, public diagnostic requests, and session batching. |
| [BlockTokSessionPolicy.h](BlockTokSessionPolicy.h) | Timing gates and which server receipts qualify as acknowledgments. |
| [BlockTokUpdates.h](BlockTokUpdates.h) | Update-channel selection, release metadata, and notice behavior. |
| [BlockTokPlacement.h](BlockTokPlacement.h) | Safe-area bounds, drag placement, and positioning the diagnostic controls. |

[![GitHub Actions state for the Build BlockTok iOS dylib workflow on main](https://img.shields.io/github/actions/workflow/status/itschase/BlockTok/build.yml?branch=main&style=for-the-badge&label=Build%20%2B%20offline%20checks&logo=githubactions&logoColor=white&labelColor=24283B)](https://github.com/itschase/BlockTok/actions/workflows/build.yml?query=branch%3Amain)

[GitHub Actions](https://github.com/itschase/BlockTok/actions/workflows/build.yml) builds an ARM64 dylib for physical iPhones, packages it with **SHA256.txt**, and runs offline checks for identity, native replies, paging, placement, reports and update policy. It doesn’t sign an IPA, launch TikTok, or verify a real account action. Use the [device acceptance checklist](docs/testing.md) for hardware and account-level tests.

</details>

## Diagnostics and privacy

> [!IMPORTANT]
> Uploading a diagnostic report publishes it to the **public GitHub Issues tab**. Anyone can read it. You can use BlockTok without sharing reports, and turning uploads off does not remove issues already published.

[![Diagnostics are opt-in and redacted](https://img.shields.io/badge/Diagnostics-Opt--in%20%2B%20redacted-176B70?style=for-the-badge&labelColor=24283B)](#when-blocktok-asks-for-logs)
[![Diagnostic uploads are published to public GitHub Issues](https://img.shields.io/badge/Uploads-Public%20GitHub%20Issues-9A4C17?style=for-the-badge&logo=github&logoColor=white&labelColor=24283B)](#what-gets-shared)

### Private creator catalog (1.3.5)

BlockTok sends qualifying **public creator usernames** to the private Apps receiver by default after confirmed TikTok Shop or Short Drama blocks. A manual block only qualifies when BlockTok can match evidence on the original item. Records include the creator’s handle, category, discovery time, block source and reason code. They do not include the reporting user’s TikTok identity, a device ID, credentials or private content.

The app checks the queue about 45 seconds after a fresh launch. Undelivered records stay queued. Raw uploads expire after seven days; the deduplicated catalog is retained separately. This is independent of the optional public diagnostics below, does not use a TikTok developer API, and does not block accounts from the catalog. See [catalog details](docs/blocktok-storing-known-accounts.md).

### When BlockTok asks for logs

I only request automatic session diagnostics for specific builds when I’m investigating bugs. When TikTok opens and **For You** is ready, BlockTok checks whether your exact installed build is accepting reports. If it is and automatic diagnostics aren’t enabled, you’ll see **Enable automatic diagnostics?**

- **Enable automatic diagnostics** turns on **Deep diagnostics** and allows redacted session uploads while your build has an active request.
- **Not now** leaves automatic sharing off. If Deep diagnostics is on, you can still collect a local timeline and choose what to send manually.
- To stop sending, hold **×** on For You for **five seconds** and go to **BlockTok Settings → Diagnostics and errors → Automatic uploads**. With no current request, or if BlockTok can’t confirm it, automatic sharing stays off even if your opt-in is saved.

### What gets shared

The version fields in an automatic report are **BlockTok, TikTok, and iOS**. The rest is a redacted record of what BlockTok did, using relative timing and technical observations rather than the contents of your feed:

| What the report records | What it helps explain |
| --- | --- |
| Screen type, UI component types, playback state, and whether an overlay or control was visible | Whether a button disappeared in Search, or whether a normal video was mistaken for a LIVE. |
| Evidence detected, target verification, and reasons an action was skipped | Whether Shop evidence was missing, the creator couldn’t be verified, or BlockTok was waiting for a cooldown. |
| Action requests, replies, and next-item playback | Whether TikTok confirmed a block, whether the pager advanced, or whether playback got stuck. |
| Flagged moments, interruptions, and technical upload outcomes | What changed around the issue, whether a report was accepted, and whether any rows had to be trimmed. |

Automatic uploads don’t include screenshots, video or audio, raw screen text, your username, or raw account and post IDs. Temporary submission reference numbers help attach later batches to the same issue without identifying your account. The local diagnostic timeline and a manually reviewed Flag report are different: a Flag report may show verified **public** creator or post details such as a handle, caption, or product label. Check the preview before posting. **Copy diagnostics** is a separate local action; don’t paste raw logs or personal details into a public issue.

### Optional Flag and Quick Send buttons

Both are hidden by default. Hold the gray **×** on For You for **five seconds**, then open **BlockTok Settings → Diagnostics and errors**. Turn on **Deep diagnostics**, then enable **Show Flag button**, **Show Quick Send button**, or both.

- **Orange Flag** marks what’s on screen as a missed detection. It saves relevant evidence in the diagnostic timeline and then follows your normal manual Block confirmation setting if it can verify the target. It records the miss even when it can’t safely send a block.
- **Quick Send** requests a batch of current, unsent events when your build is accepting reports and you’ve opted in. It may wait for a pending upload or retry delay. Otherwise, it opens the **Public diagnostics** preview sheet, where you can review and choose to send. It does not post just because you opened the sheet.

| Quick Send icon | Meaning |
| --- | --- |
| **Blue paper plane** | Idle and ready. Tap to request a batch if automatic uploads are active, or to open the manual preview if not. Blue does not mean a report was sent. |
| **Yellow spinner** | Sending or waiting for confirmation. A successful send shows this state for at least five seconds. |
| **Green checkmark** | The matching batch was acknowledged as published on GitHub. The check stays visible for about seven seconds. |
| **Red ×** | The upload failed or could not be confirmed. It’s visible for about five seconds. Check the status in Settings before retrying. |

### When automatic batches go out

Starting with **1.3.3**, the first eligible attempt is after about **15 seconds**. Later automatic sends become eligible after **five minutes** or **3,000 unsent diagnostic rows**, whichever comes first. That cadence schedules an attempt; it doesn’t guarantee a successful upload. Early sends and Quick Send are subject to pacing and retries. Flagging or backgrounding saves evidence without making a separate early upload.

Pending redacted batches are saved locally. When you relaunch the same build, previously saved events resume in their original issue, or open a separate issue for that earlier session if it had never uploaded. A fresh session gets its own issue; returning from the background isn’t a new session. A force-quit can interrupt the last local save, and opt-out prevents future replay.

The first published batch opens a public [diagnostic issue](https://github.com/itschase/BlockTok/issues); later batches for that session append to it. For a multipart batch, an issue or early comment can be visible before all parts arrive. BlockTok waits for a receipt confirming the whole batch before showing green. If a send is unconfirmed, leave **Automatic uploads** enabled and bring TikTok back to the foreground so any saved batch can retry. If automatic uploads aren’t active, use **Send diagnostics** in Settings to review a report and send it yourself.

### Which diagnostic action should I use?

| What happened | What to send or check |
| :--- | :--- |
| Gray **x** did nothing on a recorded post from a creator who was LIVE | Flag or report the moment and say whether the visible content was a video, carousel, true LIVE preview, or opened room. The red LIVE ring on the avatar alone does not identify the current item as a stream. |
| A Shop or auction LIVE stayed on screen | Say whether it was a For You preview or an opened room and what commerce control was visible. A manual block after flagging does not prove that automatic detection worked. |
| The feed moved but the action never confirmed | Include whether playback actually started on the next item. Navigation is separate from confirmation of Block or Not interested. |
| Quick Send opens a preview instead of uploading | Review your version's eligibility and saved opt-in. The preview is a manual send path; opening it does not submit anything. |
| You installed a refreshed dylib with the same version number | Note the source of the download and, if available, its SHA-256 from the release. The app version label alone cannot distinguish two artifacts with the same number. |

Do not add account identifiers, private content, or screenshots with personal information to a public issue. A description of the surface and the exact action is generally more useful than a long, unmarked report.

## Report a missed block

[![Report a bug on GitHub](https://img.shields.io/badge/GitHub-Report%20a%20bug-315CA8?style=for-the-badge&logo=github&logoColor=white&labelColor=24283B)](https://github.com/itschase/BlockTok/issues/new)

1. Turn on **Deep diagnostics** and **Show Flag button** as [described above](#optional-flag-and-quick-send-buttons).
2. Tap **Flag** while the affected video or LIVE is still visible, before swiping or opening the profile. For a playback interruption, keep the same app session open so the lead-up is retained.
3. To share manually, choose **Send diagnostics**, review the public preview, and send. For additional feedback, [open your own GitHub issue](https://github.com/itschase/BlockTok/issues/new). Include your BlockTok, TikTok, and iOS versions, where it happened, what you did, and what you expected. Do not include private screenshots, usernames, links with tokens, verification codes, or other personal information.

If you’re comfortable sharing, please enable automatic session diagnostics when BlockTok asks. Seeing what happened just before and after a miss helps me fix bugs I can’t reproduce on my own phone. I’ve kept automatic uploads opt-in and redacted because those issues are public. Thanks for using BlockTok and for helping make it better.

## Why I built it

My For You feed was flooded with Shop posts and accounts posting movie and TV clips. Sometimes **Not interested** wasn’t available. I’d open the profile, block the account, and return to a feed that had refreshed. I wanted the button right on For You.

[BSD Zero Clause license](LICENSE). Unofficial and unaffiliated with TikTok or Apple.


## What's next

### Index of blocked accounts

My next ambitious goal for BlockTok is to develop a comprehensive, continuously expanding index of creator accounts that have been identified and verified as distributing TikTok Shop content, hosting TikTok Shop livestreams, or publishing Short Drama mini-series, including content often referred to as *AI slop*.

BlockTok already establishes the foundation for this by identifying and categorizing qualifying content before initiating an automatic block. Much of this detection evidence is already captured within Deep diagnostics.

The objective is to build upon this existing functionality and establish a centralized catalog of verified accounts that can grow over time through automated detection and optional community contributions.

The first phase is defined in the [known-account manifest implementation plan](docs/blocktok-storing-known-accounts.md). It covers retrospective classification after manual blocks, built-in capture, private delivery, and monthly storage. It does not cover blocking accounts from the index. This work does not depend on TikTok developer APIs, Login Kit, OAuth, or a linked TikTok account. BlockTok observes supported content on-device and communicates directly with the private Apps receiver.

### Using the catalog later

The first idea is to recognize verified creators when they appear in your feed and use BlockTok's existing in-app controls where appropriate. Processing catalog updates can happen in the background, but this roadmap does not include bulk blocking accounts you haven't encountered, connecting to TikTok APIs, or signing you into TikTok through BlockTok.

### The challenges

**Retrospective classification:** A user may manually block an account because it distributes TikTok Shop content or Short Drama mini-series that BlockTok failed to automatically detect. Currently, manual blocks do not necessarily establish whether the account would have met the automatic blocking criteria. Exploring whether these actions can be retrospectively evaluated against available detection evidence could help identify missed detections and expand the index.

**Accuracy and verification:** A manually blocked account should not automatically qualify for inclusion in the shared index. Accounts would need sufficient supporting evidence, accurate categorization, and periodic revalidation to account for creators who change the type of content they publish.

**Performance and account safety:** A catalog lookup should stay off the critical playback path. Existing checks for followed accounts, the active target, and confirmed block results still apply.

**Resume and account switching:** Save progress locally and keep it separate from the shared creator catalog. Without TikTok account linking, a new installation cannot reliably restore progress automatically. If the active account is uncertain, pause rather than applying a different account's saved progress.

These are ambitious development goals, and their feasibility remains to be determined. Ultimately, I want BlockTok to move beyond reacting to unwanted content and toward proactively preventing it from appearing in the first place. While there are already TikTok modifications capable of hiding this type of content altogether (incl. my tested version of TikTok Plus), the fundamental purpose of BlockTok is to achieve a more permanent solution. Rather than relying forever on a modified client to hide content, I want to verify that confirmed blocks on the same account remain in place when returning to the official app. That needs on-device testing and isn't a release guarantee.

## Help make this possible 
[![kofi: buy me a coffee](https://img.shields.io/badge/kofi-buy%20me%20a%20coffee-blue?style=for-the-badge)](https://ko-fi.com/itschase)
