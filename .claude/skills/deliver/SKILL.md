---
name: deliver
description: >-
  Take one task from a JIRA ticket (or a spec file, or a raw requirement) to open pull requests, in one repo or in more repos as the spec decides: write the spec (jira-to-spec), implement, test, and review it (cook), then open the PR (create-pr). Stops and asks the user when a step needs a human (blocking questions, spec approval, failed fix loops, rebase conflicts), and resumes from a state file on the next call. Use when the user says "deliver", "deliver IMP-123", "ticket to PR", "do the whole flow", "spec, cook and PR", or "resume deliver" — even if they don't say "deliver".
---

# Deliver

Run three skills in order: `jira-to-spec` → `cook` → `create-pr`. Keep the progress in a state file, so the flow can stop for the user and continue later, also in a new session.

The spec decides if the task is **single-repo** or **multi-repo** (its `### Repos` table). For a multi-repo task, run `cook` and `create-pr` once per repo, and link the PRs at the end. By default, the repos are done at the same time, with two Claude sessions per repo, one after the other, each in its own terminal tab (rex or tmux):

1. A **cook worker** cooks the repo, then closes its tab.
2. After all repos are cooked, a new **PR worker** opens the PR and watches it until it is merged (by the worker with auto merge, else by the user). Then it reports to the orchestrator and closes its tab.

The PR worker starts with a small context. A PR watch can take days and many wake-ups, and each wake-up reads the full context again. So the watch must not run in the large context of the cook session. See Phase 2.

A single-repo task (or `--sequential`) cooks in this session. If rex or tmux is available, a PR worker still opens and watches the PR in a new tab (`pr_mode: worker`). Else this session does it (`pr_mode: local`).

Why one spec and many cook sessions:

- **Spec (shared context).** One session writes one spec for all repos. Contracts between the repos (API, queue, DB) are decided once, in one place. Questions go to the user once.
- **Cook, then PR and watch (separate contexts).** Code, tests, and reviews fill the context fast. One session per repo keeps each context small and on one repo. The PR worker gets the diff, tests, and review from the cook files, not from a long context. The sessions share only files: the spec, the state file, the worker status files, the go file, the redo files, and `<dwork>/cross-repo.md`.

You are the **orchestrator**. Keep your context small. Pass file paths, not text. Read output files by section (`grep -n '^## '`, then a line range).

## Files of this skill

`<skill>` is the absolute base folder of this skill. Read a reference file only when you reach its phase. Do not read the worker files yourself, except `cook-repo.md` when this session cooks.

| File                                 | Read by                                         | When                                             |
| ------------------------------------ | ----------------------------------------------- | ------------------------------------------------ |
| `<skill>/references/spec.md`         | Orchestrator                                    | `phase` is `spec` or `spec-gate`                 |
| `<skill>/references/cook-repo.md`    | Orchestrator (sequential or local), cook worker | Build of a repo                                  |
| `<skill>/references/worker.md`       | Cook worker                                     | Its whole session                                |
| `<skill>/references/pr-worker.md`    | PR worker                                       | Its whole session                                |
| `<skill>/references/pr-and-watch.md` | Orchestrator                                    | `phase` is `pr`, `link`, or `watch`              |
| `<skill>/references/failures.md`     | Orchestrator                                    | A step fails and its text does not say what to do |

## Input

```
/deliver <ticket | spec file | spec shorthand | raw requirement | resume> [target branch] [--no-spec-gate] [--no-auto-merge] [extra instructions]
```

