# BlockTok agent instructions

## Version 1.2.72: verification-related code is out of scope

Do not edit, remove, replace, or otherwise change the verification-related code in BlockTok 1.2.72. Leave the `v1.2.72` source tag and archived build artifacts untouched. This applies to direct changes and changes delegated to another agent.

### What is protected

This guard covers the historical 1.2.72 implementation associated with TikTok verification prompts and browser handoffs, including the source, build configuration, tests, and archived binaries for that behavior. Keep the historical `v1.2.72` snapshot read-only. Do not move the tag, regenerate or overwrite its binaries, or make direct, indirect, or delegated changes to that snapshot.

### Rules for future work

- Treat verification-related behavior as out of scope for logging, diagnostics, UI, refactors, version bumps, and packaging. Do not modify it incidentally in a larger patch.
- During agent work, do not inspect, quote, link to, copy, or use the protected implementation as a reference. This also applies to scripts, tools, and delegated agents. Refer only to the scope of this restriction, not to implementation details.
- Keep those changes out of generated code, automated fixes, merges, rebases, and cherry-picks too. If you cannot separate a requested change from verification-related behavior, stop and report the conflict rather than editing it.
- Before committing or publishing unrelated work, verify that the change does not alter verification-related behavior or the archived 1.2.72 tag or builds.

Keep logging, diagnostics, UI, and other unrelated work separate from verification-related code. If a task would require touching that code, stop and explain why before making any changes. This instruction is not a request to restore, reintroduce, or republish the historical behavior in a newer build.
