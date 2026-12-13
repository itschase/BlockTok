# BlockTok 1.3.0 preview checklist

Use TikTok 48.1.0 on an iPhone. This is a test candidate, not a stable release.

| Case | Expected behavior |
| --- | --- |
| Known TikTok Shop video opened from Search | With Shop enabled, report current-item proof, then eligibility, dispatch and the confirmed result. Advance only after confirmation. |
| Ordinary Search video, results grid, or Shop switched off | No automatic block. A visible Shop label or a product on a different item is not proof. |
| Swipe as Shop proof becomes available | No request against an item no longer visible. |
| For You LIVE card | Use TikTok's own eligible Not interested action only when bound to that item. No success or forced advance without a matching confirmation. |
| For You regular video with a LIVE ring | Treat it as a regular video if the post model is regular. The creator's badge is not itself a LIVE card. Compare with a regular video without a ring. |
| Open a LIVE room with LIVE Shop auto-blocking turned off | Block appears. Background and reopen TikTok, open and close a native modal, then swipe to another room. The controls return to the opened room and do not appear in the feed behind it. |
| Open LIVE with Deep Diagnostics enabled | Show Flag and Quick Send independently according to settings. Flag marks a miss before the usual manual Block path; it never blocks if room/host proof changes. Quick Send follows the existing report and consent behavior. |
| Followed creator or unknown follow status | Keep the existing protection on automatic Shop blocking. |
| Deep Diagnostics and automatic upload enabled | For the exact preview build, verify consent and eligibility first. Confirm one new issue and a subsequent batch for the same session. If automatic preview upload is off, use Quick Send and verify the new decision labels. |

Record Shop proof, feedback route, native result, and which item settled. Report unavailable or unconfirmed actions as such. Windows offline checks do not validate UIKit behavior.