| Input                       | Effect                                                                                                                                          |
| --------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------- |
| JIRA ticket (`[A-Z]+-\d+`)  | Full flow. Phase 1 makes the spec.                                                                                                              |
| Raw requirement             | Full flow. Phase 1 makes the spec from the text.                                                                                                |
| Spec file or `spec IMP-123` | Skip Phase 1 and the spec gate. The user already has the spec.                                                                                  |
| `resume`                    | Continue the newest state file with a `status` that is not `done`.                                                                              |
| `--no-spec-gate`            | Do not stop for spec approval after Phase 1.                                                                                                    |
| `--no-auto-merge`           | Do not merge the PRs. Stop at ready to merge and ask the user to merge. Default: auto merge on (see `## Merge order` in `pr-worker.md`).         |
| Target branch               | Default base branch for each repo, e.g. `develop`, `staging`. Default: `develop`. A base in the Repos table wins.                               |
| Extra instructions          | Pass to `cook` as overrides.                                                                                                                    |
| `--worktree`                | Pass to `cook`. Work in a new worktree per repo. Default: off.                                                                                  |
| `--sequential`              | Multi-repo: cook the repos one at a time in this session. Default: parallel if rex or tmux is available. If neither is available, ask the user. |

If a state file already exists for the ticket, resume it (see "Resume"). Do not start again.

## Authorization

A `/deliver` call is a clear request from the user to commit, push, and open a PR for each repo in Phase 3, to edit those PRs in Phase 4, and to fix, commit, push, and reply to review comments on those PRs in Phase 5. If `auto_merge` is `true`, it is also a clear request to merge each PR when it is ready, in the merge order, and delete its branch (create-pr 9.7.1). If `auto_merge` is `false`, it is never a request to merge. This applies only to Phases 3, 4, and 5 of this run. All other phases do not commit.

With `pr_mode: worker`, this also applies to each PR worker for its own repo (`pr-worker.md`), but only after the go file exists. A cook worker never commits.

Merge order: see the `## Merge order` section of `pr-worker.md`.

## State file

Path: `notes/deliver/<ticket>-<subject>/state.md` in the repo where you start (the **home repo**). `<subject>` is a short kebab-case name. Omit `<ticket>-` if there is no ticket. This folder is `<dwork>`.

