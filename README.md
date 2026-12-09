<h1 align="center">BlockTok</h1>
<p align="center"><strong>One tap to block the account behind a TikTok post.</strong></p>
<p align="center"><a href="https://github.com/itschase/BlockTok/releases"><b>Download</b></a> · <a href="#installation">Install guide</a> · <a href="https://github.com/itschase/BlockTok/issues">Report a problem</a></p>

![BlockTok iOS For You feed concept](docs/preview.svg)

*Interface concept, not a screenshot of a tested build.*

> **Development preview:** BlockTok is experimental. No TikTok version has yet passed an on-device account-blocking test. A successful GitHub build does not establish compatibility.

## What is BlockTok?

BlockTok is an iPhone modification with one purpose: add a dedicated account-blocking button to TikTok's For You feed. Instead of opening a creator's profile, finding the share menu and selecting Block yourself, tap the red block button.

The goal is to work with every account-backed feed item, including regular videos, photo posts, Shop promotions, sponsored posts and show-related content. An item without a resolvable author cannot safely be blocked. Support for each type is being tested, not guaranteed.

BlockTok does not remove ads, filter content by keywords, or maintain a separate hidden-account list. It aims to use TikTok's own account-blocking mechanism. The current prototype may briefly open the author's profile; a future direct native action would eliminate that transition.

## Installation

### What you need

- An iPhone running iOS 15 or later.
- A Windows PC or Mac with [Sideloadly](https://sideloadly.io/).
- A compatible decrypted TikTok IPA that you have lawfully obtained and are authorized to modify. An IPA is an iPhone app installation file. An ordinary encrypted App Store download is not sufficient.
- The BlockTok dylib from this repository. A dylib is the small modification added to the app, not an app itself.
- Your Apple Account and a USB cable.

### Step 1 — Download BlockTok

Open [Releases](https://github.com/itschase/BlockTok/releases). Download **BlockTok.dylib** from the newest development prerelease, if available. If no release is available, open [Actions](https://github.com/itschase/BlockTok/actions), select a successful build, download the BlockTok-iOS artifact at the bottom of its page, and extract the ZIP. GitHub may require you to sign in to download an Actions artifact. If neither exists, there is no usable compiled download yet.

You do not need the source code ZIP, Xcode, Theos, Git, or Codex.

### Step 2 — Add the modification

1. Install and open [Sideloadly](https://sideloadly.io/). Follow its Windows prerequisite instructions if prompted.
2. Connect your iPhone via USB, unlock it and accept Trust This Computer if shown.
3. Drag your compatible TikTok IPA into Sideloadly's IPA box.
4. Open **Advanced Options**, find the tweak injection section (the exact label may differ by Sideloadly version), and add the downloaded **BlockTok.dylib**.
5. Select **Apple ID Sideload**, enter your Apple Account in Sideloadly and click **Start**. Complete any sign-in verification on your device.
6. Follow iOS prompts for Developer Mode and developer trust, if required. See the [Sideloadly FAQ](https://sideloadly.io/faq.html).

Do not send your Apple credentials, signing certificates, or TikTok IPA to this repository or its maintainers. The patching and signing take place on your own computer. A free Apple Account generally requires re-signing every seven days; Sideloadly offers automatic refresh. Modified apps may have limitations or fail to sign or launch.

### Step 3 — Try the quick block

1. Launch the sideloaded TikTok app and open the For You feed.
2. Find a post from a test account you control.
3. Tap the red circle with the slash icon.
4. Wait for the native block flow. Check Settings and privacy > Privacy > Blocked accounts to verify that the correct account is actually listed.
5. If it is not listed, report the result instead of assuming the block worked. You can unblock the test account in TikTok.

## Compatibility

| Component | Status |
| --- | --- |
| ARM64 / iOS 15+ | Build target, not device-tested |
| Recent TikTok releases | Target; no verified version yet |
| Standard video / photo posts | Experimental |
| Shop / sponsored / show posts | Target; unverified |
| Posts without account identity | Must not attempt a block |
| Jailbreak | Not required by intended injection method; unverified on device |
| Android | Not supported |

## Troubleshooting

- **No download:** check whether the Actions build finished successfully.
- **No button:** your TikTok version may use a different feed controller. Report the TikTok version, iOS version and device model.
- **Button opens an error:** the tweak could not uniquely identify the author, native controls or blocked state. Check the account manually.
- **App crashes or fails to install:** first test your original IPA without BlockTok. Remove the injected tweak if the issue occurs only with it.
- **App expires:** refresh its Apple signature using Sideloadly.
- **Want to remove BlockTok?** Remove the sideloaded copy and install TikTok normally from the App Store. Removing BlockTok does not undo account blocks.

See [device test checklist](docs/testing.md) for reporting a reproducible issue. Do not attach private account details, credentials or device identifiers.

## Build from source

GitHub Actions compiles the Objective-C source against the iPhoneOS SDK on a macOS runner. Builds are unsigned tweak binaries. No TikTok IPA is stored or uploaded to GitHub. See [.github/workflows/build.yml](.github/workflows/build.yml) for the exact build.

## Distribution and affiliation

BlockTok is an independent, unofficial modification. It is not affiliated with TikTok or Apple. The repository distributes only the original tweak source and compiled modification, not TikTok's proprietary app. Users are responsible for obtaining and modifying their own authorized copy and complying with applicable terms and law. Modified clients can break after app updates or affect account access.

Technical references: [BHTikTok](https://github.com/BandarHL/BHTikTok) documents historical native feed and photo controllers; [TikTokClean](https://github.com/Selandros/TikTokClean) documents recent-version compatibility challenges. Neither establishes that BlockTok works on any particular version.
