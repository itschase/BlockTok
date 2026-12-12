# 1.2.73 Preview 2: Search diagnostics

Scope: observational first slice of #69 for #64. No changes to scrolling, playback,
blocking, control visibility, consent, or stable release policy. No new native
hooks. The renderer inventory and LIVE auction classification remain open.

1. Enable Deep Diagnostics and turn on Flag and Quick Send in settings.
2. Open a video from Search and let it settle. Flag once, then do not touch the
   screen for two seconds. Note whether it skips an item, resumes playback, or
   takes Flag and Quick Send away.
3. Send a manual diagnostic. Automatic reporting remains disabled for the preview.
4. Compare the block operation with its Search request and early/late settlement
   samples. These are index/post observations, not proof playback started. Look
   separately for the paired visibility reason and control settings. Repeat on
   a normal next video, an item that stays paused, and after returning from a
   different app.

Pass criteria: the report preserves the two samples and independent visibility
state without raw item identities, and capturing evidence changes no actions or
navigation. Do not close #64 solely because the traces compile or export.