```markdown
---
ticket: IMP-123
subject: filter-by-site
target_branch: develop
worktree_mode: false # true with --worktree
spec_gate: true
auto_merge: true # false with --no-auto-merge
build_mode: parallel # parallel | sequential. Set in Phase 2.
mux: rex # rex | tmux | none. Set in Phase 2.
pr_mode: worker # worker | local. Set in Phase 2. worker: a PR worker tab opens and watches each PR.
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
    pane: # rex block ID or tmux pane ID of the live worker (cook worker, then PR worker)
    local: false # true if this session does the rest of this repo (no worker), for example after a worker cannot start
    worker_status: <dwork>/workers/order-api.status.md # parallel mode, or pr_mode: worker
    worker_report: <dwork>/workers/order-api.report.md # pr_mode: worker, set in Phase 5p
    pr_url:
    watch: # mergeable | merged | closed | timeout. Set in Phase 5. With `pr_mode: worker`, the watch ends only at merged, closed, or timeout.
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
4. Continue at `phase`. In `build`, `pr`, and `watch`, continue at the first repo that is not done. Each step checks its outputs first and skips work that is already done. With `build_mode: parallel`, in `build`, go to 2p step 4 (wait). With `pr_mode: worker`, in `pr`, go to 3p; in `watch`, go to 5p. With `pr_mode: local`, go to 3s and 5s. For `spec`, `spec-gate`, `pr`, `link`, and `watch`, read the reference file first (see "Files of this skill"). Do not start a worker again while its pane is live. A repo with `local: true` has no worker: continue its steps in this session (2p step 5a, 3p step 0, 5p step 0).

## Subagent rules

**Model routing.** Each agent has a model tier: `light`, `standard`, or `main`. Do not write a model name yourself. Read the tier file one time, before the first agent: `$KIT_CONFIG_DIR/model-tiers.conf` if `KIT_CONFIG_DIR` is set, else `~/.config/vscode-copilot-kit/model-tiers.conf`. Its lines are `<tool>.<tier>=<model>`, where `<tool>` is the tool you run in (`claude` or `opencode`). When you start an agent, find the value for your tool and the agent's tier:

- A model name: set it as the model of the agent (Claude Code: the `model` parameter).
- `inherit`, an empty value, or no line: do not set a model. The agent uses the model of this session.
- Your tool cannot set a model for one agent: do not set a model.

If the file is missing or cannot be read, tell the user once and do not set models. This is a soft failure.

Put these in each subagent prompt:

- Repo path, `<dwork>`, input file paths, output file paths, and the skills to load.
- Current environment info (date, OS, cwd, tool versions).
- **Do not start subagents.** If a skill says to delegate (for example to `jira-ticket-analysis`), load that skill and do the work yourself.
- **Do not ask the user.** If you need an answer, write the question to a file and return `blocked`.
- Git is read-only, except in Phases 3, 4, and 5.
- Mask secrets in all files and messages.
- Return 15 lines or less: status (done / blocked / failed), output file paths, and open questions.

## Phase 0 — Prep (main thread)

1. Parse the input. Make `<dwork>`. Write the state file with `phase: prep`.
2. Check that `gh auth status` works. If it does not, tell the user to run `! gh auth login`. This is a soft check: continue, and check again in Phase 3.
3. Set `phase: spec` (or `phase: repos` for a spec file input, with `spec` set).

## Phase 1 — Spec

Skip if `spec` is set and the file exists. Else read `<skill>/references/spec.md` and do it.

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

Build all repos before any PR. Then a problem found in one repo (for example a wrong API contract) can still be fixed in another repo before its PR is open. With workers, the go file (`<dwork>/workers/go`) is this barrier: a PR worker opens its PR only after the orchestrator writes the go file.

### Pick the build mode and the PR mode

Do this once, when `build_mode` is not set.

First find `mux`, the terminal tool that can open a new tab:

| Case                                                             | `mux` |
| ---------------------------------------------------------------- | ----- |
| `claude` is not on `PATH` (`command -v claude`)                  | none  |
| `REX_BLOCK` is set and `rex whoami --json` works                 | rex   |
| Else `TMUX` is set and `tmux display -p '#{session_name}'` works | tmux  |
| Else                                                             | none  |

Then pick the modes:

| Case                                        | `build_mode` | `pr_mode`                                   |
| ------------------------------------------- | ------------ | ------------------------------------------- |
| Single-repo task, or `--sequential`         | `sequential` | `worker` if `mux` is not none, else `local` |
| Multi-repo, `mux` is rex or tmux            | `parallel`   | `worker`                                    |
| Multi-repo, `mux: none`, `claude` on `PATH` | Ask the user | -                                           |
| Multi-repo, `claude` not on `PATH`          | `sequential` | `local`                                     |

If you must ask the user, ask one question (`AskUserQuestion`). Give two options in this order. Do not mark any option as recommended. Do not say which one is better.

- **Install rex or tmux.** Tell the user to install one and start the session inside it. Then wait. When the user says it is done, run these tables again. If rex and tmux are still not usable, ask the question again.
- **Stay in this session.** Set `build_mode: sequential`, `mux: none`, and `pr_mode: local`. Cook the repos one at a time here.

If the user picks neither or does not answer, set `status: waiting-user` and `pending: "choose: install rex or tmux, or stay in one session"`, and stop. This is a hard stop, because the choice is the user's.

For a multi-repo task with `claude` not on `PATH`, do not ask. Tell the user why in one line and continue. This is a soft failure.

- **Sequential mode:** read `<skill>/references/cook-repo.md`. Do 2a and 2b for each repo in `repos` with `cooked: false`, one repo at a time, in order. When all repos are cooked:
  - `pr_mode: worker`: do 2s.
  - `pr_mode: local`: set `phase: pr`. Read `<skill>/references/pr-and-watch.md` and go to 3s.
- **Parallel mode:** do 2p.

### 2s. Release the PRs to PR workers (sequential mode, `pr_mode: worker`)

The cook of each repo ran in this session, so this context is large. A PR worker opens and watches each PR in a new tab with a small context.

1. Make `<dwork>/workers/`. Make `<dwork>/cross-repo.md` with one heading `# Cross-repo notes` if it does not exist.
2. For each repo without `pr_url`: set `worker_status` to `<dwork>/workers/<name>.status.md`. Write that file in the format of `<skill>/references/worker.md` step 2, from the state: `repo`, `status: cooked`, `branch`, `worktree`, `cook_work`, `review`, `updated`. Leave the other fields empty.
3. Write the go file (`<dwork>/workers/go`, one line: the date and time).
4. For each of these repos: start a PR worker (see "Start a worker session" in 2p), and set `pane` to its ID. If a PR worker cannot start (2 tries), set `local: true` for this repo. This session opens and watches its PR (3p step 0, 5p step 0).
5. Tell the user the tab names, and that they can say "resume deliver" here at any time.
6. Set `phase: pr` and `status: running`. Read `<skill>/references/pr-and-watch.md` and go to 3p.

