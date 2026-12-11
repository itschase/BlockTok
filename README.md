# BlockTok

**Block accounts and mark posts Not interested without leaving the TikTok feed.** BlockTok is an iPhone tweak for filtering TikTok Shop content and Short Drama accounts. It uses TikTok’s own block and feedback actions rather than opening a profile or trying to guess what a video contains.

**[Download the latest stable release](https://github.com/itschase/BlockTok/releases/latest)** · [Install](#install-with-sideloadly) · [How detection works](#how-detection-works) · [Diagnostics](#diagnostics-and-privacy)

## Auto-blocking

| Feature | Where it works | What it looks for |
| --- | --- | --- |
| **For You TikTok Shop Content** | For You videos and photo posts | A verified TikTok Shop product link tied to the visible post. You don’t have to tap the orange cart. |
| **TikTok Shop Livestreams** | Inside an opened LIVE | Native commerce evidence tied to the current room and host. After a confirmed block, BlockTok advances if TikTok has another room ready. |
| **Short Drama TV & Movie Clips** | For You, opened Search playback, and supported creator profiles you open | TikTok’s Short Drama category or native episode/card evidence. This catches some of the recycled clips and AI-generated mini-dramas people call *AI slop*. It is not a general AI-content detector. |

Automatic blocks affect the **creator account**, not just the post. BlockTok skips creators you follow and creators whose follow status it can’t verify. All three switches default to On for a verified account with no saved choice, including after upgrading. They are independent, and a saved Off stays off.

## On-screen controls

<img src="docs/blocktok-preview.webp" width="100%" alt="BlockTok’s red Block button on the TikTok For You feed" />

| Control | What it does |
| --- | --- |
| **Red Block** | Blocks the visible account in For You or opened Search playback, or the host of an opened LIVE. Confirmation is on by default. |
| **Gray × Not interested** | Sends TikTok’s native recommendation feedback on For You without blocking the creator or opening Share. BlockTok only asks to advance after a matching native confirmation. |
| **Orange flag** | Logs a missed detection before using the normal manual block path. Available in For You and opened Search playback when **Deep diagnostics** is on. |

Hold and drag the red and gray buttons to move them independently. Hold the gray × on For You for about five seconds to open **BlockTok Settings**. VoiceOver users can open settings and reset button positions through accessibility actions.

### What’s new in 1.2.1

- **LIVE automation recovers without a Resume button.** It leaves playback alone while TikTok is not in focus, then checks the visible LIVE again. An uncertain request doesn’t trigger a repeat against that host in the same session.
- **For You Shop keeps checking consecutive posts.** It checks the next visible post after a confirmed block and waits for the request cooldown without losing a valid match.
- **Search can catch the episode before the card appears.** The detector can use native Short Drama data already configured for the visible result.
- **Miss reports show more than a failed match.** The orange flag captures the post and its available evidence before the feed changes. A local timeline records playback, feedback, and interruptions.
- **Check for new stable builds in-app.** Download and verify a newer release, then export it for your normal signing and install flow.

## Why I built it

My For You feed was getting flooded with Shop posts and accounts posting movie and TV clips. Sometimes there wasn’t even a **Not interested** option. I’d open the profile, block the account, and come back to a feed that had refreshed. I wanted a block button right on For You, so I made one.

## Install with Sideloadly

BlockTok is a **dylib**, not a standalone app. It does not include TikTok. You’ll need [Sideloadly](https://sideloadly.io/), an iPhone, your Apple Account, and a compatible TikTok IPA you’re authorized to modify.

1. Get **BlockTok.dylib** from the [latest stable release](https://github.com/itschase/BlockTok/releases/latest). Connect and unlock your iPhone and load your IPA in Sideloadly.
2. Under **Advanced Options**, enable **Inject dylibs/frameworks**, choose **+dylib/deb**, and select the dylib. Use **Apple ID Sideload** with **Cydia Substrate** enabled. Include only one copy of BlockTok.
3. To install alongside the App Store copy, turn off **Use automatic bundle ID** and append **.blocktok** to the bundle ID shown for your IPA. When updating an existing install, replace the old injection entry and keep the same bundle ID and signing account.
4. Select **Start** and follow your device prompts. Open the sideloaded copy, go to For You, and hold × to review or turn off any of the three automatic modes.

<details>
<summary>Sideloadly setup screenshot</summary>

<img src="docs/sideload-preview.webp" width="602" alt="TikTok IPA and BlockTok.dylib loaded in Sideloadly" />

</details>

## How detection works

BlockTok reads TikTok’s native views and models on supported iOS builds. It does not read screenshots, transcribe videos, or auto-block based on captions, hashtags, or creator handles.

### For You Shop: native product evidence

- Watches the commerce renderer at setup and presentation, including the compact product link used for the orange cart. It can also use a verified first-party product exposure or Shop card.
- Binds the evidence to the **visible post and creator**. A prepared card for the next video, a generic link, a product title, or a Featured Shop Creator badge is not enough. Paid ads and ambiguous commerce signals are not treated as verified organic Shop posts by that path.

### Short Drama: account category and episode evidence

- Checks TikTok’s populated **Short Drama** category on the current author or an eligible profile you opened. BlockTok doesn’t open profiles to classify them.
- Recognizes native episode controls and PineDrama banners, including episode data bound to the exact post and author before the banner appears. A renderer that can’t be tied to the current author is not sufficient.
- Search checks the **centered video in opened playback**, not the results grid, the search query, or the first item retained by the search screen. A requested Search advance must lead to another full playback item, not a short row.

### LIVE Shop: room, host, and foreground checks

- Resolves the **current room and its owner**, not a guest, preview tile, or another host in Shopping Ranking. Matches native room commerce data, a shopping bag/showcase, or qualifying Shopping Ranking evidence to the same room. Ranking text alone does not qualify.
- Gives a new host a bounded load window: normally **10 seconds**, or up to **16 seconds** after four consecutive confirmed automatic blocks. The window ends if no Shop evidence turns up. Opening or swiping to a new room starts a fresh check; there is no eight-host cutoff.
- Requires visible, focused playback before automatic actions. It checks the room and target again before sending, and only asks the pager to advance after a confirmed block while that same room is still visible. A pager request is not proof that the room changed.

### Targeting and confirmations

Before an automatic block, BlockTok checks the enabled setting, signed-in account, current post or room, creator identity, and follow status. A swipe or a delayed card cannot authorize an action against the next creator. A native request starting, a screen disappearing, or an unconfirmed response is not counted as a successful block. Manual **Block** and **Not interested** remain separate actions; BlockTok doesn’t submit LIVE **Not interested** feedback.

## Diagnostics and privacy

- **Deep diagnostics** is off by default. Turn it on and tap the **orange flag** before leaving a missed post. BlockTok records the visible target, available Shop or Drama evidence, follow state, and detector state, then uses the normal manual block path and confirmation setting.
- **Copy diagnostics** copies a bounded local timeline, including detection decisions, native feedback, block results, paging, and app/window changes. It can include public creator handles and numeric IDs for marked posts. Review it before pasting or sharing.
- **Send diagnostics** previews a separate, redacted report before you tap **Send**. It includes software versions, event timing, and recognized technical details, but excludes handles, creator/post IDs, device identifiers, URLs, and typed text. The report is sent only when you choose to send it; reports expire after seven days. **Clear session diagnostics** clears the in-app history.
- Interruption traces distinguish opening a link, losing focus, and a change in the LIVE overlay. A menu tap or a screen change is not proof TikTok accepted feedback. BlockTok does not suppress system prompts or handle verification for you.

## Updates

Open **BlockTok Settings → BlockTok updates → Check for updates**. You can also opt in to a foreground check at most once per day. The check compares installed BlockTok against the latest public stable version, not previews or TikTok’s app version.

If a newer stable release exists, choose **Download BlockTok** and then **Export verified files**. BlockTok checks the dylib against the release’s SHA-256 file. Both files come from GitHub HTTPS; the checksum verifies download integrity, not an independent signature. A downloaded dylib cannot replace bundled code on stock iOS. Export it, then sign and install it through the same sideload setup.

## Compatibility and troubleshooting

The 1.2.1 automation and LIVE controls target **TikTok 48.1.0 on iPhone**. Older builds may still show manual controls without supporting these detectors. TikTok experiments, regions, and other tweaks can change what the app exposes.

- **No LIVE controls or automation?** Check the TikTok version and make sure you’re in the sideloaded copy with only one BlockTok injection.
- **A card was missed?** Use the orange flag before opening the product link or swiping, then copy the relevant lines or preview a redacted report. Don’t share your IPA, signing files, or verification links.
- **Undo or verify a block:** In TikTok, open **Settings and privacy → Privacy → Blocked accounts**. Check the list before retrying an uncertain request.

## Build and verify

[Source](BlockTok.m) · [Device test checklist](docs/testing.md) · [GitHub Actions](https://github.com/itschase/BlockTok/actions/workflows/build.yml) · [Releases and checksums](https://github.com/itschase/BlockTok/releases)

CI builds a physical-device ARM64 dylib and tests targeting, native response handling, paging and placement, report redaction, and the update policy with offline inputs. The build artifact contains **BlockTok.dylib** and **SHA256.txt**. It doesn’t sign or install TikTok or exercise real account actions.

[BSD Zero Clause license](LICENSE). Unofficial and unaffiliated with TikTok or Apple.
