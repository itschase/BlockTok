# BlockTok

Block accounts from TikTok’s **For You** feed without opening their profiles.

**[Download BlockTok.dylib for iPhone](https://github.com/itschase/BlockTok/releases/download/v1.0.0/BlockTok.dylib)** · [Release 1.0.0](https://github.com/itschase/BlockTok/releases/tag/v1.0.0)

<p align="center">
  <img src="docs/blocktok-preview.webp" alt="Illustration of the red BlockTok button in the For You feed" width="100%" />
</p>

## Install with Sideloadly

You’ll need [Sideloadly](https://sideloadly.io/), the dylib above, and your own compatible TikTok IPA. BlockTok does not include TikTok.

1. Connect and unlock your iPhone. In Sideloadly, select the phone and put the **TikTok IPA** in the main IPA box.
2. Open **Advanced Options**. Select **Apple ID Sideload**, turn on **Inject dylibs/frameworks**, and add **BlockTok.dylib** with **+dylib/deb**. Leave **Cydia Substrate** on.
3. On a first install, turn off **Use automatic bundle ID** and enter `com.zhiliaoapp.musically.blocktok` to keep BlockTok separate from the App Store version. If you’re updating, keep the same Apple Account and bundle ID and replace the old dylib in the list. Add only one copy.
4. Click **Start** and follow the prompts. You don’t need to uninstall the official TikTok app.

<details>
<summary>See the Sideloadly setup</summary>

<img src="docs/sideload-preview.webp" alt="Sideloadly with the TikTok IPA in its main box and BlockTok.dylib in the tweak injection list" width="602" />

Use your own IPA path and the bundle ID above. You can also run the [optional file check](docs/testing.md#before-using-an-app-id) before signing.

</details>

## Use the button

- **Tap to block:** Tap the red button on a For You post. Check the username, then confirm. You can verify or undo the block under **Settings and privacy → Privacy → Blocked accounts**.
- **Hold to move:** In the movable-button test build, hold the red button briefly, drag it out of the way, and release. It remembers where you left it after you reopen the app. Dragging doesn’t ask you to block anyone. The public 1.0.0 download above does not include this update yet.

<details>
<summary>Compatibility and support</summary>

Direct blocking has been reported working on TikTok Plus 48.1.0 on one iPhone setup. Other TikTok versions, IPA sources, tweaks, and post types may behave differently. BlockTok is unofficial and not affiliated with TikTok or Apple. Use only an IPA you’re authorized to modify and trust.

If the result is unclear, check **Blocked accounts** before retrying. For a missing button, failed block, or overlap, [report the issue](https://github.com/itschase/BlockTok/issues) with the TikTok, iOS, and BlockTok versions and the exact error if shown. See the [device test checklist](docs/testing.md). Don’t share your IPA, Apple Account, or signing files.

</details>

<details>
<summary>Developers</summary>

The tweak lives in [BlockTok.m](BlockTok.m). It uses the current post’s creator and asks for username confirmation before trying to block. It stops if it cannot identify the account confidently. See [testing and verification](docs/testing.md) for the offline checks and the separate iPhone acceptance test.

</details>

<details>
<summary>Maintainers: build and release</summary>

[GitHub Actions](https://github.com/itschase/BlockTok/actions/workflows/build.yml) builds the ARM64 iPhone dylib. A successful build’s **BlockTok-iOS** artifact contains `BlockTok.dylib` and `SHA256.txt`.

Verify the exact build on a physical iPhone before making it the public download. Keep the release tag, dylib, and matching checksum tied to the tested source. Never attach a TikTok IPA.

</details>