If a step fails before a PR worker starts (for example a file cannot be written), this is a soft failure: set `pr_mode: local`, tell the user in one line, and go to 3s.

### 2p. Parallel build (orchestrator)

The orchestrator (this session) starts one **cook worker** session per repo. Each cook worker runs cook for its repo in its own terminal tab, then closes its tab. After all repos are cooked, the orchestrator writes the go file and starts one **PR worker** session per repo. The user answers the questions of a worker in that tab. The orchestrator does not run cook, does not run git in the repos, and does not run create-pr while the workers run.

**Start a worker session.** Start the session in the repo folder (`worktree` if set, else `path`), without focus. Use the tab name and the one-line prompt of the worker kind:

| Kind        | Tab name    | Prompt                                                                                                   |
| ----------- | ----------- | -------------------------------------------------------------------------------------------------------- |
| Cook worker | `<name>`    | `Read <skill>/references/worker.md and do it for repo <name>. State file: <state file path>.`            |
| PR worker   | `<name>-pr` | `Read <skill>/references/pr-worker.md and do it for repo <name>. State file: <state file path>.`         |

Do not tell a worker to load the deliver skill. It reads only its own file.

| `mux` | Command                                                                                     | Save as `pane`      |
| ----- | ------------------------------------------------------------------------------------------- | ------------------- |
| rex   | `rex window new <tab> -c <dir> --focus=false --json -- zsh -ic 'claude "<prompt>"'`         | `.block_ids[0]`     |
| tmux  | `tmux new-window -d -P -F '#{pane_id}' -n <tab> -c <dir> "zsh -ic \"claude '<prompt>'\""` | the printed pane ID |

Start `claude` through an interactive zsh (`zsh -ic`). Then `~/.zshrc` runs and the worker gets the same env as the user's terminal (for example `GH_TOKEN`). If you start `claude` directly, it gets the env of the rex server or tmux server, and `gh` and `git push` can fail.

Set `pane` and log one line per worker. If the start fails, retry once. If it fails again, set `local: true` for this repo. This session does the rest of that repo (cook in step 5a, PR in 3p step 0, watch in 5p step 0).

Steps:

1. **Write the shared files.** Make `<dwork>/workers/`. Make `<dwork>/cross-repo.md` with one heading `# Cross-repo notes` if it does not exist. Delete an old `<dwork>/workers/go` file if `phase` is `build`.
2. **Start the cook workers.** For each repo with `cooked: false`, `local: false`, and no live `pane`:
   - Set `worker_status` to `<dwork>/workers/<name>.status.md`. If no redo file exists for this repo, delete an old status file first, so a stale `cooked` is not read.
   - Start a cook worker (see above).
