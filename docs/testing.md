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

- On For You, try the gray x once on a normal post whose manual TikTok menu offers Not interested. It should submit native feedback and continue to the next video without opening Share, a hold menu, or a BlockTok confirmation. A native feedback toast is fine. The blocked accounts list must not change.
- Repeat with ASJTok installed. On an unsupported post or during a failed native request, there should be no menu, no fabricated success, no automatic retry, and no advance by BlockTok.
- Drag each button separately, verify the other does not move, then reopen TikTok. Reset each separately with VoiceOver. Use the same Apple Account and bundle ID as an existing sideloaded installation, replacing the previous injection.
- Tap a video in search results to enter full-screen playback. Only the red button should appear there. Check the username once and confirm against a test account. Swipe through at least three videos and wait for each to settle. The red button should return for each unambiguous centered result and should never offer the previous creator. Try swiping away while the confirmation is open to verify the old target is not submitted. A verified Short Drama category or card may also trigger the configured auto-block in full-screen search playback, never from search text or a grid tile. Verify the target in Blocked accounts. Nothing should appear over the search grid, search box, or non-video results.
- Hold the gray x for about five seconds. Settings should open even if you drag during the hold; if moved, its position should be remembered. Releasing before five seconds during a drag should only save the new position, never open Settings or send feedback. A quick tap should still send normal feedback. The red button never opens Settings. VoiceOver exposes a separate BlockTok Settings action.
- Confirm blocking is initially on. Turn it off in BlockTok Settings, relaunch, and confirm the preference is still off. Test only with an account you control. Turning it on again should restore the username confirmation. The gray x must still never prompt for a confirmation.
- Switch posts, open another panel, or leave the feed during the feedback action. The shortcut must never apply to the next post. Lack of a crash is not proof of a successful native action.

## Short Drama and LIVE feedback

- On a fresh TikTok 48.1.0 install, Short Drama auto-block starts on for the first verified signed-in account. Check BlockTok Settings shows it on; turn it off and restart to ensure it stays off. Test on an account you control and check Blocked accounts.
- Use a supported native “Tap to watch this drama” card on For You. A normal upload using those words in a caption, an ad, a different tab, and a view that cannot be matched to the current creator must not auto-block. Also test a creator whose TikTok profile category is exactly Short Drama on a post with no drama card. This path requires TikTok to supply the category on the centered post’s native author; it never fetches or opens the profile. A matching bio or display name must not trigger it. You can also intentionally open an account profile with that exact category should it appear only on the profile. Test that merely seeing the account in a search result, backing out before it settles, or opening your own profile does not block it.
- Quickly swipe away before the post settles, leave For You, switch TikTok accounts, and restart TikTok. Switching accounts uses the newly verified account’s settings. Check that queued actions from the old account cannot send after switching. Auto-blocking stops when a request returns an uncertain outcome. There is no retry, and the same creator cannot be auto-blocked twice in one app session.
- LIVE feedback is not included in 1.2.0. Do not interpret a removed preview as accepted feedback; the ordinary native video path is separate. A read-only binary inspection identifies distinct live-room services but does not prove which For You preview context and callback confirm a LIVE dislike.

## TikTok Shop auto-block

- Start in For You with TikTok Shop auto-block off. In BlockTok Settings (hold the gray ×), choose **Turn on TikTok Shop auto-block** and confirm. Turning off ordinary block confirmations or enabling Short Drama does not enable Shop.
- Use a controlled creator's organic video carrying TikTok's native, in-app Shop product card; the expected result is one account block after the post settles. Also test a photo carousel with the same native product card (orange cart, product title, and optional item count). The cart by itself is not evidence; both formats must supply the same native author and product binding. Verify the account actually appears in **Blocked accounts**, then unblock it. No Shop item purchase, selection, or Share action is required.
- Compare an ordinary post mentioning Shop, a sponsored ad, an external product link, a LIVE card, and a different creator reached by a quick swipe. None should be blocked by the Shop option. Turning the option off, switching accounts, or an uncertain native outcome cancels or disarms the mode; check the blocked list before opting in again.
- Scope: When the native compact commerce renderer is configured or displayed, BlockTok reads its product model and verifies it belongs to the current post and creator. Other supported paths include the custom Shop view and native product exposure. Test no-tap detection separately from a product-card click. On unsupported layouts or unverified first-party product data, no automatic block should be sent. The offline build does not exercise the TikTok UI.

## Blocking LIVE hosts

