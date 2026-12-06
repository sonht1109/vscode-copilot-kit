# Deliver — Phases 3 to 5: PR, link, watch (orchestrator)

Read this file when `phase` is `pr`, `link`, or `watch`. Set the model of each subagent from its tier (see "Model routing" in SKILL.md). Read only the sections for your `pr_mode`: 3p and 5p for `worker`, 3s and 5s for `local`. Phase 4 is for both.

## Phase 3 — PR for each repo

### 3p. PR workers (`pr_mode: worker`, orchestrator waits)

The PR workers open the PRs (`pr-worker.md` step 2). Do not run create-pr here for a repo that has a PR worker.

0. **Local repos.** For each repo with `local: true` and no `pr_url`, do 3s for this repo now. On `blocked`, stop and ask as in 3s. Steps 1–4 below are only for the repos with a PR worker.
1. Set `status: waiting-user` and `pending: "workers opening PRs"`. Run a background poll (every 60 s) that ends when each `worker_status` has a `pr_url`, or `status: waiting-user`, `blocked`, or `failed`, or its pane is gone.
2. Copy each `pr_url` to the state.
3. A worker that is not done: show its `reason`. The user answers in the worker tab. A gone pane: start the PR worker again (SKILL.md "Start a worker session" in 2p, for this repo only). It continues from its status file. Then go back to step 1.
4. When all repos have a `pr_url`: set `status: running`, clear `pending`. Set `phase: link` (multi-repo) or `phase: watch` (single-repo).

### 3s. This session (`pr_mode: local`, subagent, tier `standard`)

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

## Phase 4 — Link PRs (multi-repo only, subagent, tier `light`)

Give the agent the list of repos and their `pr_url`. For each PR:

- Get the body (`gh pr view <url> --json body`).
- Replace the `**Related PRs:**` line with the links to the other PRs, in the Repos table order. If the line is missing, add it under the JIRA ticket line.
- Save the body (`gh pr edit <url> --body-file <file>`).

A failure here is soft. Give the user the links to add by hand. Then set `phase: watch`.

## Phase 5 — Watch PRs

### 5p. PR workers (`pr_mode: worker`, orchestrator waits)

The PR workers watch and fix their own PRs until the PRs are merged (`pr-worker.md` step 3). Then each PR worker writes a report and closes its own tab.

0. **Local repos.** For each repo with `local: true` and no `watch`, watch its PR in this session as in 5s, at the same time as the poll in step 1. Its watch ends as in 5s (`mergeable`, `merged`, `closed`, or `timeout`). Steps 1–6 below are only for the repos with a PR worker.
1. Set `status: waiting-user` and `pending: "workers watching PRs"`. Run a background poll (every 60 s) that ends only on an event that the user must know or act on:
   - A worker gets `status: done`, `waiting-user`, `blocked`, or `failed`.
   - A worker gets `status: ready` and `auto_merge` is `false`.
   - A pane is gone and its worker status is not `done`.
   - `cross-repo.md` gets an open entry.

   The poll keeps the last status that it reported for each worker, and ends only on a new event. Other changes (for example `watching` to `ready` with `auto_merge: true`, or `ready` back to `watching`) do not end the poll. Do not give timed progress lines in this phase. The user can say "resume deliver" to see the status.
2. Worker `ready` (only with `auto_merge: false`): tell the user in one line that the PR is ready to merge, with the link, and ask the user to merge it. Multi-repo: also give the merge order (the Repos table order). The orchestrator does not merge a worker's PR. Do not copy `watch: mergeable` to the state. It is not an end value with `pr_mode: worker`.
3. Worker `done`: copy its `watch`, `merge_sha`, and `report` to the state (`worker_report`). Read the report and tell the user in 1–3 lines: the repo, the result (merged, closed, or timeout), and open items.
4. Worker `waiting-user`, `blocked`, or `failed`: tell the user in one line the repo, its `reason`, and that the worker tab waits for an answer. The user answers in the worker tab.
5. Open entry in `cross-repo.md`: show it to the user. On accept, update the spec and mark the entry `resolved`. Tell the user to give the change to the PR worker of the affected repo in its tab.
6. Pane gone:
   - Status `done`: this is the normal end. The PR worker closed its tab after the merge. Do nothing.
   - Status not `done`: start the PR worker again (SKILL.md "Start a worker session" in 2p, for this repo only). It continues at the watch from its status file.
7. Go back to step 1 until each worker repo has `watch` set to `merged`, `closed`, or `timeout`, and each local repo has a `watch` value. Then set `phase: done`, `status: done`, clear `pending`, and give the final summary.

### 5s. This session (`pr_mode: local`, main thread)

Do step 9 of the `create-pr` skill for each repo, with `$pr_url` set to its `pr_url`. Use the spec file as the requirement.

- `auto_merge: false`: set `$auto_merge: false`.
- `auto_merge: true`: set `$auto_merge: true`, with the merge order rule (the `## Merge order` section of `pr-worker.md`). When a PR is ready but an earlier repo is not merged yet, do not merge it. Keep its watcher and check again when the earlier PR is merged.

- Watch all PRs at the same time: one background watcher per PR.
- Fix one repo at a time. `cd` to its `worktree` (or `path`) before each command.
- When step 9 stops and asks the user, set `status: waiting-user` and `pending`. On resume, continue at Phase 5 with the same `notes/pr-watch/` state files.
- Set `watch: mergeable | merged | closed | timeout` for each repo when its watch ends.
- Multi-repo: a fix in one repo can need a change in another repo. Do not change the other repo. Ask the user.

When all repos have a `watch` value, set `phase: done`, `status: done`.
