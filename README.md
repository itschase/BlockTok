# BlockTok

Block accounts and mark posts **Not interested** without leaving TikTok’s **For You** feed.

**[Download BlockTok.dylib · 1.1.0](https://github.com/itschase/BlockTok/releases/download/v1.1.0/BlockTok.dylib)** · [Install](#install-with-sideloadly) · [Troubleshooting](#troubleshooting)

<img src="docs/blocktok-preview.webp" width="100%" alt="BlockTok in TikTok’s For You feed, with the red block button centered above the avatar" />

## Why I built BlockTok

My For You feed was getting flooded with TikTok Shop posts and accounts posting movie and TV clips. On some posts I’d hold down and there wasn’t even a ‘Not interested’ option. So I’d open the profile, block the account, and come back to a feed that had refreshed. I finally got tired of doing that over and over. I couldn’t find a block button for For You, so I made one.

## Install with Sideloadly

You need [Sideloadly](https://sideloadly.io/), your iPhone, an Apple Account, a compatible TikTok IPA, and the **BlockTok.dylib** linked above. BlockTok doesn’t include a TikTok IPA.

### 1. Load the two files

Connect and unlock your iPhone, then select it in Sideloadly.

| File | Where it goes |
| --- | --- |
| **TikTok IPA** | The main IPA box |
| **BlockTok.dylib** | **Advanced Options → Inject dylibs/frameworks → +dylib/deb** |

Under **Advanced Options**, select **Apple ID Sideload** and leave **Cydia Substrate** enabled. There should be just one BlockTok dylib in the list.

### 2. Set the bundle ID

| If you’re… | What to do |
| --- | --- |
| **Installing for the first time** | Turn off **Use automatic bundle ID**. Take the original bundle ID shown for your loaded IPA and add `.blocktok` to the end. Use that new ID for the sideloaded copy so it can sit alongside the App Store app. |
| **Updating an existing install** | Keep the same Apple Account and bundle ID. Remove the old BlockTok dylib from the list before adding the new one. |

<details>
<summary>See where the files go in Sideloadly</summary>

<img src="docs/sideload-preview.webp" width="602" alt="Sideloadly showing the IPA in the main field and BlockTok.dylib in the injection list" />

Use your own file paths and bundle ID.

</details>

### 3. Install and open

Click **Start**, follow the device prompts, and open the sideloaded TikTok copy. **Keep the App Store copy installed.** You don’t need to delete it.

## Use BlockTok

- **Tap** the red button on a For You post, check the username, then confirm the block.
- **Hold and drag** the button to move it. It stays where you put it after you reopen TikTok.

To check or undo a block: **Settings and privacy → Privacy → Blocked accounts**.

### New in 1.1.0

| Control | What it does |
| --- | --- |
| **Gray × · Not interested** | Tap once on **For You** to use TikTok’s own **Not interested** action when it’s available for that post. No BlockTok confirmation and no account block. |
| **Red Block button in search** | Open a video from search results. In supported full-screen playback, tap Block, check the username, then confirm. The button doesn’t appear on the search grid. |

The semi-transparent **×** starts below the red button. **Hold and drag either button** to move it on its own. Each remembers where you left it after reopening TikTok.

If the × can’t select the action, use **Not interested** in TikTok’s Share menu if it’s available. Some posts don’t offer it.

## Troubleshooting

<details>
<summary>The button is missing</summary>

Make sure you’re in the sideloaded copy. Try **For You** first. Check that Sideloadly’s injection list has exactly one BlockTok dylib. You can [check the files before signing again](docs/testing.md#before-using-an-app-id).

</details>

<details>
<summary>A block may not have worked</summary>

Check **Blocked accounts** before trying again. If you saw an error, [report the wording](https://github.com/itschase/BlockTok/issues) along with your BlockTok, TikTok, and iOS versions. Don’t upload your IPA, credentials, or signing files.

</details>

<details>
<summary>Compatibility</summary>

For You blocking was confirmed on an iPhone running TikTok Plus 48.1.0. The updated **Not interested** action and search playback still need on-device confirmation. [Download the previous 1.0.0 release](https://github.com/itschase/BlockTok/releases/tag/v1.0.0) if needed. Other versions, IPA sources, tweaks, and post types may behave differently. Use only an IPA you trust and are authorized to modify.

</details>

<details>
<summary>Developers and maintainers</summary>

[Source](BlockTok.m) · [Device test checklist](docs/testing.md) · [Build workflow](https://github.com/itschase/BlockTok/actions/workflows/build.yml)

The **BlockTok-iOS** build artifact contains the ARM64 dylib and `SHA256.txt`. Verify the exact build on an iPhone before publishing it. Keep the release tag, dylib, and checksum together. Never publish a TikTok IPA.

The preview uses the [TikTok iPhone app listing](https://apps.apple.com/us/app/tiktok-videos-shop-live/id835599320) as a layout reference.

</details>

<sub>BlockTok is unofficial and not affiliated with TikTok or Apple.</sub>