- Open a controlled account's LIVE. Use the red button and confirm the host's exact handle. Change rooms before confirming and verify that nothing is sent. Guests, viewers, and the signed-in account must not be targets.
- **LIVE Shop auto-block** is a separate setting, on by default for each verified TikTok account. Verify that it remains on after reopening TikTok, a new account starts on, and an explicit off choice persists after restarting or switching accounts. An uncertain request is not retried against the same host in that session. With it on, only an opened host with native Shop LIVE room data, room goods and a native shop/showcase, or a Shopping Ranking entry matching that same room owner can qualify. A retail category, a badge, a label alone, other leaderboard entries, or an old room's rank must not trigger a block.
- After four confirmed automatic blocks in a row, verify the next room has an extended detection window. Check beyond eight distinct qualifying hosts without a chain cutoff, then stay in a regular LIVE and confirm Shop checks wind down without a block. Swipe to verify a fresh window. Repeat after an uncertain request and verify a different eligible host can still be blocked. Verify outcomes against Blocked accounts. After confirmed success, verify the room advances once if it is still showing and a next LIVE exists. Swipe during the request to verify it does not skip the new room. Try three distinct Shop hosts in succession, including LIVE Auctions. The confirmation of one block starts a bounded check for the next room even without a scroll callback. Verify a late Shop signal is picked up, and that waiting in the old room never sends a second block for the same host. Neither LIVE blocking mode should mark a stream Not interested, change the global LIVE preference, or fabricate a skip.

- Switch to the Home Screen and back while viewing a LIVE. Confirm returning rechecks the visible host. In a failed-response test, verify the current host is not retried automatically in that session and that the next eligible host can still be blocked.

- Follow a qualifying Shop LIVE host and a qualifying Shop or Short Drama creator. Verify auto-block leaves them alone, the LIVE diagnostic says the host was protected, and manual Block still works. Repeat with missing follow data and verify no automatic action. Unfollow a controlled test host and verify a fresh room read can become eligible.

## Report

The session copy includes successful and skipped manual blocks, For You feedback, Shop and Drama detection, search paging, and LIVE outcomes. Try each once, then compare the different feature labels in a single copy.

After a missed Shop LIVE, leave the stream without opening another, then hold the gray × on For You and select **Copy diagnostics**. The copy includes public host handles, per-launch room labels, device model, versions, pager outcomes, LIVE Shop setting, and chain count. A local copy may also contain numeric creator and post IDs from marked misses. The redacted Send diagnostics export omits these and the public handles. Neither includes unique device identifiers, verification links, or raw network payloads.

Open an issue with: build commit, TikTok version, iOS version, iPhone model, content type, exact symptom, whether the intended account appeared in the blocked list, and reproducible steps. Redact usernames and personal content in screenshots.

No device test is recorded as passing until someone actually completes it.


## 1.2.1 preview: Deep diagnostics

1. With Deep diagnostics off, confirm there is no orange button and normal controls still work. Hold the gray × to open BlockTok settings and turn Deep diagnostics on.
2. On a missed Shop or Short Drama post, tap the orange flag **before** opening the product card or swiping. Confirm the setting for manual block confirmation still applies. **Copy diagnostics** should include a numbered mark before the manual block appears. Repeat in opened Search playback, not its grid.
3. Scroll rapidly, then tap only after the next item settles. Confirm BlockTok does not block a different author than the one in the marked snapshot. Check that followed creators remain protected from automatic blocks.
4. In LIVE, let an interruption occur naturally. Note what you saw, return to For You, and copy diagnostics. Check for the block callback, app activity, presenter or window changes, and whether LIVE checks continued. The preview does not suppress dialogs or redirect links.
5. Disable Deep diagnostics and confirm the orange control disappears. **Clear session diagnostics** removes both the recent timeline and the retained marked misses. No report leaves the device unless you share it.

### Native feedback and pop-up trace

With **Deep diagnostics** on, try TikTok’s built-in **Not interested** on For You, separately from the gray ×. Where the native action is offered, repeat in LIVE using the menu you normally use. Copy the timeline after each attempt. Look for the playback action, native handler, notification or pager removal, and the subsequent room/post state. A screen change by itself is not confirmation. The preview observes LIVE feedback but does not add a LIVE feedback shortcut or submit any extra feedback. Verify that keyboard input and unrelated app activity are not included.

On return from an interruption, note whether the gray cover was actually on screen. Compare that observation to any presentation request and the later shown sample. A request without a shown sample leaves the outcome unverified.

### GitHub update checks

Open **BlockTok updates** from BlockTok Settings. With foreground checks off, use **Check for updates**. When GitHub's stable release is older than the build on the phone, expect “No newer stable BlockTok release.” Enable foreground checks and transition to the Home Screen and back. Repeated foreground transitions within the check interval should not launch another automatic check.

When an official release is newer, the update notice and menu should open the exact GitHub release. Neither route downloads or exports files on the phone. Verify the release ZIP contents or dylib/checksum on your PC as applicable. The offline tests check metadata, preview fallback, release URLs and upload receipt policy.

### Sending a redacted report

