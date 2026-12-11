# BlockTok

Add **Block** and **Not interested** buttons to TikTok’s For You feed on iPhone.

**[Download BlockTok 1.1.0](https://github.com/itschase/BlockTok/releases/download/v1.1.0/BlockTok.dylib)** · [Install](#install-with-sideloadly) · [Release notes](https://github.com/itschase/BlockTok/releases/tag/v1.1.0)

<img src="docs/blocktok-preview.webp" width="100%" alt="BlockTok’s red Block button on the TikTok For You feed" />

## How it works

- **Block (red):** Tap, check the username, then confirm. Also available when you open a video in supported full-screen search playback, not on the results grid.
- **Not interested (gray ×):** Tap once on For You. If TikTok accepts the feedback, the feed moves to the next video. No Share menu, no confirmation, and no account block. Some posts don’t offer this action.
- **Move either button:** Hold and drag it. The gray × starts below Block, and each button remembers its own position.

## 1.2.0 development preview

Hold the gray x for about five seconds (even if you drag it first) to open **BlockTok Settings**. Block confirmation is on by default and can be turned off. Short Drama auto-block is on by default on the 48.1.0 preview and can be turned off in Settings. It acts on verified previews in For You or full-screen search playback with TikTok’s exact Short Drama account category or built-in drama card. Opening a profile with the exact native category can also qualify. Searching for text or scrolling past a grid result never triggers a block. Turning it off survives restart; switching accounts mid-session pauses it. The preview still needs device testing, and it does not yet support **Not interested** for LIVE.

## Why I built BlockTok

My For You feed was getting flooded with TikTok Shop posts and accounts posting movie and TV clips. On some posts I’d hold down and there wasn’t even a “Not interested” option. So I’d open the profile, block the account, and come back to a feed that had refreshed. I finally got tired of doing that over and over. I couldn’t find a block button for For You, so I made one.

## Install with Sideloadly

You’ll need [Sideloadly](https://sideloadly.io/), an iPhone, an Apple Account, your own compatible TikTok IPA, and the [BlockTok dylib](https://github.com/itschase/BlockTok/releases/download/v1.1.0/BlockTok.dylib). BlockTok doesn’t include TikTok.

1. **Load the files.** Connect and unlock your iPhone, select it in Sideloadly, and load your TikTok IPA in the main IPA box.
2. **Add BlockTok.** Open **Advanced Options → Inject dylibs/frameworks → +dylib/deb** and select `BlockTok.dylib`. Use **Apple ID Sideload** and leave **Cydia Substrate** enabled. Keep only one copy of BlockTok in the injection list.
3. **Set the bundle ID.** For a first install, turn off **Use automatic bundle ID** and add `.blocktok` to the end of the bundle ID shown for your IPA. For an update, keep the same Apple Account and bundle ID, and replace the old dylib in the injection list.
4. **Install.** Click **Start**, follow the device prompts, then open your sideloaded TikTok. You can keep the App Store copy installed.

<details>
<summary>Sideloadly setup screenshot</summary>

<img src="docs/sideload-preview.webp" width="602" alt="Sideloadly with a TikTok IPA loaded and BlockTok.dylib in the injection list" />

</details>

## Troubleshooting

<details>
<summary>The buttons are missing</summary>

Open the sideloaded copy and check For You first. If neither button appears, confirm there’s exactly one BlockTok dylib in Sideloadly. [Check your files before signing again.](docs/testing.md#before-using-an-app-id)

</details>

<details>
<summary>Feedback didn’t go through, or I need to undo a block</summary>

If the gray × doesn’t advance the feed, check whether TikTok offers **Not interested** for that post in its own menu. To check or undo a block, go to **Settings and privacy → Privacy → Blocked accounts**.

</details>

<details>
<summary>Compatibility and support</summary>

For You blocking and one-tap Not interested were tested on an iPhone with TikTok Plus 48.1.0. Full-screen search playback hasn’t been confirmed on-device. Other TikTok builds and tweaks may behave differently. Use an IPA you trust and are authorized to modify.

If you [report an issue](https://github.com/itschase/BlockTok/issues), include your BlockTok, TikTok, and iOS versions and what happened. Don’t upload your IPA or signing files.

</details>

<details>
<summary>Build and release</summary>

[Source](BlockTok.m) · [Device test checklist](docs/testing.md) · [Build workflow](https://github.com/itschase/BlockTok/actions/workflows/build.yml)

The **BlockTok-iOS** artifact contains the ARM64 dylib and `SHA256.txt`. Test the exact binary on an iPhone before publishing. Keep the release tag, binary, and checksum in sync. Do not distribute a TikTok IPA.

</details>

[MIT license](LICENSE) · Unofficial; not affiliated with TikTok or Apple.
