# BlockTok

Block an account directly from TikTok's **For You** feed without opening its profile. BlockTok is an iPhone add-on, not a standalone app. It does not include TikTok.

**Primary release: [BlockTok 1.0.0](https://github.com/itschase/BlockTok/releases/tag/v1.0.0)** · [Download BlockTok.dylib](https://github.com/itschase/BlockTok/releases/download/v1.0.0/BlockTok.dylib)

<p align="center">
  <img src="docs/blocktok-preview.webp" alt="Illustration of the BlockTok button in the For You feed" width="100%" />
</p>

## Install with Sideloadly

You need [Sideloadly](https://sideloadly.io/), the BlockTok dylib above, and your own compatible, authorized TikTok IPA. Use a physical iPhone and an Apple Account. Keep an untouched copy of your IPA.

1. Connect and unlock your iPhone, then select it in Sideloadly. Put the **TikTok IPA** in the main IPA box.
2. Open **Advanced Options**. Use **Apple ID Sideload**, enable **Inject dylibs/frameworks**, then use **+dylib/deb** to add **BlockTok.dylib** once. Leave **Cydia Substrate** on for this configuration.
3. **Keep your official TikTok app.** For a first side-by-side install, turn off **Use automatic bundle ID** and enter `com.zhiliaoapp.musically.blocktok`. For an update, keep the exact bundle ID and Apple Account you already used for BlockTok.
4. Click **Start**. Follow the signing or device prompts in Sideloadly.

To update, remove the old BlockTok dylib from the injection list before adding the new one. Do not install both or delete the official TikTok app. Optionally use the [no-signing file check](docs/testing.md#before-using-an-app-id) before clicking **Start**.

<p align="center">
  <img src="docs/sideload-preview.webp" alt="Sideloadly showing the IPA in the main box and BlockTok in the injection list" width="602" />
</p>

*The screenshot is an example. Use your own IPA path and the bundle ID described above.*

## Use BlockTok

- **Block:** Tap the red button in **For You**. Check the username and confirm. To verify the result, open **Settings and privacy → Privacy → Blocked accounts**.
- **Move:** In test builds with the movable button, touch and hold the button briefly, drag it to a clear spot, then release. The app remembers the position. If the button does not move and you installed the public 1.0.0 download, you may be on the original build without dragging.

BlockTok stops if it cannot identify the account confidently. If a request times out or gives an unclear result, check **Blocked accounts** before trying again.

## Compatibility and support

Direct blocking has been reported working on TikTok Plus 48.1.0 on one iPhone setup. That does not establish compatibility with other iOS versions, IPA sources, existing tweaks, or every post type. An already-modified IPA can conflict with BlockTok and can access account data; don't use an untrusted build with your credentials.

For a missing button, failed block, or overlap with another tweak, [report the issue](https://github.com/itschase/BlockTok/issues) with your TikTok, iOS, and BlockTok versions, the type of post, and the exact message if shown. Don't share your IPA, passwords, signing files, or account details. See the [device test checklist](docs/testing.md).

## Builds and releases

[One GitHub Actions workflow](https://github.com/itschase/BlockTok/actions/workflows/build.yml) produces a checked ARM64 iPhone dylib and SHA-256 file as the **BlockTok-iOS** artifact. Pull requests and pushes run checks; they do not publish or replace a release.

For a new public release, test that exact build on a physical iPhone first. Attach its dylib and matching checksum to the corresponding GitHub release, using a tag that points to the tested commit. Keep the public download and tagged source aligned. Never attach a TikTok IPA.

BlockTok is unofficial and not affiliated with TikTok or Apple.