Enable **Deep diagnostics**, generate a playback trace, then open BlockTok Settings and choose **Send diagnostics**. The preview shows software versions, relative times, events, operation numbers, and recognized technical details such as window and renderer classes. Creator handles and IDs, device identifiers, URL strings, and typed text are excluded. Cancel once to verify that opening the preview does not send a report. Then reopen it and tap **Send** without an invite. Compare the receipt ID with the private inbox. Reports expire after seven days. **Copy diagnostics** is still available for full local review.

For the LIVE interruption regression, confirm that another key window defers BlockTok's automatic action and advance, then verify the original room is still the only eligible target after playback returns. A manually blocked host should not get an automatic block if the same host remains visible on return. An external open that occurs before a block is a separate event, and the trace does not identify its destination from backgrounding alone.

With TikTok 48.1.0, compare a native Drama card in For You and one opened from Search. If a card is missed, leave the video centered and use the orange marker. Check whether the report found no native proof, saw an unbound renderer, or could not verify an organic video. After a confirmed Search block, verify that any requested advance lands on a full playback item. A short row, off-center item, or moving scroll view must not trigger an advance.

LIVE host controls and automatic Shop and Short Drama detection are build-gated to TikTok 48.1.0 in this preview. On another TikTok version, a successful manual For You or Search block does not exercise those paths. Compare LIVE interruptions on the same TikTok version, first with only BlockTok injected and LIVE Shop off, then with the feature on. This separates a version change from the effects of other bundled tweaks.

If LIVE opens another app while LIVE Shop is enabled, return and confirm that BlockTok waits until the playback window regains focus and the recognized stream cover is gone. A handoff does not disable LIVE Shop. Compare the same LIVE flow with automation off. Record what actually opened and whether the gray cover cleared without tapping. A caller frame category is evidence about the open request, not proof of the destination.

### Fresh-account defaults

On supported TikTok 48.1.0, confirm all three switches are on for a newly verified account. Turn each off, switch to a second account, then switch back and check that the saved off choices survive. Verify that signed-out playback never starts an automatic block.

### Consecutive For You Shop posts

With For You Shop on, test more than eight distinct, qualifying unfollowed creators across consecutive posts. A native Shop match arriving during the cooldown should be rechecked when the request can send. Swipe away during that wait and confirm only a freshly verified visible post can be blocked. Confirm no duplicate requests and no additional automatic request after an unconfirmed outcome.
# Issue #41: unsolicited handoffs and verification windows

The 1.2.5 session in issue #41 records repeated `x-safari-https` opens with
`ASJTok` in the stack and no synchronous touch/control dispatch, followed by
`OECTuringPresentView` windows rooted in `OECTuringNavigationController`.
The old observers forwarded these operations unchanged.

The guard rejects unsolicited forced-Safari opens, and unsolicited HTTP(S)
opens attributed to ASJTok, at both UIApplication URL entry points and the
UIScene URL entry point. Rejected URL calls return failure rather than claiming
a successful open. The verification guard prevents the identified controller
presentation and window visibility/key operations. Real synchronous touch
dispatch permits intentional navigation. These guards run with deep diagnostics
disabled and without requiring a visible playback controller.

Block requests continue unchanged. Suppressing challenge UI does not solve a
server-side challenge or guarantee that TikTok accepts a subsequent request.
No verification response is fabricated and no success is inferred from hiding UI.

Device regression checks on TikTok 48.1.0:

- Reproduce issue #41 and confirm queued ASJTok Safari launches stay in TikTok.
- Confirm OECTuring does not become visible or key during unsolicited presentation.
- Repeat with diagnostics disabled and during playback transitions.
- Confirm ordinary TikTok menus, intentional links, and BlockTok update links work.
- Confirm block requests continue and their native replies are still checked.

The portable policy fixture covers the decision boundary; CI also compiles the
full dylib against the physical iPhone SDK. An on-device session is required to
verify the installed TikTok/tweak combination.


Issue #43 follow-up: the report contains 14 block sends, 12 confirmed replies,
one transport failure and one request still in flight at capture. It records
one accepted HTTPS handoff after the initial suppression entries. Those entries
were previously redacted to generic observed events, so the report could not
count later blocked challenges reliably.

Suppression now uses the existing state code with the intercepted UI class,
selector or URL route. In presentation/external scopes, state means the guard
prevented that operation; it is distinct from shown or an accepted external open.
The HTTPS fallback is recognized by the exact image UUID and two call sites from
issues #41/#43, without matching offsets in unrelated builds.

Automatic reporting now attempts its first batch after 15 seconds. Routine
batches remain five minutes apart; interception/background events can send a
checkpoint at most every 30 seconds. The timer runs in common run-loop modes,
so scrolling does not defer it. Automatic uploads record network request/result
phases, retain unacknowledged rows, retry failures and honor Retry-After. Existing
upload consent and diagnostic preferences still apply. Block sends are unchanged.