3. **Tell the user** the tab names, that each tab may ask for permission or for answers, that a cook tab closes itself when its repo is cooked, and that they can say "resume deliver" here at any time.
4. **Wait.** Run a background poll (every 60 s) that ends when each `worker_status` file has `status: cooked`, `blocked`, or `failed`, or when its pane is gone (rex: `rex block inspect <pane>` fails; tmux: the ID is not in `tmux list-panes -a -F '#{pane_id}'`). Give the user a short progress line about every 5 minutes (the `status` of each worker). Set `status: waiting-user` and `pending: "workers running"` before the wait, so a new session can resume here.
5. **Collect.** For each repo, read only the frontmatter of its `worker_status` and copy `branch`, `worktree`, `cook_work`, and `review` to the state.
   - `cooked`: the cook worker did the gate (2b). Set `cooked: true` for this repo. A gone pane is normal here: the cook worker closed its tab.
   - `cooked`, pane gone, and `<dwork>/workers/<name>.redo.md` exists: the worker closed before it read the redo file. Set `cooked: false` and start its cook worker again (step 2).
   - `blocked` or `failed`: show the `reason` to the user. The user can answer in the worker tab and the worker continues, or the user tells you what to do.
   - Pane gone and no end status: the session ended early. Ask the user to start it again (step 2 for this repo) or to cook it in this session (set `local: true`). Cook resumes from its files.
   - **Local repos (step 5a).** When each worker has an end status, read `<skill>/references/cook-repo.md` and do 2a and 2b here for each repo with `local: true` and `cooked: false`, one at a time. The workers do not commit, so they do not block git here.
6. **Cross-repo notes.** If `<dwork>/cross-repo.md` has open entries, show them to the user. For each change that the user accepts, update the spec, set `cooked: false` for the affected repo, and send the change to it:
   - Not `local`: write the override to `<dwork>/workers/<name>.redo.md`. If its pane is live, the cook worker reads the file before it closes. If its pane is gone, start its cook worker again (step 2). It reads the redo file first.
   - `local: true`: run 2a and 2b again here, with the override. Cook resumes from its files and does only the change.

   Mark the entry `resolved`. Go back to step 4.

7. **Release the PRs.** When all repos are cooked, `cross-repo.md` has no open entries, and no redo file is left:
   1. Write the go file (`<dwork>/workers/go`, one line: the date and time).
   2. For each repo with `local: false`: start a PR worker (see above) and set `pane` to its ID. If the old cook tab is still open (its close failed), tell the user to close it.
   3. Set `phase: pr` and `status: running`, clear `pending`. Read `<skill>/references/pr-and-watch.md` and go to 3p.

## Phases 3 to 5 — PR, link, watch

Read `<skill>/references/pr-and-watch.md` and do the phase in `phase`.

## Failure handling

Each step says what to do when it fails. For a case that the step does not cover, read `<skill>/references/failures.md`.

## Final summary

When `phase: done`, tell the user in short bullets:

- For each repo: PR link, branch, and watch result (mergeable, merged, closed, or timeout). Merged: give the merge commit SHA. With `auto_merge: false`: tell the user that the PRs are not merged, and ask the user to merge each PR that is ready (mergeable, all threads resolved), in the merge order. With `--worktree`: the worktree path, and tell the user to remove it with the `worktree` skill after the PR is merged.
- Multi-repo: the merge order (the Repos table order).
- Spec path.
- What changed, test results, and review findings (fixed / skipped) per repo. Take these from each `worker_report` if it is set, else from cook's final summaries.
- Assumptions and open items.
- The `<dwork>` path.

## Constraints

- Merge a PR only with `auto_merge: true`, only in the merge order, and only with create-pr 9.7.1. Never merge with `--admin`. With `auto_merge: false`, do not merge.
- Do not remove the worktrees.
- Do not commit or push before Phase 3. A worker does not commit or push before the go file exists.
- The orchestrator does not run git or create-pr in a repo that has a worker. For those repos, it only edits PR bodies in Phase 4. Repos with `local: true` have no worker, so the orchestrator does all their steps. A worker does not edit the state file, the spec, or other repos.
- The orchestrator does not close the worker tabs. A cook worker closes its own tab after `status: cooked`. A PR worker closes its own tab only after its PR is merged or closed and its status is `done`.
- Do not show secrets, tokens, or passwords in notes, reports, or messages. Mask them.
- Do not refer to the JIRA ticket in code comments.
