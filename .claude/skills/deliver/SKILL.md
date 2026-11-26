---
name: deliver
description: >-
  Take one task from a JIRA ticket (or a spec file, or a raw requirement) to open pull requests, in one repo or in more repos as the spec decides: write the spec (jira-to-spec), implement, test, and review it (cook), then open the PR (create-pr). Stops and asks the user when a step needs a human (blocking questions, spec approval, failed fix loops, rebase conflicts), and resumes from a state file on the next call. Use when the user says "deliver", "deliver IMP-123", "ticket to PR", "do the whole flow", "spec, cook and PR", or "resume deliver" — even if they don't say "deliver".
---

# Deliver

Run three skills in order: `jira-to-spec` → `cook` → `create-pr`. Keep the progress in a state file, so the flow can stop for the user and continue later, also in a new session.

The spec decides if the task is **single-repo** or **multi-repo** (its `### Repos` table). For a multi-repo task, run `cook` and `create-pr` once per repo, and link the PRs at the end. By default, the repos are cooked at the same time: one Claude session per repo, each in its own terminal tab (rex or tmux). See Phase 2.

Why one spec and many cook sessions:

- **Spec (shared context).** One session writes one spec for all repos. Contracts between the repos (API, queue, DB) are decided once, in one place. Questions go to the user once.
- **Cook (separate context).** Code, tests, and reviews fill the context fast. One session per repo keeps each context small and on one repo. The sessions share only files: the spec, the state file, the worker status files, and `<dwork>/cross-repo.md`.

You are the **orchestrator**. Keep your context small. Pass file paths, not text. Read output files by section (`grep -n '^## '`, then a line range).

## Input

```
/deliver <ticket | spec file | spec shorthand | raw requirement | resume> [target branch] [--no-spec-gate] [extra instructions]
```

| Input                       | Effect                                                                                                            |
| --------------------------- | ----------------------------------------------------------------------------------------------------------------- |
| JIRA ticket (`[A-Z]+-\d+`)  | Full flow. Phase 1 makes the spec.                                                                                |
| Raw requirement             | Full flow. Phase 1 makes the spec from the text.                                                                  |
| Spec file or `spec IMP-123` | Skip Phase 1 and the spec gate. The user already has the spec.                                                    |
| `resume`                    | Continue the newest state file with a `status` that is not `done`.                                                |
| `--no-spec-gate`            | Do not stop for spec approval after Phase 1.                                                                      |
| Target branch               | Default base branch for each repo, e.g. `develop`, `staging`. Default: `develop`. A base in the Repos table wins. |
| Extra instructions          | Pass to `cook` as overrides.                                                                                      |
| `--worktree`                | Pass to `cook`. Work in a new worktree per repo. Default: off.                                                    |
| `--sequential`              | Multi-repo: cook the repos one at a time in this session. Default: parallel if rex or tmux is available.          |

If a state file already exists for the ticket, resume it (see "Resume"). Do not start again.

## Authorization

A `/deliver` call is a clear request from the user to commit, push, and open a PR for each repo in Phase 3, to edit those PRs in Phase 4, and to fix, commit, push, and reply to review comments on those PRs in Phase 5. It is never a request to merge. This applies only to Phases 3, 4, and 5 of this run. All other phases do not commit.

## State file

Path: `notes/deliver/<ticket>-<subject>/state.md` in the repo where you start (the **home repo**). `<subject>` is a short kebab-case name. Omit `<ticket>-` if there is no ticket. This folder is `<dwork>`.

