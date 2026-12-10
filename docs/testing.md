# Device acceptance tests

Use a separate account you control. Record TikTok version (Settings and privacy), iOS version, device model, BlockTok build commit and injection tool version. Do not share account credentials, user IDs, device identifiers or IPAs.

## Before using an App ID

Download the versioned release's `BlockTok.dylib` and `SHA256.txt` into the same directory. From the repo on Windows, run with Python 3.11 or newer:

```powershell
py tools/Test-BlockTokPreflight.py --dylib .\BlockTok.dylib --checksum .\SHA256.txt --ipa "D:\Downloads\TikTok-Plus48.1.0.ipa" --expect-version 48.1.0
```

This only reads local files. It checks the release hash, physical iPhone ARM64 packaging, the base IPA version, the main app encryption flag where present, and whether BlockTok is already embedded. It does not sign, install, launch, check what other tweaks do, or prove that TikTok accepts a block. Keep the original IPA and the effective BlockTok bundle ID. Do not reinstall solely to confirm a new build compiled.

For a single device acceptance run, first verify the test author is absent from Blocked accounts. From their post on For You, confirm the exact handle once, then verify the account appears in Blocked accounts. A success haptic, disappearing post, native request starting, or a successful build is not enough. If the result is uncertain, check the list before any retry. No profile navigation is part of the expected flow.

## What automated checks cover

The macOS build runs the same identity and reply checks used by the tweak against synthetic inputs. They verify that conflicting or incomplete creator data cannot be used as a target, a different creator cannot match a confirmation, and malformed replies are not reported as successful. These checks never launch TikTok or make a real block request. A passing build is only a prerequisite for the following device check.

## Pass criteria

- Button appears once on For You. A quick tap opens the existing confirmation.
- Hold briefly and drag away from an overlapping control. Releasing the drag must never show a block confirmation or send a block. A stationary hold must not move the button.
- Scroll to the next post, visit another tab and return, then close and reopen TikTok. The button stays in its chosen place. If the feed can rotate, the button stays inside the usable screen area.
- With VoiceOver, the button's Reset button position action returns it to the default location.
- Tap the button for a post from a known test author.
- Verify the intended author is in TikTok's Blocked accounts list; the unrelated test account must not be blocked.
- Verify the feed returns after successful blocking, and advances only if still on the original post and supported by the app.
- Unblock the account through TikTok settings.
- Repeat separately with video, photo carousel, Shop, sponsored, show and other account-backed posts wherever available. Record unavailable types as not tested.
- If the author cannot be identified, native controls are ambiguous or the app fails to confirm a block, no additional account should be blocked and no success should be reported.
- Test a rapid double tap, scrolling during a tap, navigating away, changing accounts, losing network connectivity, and a post without a resolvable author.
- Test original IPA before injection, then launch and sign in after injection.

## Feed feedback and search

- On For You, find a normal post whose native Share menu offers Not interested. The gray x should start under the red Block button on a fresh layout. Tap the x once. TikTok should show its usual feedback result from one tap. BlockTok does not ask for confirmation or change Blocked accounts. Test the vertical native Share panel as well as any other variant your build shows.
- With the revised 1.1.0 build, try a post whose Share button has no readable label. The shortcut should use the current post native Share or hold menu without guessing a button from its position.
- Try a post whose native menu does not have Not interested. No substitute feedback, block, or report should be submitted. If TikTok opens its Share menu, dismiss it normally.
- Drag each button separately, verify the other does not move, then reopen TikTok. Reset each separately with VoiceOver. Use the same Apple Account and bundle ID as an existing sideloaded installation, replacing the previous injection.
- Tap a video in search results to enter full-screen playback. Only the red button should appear there. Check the username once and confirm against a test account. Swipe to a different result before a second test, and compare the confirmation to that result. Verify the target in Blocked accounts. Nothing should appear over the search grid, search box, or non-video results.
- Switch posts, open another panel, or leave the feed during the feedback action. The shortcut must never apply to the next post. Lack of a crash is not proof of a successful native action.

## Report

Open an issue with: build commit, TikTok version, iOS version, iPhone model, content type, exact symptom, whether the intended account appeared in the blocked list, and reproducible steps. Redact usernames and personal content in screenshots.

No device test is recorded as passing until someone actually completes it.
