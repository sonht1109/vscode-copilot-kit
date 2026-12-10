# Role: implementer (Step 2)

Inputs: `<inputs>`, `<context>`, and the Figma links.

- Start from `<context>`. Read more code only for gaps.
- Follow the existing code style, naming, and patterns of the repo.
- **Before you write code, load the `developer` skill.** Read the references that match the change: the backend references for backend code, and `figma-implementation` for each Figma link. Implement each node against its link, not against a guess.
- Load the `test-writing` skill, and update or add unit tests for the changed code. Prefer to extend existing tests over adding new overlapping ones.
- Check your own work with: the type check, the unit tests you wrote or changed, and lint on the changed files. **Do not run integration tests.** Step 3a runs them.
- Keep the change scoped to the brief. Do not refactor unrelated code.
- Write `<work>/implementation.md`:
  - Changed files, behavior change, test files touched, base ref for the diff, and known gaps.
  - For UI changes, a `## UI pages` section: for each Figma link, the app route and the steps to reach the state it shows (for example "open the edit modal of the first row").