```markdown
---
ticket: IMP-123
subject: filter-by-site
target_branch: develop
worktree_mode: false # true with --worktree
spec_gate: true
build_mode: parallel # parallel | sequential. Set in Phase 2.
mux: rex # rex | tmux | none. Set in Phase 2.
phase: spec # prep | spec | spec-gate | repos | build | pr | link | watch | done
status: running # running | waiting-user | failed | done
spec: /work/order-api/notes/specs/IMP-123-filter-by-site.spec.md
overrides: "<extra instructions, or empty>"
pending: "<the question you asked the user, or empty>"
repos: # from the spec's Repos table, in order. One item for a single-repo task.
  - name: order-api
    path: /work/order-api
    base: develop
    groups: "A, B"
    branch: feat/IMP-123
    worktree: # absolute path, only with --worktree
    cook_work: /work/order-api/notes/cook/IMP-123-filter-by-site/
    review: /work/order-api/notes/code-review/IMP-123-filter-by-site.md
    cooked: false # true after the gate in 2b passes
    pane: # parallel mode: rex block ID or tmux pane ID of the worker
    worker_status: <dwork>/workers/order-api.status.md # parallel mode
    pr_url:
    watch: # mergeable | merged | closed | timeout. Set in Phase 5.
  - name: console
    path: /work/console
    base: develop
    groups: "C"
    cooked: false
    pr_url:
---

## Log

- 2026-11-26 09:10 prep: done.
- 2026-11-26 09:25 spec: waiting-user. Asked Q1, Q2.
- 2026-11-26 10:40 build order-api: done.
```

Rules:

- Update the state file **before** each stop, and after each phase or repo step ends.
- Add one log line for each phase change, repo step, stop, and decision of the user.
- Keep it short. Put details in the phase output files, not in the state.
- Use absolute paths. The state file stays in the home repo. The code and cook files are in each repo (or its worktree with `--worktree`).
- Mask secrets.

## Resume

1. Find the state file in the home repo: `notes/deliver/<ticket>-*/state.md`, or for `resume`, the newest one that is not `done`. If you run inside a worktree, look in its main repo (`git rev-parse --path-format=absolute --git-common-dir`, then its parent folder).
2. Read the frontmatter only.
3. If `status: waiting-user`, the user's message is the answer to `pending`. Write the answer where the phase needs it (see each phase), log it, and clear `pending`.
4. Continue at `phase`. In `build`, `pr`, and `watch`, continue at the first repo that is not done. Each step checks its outputs first and skips work that is already done. In `build` with `build_mode: parallel`, go to 2p step 4 (wait). Do not start the workers again.

## Subagent rules

Put these in each subagent prompt:

- Repo path, `<dwork>`, input file paths, output file paths, and the skills to load.
- Current environment info (date, OS, cwd, tool versions).
- **Do not start subagents.** If a skill says to delegate (for example to `jira-ticket-analysis`), load that skill and do the work yourself.
- **Do not ask the user.** If you need an answer, write the question to a file and return `blocked`.
- Git is read-only, except in Phases 3 and 4.
- Mask secrets in all files and messages.
- Return 15 lines or less: status (done / blocked / failed), output file paths, and open questions.

## Phase 0 — Prep (main thread)

1. Parse the input. Make `<dwork>`. Write the state file with `phase: prep`.
2. Check that `gh auth status` works. If it does not, tell the user to run `! gh auth login`. This is a soft check: continue, and check again in Phase 3.
3. Set `phase: spec` (or `phase: repos` for a spec file input, with `spec` set).

## Phase 1 — Spec

Skip if `spec` is set and the file exists.

### 1a. Draft (subagent, inherit model)

Tell the agent to use the `jira-to-spec` skill (it loads `planning`) for the ticket or raw requirement, with these changes:

- Write the facts it found (with `file:line` references) to `<dwork>/spec-facts.md`.
- If there are **blocking** questions: write them to `<dwork>/questions.md`, labeled `Q1`, `Q2`, …, each with a proposed answer and a short reason. Do not write the spec. Return `blocked`.
- If there are no blocking questions: write the spec to `notes/specs/<ticket>-<subject>.spec.md`. Return the path.

### 1b. Ask (main thread)

If the agent returns `blocked`: show the questions from `questions.md` to the user, with the proposals. Ask the user to answer by label. Set `status: waiting-user` and `pending`. **Stop.**

