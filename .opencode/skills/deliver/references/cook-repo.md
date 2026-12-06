# Deliver — cook one repo (2a and 2b)

Two kinds of session use this file:

- The orchestrator in sequential mode, or for a repo with `local: true` in parallel mode. Its progress file is the state file.
- A cook worker in parallel mode (`worker.md`). Its progress file is its `worker_status`. It does not edit the state file.

## 2a. Run cook

Load the `cook` skill and follow it, with these inputs and changes:

- Input: the absolute spec file path, plus `overrides` from the state.
- Flags:
  - `--repo=<path>` and `--base=<base>` of this repo.
  - Multi-repo only: `--scope=<name>`. Cook then does only the task groups of this repo.
  - `--worktree` if `worktree_mode: true`.
- Multi-repo only: tell cook the branches of the repos that are already built. A functional test in this repo can need them (for example the console calls the new API). If cook needs a running service from another repo, it asks the user.
- Cook Step 0 sets the branch. By default it works in the repo folder and makes a new branch from `origin/<base>` if the repo is on a protected branch. With `--worktree`, it makes a new worktree next to the repo (`../<repo>-<branch>`). Right after Step 0, set `branch` (and `worktree`) of this repo in the progress file.
- When cook stops to ask the user, set `status: waiting-user` (and `pending` in the state file) first.
- After cook makes its `<work>` folder, set `cook_work` and `review` of this repo in the progress file.

On resume, skip cook Step 0. Use `worktree` as cook's `<repo>` if it is set, else `path`. Check that `<repo>` is on `branch`. If the worktree path is gone, or the repo is on another branch, stop and ask the user.

On resume, use the files in `cook_work` to find where to start. Do not run a done step again:

| Files in `cook_work`                                         | Start at |
| ------------------------------------------------------------ | -------- |
| No `implementation.md`                                       | Step 1   |
| `implementation.md`, but no test result or no review file    | Step 3/4 |
| Review file without `## Resolution`                          | Step 5   |
| `## Resolution` with fixes, test result without `## Re-test` | Step 6   |
| All of the above are done                                    | 2b       |

## 2b. Gate after cook

Read only the `## Resolution` sections of the review file and `visual-check.md`, and the summary lines of the test result files. Stop and ask the user if one of these is true:

- A test that the change caused still fails.
- A critical or major finding is skipped, or a major visual difference is skipped.
- The fix loop stopped after 3 rounds.

Else the repo is cooked. The orchestrator sets `cooked: true` for this repo in the state. A cook worker sets `status: cooked` in its `worker_status`.
