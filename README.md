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

## Installation — no fork, no coding

**BlockTok is not an app by itself.** It is a small modification that Sideloadly adds to your own TikTok app file. You do not need to fork this repository, run GitHub Actions, install Xcode, or write code.

### Before you start

| You need | Where to get it |
| --- | --- |
| BlockTok.dylib | [BlockTok Releases](https://github.com/itschase/BlockTok/releases). If there is no release, the compiled download is not ready. |
| TikTok.ipa | Supply your own compatible, lawfully obtained decrypted TikTok app file. The ordinary App Store installation cannot be used directly. |
| Sideloadly | [Official Windows/macOS download](https://sideloadly.io/). Follow its Windows prerequisites if needed. |
| iPhone + Apple Account | Connect by USB and unlock your phone. |

The IPA is the original app. The dylib is the BlockTok modification. Sideloadly combines them and signs the result for your iPhone.

**Important:** An encrypted App Store IPA cannot simply be renamed or modified to work. BlockTok does not distribute TikTok's app or obtain decrypted copies on your behalf. Obtaining a compatible authorized decrypted IPA is a prerequisite, and no particular TikTok version is yet device-tested. Do not download app files from sources you cannot trust.

### Step 1 — Patch and install in Sideloadly

1. Open Sideloadly on your PC or Mac.
2. Drag your original TikTok IPA into the large IPA box.
3. Open **Advanced Options**.
4. Enable **Inject dylibs/frameworks**, click **+dylib/deb/bundle**, and choose **BlockTok.dylib**. Labels may vary slightly by version.
5. Connect your iPhone, select it in Sideloadly, and choose **Apple ID Sideload**.
6. Enter your Apple Account directly in Sideloadly and click **Start**.
7. Complete Apple's device verification, developer trust and Developer Mode prompts as applicable.

That's it: Sideloadly modifies, signs and installs the app in one operation. You do not need to generate a separate IPA first.

### Optional — Save a modified IPA instead

If you prefer to use another signing tool, choose the **Export tweaked IPA** signing option in Sideloadly after adding the dylib, then save the resulting IPA locally. Exporting does not by itself install or properly provision the app for your iPhone; sign it with your preferred compatible tool afterward.

Reference: [Sideloadly official website](https://sideloadly.io/) · [FAQ](https://sideloadly.io/faq) · [OWASP injection walkthrough](https://mas.owasp.org/MASTG/techniques/ios/MASTG-TECH-0090/).

### Step 2 — Test BlockTok

Open the sideloaded app, go to For You, and try the red block button on a post from an account you control. Verify that the correct account appears in TikTok Settings and privacy > Privacy > Blocked accounts. If the button does not work, do not assume the account was blocked. Report the version and result.

Free Apple Accounts generally require signature refresh every seven days. Modified apps may fail to sign, launch or authenticate. Never share your Apple credentials or TikTok IPA in a GitHub issue.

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
