<h1 align="center">BlockTok</h1>
<p align="center"><strong>One button to block the account behind a TikTok post.</strong></p>
<p align="center"><a href="https://github.com/itschase/BlockTok/releases">Download</a> · <a href="#install">Install</a> · <a href="https://github.com/itschase/BlockTok/issues">Report a problem</a></p>

> **Experimental:** The quick-block button is a prototype. No TikTok IPA has been verified on a physical iPhone yet.

## Installation

No GitHub fork, coding, or Xcode is required. Sideloadly patches, signs and installs the app on your iPhone.

### 1. Get everything ready

| Required | Download |
| --- | --- |
| Sideloadly | [Windows / macOS](https://sideloadly.io/) |
| BlockTok.dylib | [BlockTok Releases](https://github.com/itschase/BlockTok/releases) |
| TikTok IPA | Your own compatible, authorized decrypted IPA |

You also need your iPhone, USB cable and Apple Account. If there is no compiled dylib in Releases, BlockTok is not ready to install.

### 2. Load your TikTok IPA

1. Open Sideloadly.
2. Connect your iPhone, unlock it and accept the computer trust prompt if shown.
3. Drag your TikTok IPA into the main IPA box.
4. Select your iPhone in the device selector.

### 3. Configure the patch

Expand **Advanced Options** and configure the following:

| Setting | Value |
| --- | --- |
| Signing mode | Apple ID Sideload |
| Inject dylibs/frameworks | Enabled |
| +dylib/deb/bundle | Select BlockTok.dylib |
| Remove existing tweaks, if offered | Disabled for initial testing |
| Other advanced options | Leave at defaults initially |

Exact option labels can vary with the Sideloadly version. Keep your original IPA unchanged.

### 4. Install on your iPhone

Enter your Apple Account directly in Sideloadly, click **Start**, and complete any Apple verification, developer trust or Developer Mode prompts. Sideloadly handles patching and signing together.

To save a patched IPA instead, use **Export tweaked IPA** if available and sign the exported file separately.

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
