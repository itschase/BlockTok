<h1 align="center">BlockTok</h1>
<p align="center"><strong>One button to block the account behind a TikTok post.</strong></p>
<p align="center"><a href="https://github.com/itschase/BlockTok/releases">Download</a> · <a href="#install">Install</a> · <a href="https://github.com/itschase/BlockTok/issues">Report a problem</a></p>

![BlockTok interface concept](docs/preview.svg)

> **Experimental:** The quick-block button is a prototype. No TikTok IPA has been verified on a physical iPhone yet. The image is an interface concept, not a device screenshot.

## Install

**No GitHub fork. No coding. No Xcode.** Sideloadly patches, signs and installs in one operation.

You need three files/tools:

| Item | Where to get it |
| --- | --- |
| Your TikTok IPA | A compatible, authorized decrypted copy of TikTok. An existing modified IPA may work, but is not guaranteed. |
| BlockTok.dylib | [BlockTok Releases](https://github.com/itschase/BlockTok/releases). If no file is available, the build is not ready. |
| Sideloadly | [Official Windows and macOS download](https://sideloadly.io/). |

1. Open Sideloadly and drag your TikTok IPA into the IPA box.
2. In **Advanced Options**, enable **Inject dylibs/frameworks** and use **+dylib/deb/bundle** to add BlockTok.dylib (labels may vary).
3. Connect your unlocked iPhone over USB. Select your device, select **Apple ID Sideload**, enter your Apple Account directly in Sideloadly and click **Start**.
4. Follow Apple verification, developer trust and Developer Mode prompts as applicable.

Sideloadly now combines the files and installs the modified app. No additional patching program is necessary. Alternatively, choose **Export tweaked IPA** to save a modified IPA for signing with another tool.

### Already using TikTok Plus or another modified IPA?

You can attempt to add BlockTok to an already-modified, decrypted IPA. Existing tweaks may conflict, especially if they modify the feed, profile menu or account actions. Keep an untouched copy of your original IPA. Do not add duplicate copies of the same tweak. If the base IPA fails to install or launch on its own, fix that first.

Third-party IPA providers are not endorsed by BlockTok. We have not inspected or validated the TikTok Plus IPA from TweakHome. Its TikTok version, embedded modifications, provenance and compatibility are unknown. A modified IPA can access account data; do not use an untrusted binary with your personal credentials.

### Try it

Open For You and tap the red block button on a post from an account you control. Verify that the correct account appears in TikTok's **Settings and privacy → Privacy → Blocked accounts**. Do not assume a block succeeded merely because a post disappeared.

## What it does

BlockTok aims to use TikTok's own account-blocking functionality on the account behind the current feed item, whether it is a video, photo post, Shop promotion or other account-backed content. It does not hide ads, filter keywords or maintain a separate blocklist. The current implementation may briefly navigate to the native profile UI.

## Compatibility and support

- Target: physical ARM64 iPhones on iOS 15 or later.
- English TikTok interface only in this prototype.
- Recent TikTok versions, including already-modified IPAs, are unverified.
- Missing/ambiguous author identity or native controls should stop the action.
- Free Apple Accounts generally need signature refresh every seven days.

If the app fails to launch, test your original IPA without BlockTok. If the button is missing or doesn't block the correct account, report the TikTok version, iOS version, device model, BlockTok release, content type and symptom. See the [device test checklist](docs/testing.md). Never upload your IPA, passwords, signing certificates or personal account details to an issue.

## Developers

[Build status](https://github.com/itschase/BlockTok/actions) · [Source](BlockTok.m) · [Build workflow](.github/workflows/build.yml)

GitHub Actions builds an ARM64 dylib and publishes a development prerelease only after compilation succeeds. Users do not need to run workflows or fork the repository. No proprietary TikTok app is included.

BlockTok is unofficial and is not affiliated with TikTok or Apple. Modify only a copy you are authorized to use; modified apps may break, violate service terms or affect account access. Sideloading help: [Sideloadly FAQ](https://sideloadly.io/faq.html).
