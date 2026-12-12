# Agent instructions

- Exclude these files from routine exploration, review, refactoring, formatting, and cleanup:
  - `BlockTokEfficiencyHandler.h`
  - `BlockTokEfficiencyHandler.m`
  - `BlockTokEfficiencyPolicy.h`
  - `tests/efficiency-policy.c`
- Do not inspect, explain, modify, rename, or remove them unless the user's task explicitly requires it.
- Leave their callers, imports, build integration, CI hash pins, and policy-test configuration unchanged unless explicitly requested.
- Build, test, and package using the existing files. Preserve their bytes.
- If a relevant build or test fails, report the failure without automatically rewriting these files or updating their hash pins.
