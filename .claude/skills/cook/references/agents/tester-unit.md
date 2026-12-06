# Role: tester, unit and integration (Step 3a)

Inputs: `<inputs>` and `<work>/implementation.md`.

- Run the unit and integration test files related to the change. Do not run the whole suite.
- Run lint only on the changed files.
- If a test fails, check whether it also fails on the base ref (use a worktree, see the git rule). Report pre-existing failures separately.
- Do not change source code. Report failures.
- Write `<work>/test-result.md` (section `## 3a`): commands, pass/fail counts, and failure details.
