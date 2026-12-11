# BlockTok

**Auto-block TikTok Shop and Short Drama accounts on iPhone.** BlockTok also puts **Block** and **Not interested** right on the feed, so you can act without opening a profile or the Share sheet.

**[Download BlockTok 1.2.0](https://github.com/itschase/BlockTok/releases/download/v1.2.0/BlockTok.dylib)** · [Installation](#install-with-sideloadly) · [Detection details](#how-detection-works) · [Release notes](https://github.com/itschase/BlockTok/releases/tag/v1.2.0)

## Auto-blocking

### For You TikTok Shop Content

Block creators whose videos or photo carousels have a verified TikTok Shop product link. The little orange cart is a common example. Leave the card unopened; BlockTok checks the post on its own.

### TikTok Shop Livestreams

Block the host of a verified Shop LIVE and advance when TikTok has another stream ready. Regular livestreams are left alone.

### Short Drama TV & Movie Clips

Block accounts TikTok labels **Short Drama** or creators whose posts carry a recognized drama episode card. This includes some of the AI-generated mini-dramas and recycled clips people call **AI slop**. Detection is based on TikTok's labels and cards, not whether a clip looks AI-generated.

**Defaults:** Short Drama starts on for the first verified account. For You Shop and LIVE Shop are separate settings, both off by default. All three modes block **accounts**, not individual posts, and skip creators you follow or whose follow status is unknown.

## Manual controls & settings

<img src="docs/blocktok-preview.webp" width="100%" alt="BlockTok's red Block button shown on TikTok's For You feed" />

- **Red Block:** Block the visible creator on For You or in supported full-screen search playback, or block the host of an opened LIVE. Confirmation is on by default.
- **Gray × Not interested:** Send TikTok's native feedback on For You. BlockTok can advance after TikTok confirms it, without blocking the creator or changing LIVE recommendations.
- **Move either button:** Hold and drag. Each button remembers its own position; VoiceOver can reset it.
- **Open Settings:** Hold the gray × on For You for about five seconds, even if you drag during the hold. Change the confirmation and auto-block options or select **Copy diagnostics**. VoiceOver also has a **BlockTok Settings** action.

## Why I built it

My For You feed was getting flooded with Shop posts and accounts posting movie and TV clips. Sometimes there wasn't even a **Not interested** option. I'd open the profile, block the account, and come back to a feed that had refreshed. I wanted a block button right on For You, so I made one.

## Install with Sideloadly

Use an iPhone, your Apple Account, [Sideloadly](https://sideloadly.io/), your own compatible TikTok IPA that you're authorized to modify, and [BlockTok.dylib](https://github.com/itschase/BlockTok/releases/download/v1.2.0/BlockTok.dylib). **BlockTok is a dylib, not a standalone app. No TikTok IPA is included.**

1. **Load the IPA.** Connect and unlock your iPhone, select it in Sideloadly, and load your TikTok IPA.
2. **Add the dylib.** Under **Advanced Options**, enable **Inject dylibs/frameworks**, click **+dylib/deb**, and select `BlockTok.dylib`. Use **Apple ID Sideload** and keep **Cydia Substrate** enabled. Include only one BlockTok dylib.
3. **Keep a consistent bundle ID.** For a first install alongside the App Store copy, turn off **Use automatic bundle ID** and append `.blocktok` to the bundle ID shown for your IPA. For updates, keep the same Apple Account and bundle ID and replace the old injection entry.
4. **Install and open the sideloaded copy.** Click **Start**, follow the device prompts, and open For You. Hold × to review the settings before scrolling if you want to turn off Short Drama or opt in to either Shop mode.

<details>
<summary>Sideloadly setup screenshot</summary>

<img src="docs/sideload-preview.webp" width="602" alt="TikTok IPA loaded in Sideloadly with BlockTok.dylib in the injection list" />

</details>

### Checking for BlockTok updates

In the preview, hold the gray ×, open **BlockTok updates**, and select **Check for updates**. Foreground checks are optional and run at most once per 24 hours. BlockTok compares the latest public stable release from `itschase/BlockTok` with the installed BlockTok version.

When a newer release is available, choose **Download BlockTok** and then **Export verified files**. BlockTok checks `BlockTok.dylib` against that release's `SHA256.txt` and keeps the verified files in a separate local cache for export. This trusts GitHub HTTPS and the repository's release publishers for both files. The checksum verifies integrity and is not an independent signature.

On stock iOS the dylib is bundled code. Export the files and follow the Sideloadly steps above using your compatible IPA. Replace the previous injection entry and keep the same bundle identifier and signing identity when supported by the installer. App data and App ID behavior depend on your installation and have not been verified for this flow.

## How detection works

BlockTok reads TikTok's native iOS views and models on supported builds. It doesn't classify pixels, transcribe videos, or guess from a creator's handle. The same screenshot can look shoppable to you while TikTok exposes different data to the tweak; unsupported or ambiguous cases are left alone.

### Short Drama: account category and episode links

- **Category:** Match TikTok's own populated **Short Drama** category exactly, ignoring case and surrounding whitespace. The source is the native author of the centered post or the account on a profile you intentionally opened. BlockTok does not open or fetch profiles to classify them.
- **Episode UI:** Recognize native drama episode controls and PineDrama banners associated with the current post and creator. A title or overlay can appear after playback starts, so checks may be repeated as the post settles.
- **Search:** Applies to opened full-screen playback only. Checks use the centered result, not the first result the search launcher retains. Search terms, captions, profiles' bios, repost text, and the results grid don't trigger a block.

### For You TikTok Shop: the native product link

- **Read at setup and display:** Observe the native e-commerce renderer (`TikTokFeedAnchorECommerceConfig`) when TikTok configures its compact product UI or presents it. This supports the orange-cart layout without requiring a product tap. A separate native Shop card/configuration path and TikTok's own product exposure signal cover other supported layouts.
- **Prove the product and owner:** Match the renderer, native product IDs, current post, and creator. Accept verified in-app commerce or typed first-party product data, not generic links. A prepared card for a neighboring post cannot target the visible creator.
- **Ignore lookalikes:** A drawn cart, product title or caption, Featured Shop Creator badge, verified business badge, retail category, or unrelated link is not enough. Content recognized as a paid ad stays out of the compact renderer path. If the post, creator, or native signal is unclear, no automatic block is sent.

### TikTok Shop Livestreams: the opened room and its host

- **Verify the host:** Resolve the visible room and canonical owner, not the guest list, a preview tile, or another row in Shopping Ranking.
- **Match commerce to that room:** Look for native room commerce data, a shopping bag or showcase with matching room and goods, or native Shopping Ranking data tied to the same room and host. A ranking label alone isn't enough.
- **Check as the room loads:** The normal detection window is 10 seconds. After four confirmed automatic blocks in a row, the next room gets up to 16 seconds for late-loading data. Checks wind down on a non-Shop room and start fresh when the host changes. There's no eight-host cutoff for LIVE. The tweak doesn't issue background blocks.
- **Advance only after confirmation:** If the blocked host is still on screen and TikTok has a next room, BlockTok asks the native pager to advance. A rejected or unconfirmed request stops automatic actions; a swipe or ordinary foreground return isn't treated as a confirmed block.

### Identity, timing, and diagnostics

- **Target checks:** Automatic actions require an enabled feature, a known signed-in account, a verified visible target, and a confirmed not-following state. BlockTok checks the post or room again before sending. It keeps a short settling delay on feed posts so a quick swipe doesn't send a block against the wrong creator.
- **Native outcomes:** The red button uses an account block, not recommendation feedback. The gray × uses native feedback, not an account block. An attempted request, disappearing post, or pager response by itself isn't logged as success.
- **Local report:** **Copy diagnostics** puts a bounded session history on the clipboard. It covers matches and skips, follow protection, manual actions, response confirmation, and paging. It includes app and OS versions, device model, public handles when available, and local room labels. It excludes credentials, unique device identifiers, and request payloads. Review before sharing.
- **Deep diagnostics (1.2.1 preview):** In BlockTok settings, turn on **Deep diagnostics** to show the larger orange flag button in For You and opened Search playback. Tap it on a missed post to capture the currently verified creator and post, renderer classes, detector results, and follow state before the normal manual block. It respects your confirmation setting. The same report records playback touch and control classes, native Not interested handlers, modal presentation, app and window transitions, visible LIVE cover changes, and block timing. It does not log keyboard input or dialog text, and it does not submit LIVE feedback. Reports may show numeric creator and post IDs; they do not include screenshots, captions, URLs, or verification data. Nothing is uploaded automatically. An app switch is recorded as an interruption, not proof of which app opened or why.

## Compatibility and troubleshooting

The 1.2.0 preview used for this release was tested on an iPhone with **TikTok Plus 48.1.0**. The device logs confirmed tap-free For You Shop blocking, Short Drama blocking, follow protection, native feed feedback, and repeated LIVE Shop blocks. TikTok experiments, regions, app updates, and other installed tweaks can change which views and models are available. This isn't a claim that every layout or build works.

- **No buttons:** Make sure you're in the sideloaded app and only one BlockTok dylib is injected. Start on For You. [Check your files without signing again.](docs/testing.md#before-using-an-app-id)
- **Shop post missed:** Check that the correct Shop switch is on. Leave the post open, copy diagnostics before tapping the product card or swiping away, and note the public handle. [Report an issue](https://github.com/itschase/BlockTok/issues) with your version and the relevant lines, not your IPA, credentials or signing files.
- **Undo a block:** Open TikTok's **Settings and privacy → Privacy → Blocked accounts**. If a request was uncertain, check this list before retrying or turning auto-block back on.

## Build and verify

[Source](BlockTok.m) · [Device test checklist](docs/testing.md) · [GitHub Actions build](https://github.com/itschase/BlockTok/actions/workflows/build.yml) · [Release checksums](https://github.com/itschase/BlockTok/releases/download/v1.2.0/SHA256.txt)

The workflow compiles a physical-device ARM64 dylib, tests identity and response checks, and verifies packaging. The `BlockTok-iOS` artifact includes `BlockTok.dylib` and `SHA256.txt`. The checks don't sign or install the app, launch TikTok, or exercise real block requests. Use the device checklist before publishing new code.

[BSD Zero Clause license](LICENSE). Unofficial and unaffiliated with TikTok or Apple.
