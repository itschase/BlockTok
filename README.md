<h1 align="center">BlockTok</h1>
<p align="center"><strong>One button to block the account behind a TikTok post.</strong></p>
<p align="center"><a href="https://github.com/itschase/BlockTok/releases/download/preview-8f3717cd45fa/BlockTok.dylib">Download BlockTok.dylib</a> · <a href="#installation">Install</a> · <a href="https://github.com/itschase/BlockTok/issues">Report a problem</a></p>

<p align="center">
  <img src="docs/blocktok-preview.webp" alt="BlockTok for iOS — quick account blocking from the For You feed (interface concept)" width="100%" />
</p>

> **Development preview available:** Build #9 passed compilation and release publishing. [Download BlockTok.dylib](https://github.com/itschase/BlockTok/releases/download/preview-8f3717cd45fa/BlockTok.dylib) or [view the release](https://github.com/itschase/BlockTok/releases/tag/preview-8f3717cd45fa). The published file is a prerelease, not a draft. Actual account blocking on an iPhone is not yet verified.

## Installation

No GitHub fork, coding, or Xcode is required. Sideloadly patches, signs and installs the app on your iPhone.

### 1. Get everything ready

| Required | Download |
| --- | --- |
| Sideloadly | [Windows / macOS](https://sideloadly.io/) |
| BlockTok.dylib | [Download compiled dylib](https://github.com/itschase/BlockTok/releases/download/preview-8f3717cd45fa/BlockTok.dylib) · [Release details](https://github.com/itschase/BlockTok/releases/tag/preview-8f3717cd45fa) |
| TikTok IPA | Your own compatible, authorized decrypted IPA |

You also need your iPhone, USB cable and Apple Account. Download the dylib itself, not the source-code ZIP.

### Keep your existing TikTok app

You do not need to uninstall the official App Store version for the first test. Keep **Use automatic bundle ID** enabled in Sideloadly so the signed copy can use a distinct app identifier. If necessary, choose a separate custom bundle ID (for example, `com.zhiliaoapp.musically.blocktok`) to install both copies. Do not attempt to overwrite the official app with a personally signed IPA. If installation reports a bundle ID or signing conflict, keep the original app and resolve the identifier conflict instead of deleting it.

To make the two copies easier to distinguish, optionally enable **Change app name** and enter **BlockTok**. Changing the display name alone does not create a separate app. Keep the same Apple Account and effective bundle ID when updating a previously sideloaded copy. Deleting TikTok can erase locally stored drafts and app data. See the [Sideloadly FAQ](https://sideloadly.io/faq).

### 2. Load your TikTok IPA

1. Open Sideloadly.
2. Connect your iPhone, unlock it and accept the computer trust prompt if shown.
3. Drag your TikTok IPA into the main IPA box.
4. Select your iPhone in the device selector.

### 3. Configure the patch

1. Expand **Advanced Options** in Sideloadly.
2. Under signing mode, select **Apple ID Sideload**.
3. Enable **Inject dylibs/frameworks**.
4. In the Tweak Injection section, click **+dylib/deb** and select the downloaded `BlockTok.dylib`.
5. Confirm BlockTok is listed among the files to inject before clicking Start.

| Setting | First-test configuration |
| --- | --- |
| Signing mode | Apple ID Sideload |
| Use automatic bundle ID | On |
| Inject dylibs/frameworks | On |
| Cydia Substrate | On (as shown in the first-test configuration) |
| Substitute / Sideload Spoofer | Off for initial testing |
| Added file | BlockTok.dylib (one copy) |
| Remove existing tweaks, if offered | Off |
| Other advanced options | Default |

The original IPA goes in the main IPA box; BlockTok.dylib goes in the injection list. They are two separate files. Exact labels may differ between Sideloadly versions. Keep your original IPA unchanged.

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

## Maintainer: build and release

Ordinary users do not need these steps. Only the repository maintainer publishes releases.

### Automatic publishing (recommended)

1. Open [Actions → Build BlockTok iOS dylib](https://github.com/itschase/BlockTok/actions/workflows/build.yml).
2. Open the newest run for `main`. If a run is queued or in progress, do not start another one. If no run exists, select **Run workflow**, choose **main**, then **Run workflow**.
3. The **build** job compiles BlockTok and uploads `BlockTok-iOS` (a ZIP containing `BlockTok.dylib` and `SHA256.txt`).
4. The **publish-preview** job automatically creates a versioned prerelease and attaches both files.
5. Open [Releases](https://github.com/itschase/BlockTok/releases) and confirm the two assets are present.

If the build fails, open the failed job and inspect its first error. A failed build does not produce an installable release. If only publishing fails, use the build artifact to publish manually as described below.

### Publish manually

1. Open a successful **build** job's workflow run. Under **Artifacts**, download **BlockTok-iOS** and extract it.
2. Open [Draft a new release](https://github.com/itschase/BlockTok/releases/new).
3. Under **Choose a tag**, enter `v0.1.0-preview.1` (use a new version if it already exists) and create the tag. Set the target to the exact commit used for the successful build, not an unrelated newer commit.
4. Set the title to **BlockTok v0.1.0 — Development Preview**.
5. Use release notes explaining that this is a compiled experimental modification, not a verified working TikTok app. Attach **BlockTok.dylib** and **SHA256.txt** from the same build. Never upload a TikTok IPA.
6. Select **Set as a pre-release**, then **Publish release**.
7. Verify the downloadable files appear under Assets on the published release.

Do not publish an empty release, attach a source-code ZIP as a replacement for the dylib, or mark this project stable before actual device testing.
