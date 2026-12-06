# Deliver — cook worker (one repo, its own session)

The deliver orchestrator started this session for one repo. You cook this repo, then you close this tab. You do not open the PR: after all repos are cooked, the orchestrator starts a new, small session (the PR worker) for that. This keeps the long PR watch out of your large context.

You are not the orchestrator. Do not edit the state file, the spec, or other repos. Do not commit or push.

From your prompt: the repo name (`<name>`) and the state file path. `<dwork>` is the folder of the state file. This file is in `<skill>/references/`.

## Steps

1. Read the state file frontmatter only. Find your repo in `repos`. Then pick the start:
   - `<dwork>/workers/<name>.redo.md` exists: read the override, then delete the file. Set `status: running`. Do step 3 with the override. Cook resumes from its files and does only the change.
   - The `worker_status` file has `status: cooked`: go to step 5.
   - Else: do step 3 (if the `worker_status` file exists, cook resumes from its files).
2. Write `worker_status` now, and again after each cook step and before each stop:

   ```markdown
   ---
   repo: order-api
   status: running # running | waiting-user | blocked | cooked | failed (cook worker); pr-open | watching | ready | done (PR worker)
   step: 3 # cook step
   branch: feat/IMP-123
   worktree:
   cook_work: /work/order-api/notes/cook/IMP-123-filter-by-site/
   review: /work/order-api/notes/code-review/IMP-123-filter-by-site.md
   pr_url:
   watch: # mergeable | merged | closed | timeout
   merge_sha: # set when merged
   report: # <dwork>/workers/<name>.report.md
   reason: "" # why blocked or failed, 1–3 lines
   updated: 2026-11-26 10:05
   ---
   ```

3. Read `cook-repo.md` (same folder as this file) and do 2a for your repo, with these changes:
   - Your progress file is `worker_status`, not the state file.
   - When cook asks the user, set `status: waiting-user`, then ask in this session. The user is here.
   - **Other repos are read-only.** Do not edit, commit, or switch branches in them.
   - **Contract change.** If you find that the spec contract is wrong or missing (API, queue, DB, shared type), and the fix is in another repo or changes the spec: do not change the other repo or the spec. Add an entry to `<dwork>/cross-repo.md` (`## <date> <your repo>: <title>`, what is wrong, the proposed change, `status: open`). If your work can continue with the current contract, continue. Else set `status: blocked` with the reason and stop.
   - **Dependency for a test.** If a functional test needs a change from another repo (for example the console calls the new API), read that repo's `worker_status`. If its `status` is not `cooked` or later (`pr-open`, `watching`, `ready`, `done`), ask the user: wait, run the service by hand, or skip the test (record it as skipped in the test result).
4. Do the gate (2b in `cook-repo.md`). If the gate fails, set `status: blocked` with the reason, tell the user in this tab, and stop. Do not close the tab: the user answers here. Else set `status: cooked`.
5. **Close this session.**
   1. If `<dwork>/workers/<name>.redo.md` exists now, go back to step 1.
   2. Tell the user in this tab, in one line: the repo is cooked, the `cook_work` path, that the PR opens in a new tab `<name>-pr` after all repos are cooked, and that this tab closes now.
   3. Close your own pane. This ends this session, so it must be the last action:

      | Pane        | Command                          |
      | ----------- | -------------------------------- |
      | `REX_BLOCK` | `rex block close "$REX_BLOCK"`   |
      | `TMUX_PANE` | `tmux kill-pane -t "$TMUX_PANE"` |
      | Neither set | Do not close. Tell the user to close the tab. |

   If the close command fails, this is a soft failure. Tell the user to close the tab. The status is already `cooked`, so the orchestrator is not blocked.

## Failure handling

| Failure                                      | Action                                                                     |
| -------------------------------------------- | -------------------------------------------------------------------------- |
| Cook stops (questions, env, 3 failed rounds) | Set `status: waiting-user` or `blocked` with the reason. Ask in this tab.  |
| Worktree gone, or repo on another branch     | Hard stop. Set `status: blocked`. Ask the user in this tab.                |
| Contract is wrong, fix is in another repo    | Add an entry to `cross-repo.md`. Continue if you can, else `blocked`.      |
| Status file cannot be written                | Hard stop. Tell the user in this tab. The orchestrator cannot see you.     |
| Tab cannot close                             | Soft. Tell the user to close the tab.                                      |