On resume: add the answers under each question in `questions.md` (`**Answer:** ...`).

### 1c. Write (new subagent, inherit model)

Only if `questions.md` has answers and the spec does not exist. Give the agent `spec-facts.md`, `questions.md`, and the input. Tell it to use the `planning` skill to write the spec from these files. It must not gather facts again unless a fact is missing. Write the spec to `notes/specs/<ticket>-<subject>.spec.md`.

If the writer finds new blocking questions, go back to 1b. After 2 rounds of questions, stop and tell the user to finish the spec by hand.

Set `spec`, then `phase: spec-gate` (or `phase: repos` if `spec_gate: false`).

### 1d. Spec gate (main thread)

Tell the user:

- The spec path and a 3–5 line summary. Get the summary from the section headings and the requirement titles only (`grep -n '^#'`).
- The `### Repos` table rows: **single-repo** or **multi-repo**, which repo gets which task groups, and the order.

Ask the user to approve, or to edit the file and then say "continue". Set `status: waiting-user`. **Stop.**

On resume: if the user asks for changes in the message, start a new subagent to apply them to the spec, then ask again. If the user approves, set `phase: repos`.

## Phase 1e — Repos (main thread)

Read only the `### Repos` table of the spec (`grep -n '^### Repos'`, then the table lines).

- **No Repos table** (an older spec): use one repo, the home repo, with all task groups.
- **One row**: single-repo task.
- **Two or more rows**: multi-repo task.

For each row, in the table order:

1. Make the path absolute (relative paths are from the home repo).
2. Check that it is a git repo (`git -C <path> rev-parse --show-toplevel`). If not, ask the user for the right path, or to clone the repo. **Stop.**
3. Base branch: the table value, else `target_branch`.
4. Add the item to `repos` in the state.

Set `phase: build`.

## Phase 2 — Build each repo (main thread)

`cook` starts its own subagents, so it cannot run in a subagent. A subagent cannot start subagents. It runs in this session (sequential mode) or in a new Claude session per repo (parallel mode).

Build all repos before any PR. Then a problem found in one repo (for example a wrong API contract) can still be fixed in another repo before its PR is open.

### Pick the build mode

Do this once, when `build_mode` is not set:

| Case                                                             | `build_mode` | `mux` |
| ---------------------------------------------------------------- | ------------ | ----- |
| Single-repo task, or `--sequential`                              | `sequential` | none  |
| `claude` is not on `PATH` (`command -v claude`)                  | `sequential` | none  |
| `REX_BLOCK` is set and `rex whoami --json` works                 | `parallel`   | rex   |
| Else `TMUX` is set and `tmux display -p '#{session_name}'` works | `parallel`   | tmux  |
| Else                                                             | `sequential` | none  |

If a multi-repo task falls back to `sequential`, tell the user why in one line. This is a soft failure: continue.

- **Sequential mode:** do 2a and 2b for each repo in `repos` with `cooked: false`, one repo at a time, in order.
- **Parallel mode:** do 2p.

### 2a. Run cook

Load the `cook` skill and follow it, with these inputs and changes:

- Input: the absolute spec file path, plus `overrides` from the state.
- Flags:
  - `--repo=<path>` and `--base=<base>` of this repo.
  - Multi-repo only: `--scope=<name>`. Cook then does only the task groups of this repo.
  - `--worktree` if `worktree_mode: true`.
- Multi-repo only: tell cook the branches of the repos that are already built. A functional test in this repo can need them (for example the console calls the new API). If cook needs a running service from another repo, it asks the user.
- Cook Step 0 sets the branch. By default it works in the repo folder and makes a new branch from `origin/<base>` if the repo is on a protected branch. With `--worktree`, it makes a new worktree next to the repo (`../<repo>-<branch>`). Right after Step 0, set `branch` (and `worktree`) of this repo in the state.
- When cook stops to ask the user, set `status: waiting-user` and `pending` first.
- After cook makes its `<work>` folder, set `cook_work` and `review` of this repo in the state.

