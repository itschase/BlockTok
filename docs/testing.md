# Device acceptance tests

Use a separate account you control. Record TikTok version (Settings and privacy), iOS version, device model, BlockTok build commit and injection tool version. Do not share account credentials, user IDs, device identifiers or IPAs.

## Pass criteria

- Button appears once on For You and does not cover an existing control.
- Tap the button for a post from a known test author.
- Verify the intended author is in TikTok's Blocked accounts list; the unrelated test account must not be blocked.
- Verify the feed returns after successful blocking, and advances only if still on the original post and supported by the app.
- Unblock the account through TikTok settings.
- Repeat separately with video, photo carousel, Shop, sponsored, show and other account-backed posts wherever available. Record unavailable types as not tested.
- If the author cannot be identified, native controls are ambiguous or the app fails to confirm a block, no additional account should be blocked and no success should be reported.
- Test a rapid double tap, scrolling during a tap, navigating away, changing accounts, losing network connectivity, and a post without a resolvable author.
- Test original IPA before injection, then launch and sign in after injection.

## Report

Open an issue with: build commit, TikTok version, iOS version, iPhone model, content type, exact symptom, whether the intended account appeared in the blocked list, and reproducible steps. Redact usernames and personal content in screenshots.

No device test is recorded as passing until someone actually completes it.
