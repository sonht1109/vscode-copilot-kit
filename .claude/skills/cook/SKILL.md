---
name: cook
description: End-to-end delivery flow for a coding task — understand the requirement, implement, test, get an independent code review, fix the feedback, and re-test, with each step delegated to a subagent. Accepts a JIRA ticket ID (e.g. IMP-123, IOS-45), a path to a plan/spec file, a spec shorthand (`spec IMP-123`, `last spec`), or a raw requirement, optionally followed by extra instructions that override the plan. Works in the current tree on a feature branch by default (`--worktree` to work in a new git worktree next to the repo). Use whenever the user says "cook", "cook this ticket", "implement and review", "take this ticket end-to-end", or hands over a ticket/plan and expects working, tested, reviewed code — even if they don't say "cook".
---

# Cook

Take one task from input to tested, reviewed code.

You are the **orchestrator**. You do not do the step work yourself. You give each step to a subagent, read its output file, and decide the next step. Do the steps in order. Do not skip a step unless this file says so.

**Cost rule:** the cost of an agent is about its context size × its number of turns. Text that an agent reads early is paid again on every later turn. So keep each context small: give file paths, not text; start a new agent instead of continuing a large one; use a smaller model tier where the work is mechanical.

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
- `<skill>`: the absolute base folder of this skill. The agent role files are in `<skill>/references/agents/`.

Subagents share data **only through files**. Each subagent writes its result to a file and returns a short summary. You pass file paths to the next subagent, not long text.

## Subagents

| Role          | Steps        | Tier       | Reuse                                                    |
| ------------- | ------------ | ---------- | -------------------------------------------------------- |
| `analyst`     | 1            | `main`     | No. Not used for a plan file input.                      |
| `scout`       | 1            | `standard` | No. Plan file input only, when the plan has no code map. |
| `implementer` | 2            | `main`     | No.                                                      |
| `tester`      | 3, 6         | `standard` | Only inside one fix loop (Step 6 rounds).                |
| `reviewer`    | 4            | `main`     | No. Always a new agent, so the review is not biased.     |
| `fixer`       | 5, fix loops | `main`     | Only inside one fix loop (Step 5 → 6 rounds).            |

**Model routing.** Each agent has a model tier: `light`, `standard`, or `main`. Do not write a model name yourself. Read the tier file one time, before the first agent: `$KIT_CONFIG_DIR/model-tiers.conf` if `KIT_CONFIG_DIR` is set, else `~/.config/vscode-copilot-kit/model-tiers.conf`. Its lines are `<tool>.<tier>=<model>`, where `<tool>` is the tool you run in (`claude` or `opencode`). When you start an agent, find the value for your tool and the agent's tier:

- A model name: set it as the model of the agent (Claude Code: the `model` parameter).
- `inherit`, an empty value, or no line: do not set a model. The agent uses the model of this session.
- Your tool cannot set a model for one agent: do not set a model.

If the file is missing or cannot be read, tell the user once and do not set models. This is a soft failure.

Do not continue the `implementer` for fixes. After Step 2 its context is large, and each extra turn costs a lot. A new `fixer` reads `implementation.md` and the finding files and starts small.

Do not continue an agent that was idle for more than 1 hour. Its cache is gone, and the next turn writes its full context again at a high price. Start a new agent of the same role and give it the result files of the old one.

### Agent prompts

The instructions of each role are in `<skill>/references/agents/`. Do not copy them into the prompt. Each prompt has only:

