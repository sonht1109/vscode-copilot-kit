---
name: cook
description: End-to-end delivery flow for a coding task — understand the requirement, implement, test, get an independent code review, fix the feedback, and re-test, with each step delegated to a subagent. Accepts a JIRA ticket ID (e.g. IMP-123, IOS-45), a path to a plan/spec file, a spec shorthand (`spec IMP-123`, `last spec`), or a raw requirement, optionally followed by extra instructions that override the plan. Use whenever the user says "cook", "cook this ticket", "implement and review", "take this ticket end-to-end", or hands over a ticket/plan and expects working, tested, reviewed code — even if they don't say "cook".
---

# Cook

Take one task from input to tested, reviewed code.

You are the **orchestrator**. You do not do the step work yourself. You give each step to a subagent, read its output file, and decide the next step. Do the steps in order. Do not skip a step unless this file says so.

**Cost rule:** the cost of an agent is about its context size × its number of turns. Text that an agent reads early is paid again on every later turn. So keep each context small: give file paths, not text; start a new agent instead of continuing a large one; use a smaller model where the work is mechanical.

## Input

Detect the input type first. Check the rows in this order:

| Input type      | How to detect                                                 | Example                          |
| --------------- | ------------------------------------------------------------- | -------------------------------- |
| Plan file       | A path to an existing file (usually `.md`)                    | `notes/specs/IMP-1234-x.spec.md` |
| Spec shorthand  | `spec <ticket>` (any case) → `notes/specs/<TICKET>-*.spec.md` | `spec imp-1234`                  |
|                 | `last spec` → the newest file in `notes/specs/`               | `last spec`                      |
| JIRA ticket     | Matches `[A-Z]+-\d+` with no `spec` word                      | `IMP-1234`                       |
| Raw requirement | Anything else                                                 | "Add a filter by site..."        |

- A spec shorthand is a plan file input. Do not fetch JIRA for it.
- If a spec shorthand finds no file or more than one file, ask the user which file to use.
- If the input is empty or not clear, ask the user one short question. Do not guess.

### Overrides

An **override** is extra text after a plan file or spec shorthand that changes or adds to the plan. Example: `/cook spec imp-1234, use queue init-workflow-transaction`.

- Write the overrides to `<work>/overrides.md` as short bullets. Keep the user's meaning. Do not add new requirements.
- If an override conflicts with the plan, the override wins. Write this rule at the top of the file.
- If the override is large (a new flow or a different design), tell the user to update the plan first. Do not continue until the user answers.

## Naming and work folder

- `<jira-ticket>`: the ticket ID, e.g. `IMP-1234`. If the input has no ticket, omit it and the dash.
- `<subject>`: a short kebab-case name for the task, e.g. `filter-employee-by-site`.
- `<work>`: `notes/cook/<jira-ticket>-<subject>/` (relative to the repo root). Subagents write their hand-off files here.
- `<brief>`: the requirement file. For a plan file input, it is the plan file path. For other inputs, it is `<work>/brief.md`.
- `<inputs>`: `<brief>`, plus `<work>/overrides.md` if it exists. Give `<inputs>` to every agent that needs the requirement.
- `<context>`: `<work>/context.md`. A short map of the code to change (see Step 1).

Subagents share data **only through files**. Each subagent writes its result to a file and returns a short summary. You pass file paths to the next subagent, not long text.

## Subagents

| Agent         | Steps        | Model    | Reuse                                                    |
| ------------- | ------------ | -------- | -------------------------------------------------------- |
| `analyst`     | 1            | inherit  | No. Not used for a plan file input.                      |
| `scout`       | 1            | `sonnet` | No. Plan file input only, when the plan has no code map. |
| `implementer` | 2            | inherit  | No.                                                      |
| `tester`      | 3, 6         | `sonnet` | Only inside one fix loop (Step 6 rounds).                |
| `reviewer`    | 4            | inherit  | No. Always a new agent, so the review is not biased.     |
| `fixer`       | 5, fix loops | inherit  | Only inside one fix loop (Step 5 → 6 rounds).            |

"inherit" means: do not set the `model` parameter.

Do not continue the `implementer` for fixes. After Step 2 its context is large, and each extra turn costs a lot. A new `fixer` reads `implementation.md` and the finding files and starts small.

### Rules for every subagent prompt

Put all of these rules in each prompt:

- Repo path, `<work>` folder, input file paths, output file path, and the skills to load.
- Current environment info (date, OS, cwd, tool versions).
- **Read with care:**
  - Read each input file one time. Do not read it again with another tool.
  - For source files, find the lines first (`grep -n`), then read only that range (`Read` with offset/limit, or `sed -n`). Do not `cat` whole source files or many files in one command.
  - Do not read a file again if it did not change.
