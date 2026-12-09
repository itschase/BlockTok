<h1 align="center">BlockTok</h1>
<p align="center"><strong>Quick account blocking from the For You feed.</strong></p>
<p align="center"><a href="https://github.com/itschase/BlockTok/releases">Download BlockTok</a> · <a href="#installation">Install</a> · <a href="https://github.com/itschase/BlockTok/issues">Report a problem</a></p>

<p align="center">
  <img src="docs/blocktok-preview.webp" alt="BlockTok for iOS — quick account blocking from the For You feed (interface concept)" width="100%" />
</p>

*Illustrative interface concept. Compatibility and successful blocking on modified clients are not yet verified.*

> **Preview 2.1 is available.** [Download BlockTok.dylib](https://github.com/itschase/BlockTok/releases/download/preview-762ee78f8dfe/BlockTok.dylib) · [Release notes](https://github.com/itschase/BlockTok/releases/tag/preview-762ee78f8dfe). The build passed compilation. Creator resolution and actual account blocking still require device testing.

## Installation

No GitHub fork, coding, or Xcode is required. Sideloadly patches, signs and installs the app on your iPhone.

### 1. Get everything ready

| Required | Download |
| --- | --- |
| Sideloadly | [Windows / macOS](https://sideloadly.io/) |
| BlockTok.dylib | [Download Preview 2.1](https://github.com/itschase/BlockTok/releases/download/preview-762ee78f8dfe/BlockTok.dylib) · [All releases](https://github.com/itschase/BlockTok/releases) |
| TikTok IPA | Your own compatible, authorized decrypted IPA |

You also need your iPhone, USB cable and Apple Account. Download the dylib itself, not the source-code ZIP.

### Keep your existing TikTok app

You do not need to uninstall the official App Store version. Use a distinct bundle ID for BlockTok. For a predictable side-by-side installation, disable **Use automatic bundle ID** and enter `com.zhiliaoapp.musically.blocktok`. If you already installed BlockTok, retain its existing effective bundle ID and signing account when updating. Do not attempt to overwrite the official app with a personally signed IPA. If installation reports a bundle ID or signing conflict, keep the original app and resolve the identifier conflict instead of deleting it.

To make the two copies easier to distinguish, optionally enable **Change app name** and enter **BlockTok**. Changing the display name alone does not create a separate app. Keep the same Apple Account and effective bundle ID when updating a previously sideloaded copy. Deleting TikTok can erase locally stored drafts and app data. See the [Sideloadly FAQ](https://sideloadly.io/faq).

### 2. Load your TikTok IPA

1. Open Sideloadly.
2. Connect your iPhone, unlock it and accept the computer trust prompt if shown.
3. Drag your TikTok IPA into the main IPA box.
4. Select your iPhone in the device selector.

### 3. Configure the patch

For side-by-side installation, uncheck **Use automatic bundle ID** and enter `com.zhiliaoapp.musically.blocktok`. For updates, reuse the exact identifier already used for your installed BlockTok copy.

1. Expand **Advanced Options** in Sideloadly.
2. Under signing mode, select **Apple ID Sideload**.
3. Enable **Inject dylibs/frameworks**.
4. In the Tweak Injection section, click **+dylib/deb** and select the downloaded `BlockTok.dylib`.
5. Confirm BlockTok is listed among the files to inject before clicking Start.

| Setting | First-test configuration |
| --- | --- |
| Signing mode | Apple ID Sideload |
| Bundle ID | Use a distinct ID; retain the existing BlockTok ID for updates |
| Inject dylibs/frameworks | On |
| Cydia Substrate | On (as shown in the first-test configuration) |
| Substitute / Sideload Spoofer | Off for initial testing |
| Added file | BlockTok.dylib (one copy) |
| Remove existing tweaks, if offered | Off |
| Other advanced options | Default |

The original IPA goes in the main IPA box; BlockTok.dylib goes in the injection list. They are two separate files. Exact labels may differ between Sideloadly versions. Keep your original IPA unchanged.

<p align="center">
  <img src="docs/sideload-preview.webp" alt="Redacted Sideloadly v0.80 screenshot showing the TikTok IPA and BlockTok.dylib in the tweak injection list" width="602" />
</p>

*Sideloadly configuration example. For a separate BlockTok installation, disable automatic bundle ID and enter your chosen custom identifier as described above. Do not copy the screenshot’s local file path.*

### 4. Install on your iPhone

Enter your Apple Account directly in Sideloadly, click **Start**, and complete any Apple verification, developer trust or Developer Mode prompts. Sideloadly handles patching and signing together.

To save a patched IPA instead, use **Export tweaked IPA** if available and sign the exported file separately.

### Already using TikTok Plus or another modified IPA?

You can attempt to add BlockTok to an already-modified, decrypted IPA. Existing tweaks may conflict, especially if they modify the feed, profile menu or account actions. Keep an untouched copy of your original IPA. Do not add duplicate copies of the same tweak. If the base IPA fails to install or launch on its own, fix that first.

Third-party IPA providers are not endorsed by BlockTok. We have not inspected or validated the TikTok Plus IPA from TweakHome. Its TikTok version, embedded modifications, provenance and compatibility are unknown. A modified IPA can access account data; do not use an untrusted binary with your personal credentials.

### Try it

1. Open **For You** and find a normal post from an account you control.
2. Tap the smaller red BlockTok button, positioned above the creator avatar when detectable.
3. Confirm **Block @username?** or cancel. The fallback may open the creator profile before showing confirmation.
4. Verify the correct account appears in TikTok’s **Settings and privacy → Privacy → Blocked accounts**. A disappearing post does not prove an account was blocked.

If BlockTok cannot resolve a creator or safely access the native controls, it stops. Tap **Copy diagnostics** in the error alert and include the copied version and class information in an issue. Do not include credentials or private screenshots. Drama, Shop, sponsored and photo layouts need separate verification.

### Update an existing BlockTok installation

Keep the original IPA, replace only the old dylib in the injection list with the newest release, and reuse the same signing account and effective bundle ID. Do not inject two copies of BlockTok. If error `0xe8008021` says the device reached the maximum number of installed apps using a free developer profile, free one existing sideloaded-app slot before retrying; official App Store apps do not occupy those slots.

## What it does

BlockTok aims to use TikTok's own account-blocking functionality on the account behind the current feed item, whether it is a video, photo post, Shop promotion or other account-backed content. It does not hide ads, filter keywords or maintain a separate blocklist. Preview 2.1 resolves visible feed models and native author-name elements and native creator controls, asks for explicit username confirmation, and attempts TikTok’s native block flow. It may briefly navigate to the profile UI. If the content has no verifiable creator, it will not block an arbitrary account.

## Compatibility and support

- Target: physical ARM64 iPhones on iOS 15 or later.
- English TikTok interface only in this prototype.
- Recent TikTok versions, including already-modified IPAs, are unverified.
- Missing/ambiguous author identity or native controls should stop the action.
- Free Apple Accounts generally need signature refresh every seven days.

If the app fails to launch, test your original IPA without BlockTok. If the button is missing or doesn't block the correct account, report the TikTok version, iOS version, device model, BlockTok release, content type and symptom. See the [device test checklist](docs/testing.md). Never upload your IPA, passwords, signing certificates or personal account details to an issue.

## Developers

### Direct-block compatibility investigation

The 48.1.0 device test resolved the creator but could not activate the native profile menu. Profile navigation is not the intended final behavior. Direct account blocking must use an identified iOS-native service with verified parameters and completion semantics. Do not reinstall an experimental build merely to discover private method names. The [offline IPA inspector](tools/Inspect-TikTok.ps1) reads candidate native symbols from the original IPA on Windows, without installing or signing anything. It writes a local text report and does not send network requests or read runtime account data. Static symbol matches are not proof of a callable service; they are evidence for identifying the implementation.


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