- This line: "Read `<skill>/references/agents/common.md` and `<skill>/references/agents/<role file>`, then do the task." Use absolute paths.
- `<repo>`, `<work>`, the input file paths, and the output file path. All paths absolute.
- Current environment info (date, OS, cwd, tool versions).
- Facts for this run that the role file asks for (Figma links, test scope, server URL, the user's answer).

| Role          | Role file              |
| ------------- | ---------------------- |
| `analyst`     | `analyst.md`           |
| `scout`       | `scout.md`             |
| `implementer` | `implementer.md`       |
| `tester` 3a   | `tester-unit.md`       |
| `tester` 3b   | `tester-functional.md` |
| `tester` 3c   | `tester-visual.md`     |
| `reviewer`    | `reviewer.md`          |
| `fixer`       | `fixer.md`             |
| `tester` 6    | `retester.md`          |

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

### JIRA ticket or raw requirement (`analyst`, tier `main`)

Start an `analyst`. It writes `<work>/brief.md` and `<context>`.

After the agent returns: read only the `## Open questions` section of `brief.md` (`grep` or a line range). If an open question blocks the work, ask the user, then add the answer to `brief.md`. If it does not block, keep the assumption in the brief and continue.

### Figma check

If the brief has Figma links, check that the Figma MCP tools are available (search the tool list for `figma`). If they are not, ask the user to connect Figma, or to continue without it. Without Figma, Step 2 builds from the brief and the existing UI, and Step 3c is skipped.

### Scout (`scout`, tier `standard`)

Read-only. Give it `<inputs>`. It writes `<context>` and does not change code.

## Step 2 — Implement (`implementer`, tier `main`)

Give the agent `<inputs>`, `<context>`, and the Figma links. It writes `<work>/implementation.md`.

## Steps 3 and 4 — Test and review, in parallel

Steps 3a, 3b, 3c, and 4 do not depend on each other. **Start all of them in the same message.** Wait until all of them return, then go to Step 5.

One exception: 3b (Console UI) and 3c both use the one Playwright browser. If both run, give them to **one** `tester` agent, which does 3b and then 3c. Two agents in one browser break each other's steps.

### 3a. Unit / integration tests (`tester`, tier `standard`)

Give it `<inputs>` and `<work>/implementation.md`. It writes `<work>/test-result.md`.

### 3b. Functional test (`tester`, tier `standard`, only when a live environment is available)

Give it `<inputs>` and `<work>/implementation.md`, and the kind: backend or Console UI. Both → two `tester` agents in parallel. It writes `<work>/test-result-functional.md`.

If 3b is blocked: ask the user for the missing item. If the user cannot give it, skip 3b and say so in the final summary.

**Server down (3b, 3c, 6).** If a tester returns `blocked` because the server does not answer, ask the user with `AskUserQuestion`:

- **Give the URL**: the user types the correct URL.
- **Find and start it**: the tester finds the start command in `<repo>`, starts the server, and stops it after the test.
- **Skip**: skip this test and report it in the final summary.

Then continue the same tester with the answer. Exception: if the tester was idle for more than 1 hour, its cache is gone. Start a new tester with the answer instead.

### 3c. Visual check (`tester`, tier `standard`, UI changes with Figma links only)

Skip if the change has no UI files, the brief has no Figma links, or the Figma MCP is not available.

Give it `<inputs>`, `<work>/implementation.md`, and the Figma links. It writes `<work>/visual-check.md` and the screenshots in `<work>/visual/`.

If 3c is blocked: ask the user for the missing item. If the user cannot give it, skip 3c and say so in the final summary.

### 4. Independent code review (`reviewer`, tier `main`)

Start a **new** agent. Give it `<inputs>`, the repo path, the base ref, and the output path `<repo>/notes/code-review/<jira-ticket>-<subject>.md`. Do not give `implementation.md`, test results, or your opinion of the code.

## Step 5 — Assess and fix (`fixer`, tier `main`)

Skip this step if all 3a tests pass (or fail only on the base ref too), all functional cases pass, the review has no findings, and the visual check has no differences.

Start a **new** `fixer`. Give it `<inputs>`, `<work>/implementation.md`, `<work>/test-result.md`, `<work>/test-result-functional.md` (if it exists), the review file, and `<work>/visual-check.md` (if it exists). It adds `## Resolution` sections to the result files, and returns whether code changed, whether the change touched logic or UI files, and the functional cases it fixed or corrected.

Read only the `## Resolution` sections. If you disagree with a skip on a critical or major finding (or a major visual difference, or a failed functional case), tell the `fixer` to fix it, or ask the user.

If no code changed and no functional test case was corrected, skip Step 6.

## Step 6 — Re-test after fixes (`tester`, tier `standard`)

Do this step only if Step 5 changed code or corrected a functional test case. Start a **new** `tester` (one for 3a scope, one for 3b and 3c scope if needed, in parallel). Give it `<inputs>`, `<work>/implementation.md`, the review file, the earlier test result files, its scope, whether the fix changed logic or UI files, and whether the user chose "Find and start it" before. It adds a `## Re-test` section to the test result file.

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
