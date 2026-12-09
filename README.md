# BlockTok
Experimental native iOS TikTok feed account-blocking tweak. Adds a red block button and uses native profile controls. No ad filtering, no fake API calls, no bundled TikTok binary.

## Build
Open [Actions](https://github.com/itschase/BlockTok/actions) and download BlockTok-iOS from a successful run. The dylib targets physical arm64 iPhones, iOS 15 or newer.

## Install
Use Sideloadly advanced dylib injection with a compatible, lawfully obtained decrypted TikTok IPA. Sign and install on your iPhone. This is not a standalone IPA and cannot patch an installed App Store app directly.

## Validation
Experimental: current TikTok selectors and UI are not verified on a device. English UI only. The tweak stops when identity or controls cannot be uniquely matched. It uses the native Unblock UI as evidence, not independently confirmed server state. Test with an account you control and verify the blocked accounts list. The profile may briefly open during blocking. No TikTok binary or credentials belong in this repository.