- **Git is read-only:** do not run `git stash`, `reset`, `checkout`, `restore`, `clean`, `rebase`, `commit`, or `push`. Other agents work in the same tree at the same time. To check behavior on the base ref, use `git worktree add <scratchpad>/base <base-ref>`, run the check there, then `git worktree remove` it.
- Mask secrets in all files and messages.
- Return a summary of 15 lines or less: status (done / blocked / failed), output file path, and open questions. The details go in the output file.

## Step 0 — Prepare

- Make the `<work>` folder.
- Run `git status --short`. If the tree has changes that are not part of this task, tell the user and suggest the `worktree` skill. Continue only after the user answers. Two tasks in one tree cause mixed diffs and merge conflicts later.

## Step 1 — Know the requirement

### Plan file input

The plan is already the result of requirement analysis. Do not start an `analyst` agent, also when there are overrides.

- Use the plan file directly as `<brief>`. Do not copy or rewrite it.
- Do not read the whole plan yourself. Use `grep` for these checks, and tell the results to the `implementer`:
  - Does the plan have a Figma link? (`grep -i figma`)
  - Does the plan list the files to change? (`grep -n` for a files or components section)
- Write `<work>/overrides.md` if the input has overrides.
- If the plan does not list the files to change, start a `scout` (see below). Else go to Step 2.

### JIRA ticket or raw requirement (`analyst`)

Prompt the agent to:

- **JIRA ticket**: use the `jira-ticket-analysis` skill to build the brief.
- **Raw requirement**: restate it as short requirements and acceptance criteria.
- Write `<work>/brief.md`: requirements, acceptance criteria, technical notes, UI/Figma flag, open questions.
- Write `<context>` (format below).

After the agent returns: read only the `Open questions` section of `brief.md` (`grep` or a line range). If an open question blocks the work, ask the user, then add the answer to `brief.md`. If it does not block, keep the assumption in the brief and continue.

### Scout (`scout`, model `sonnet`)

Read-only. Give it `<inputs>`. It writes `<context>` and does not change code.

### `<context>` format

Keep it short (aim for less than 150 lines). No full file contents.

- Files to change or add, each with the line ranges that matter.
- Patterns to copy: one similar existing feature, with file paths and line ranges (e.g. an existing handler, repository, and test file of the same kind).
- Related test files, and the commands to run them (unit, integration, type check, lint).
- Traps found (e.g. shared enums with snapshot tests, env vars, migration setup).

## Step 2 — Implement (`implementer`)

Give the agent `<inputs>`, `<context>`, and (for a plan file input) the Figma flag. Tell it to:

- Start from `<context>`. Read more code only for gaps.
- Follow the existing code style, naming, and patterns of the repo.
- Use `figma-implementation` if the brief has a Figma link.
- Update or add unit tests for the changed code with `test-writing`. Prefer to extend existing tests over adding new overlapping ones.
- Check its own work with: the type check, the unit tests it wrote or changed, and lint on the changed files. **Do not run integration tests.** Step 3a runs them.
- Keep the change scoped to the brief. Do not refactor unrelated code.
- Write `<work>/implementation.md`: changed files, behavior change, test files touched, base ref for the diff, and known gaps.

## Steps 3 and 4 — Test and review, in parallel

Steps 3a, 3b, and 4 do not depend on each other. **Start all of them in the same message.** Wait until all of them return, then go to Step 5.

### 3a. Unit / integration tests (`tester`, model `sonnet`)

Give it `<inputs>` and `<work>/implementation.md`.

- Run the unit and integration test files related to the change. Do not run the whole suite.
- Run lint only on the changed files.
- If a test fails, check whether it also fails on the base ref (use a worktree, see the git rule). Report pre-existing failures separately.
- The `tester` does not change source code. It reports failures.
- Write `<work>/test-result.md` (section `## 3a`).

### 3b. Functional test (`tester`, model `sonnet`, only if the repo has a functional test setup)

Give it `<inputs>` and `<work>/implementation.md`. Use the functional test setup of the repo (API test scripts, e2e tests, or a project skill for API or UI tests):

- Backend change → API test.
- UI change → UI test.
- Both → two `tester` agents in parallel.
- No functional test setup → skip 3b and say so in the final summary.

Rules:

- **Draft the test cases from `<inputs>` (the requirement), not from the code.** The test must check what the feature should do, not what the code does now. Cover the happy path, error cases, and edge cases from the acceptance criteria.
- Follow the repo conventions for the report location and format.
- If the environment is not available (server down, no URL, no credentials), return `blocked` with what is missing.
- Write `<work>/test-result-functional.md`: test cases, pass/fail per case, report paths, and failure details.

If 3b is blocked: ask the user for the missing item. If the user cannot give it, skip 3b and say so in the final summary.

### 4. Independent code review (`reviewer`)

Start a **new** agent. Give it:

- The instruction to use the `code-review-ocr` skill with:
  - repo: the repo path
  - diff target: workspace mode if the change is not committed, else range from the base ref to `HEAD`
  - requirement: `<inputs>`. Tell it that `overrides.md` wins over the plan, so it does not report an override as a mismatch.
  - output path: `notes/code-review/<jira-ticket>-<subject>.md`
- Do not give `implementation.md`, test results, or your opinion of the code.

The skill checks the diff against the requirement before quality checks, checks breaking changes and cross-service impact, and writes findings with severity critical / major / minor / nit. If `ocr` cannot run, the skill reviews without it and notes this in the file.

## Step 5 — Assess and fix (`fixer`)

Skip this step if all tests pass (or fail only on the base ref too) and the review has no findings.

Start a **new** `fixer`. Give it `<inputs>`, `<work>/implementation.md`, the test result files, and the review file. Tell it to:

- Fix every test failure that the change caused.
- **Assess each review finding before you fix it.** Do not accept a finding only because the reviewer wrote it. For each finding, check:
  - Is it true? Read the code at the given line and trace the real flow. The reviewer can be wrong or can miss context.
  - Is it correct against the requirement? Compare the finding with the requirement in `<inputs>`. A finding that goes against the requirement is wrong, even if it looks like good practice. An override in `overrides.md` wins over the plan.
  - Is it in scope of `<inputs>`?
  - Is the fix worth it? Compare the benefit with the risk and size of the change.
  - Is the suggested fix correct? Does it still meet the requirement? Will it break other behavior or go against the repo patterns? If the suggested fix is not good, use a better fix.
- Decide for each finding: **fix** (true, correct against the requirement, in scope, and worth it) or **skip** (wrong, against the requirement, out of scope, a matter of taste, or not worth the risk). Give a one-line reason for each decision.
- Fix only the findings marked **fix**. Update the related tests if the fix needs it.
- Check its own work with the type check and the unit tests of the changed files.
- Add a `## Resolution` section at the end of the review file: each finding, its decision (fixed / skipped), and the reason.
- Return: whether code changed, and whether the change touched **logic** or only naming, comments, types, or style.

Read only the `## Resolution` section. If you disagree with a skip on a critical or major finding, tell the `fixer` to fix it, or ask the user.

If no code changed, skip Step 6.

## Step 6 — Re-test after fixes (`tester`, model `sonnet`)

Do this step only if Step 5 changed code. Start a **new** `tester` (one for 3a scope, one for 3b scope if needed, in parallel). Give it `<inputs>`, `<work>/implementation.md`, the review file, and the earlier test result file. Tell it to:

- Run the same test scope as 3a again.
- Run the functional test (3b) again with the same test cases **only if the fix changed logic**.
- Add a `## Re-test` section to the test result file.

If a test fails: continue the same `fixer` with the failure, then continue the same Step 6 `tester`. After 3 failed rounds, stop and tell the user.

## Orchestrator rules

- Read output files by section (`grep -n '^## '`, then a line range). Do not read whole reports unless you must.
- A task-notification can arrive after the agent's hand-back that you already used. Ignore it. Do not reply to it.
- Do not do step work yourself (no code edits, no test runs). If a step needs more work, send it to an agent.

## Failure handling

| Step | Failure                                 | Action                                                                  |
| ---- | --------------------------------------- | ----------------------------------------------------------------------- |
| Any  | Subagent fails or returns no output     | Retry once with a new agent. If it fails again, stop and tell the user. |
| 0    | Tree has changes from other work        | Soft. Ask the user (worktree or continue).                              |
| 1    | Cannot fetch ticket / plan file missing | Hard stop. Tell the user.                                               |
| 1    | Spec shorthand matches 0 or 2+ files    | Hard stop. Ask the user which file.                                     |
| 1    | Blocking open question                  | Hard stop. Ask the user.                                                |
| 1    | Scout fails twice                       | Soft. Go to Step 2 without `<context>`. Note it.                        |
| 2    | Figma MCP not available                 | Soft. Implement from the brief and existing UI. Note it.                |
| 3, 6 | Test fails                              | Fix loop (fixer → tester). After 3 rounds, stop and tell the user.      |
| 3b   | Environment not available               | Soft. Ask the user, else skip and report it.                            |
| 4    | Review agent fails twice                | Soft. Tell the user and continue with test fixes only.                  |

## Final summary

Tell the user, in short bullets:

- What changed (files, behavior).
- Test results: unit, integration, functional (or why skipped), and report paths.
- Review file path, number of findings, and how many fixed / skipped.
- Overrides used, assumptions, and open items.
- The `<work>` folder path.

## Constraints

- Do not commit, push, or create a PR unless the user asks.
- Do not show secrets, tokens, or passwords in notes, reports, or messages. Mask them.
- Do not refer to the JIRA ticket in code comments.