On resume, skip cook Step 0. Use `worktree` as cook's `<repo>` if it is set, else `path`. Check that `<repo>` is on `branch`. If the worktree path is gone, or the repo is on another branch, stop and ask the user.

On resume, use the files in `cook_work` to find where to start. Do not run a done step again:

| Files in `cook_work`                                         | Start at |
| ------------------------------------------------------------ | -------- |
| No `implementation.md`                                       | Step 1   |
| `implementation.md`, but no test result or no review file    | Step 3/4 |
| Review file without `## Resolution`                          | Step 5   |
| `## Resolution` with fixes, test result without `## Re-test` | Step 6   |
| All of the above are done                                    | 2b       |

### 2b. Gate after cook

Read only the `## Resolution` sections of the review file and `visual-check.md`, and the summary lines of the test result files. Stop and ask the user if one of these is true:

- A test that the change caused still fails.
- A critical or major finding is skipped, or a major visual difference is skipped.
- The fix loop stopped after 3 rounds.

Else set `cooked: true` for this repo and go to the next repo. When all repos are cooked, set `phase: pr`. No stop is needed.

### 2p. Parallel build (orchestrator)

The orchestrator (this session) starts one **worker** session per repo. Each worker runs cook for its repo in its own terminal tab. The user answers the questions of a worker in that tab. The orchestrator does not run cook and does not touch git in the repos while the workers run.

1. **Write the shared files.** Make `<dwork>/workers/`. Make `<dwork>/cross-repo.md` with one heading `# Cross-repo notes` if it does not exist.
2. **Start the workers.** For each repo with `cooked: false` and no live `pane`:
   - Set `worker_status` to `<dwork>/workers/<name>.status.md`. Delete an old status file for this repo first, so a stale `done` is not read.
   - Start the session in the repo folder (`worktree` if set, else `path`), with the tab named after the repo and without focus. The prompt is one line:

     ```
     Load the deliver skill. Do Phase 2w (Worker) for repo <name>. State file: <state file path>.
     ```

     | `mux` | Command                                                                        | Save as `pane`      |
     | ----- | ------------------------------------------------------------------------------ | ------------------- |
     | rex   | `rex window new <name> -c <dir> --focus=false --json -- claude "<prompt>"`     | `.block_ids[0]`     |
     | tmux  | `tmux new-window -d -P -F '#{pane_id}' -n <name> -c <dir> "claude '<prompt>'"` | the printed pane ID |

   - Set `pane` and log one line per worker. If the start fails, retry once. If it fails again, cook that repo in sequential mode after the other workers end.
3. **Tell the user** the tab names, that each tab may ask for permission or for answers, and that they can say "resume deliver" here at any time.
4. **Wait.** Run a background poll (every 60 s) that ends when each `worker_status` file has `status: done`, `blocked`, or `failed`, or when its pane is gone (rex: `rex block inspect <pane>` fails; tmux: the ID is not in `tmux list-panes -a -F '#{pane_id}'`). Give the user a short progress line about every 5 minutes (the `status` of each worker). Set `status: waiting-user` and `pending: "workers running"` before the wait, so a new session can resume here.
5. **Collect.** For each repo, read only the frontmatter of its `worker_status` and copy `branch`, `worktree`, `cook_work`, and `review` to the state.
   - `done`: do the gate in 2b for this repo.
   - `blocked` or `failed`: show the `reason` to the user. The user can answer in the worker tab and the worker continues, or the user tells you what to do.
   - Pane gone and no end status: the session ended early. Ask the user to start it again (go to step 2 for this repo) or to cook it in sequential mode. Cook resumes from its files (see the table in 2a).
6. **Cross-repo notes.** If `<dwork>/cross-repo.md` has open entries, show them to the user. For each change that the user accepts, update the spec, set `cooked: false` for the affected repo, and start its worker again with an override for the change. Mark the entry `resolved`.
7. When all repos are cooked, set `phase: pr` and `status: running`, clear `pending`. Do not close the worker tabs. The user can read them.

