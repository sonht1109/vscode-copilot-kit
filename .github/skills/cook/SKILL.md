---
name: cook
description: End-to-end delivery flow for a coding task — understand the requirement, implement, test, get an independent code review, fix the feedback, and re-test, with each step delegated to a subagent. Accepts a JIRA ticket ID (e.g. IMP-123, IOS-45), a path to a plan/spec file, a spec shorthand (`spec IMP-123`, `last spec`), or a raw requirement, optionally followed by extra instructions that override the plan. Works in the current tree on a feature branch by default (`--worktree` to work in a new git worktree next to the repo). Use whenever the user says "cook", "cook this ticket", "implement and review", "take this ticket end-to-end", or hands over a ticket/plan and expects working, tested, reviewed code — even if they don't say "cook".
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

### Flags

- `--worktree`: work in a new git worktree next to the repo (`../<repo>-<branch>`). Default: off. Work in the current tree.
- `--base=<branch>`: the base branch for a new branch or worktree. Default: `develop`.
- `--branch=<name>`: the name for a new branch. Default: from the `git` skill (see Step 0).
- `--repo=<path>`: the repo to work in (the **main repo**). Default: the repo of the current folder.
- `--scope=<repo-name>`: for a multi-repo plan. Do only the task groups of this repo (from the plan's `### Repos` table).

Flags are not overrides. Do not write them to `overrides.md`. One exception: for `--scope`, add this bullet to `overrides.md`: "Scope: only task groups <groups> (repo <name>). The other groups are in other repos. Do not implement them, and do not report them as missing." All agents read `overrides.md`, so the scope reaches the implementer, the reviewer, and the fixer.

## Naming and work folder

- `<jira-ticket>`: the ticket ID, e.g. `IMP-1234`. If the input has no ticket, omit it and the dash.
- `<subject>`: a short kebab-case name for the task, e.g. `filter-employee-by-site`.
- Main repo: the `--repo` path, else the root of the repo of the current folder.
- `<repo>`: the absolute path of the tree where all work happens. It is the main repo root, or the new worktree with `--worktree` (see Step 0).
- `<work>`: `<repo>/notes/cook/<jira-ticket>-<subject>/`. Subagents write their hand-off files here.
- Give all paths to agents as absolute paths. `notes/` is not shared between worktrees, so a plan file in the main repo stays at its main repo path.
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

- `<repo>`, `<work>` folder, input file paths, output file path, and the skills to load. All paths absolute.
- **Work only in `<repo>`.** Run commands with `cd <repo> && ...` or `git -C <repo> ...`. Do not edit files in the main repo when `<repo>` is a worktree.
- Current environment info (date, OS, cwd, tool versions).
- **Read with care:**
  - Read each input file one time. Do not read it again with another tool.
  - For source files, find the lines first (`grep -n`), then read only that range (`Read` with offset/limit, or `sed -n`). Do not `cat` whole source files or many files in one command.
  - Do not read a file again if it did not change.
- **Git is read-only:** do not run `git stash`, `reset`, `checkout`, `restore`, `clean`, `rebase`, `commit`, or `push`. Other agents work in the same tree at the same time. To check behavior on the base ref, use `git worktree add <scratchpad>/base <base-ref>`, run the check there, then `git worktree remove` it.
- Mask secrets in all files and messages.
- Return a summary of 15 lines or less: status (done / blocked / failed), output file path, and open questions. The details go in the output file.

## Step 0 — Prepare

### 0a. Pick the tree

Run the checks in the main repo (`git -C <main repo> ...`). With `--repo`, ignore the current folder.

| Case                                                                                                                            | `<repo>`                                                                                                                          |
| ------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------- |
| No `--worktree` (default)                                                                                                       | The `--repo` path, else the root of the current tree (`git rev-parse --show-toplevel`, also when it is a linked worktree). Do 0c. |
| `--worktree`, no `--repo`, and the current folder is already a linked worktree (`git rev-parse --git-dir` ≠ `--git-common-dir`) | Current worktree root. Do not make a new one. Do 0c.                                                                              |
| `--worktree`                                                                                                                    | A new worktree. Do 0b.                                                                                                            |

Protected branches: `main`, `master`, `develop`, `staging`, `production`.

Branch name (for 0b and 0c): use `--branch`, else the `git` skill (`feat/<ticket>` or `fix/<ticket>`, or `<type>/<subject>` with no ticket). To pick `feat` or `fix`:

- Plan file: the ticket type in the plan.
- JIRA ticket: get only the issue type of the ticket (one small call).
- Raw requirement: `fix` if it describes a bug, else `feat`.
- If not clear: `feat`.

### 0b. Make the worktree (`--worktree` only)

1. Run `git fetch origin <base>`.
2. Use the `worktree` skill in the main repo folder: `create` with the branch name and `--base=origin/<base>`. The worktree goes next to the repo folder: `../<repo-name>-<branch-slug>`. Set `<repo>` to the path that the script prints.
3. Install dependencies in `<repo>` if they are needed and not linked (for example `package.json` exists and `node_modules` does not). Use the lock file to pick the command (`yarn.lock` → `yarn install --frozen-lockfile`, `package-lock.json` → `npm ci`, `go.mod` → `go mod download`).
4. Tell the user the worktree path and branch in one line. Do not wait for an answer.

### 0c. Check the tree and branch (current tree)

1. Run `git -C <repo> status --short`. If the tree has changes that are not part of this task, tell the user. Suggest to run again with `--worktree`. Continue only after the user answers. Two tasks in one tree cause mixed diffs and merge conflicts later.
2. Check the branch. Never implement on a protected branch.
   - Protected branch: run `git -C <repo> fetch origin <base>`, then `git -C <repo> checkout --no-track -b <branch> origin/<base>`. Use `--no-track`, so that a push does not go to `<base>`. If the branch already exists, run `git -C <repo> checkout <branch>`. Tell the user the branch in one line.
   - Not protected: use it. If its name does not have the ticket, tell the user in one line, then continue.

### 0d. Work folder

Make the `<work>` folder.

## Step 1 — Know the requirement

### Plan file input

The plan is already the result of requirement analysis. Do not start an `analyst` agent, also when there are overrides.

- Use the plan file directly as `<brief>`. Do not copy or rewrite it.
- Do not read the whole plan yourself. Use `grep` for these checks, and tell the results to the `implementer`:
  - Figma links in the plan: `grep -o 'https://[^ )]*figma.com/[^ )]*'`. Keep the list. Step 2 and Step 3c use it.
  - Does the plan list the files to change? (`grep -n` for a files or components section)
- Write `<work>/overrides.md` if the input has overrides or `--scope`.
- If the plan does not list the files to change, start a `scout` (see below). Else go to Step 2.

### JIRA ticket or raw requirement (`analyst`)

Prompt the agent to:

- **JIRA ticket**: use the `jira-ticket-analysis` skill to build the brief.
- **Raw requirement**: restate it as short requirements and acceptance criteria.
- Write `<work>/brief.md`: requirements, acceptance criteria, technical notes, a `## Design` section with each Figma link (full URL with `node-id`) and what it shows, open questions.
- Write `<context>` (format below).

After the agent returns: read only the `Open questions` section of `brief.md` (`grep` or a line range). If an open question blocks the work, ask the user, then add the answer to `brief.md`. If it does not block, keep the assumption in the brief and continue.

### Figma check

If the brief has Figma links, check that the Figma MCP tools are available (search the tool list for `figma`). If they are not, ask the user to connect Figma, or to continue without it. Without Figma, Step 2 builds from the brief and the existing UI, and Step 3c is skipped.

### Scout (`scout`, model `sonnet`)

Read-only. Give it `<inputs>`. It writes `<context>` and does not change code.

### `<context>` format

Keep it short (aim for less than 150 lines). No full file contents.

- Files to change or add, each with the line ranges that matter.
- Patterns to copy: one similar existing feature, with file paths and line ranges (e.g. an existing handler, repository, and test file of the same kind).
- Related test files, and the commands to run them (unit, integration, type check, lint).
- Traps found (e.g. shared enums with snapshot tests, env vars, migration setup).

## Step 2 — Implement (`implementer`)

Give the agent `<inputs>`, `<context>`, and the Figma links. Tell it to:

- Start from `<context>`. Read more code only for gaps.
- Follow the existing code style, naming, and patterns of the repo.
- Use `figma-implementation` for each Figma link. Implement each node against its link, not against a guess.
- Update or add unit tests for the changed code with `test-writing`. Prefer to extend existing tests over adding new overlapping ones.
- Check its own work with: the type check, the unit tests it wrote or changed, and lint on the changed files. **Do not run integration tests.** Step 3a runs them.
- Keep the change scoped to the brief. Do not refactor unrelated code.
- Write `<work>/implementation.md`: changed files, behavior change, test files touched, base ref for the diff, and known gaps. For UI changes, also add a `## UI pages` section: for each Figma link, the app route and the steps to reach the state it shows (for example "open the edit modal of the first row").

## Steps 3 and 4 — Test and review, in parallel

Steps 3a, 3b, 3c, and 4 do not depend on each other. **Start all of them in the same message.** Wait until all of them return, then go to Step 5.

One exception: 3b (UI test) and 3c both use the one Playwright browser. If both run, give them to **one** `tester` agent, which does 3b and then 3c. Two agents in one browser break each other's steps.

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
- Do not start a server on your own. If the server does not answer, return `blocked` with the URL (see "Server down" below). If the orchestrator tells you to start it: find the start command in `<repo>` (repo docs, `package.json` scripts, `Makefile`), run it in the background, wait until the URL answers, and stop it after the test.
- If the environment is not available (server cannot start, no URL, no credentials), return `blocked` with what is missing.
- Write `<work>/test-result-functional.md`: test cases, pass/fail per case, report paths, and failure details.

If 3b is blocked: ask the user for the missing item. If the user cannot give it, skip 3b and say so in the final summary.

**Server down (3b, 3c, 6).** If a tester returns `blocked` because the server does not answer, ask the user with `AskUserQuestion`:

- **Give the URL**: the user types the correct URL.
- **Find and start it**: the tester finds the start command in `<repo>`, starts the server, and stops it after the test.
- **Skip**: skip this test and report it in the final summary.

Then continue the same tester with the answer.

### 3c. Visual check (`tester`, model `sonnet`, UI changes with Figma links only)

Skip if the change has no UI files, the brief has no Figma links, or the Figma MCP is not available.

Give it `<inputs>`, `<work>/implementation.md` (with its `## UI pages` section), and the Figma links. If the repo has a project skill for UI tests, tell it to use that skill to start the browser, log in, and move between pages. Tell it to:

- Check at most 5 Figma nodes. Pick the ones that cover the most of the change.
- For each node:
  - Get the Figma screenshot (`get_screenshot`) and the frame size (`get_metadata`).
  - Open the app page in Playwright at the same viewport width. Go to the same state (for example open the modal, fill the form, show the error).
  - Take a screenshot of the page or of the element.
  - Compare the two screenshots. Check: elements that are missing or extra, layout and order, text and labels, colors, font size and weight, spacing, icons, and states (empty, loading, error, disabled).
- Do not report differences that come from data (real rows instead of sample rows, other names or numbers), or from browser font rendering.
- Give each difference a severity:
  - **major**: a missing or extra element, a wrong layout, wrong text, a wrong color, or a missing state.
  - **minor**: a small spacing, size, or alignment difference.
- Save the screenshots in `<work>/visual/`. Do not change source code.
- If the app does not answer, return `blocked` (see "Server down" in 3b). If the orchestrator tells you to start it, do it as in 3b. If 3b runs in the same agent, keep the server running from 3b to 3c.
- If the app cannot start, the URL or login is missing, or Figma fails: return `blocked` with what is missing.
- Write `<work>/visual-check.md`: for each node, the Figma link, the app route, the screenshot paths, and the differences with severity and the likely file.

If 3c is blocked: ask the user for the missing item. If the user cannot give it, skip 3c and say so in the final summary.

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

Skip this step if all 3a tests pass (or fail only on the base ref too), all functional cases pass, the review has no findings, and the visual check has no differences.

Start a **new** `fixer`. Give it `<inputs>`, `<work>/implementation.md`, `<work>/test-result.md`, `<work>/test-result-functional.md` (if it exists), the review file, and `<work>/visual-check.md` (if it exists). Tell it to:

- Fix every 3a test failure that the change caused.
- **Find the cause of each failed functional case before you fix it.** Trace the failed call through the code and compare the result with the requirement in `<inputs>`. Then decide:
  - **Caused by the change** (the failed path is in the diff, or the diff breaks it): fix the code.
  - **Wrong test case** (the expected result does not match the requirement): do not change code. Write the correct expected result. The Step 6 `tester` runs the case again with it.
  - **Bug before the change** (the failed path is not in the diff and the diff does not touch its flow): skip. Report it.
  - **Environment or test data** (missing data, wrong config, a service that does not answer): skip. Report what is missing.
- **Assess each review finding before you fix it.** Do not accept a finding only because the reviewer wrote it. For each finding, check:
  - Is it true? Read the code at the given line and trace the real flow. The reviewer can be wrong or can miss context.
  - Is it correct against the requirement? Compare the finding with the requirement in `<inputs>`. A finding that goes against the requirement is wrong, even if it looks like good practice. An override in `overrides.md` wins over the plan.
  - Is it in scope of `<inputs>`?
  - Is the fix worth it? Compare the benefit with the risk and size of the change.
  - Is the suggested fix correct? Does it still meet the requirement? Will it break other behavior or go against the repo patterns? If the suggested fix is not good, use a better fix.
- Assess each visual difference the same way. Use the Figma link as the source of truth: get the design values (`get_design_context`) for the node before you fix it. Do not fix a difference that comes from data.
- Decide for each finding: **fix** (true, correct against the requirement, in scope, and worth it) or **skip** (wrong, against the requirement, out of scope, a matter of taste, or not worth the risk). Give a one-line reason for each decision.
- Fix only the findings marked **fix**. Update the related tests if the fix needs it.
- Check its own work with the type check and the unit tests of the changed files.
- Add a `## Resolution` section at the end of the review file: each finding, its decision (fixed / skipped), and the reason. Do the same in `visual-check.md`. In `test-result-functional.md`, add the same section: each failed case, its cause, its decision (fixed / test case corrected / skipped), and the reason.
- Return: whether code changed, whether the change touched **logic** or only naming, comments, types, or style, whether it changed UI files, and the IDs of the functional cases it fixed or corrected.

Read only the `## Resolution` sections. If you disagree with a skip on a critical or major finding (or a major visual difference, or a failed functional case), tell the `fixer` to fix it, or ask the user.

If no code changed and no functional test case was corrected, skip Step 6.

## Step 6 — Re-test after fixes (`tester`, model `sonnet`)

Do this step only if Step 5 changed code or corrected a functional test case. Start a **new** `tester` (one for 3a scope, one for 3b and 3c scope if needed, in parallel). Give it `<inputs>`, `<work>/implementation.md`, the review file, and the earlier test result files (with their `## Resolution` sections). Tell it to:

- Run the same test scope as 3a again.
- For 3b and 3c: if the user chose "Find and start it" before, start the server again (the fix changed code). Else use the same URL. If it does not answer, return `blocked`.
- Run the functional test (3b) again:
  - **Always** run each case that the `fixer` fixed or corrected. Use the corrected expected result for a corrected case.
  - Run all the other cases again **only if the fix changed logic**.
  - Do not run again the cases that the `fixer` skipped.
- Run the visual check (3c) again **only for the nodes with fixed differences**, and only if the fix changed UI files. Add a `## Re-check` section to `visual-check.md`.
- Add a `## Re-test` section to the test result file.

If a test fails: continue the same `fixer` with the failure, then continue the same Step 6 `tester`. After 3 failed rounds, stop and tell the user.

## Orchestrator rules

- Read output files by section (`grep -n '^## '`, then a line range). Do not read whole reports unless you must.
- A task-notification can arrive after the agent's hand-back that you already used. Ignore it. Do not reply to it.
- Do not do step work yourself (no code edits, no test runs). If a step needs more work, send it to an agent.

## Failure handling

| Step   | Failure                                                         | Action                                                                         |
| ------ | --------------------------------------------------------------- | ------------------------------------------------------------------------------ |
| Any    | Subagent fails or returns no output                             | Retry once with a new agent. If it fails again, stop and tell the user.        |
| 0      | Tree has changes from other work                                | Soft. Ask the user (`--worktree` or continue).                                 |
| 0      | Branch checkout fails                                           | Hard stop. Tell the user the error.                                            |
| 0      | `git fetch` fails                                               | Soft. Use the local `<base>` branch. Tell the user it can be old.              |
| 0      | Worktree create fails (branch already checked out, path exists) | Hard stop. Tell the user the path. Ask to use that worktree or another branch. |
| 0      | Dependency install fails                                        | Soft. Continue. Tell the `implementer` and `tester` that deps are missing.     |
| 1      | Cannot fetch ticket / plan file missing                         | Hard stop. Tell the user.                                                      |
| 1      | Spec shorthand matches 0 or 2+ files                            | Hard stop. Ask the user which file.                                            |
| 1      | Blocking open question                                          | Hard stop. Ask the user.                                                       |
| 1      | Scout fails twice                                               | Soft. Go to Step 2 without `<context>`. Note it.                               |
| 1      | Figma links but no Figma MCP                                    | Soft. Ask the user to connect it, or continue without it.                      |
| 2      | Figma MCP not available                                         | Soft. Implement from the brief and existing UI. Note it.                       |
| 3b, 3c | Server does not answer                                          | Soft. Ask the user: give the URL, let the tester find and start it, or skip.   |
| 3c     | App, login, or Figma not available                              | Soft. Ask the user, else skip and report it.                                   |
| 3, 6   | Test fails                                                      | Fix loop (fixer → tester). After 3 rounds, stop and tell the user.             |
| 3b     | Environment not available                                       | Soft. Ask the user, else skip and report it.                                   |
| 5      | Functional failure not caused by the change                     | Soft. Skip it. Report the cause in the final summary.                          |
| 4      | Review agent fails twice                                        | Soft. Tell the user and continue with test fixes only.                         |

## Final summary

Tell the user, in short bullets:

- What changed (files, behavior).
- Test results: unit, integration, functional (or why skipped), and report paths. For each functional failure that was skipped, give its cause (bug before the change, or environment).
- Visual check: number of differences, fixed / skipped, and the `visual-check.md` path (or why skipped).
- Review file path, number of findings, and how many fixed / skipped.
- Overrides used, assumptions, and open items.
- The `<work>` folder path.
- The worktree path and branch (if a worktree was made). Tell the user to `cd` there for the next steps (for example `create-pr`), and to remove it with the `worktree` skill after the PR is merged.

## Constraints

- Do not commit, push, or create a PR unless the user asks.
- Do not remove the worktree. The user needs it for the PR.
- Do not show secrets, tokens, or passwords in notes, reports, or messages. Mask them.
- Do not refer to the JIRA ticket in code comments.
