# Deliver — failure handling (orchestrator)

The cook worker and the PR worker have their own tables in `worker.md` and `pr-worker.md`.

| Phase | Failure                                             | Action                                                                                                                         |
| ----- | --------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------ |
| Any   | Subagent fails or returns no output                 | Retry once with a new agent. If it fails again, set `failed` and stop.                                                         |
| Any   | State file cannot be written                        | Hard stop. Tell the user. Without state, resume is not possible.                                                               |
| 0     | `gh` not logged in                                  | Soft. Warn and continue. Phase 3 checks again.                                                                                 |
| 1     | Cannot fetch the ticket                             | Hard stop. Tell the user.                                                                                                      |
| 1     | Blocking questions                                  | Stop and ask. After 2 rounds, ask the user to finish the spec by hand.                                                         |
| 1e    | Repo path is not a git repo                         | Hard stop. Ask for the path, or to clone the repo.                                                                             |
| 2     | Worktree cannot be made                             | Hard stop (cook Step 0). Tell the user.                                                                                        |
| 2     | Worktree gone, or repo on another branch on resume  | Hard stop. Ask the user.                                                                                                       |
| 2     | Cook stops (questions, env, 3 failed rounds)        | Stop and ask. Resume from the cook files of that repo.                                                                         |
| 2     | A later repo needs a change in an earlier one       | Set `cooked: false` for the earlier repo and run cook there again with an override for the change. Tell the user.              |
| 2     | `claude` not on `PATH`                              | Soft. Use `build_mode: sequential` and `pr_mode: local`. Tell the user in one line.                                            |
| 2     | Multi-repo, rex and tmux not usable                 | Hard stop. Ask the user: install rex or tmux, or stay in one session. No recommendation.                                       |
| 2p    | A cook worker cannot start (2 tries)                | Soft. Set `local: true`. This session cooks, opens, and watches that repo (2p 5a, 3p 0, 5p 0).                                 |
| 2p    | Cook worker pane gone without an end status         | Ask the user: start the worker again (cook resumes from its files), or set `local: true` for the repo.                         |
| 2p    | Cook worker pane gone, redo file still there        | Start the cook worker again. It reads the redo file first.                                                                     |
| 2p    | Worker `blocked` or `failed`                        | Show the reason. The user answers in the worker tab, or tells the orchestrator what to do.                                     |
| 2p    | Open entry in `cross-repo.md`                       | Ask the user. On accept: update the spec, set `cooked: false` for the affected repo, write its redo file.                      |
| 2p/2s | A PR worker cannot start (2 tries)                  | Soft. Set `local: true` for this repo. This session opens and watches its PR (3p 0, 5p 0).                                     |
| 3p/5p | PR worker pane gone, status not `done`              | Start the PR worker again. It continues from its status file.                                                                  |
| 3p/5p | Worker blocked on its PR or its watch               | Show the reason. The user answers in the worker tab.                                                                           |
| 5p    | A PR fix needs a change in another repo             | Ask the user. On accept: update the spec. The user gives the change to that repo's PR worker.                                  |
| 3     | Rebase conflict, push rejected, `gh` fails          | Stop and ask. Run Phase 3 again for that repo on resume.                                                                       |
| 4     | PR body edit fails                                  | Soft. Give the user the links.                                                                                                 |
| 5     | Unclear comment, failed fix, conflict, failed check | Stop and ask (create-pr 9.8). Resume Phase 5 for that repo.                                                                    |
| 5     | Merge fails 3 times, or no merge method allowed     | Stop and ask (create-pr 9.8). Do not merge the later repos.                                                                    |
| 5     | An earlier PR in the merge order is closed          | Do not merge the later PRs. Stop and ask the user.                                                                             |
| 2s    | Status file or go file cannot be written            | Soft. Set `pr_mode: local`. Tell the user. Go to 3s.                                                                           |