## Phase 2w — Worker (one repo, its own session)

You run in a session that the orchestrator started for one repo. You are not the orchestrator. Do not edit the state file.

1. Read the state file frontmatter. Find your repo in `repos`. If the `worker_status` file exists, continue from it (it is a resume).
2. Write `worker_status` now, and again after each cook step and before each stop:

   ```markdown
   ---
   repo: order-api
   status: running # running | waiting-user | blocked | done | failed
   step: 3 # cook step
   branch: feat/IMP-123
   worktree:
   cook_work: /work/order-api/notes/cook/IMP-123-filter-by-site/
   review: /work/order-api/notes/code-review/IMP-123-filter-by-site.md
   reason: "" # why blocked or failed, 1–3 lines
   updated: 2026-11-26 10:05
   ---
   ```

3. Do 2a for your repo, with these changes:
   - Write to `worker_status`, not to the state file.
   - When cook asks the user, set `status: waiting-user`, then ask in this session. The user is here.
   - **Other repos are read-only.** Do not edit, commit, or switch branches in them.
   - **Contract change.** If you find that the spec contract is wrong or missing (API, queue, DB, shared type), and the fix is in another repo or changes the spec: do not change the other repo or the spec. Add an entry to `<dwork>/cross-repo.md` (`## <date> <your repo>: <title>`, what is wrong, the proposed change, `status: open`). If your work can continue with the current contract, continue. Else set `status: blocked` with the reason and stop.
   - **Dependency for a test.** If a functional test needs a change from another repo (for example the console calls the new API), read that repo's `worker_status`. If it is not `done`, ask the user: wait, run the service by hand, or skip the test (record it as skipped in the test result).
4. Do the gate in 2b for your repo. If the gate fails, set `status: blocked` with the reason. Else set `status: done`.
5. Tell the user in this tab: done or blocked, and to go back to the orchestrator session. Then stop. Do not open a PR. Phase 3 does that.

## Phase 3 — PR for each repo (subagent, `sonnet`)

For each repo in `repos` without `pr_url`, in order, start one agent. Give it the `create-pr` skill with:

- `$target_branch`: the `base` of this repo.
- `$jira_ticket`: the ticket.
- `$requirement`: the spec file path. It must not fetch JIRA again. Multi-repo only: tell it that this PR covers only the task groups of this repo.
- `$watch`: `false`. Phase 5 watches the PRs.
- `$test_results`: the test result files in this repo's `cook_work` (and the screenshots in `cook_work/visual/` as image evidence, after masking). It must use them and not run the tests again, unless it can add a real test result.

Also tell it:

- Work in this repo's `worktree` if it is set, else its `path`: `cd` there before each command.
- Multi-repo only: add a `**Related PRs:**` line under the JIRA ticket line, with the other repo names. Phase 4 adds the links.
- If the rebase has conflicts: run `git rebase --abort`, list the conflicting files, and return `blocked`.
- If the push is rejected or `gh` fails: return `blocked` with the error (mask secrets).

On `blocked`: tell the user the problem and the steps to fix it. Set `status: waiting-user`. **Stop.** On resume, run Phase 3 again for this repo. A commit that is already done is not made again.

On `done`: set `pr_url` of this repo. When all repos have a `pr_url`: set `phase: link` (multi-repo) or `phase: watch` (single-repo).

## Phase 4 — Link PRs (multi-repo only, subagent, `sonnet`)

Give the agent the list of repos and their `pr_url`. For each PR:

- Get the body (`gh pr view <url> --json body`).
- Replace the `**Related PRs:**` line with the links to the other PRs, in the Repos table order. If the line is missing, add it under the JIRA ticket line.
- Save the body (`gh pr edit <url> --body-file <file>`).

A failure here is soft. Give the user the links to add by hand. Then set `phase: watch`.

## Phase 5 — Watch PRs (main thread)

