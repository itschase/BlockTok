# BlockTok

Block a creator right from TikTok’s **For You** feed. Tap the red button to confirm a block, or hold and drag it out of the way.

**[Download BlockTok.dylib · 1.0.0](https://github.com/itschase/BlockTok/releases/download/v1.0.0/BlockTok.dylib)** · [Install](#install-with-sideloadly) · [Troubleshooting](#troubleshooting)

<p align="center">
  <img src="docs/blocktok-preview.webp" width="352" alt="For You mockup showing the red BlockTok button above the creator’s avatar" />
  <br />
  <sub>For You mockup with a fictional creator. The red button is BlockTok.</sub>
</p>

## Install with Sideloadly

### 1. Get the two files

| File | Where it goes |
| --- | --- |
| **Your compatible TikTok IPA** | The main IPA box in Sideloadly |
| **[BlockTok.dylib](https://github.com/itschase/BlockTok/releases/download/v1.0.0/BlockTok.dylib)** | The injection list under **Advanced Options** |

You’ll also need [Sideloadly](https://sideloadly.io/), an iPhone, and an Apple Account. BlockTok is an add-on, so it does not include a TikTok IPA. Keep your original IPA unchanged.

### 2. Set up Sideloadly

1. Connect and unlock your iPhone. Select it in Sideloadly and load the **TikTok IPA**.
2. Under **Advanced Options**, select **Apple ID Sideload** and turn on **Inject dylibs/frameworks**. Leave **Cydia Substrate** enabled. Click **+dylib/deb** and add **BlockTok.dylib** once.
3. Choose the app’s bundle ID:
   - **First install:** Turn off **Use automatic bundle ID** and enter `com.zhiliaoapp.musically.blocktok` to install BlockTok beside the official TikTok app.
   - **Updating:** Keep the same Apple Account and bundle ID you used before. Remove the old dylib from the list before adding the new one.

<details>
<summary>View the Sideloadly example</summary>

<img src="docs/sideload-preview.webp" alt="Sideloadly with the TikTok IPA in the main box and BlockTok.dylib in the injection list" width="602" />

The screenshot shows where the files go. Use your own file paths and the bundle ID described above.

</details>

### 3. Install and open

Click **Start** and follow the signing and device prompts. Open the sideloaded TikTok copy, not the App Store copy. **You don’t need to uninstall the official TikTok app.**

## Use the red button

| Action | What happens |
| --- | --- |
| **Tap** | BlockTok asks you to confirm the creator’s username before blocking. |
| **Hold and drag** | The button moves without opening the confirmation. It stays where you left it after reopening TikTok. |

To check or undo a block, open TikTok’s **Settings and privacy → Privacy → Blocked accounts**.

## Troubleshooting

<details>
<summary>The red button is missing</summary>

Open the sideloaded copy and switch to **For You**. If the button is still missing, check that you added the dylib under **Inject dylibs/frameworks** and that only one BlockTok entry is listed. Use the [optional file check](docs/testing.md#before-using-an-app-id) before signing again.

</details>

<details>
<summary>I can’t tell whether the block worked</summary>

Check **Blocked accounts** before tapping again. BlockTok stops if it can’t identify the current creator. If there’s an error, note its exact wording and whether the creator appears in the list.

</details>

<details>
<summary>Compatibility and support</summary>

Blocking and moving the button were confirmed on one iPhone running TikTok Plus 48.1.0. Other TikTok versions, IPA sources, modified builds, and post types may behave differently. Use only an IPA you trust and are authorized to modify.

[Report a problem](https://github.com/itschase/BlockTok/issues) with your BlockTok, TikTok, and iOS versions, and what happened. Don’t upload your IPA, credentials, or signing files. See the [iPhone test checklist](docs/testing.md).

</details>

<details>
<summary>Developers</summary>

The tweak is implemented in [BlockTok.m](BlockTok.m). [Testing and verification](docs/testing.md) covers the offline checks and the iPhone test. The preview is a mockup based on the [TikTok iPhone app’s public listing](https://apps.apple.com/us/app/tiktok-videos-shop-live/id835599320), not a user screenshot.

</details>

<details>
<summary>Maintainers: build and release</summary>

[GitHub Actions](https://github.com/itschase/BlockTok/actions/workflows/build.yml) builds the ARM64 iPhone dylib. The **BlockTok-iOS** artifact contains `BlockTok.dylib` and its `SHA256.txt` checksum.

Verify the exact build on an iPhone before making it the public download. Keep the tag, dylib, and checksum tied to the tested source. Never publish a TikTok IPA.

</details>

<sub>BlockTok is unofficial and not affiliated with TikTok or Apple.</sub>