Do step 9 of the `create-pr` skill for each repo, with `$pr_url` set to its `pr_url`. Use the spec file as the requirement.

- Watch all PRs at the same time: one background watcher per PR.
- Fix one repo at a time. `cd` to its `worktree` (or `path`) before each command.
- When step 9 stops and asks the user, set `status: waiting-user` and `pending`. On resume, continue at Phase 5 with the same `notes/pr-watch/` state files.
- Set `watch: mergeable | merged | closed | timeout` for each repo when its watch ends.
- Multi-repo: a fix in one repo can need a change in another repo. Do not change the other repo. Ask the user.

When all repos have a `watch` value, set `phase: done`, `status: done`. Do not merge.

## Failure handling

| Phase | Failure                                            | Action                                                                                                            |
| ----- | -------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------- |
| Any   | Subagent fails or returns no output                | Retry once with a new agent. If it fails again, set `failed` and stop.                                            |
| Any   | State file cannot be written                       | Hard stop. Tell the user. Without state, resume is not possible.                                                  |
| 0     | `gh` not logged in                                 | Soft. Warn and continue. Phase 3 checks again.                                                                    |
| 1     | Cannot fetch the ticket                            | Hard stop. Tell the user.                                                                                         |
| 1     | Blocking questions                                 | Stop and ask. After 2 rounds, ask the user to finish the spec by hand.                                            |
| 1e    | Repo path is not a git repo                        | Hard stop. Ask for the path, or to clone the repo.                                                                |
| 2     | Worktree cannot be made                            | Hard stop (cook Step 0). Tell the user.                                                                           |
| 2     | Worktree gone, or repo on another branch on resume | Hard stop. Ask the user.                                                                                          |
| 2     | Cook stops (questions, env, 3 failed rounds)       | Stop and ask. Resume from the cook files of that repo.                                                            |
| 2     | A later repo needs a change in an earlier one      | Set `cooked: false` for the earlier repo and run cook there again with an override for the change. Tell the user. |
| 2p    | rex or tmux not usable, or `claude` not on `PATH`  | Soft. Use sequential mode. Tell the user in one line.                                                             |
| 2p    | A worker cannot start (2 tries)                    | Soft. Cook that repo in sequential mode after the other workers end.                                              |
| 2p    | Worker pane gone without an end status             | Ask the user: start the worker again (cook resumes from its files), or cook the repo in sequential mode.          |
| 2p    | Worker `blocked` or `failed`                       | Show the reason. The user answers in the worker tab, or tells the orchestrator what to do.                        |
| 2p    | Open entry in `cross-repo.md`                      | Ask the user. On accept: update the spec, set `cooked: false` for the affected repo, start its worker again.      |
| 3     | Rebase conflict, push rejected, `gh` fails         | Stop and ask. Run Phase 3 again for that repo on resume.                                                          |
| 4     | PR body edit fails                                 | Soft. Give the user the links.                                                                                    |
| 5     | Unclear comment, failed fix, conflict, failed check | Stop and ask (create-pr 9.8). Resume Phase 5 for that repo.                                                       |

## Final summary

When `phase: done`, tell the user in short bullets:

- For each repo: PR link, branch, and watch result (mergeable, merged, closed, or timeout). Tell the user that the PRs are not merged. With `--worktree`: the worktree path, and tell the user to remove it with the `worktree` skill after the PR is merged.
- Multi-repo: the merge order (the Repos table order).
- Spec path.
- What changed, test results, and review findings (fixed / skipped) per repo. Take these from cook's final summaries.
- Assumptions and open items.
- The `<dwork>` path.

## Constraints

- Do not merge the PRs.
- Do not remove the worktrees.
- Do not commit or push before Phase 3.
- Parallel mode: the orchestrator does not run git in a repo while its worker runs. A worker does not edit the state file, the spec, or other repos.
- Do not show secrets, tokens, or passwords in notes, reports, or messages. Mask them.
- Do not refer to the JIRA ticket in code comments.
