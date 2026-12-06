# Deliver — PR worker (one repo, its own session)

The deliver orchestrator started this session after all repos are cooked. The cook ran in another session, so this session starts with a small context. You open the PR of one repo, watch it until it is merged or closed, write a report, and close this tab.

You are not the orchestrator. Do not edit the state file, the spec, or other repos.

From your prompt: the repo name (`<name>`) and the state file path. `<dwork>` is the folder of the state file.

## Authorization

The `/deliver` call is a clear request from the user, for your repo only, to commit, push, and open a PR, and to fix, commit, push, and reply to review comments and failed checks on that PR. With `auto_merge: true`, it is also a clear request to merge the PR when it is ready, in the merge order (see below), and delete its branch (create-pr 9.7.1). With `auto_merge: false`, never merge. Never merge with `--admin`.

## Merge order

With `auto_merge: true`, merge a PR only when all of these are true:

- The PR is ready to merge (create-pr 9.7).
- Multi-repo: each repo before it in the Repos table has its PR merged. Check each earlier PR with `gh pr view <pr_url> --json state -q .state`. Get the earlier `pr_url` from the state file, or from the earlier repo's `worker_status`.

If an earlier PR is not merged yet, do not merge. Keep the watch and check the order again on each wake-up. If an earlier PR is `CLOSED`, do not merge. Stop and ask the user. If `gh` fails, do not merge and check again on the next wake-up.

## Status file

Update your `worker_status` (`<dwork>/workers/<name>.status.md`) after each step and before each stop. Change only these fields: `status`, `pr_url`, `watch`, `merge_sha`, `report`, `reason`, `updated`. Keep the other fields.

## Steps

1. **Read the inputs.** Read only the frontmatter of the state file (`ticket`, `spec`, `auto_merge`, `overrides`, and your repo item) and of your `worker_status` (`branch`, `worktree`, `cook_work`, `review`, `status`, `pr_url`). Work in `worktree` if it is set, else in `path`.
   - `<dwork>/workers/go` does not exist: tell the user in this tab that the orchestrator did not release the PRs yet, and stop. Do not commit.
   - The repo is not on `branch`: set `status: waiting-user` with the reason, and ask the user in this tab.
   - `status: done` and `watch` is `merged` or `closed`: go to step 5.
   - `pr_url` is set: go to step 3.
   - Else: go to step 2.
2. **Open the PR.** Use the `create-pr` skill yourself (not in a subagent), with:
   - `$target_branch`: the `base` of this repo.
   - `$jira_ticket`: the ticket.
   - `$requirement`: the spec file path. Do not fetch JIRA again. Multi-repo only: this PR covers only the task groups of this repo.
   - `$watch`: `false`. Step 3 watches the PR.
   - `$test_results`: the test result files in `cook_work` (and the screenshots in `cook_work/visual/` as image evidence, after masking). Use them. Do not run the tests again, unless you can add a real test result.
   - Multi-repo only: add a `**Related PRs:**` line under the JIRA ticket line, with the other repo names. The orchestrator adds the links.

   Set `pr_url` and `status: pr-open`. If create-pr is blocked (rebase conflict, push rejected, `gh` fails), set `status: waiting-user` with the reason, and ask the user in this tab.

3. **Watch the PR until it is merged.** Set `status: watching`. Do step 9 of `create-pr` with `$pr_url`, `$auto_merge: false`, and the spec file as the requirement, with this change: **ready to merge does not end the watch.**
   - When 9.7 finds the PR ready to merge: set `status: ready` and `watch: mergeable`.
     - `auto_merge: true` and the merge order allows it: merge the PR with create-pr 9.7.1. Then the watch ends at `MERGED`.
     - `auto_merge: true` and an earlier repo is not merged yet: tell the user in this tab that the PR waits for the earlier PRs. Start the watcher (9.2) again and check the order on each wake-up.
     - `auto_merge: false`: tell the user in this tab that the PR is ready, the link, and to merge it. Do not merge. Then start the watcher (9.2) again and continue.
   - On each wake-up, do 9.3 again. A new comment, a failed check, or a conflict: set `status: watching` and handle it (9.4–9.6). When the PR is ready again, set `status: ready`.
   - The watch ends when the PR `state` is `MERGED` or `CLOSED`, or at the time limit of 9.7 (7 days after the PR is open). Set `watch` (`merged`, `closed`, or `timeout`). For `merged`, set `merge_sha` (`gh pr view <pr> --json mergeCommit -q .mergeCommit.oid`). Stop the watcher and the fallback wake-up. For `merged` or `closed`, delete `notes/pr-watch/<pr_number>.json`.
   - When step 9 stops to ask, set `status: waiting-user`, then ask in this tab.
   - The orchestrator edits only the PR body (Phase 4). Do not change the `**Related PRs:**` line after it has links.
   - A fix that needs a change in another repo is a contract change: add an entry to `<dwork>/cross-repo.md` (`## <date> <your repo>: <title>`, what is wrong, the proposed change, `status: open`). Do not change the other repo.
4. **Report to the orchestrator.** Write `<dwork>/workers/<name>.report.md`. Keep it short (30 lines or less) and mask secrets:
   - PR link, `watch` result, and merge commit SHA (if merged).
   - What changed, test results, and review findings (fixed / skipped). Take them from the `## Resolution` sections and the test result summaries in `cook_work`.
   - PR comments with the verdict of each, fixes pushed after the PR opened, and conflicts fixed.
   - Open items and follow-ups.

   Then set `report` to its path, and `status: done`. Write the status file last: the orchestrator reads `status: done` as the signal that the report is complete. If the report cannot be written, set `status: done` with the reason in `reason`. This is a soft failure.

5. **Close this session.** Only if `watch` is `merged` or `closed`. For `timeout`, keep the tab open, and tell the user in this tab the PR status and what blocks it.
   1. Tell the user in this tab, in one line: the PR is merged (or closed), the report path, and that this tab closes now.
   2. Close your own pane. This ends this session, so it must be the last action:

      | Pane        | Command                                       |
      | ----------- | --------------------------------------------- |
      | `REX_BLOCK` | `rex block close "$REX_BLOCK"`                |
      | `TMUX_PANE` | `tmux kill-pane -t "$TMUX_PANE"`              |
      | Neither set | Do not close. Tell the user to close the tab. |

   If the close command fails, this is a soft failure. Tell the user to close the tab. The status file is already `done`, so the orchestrator is not blocked.

## Failure handling

| Failure                                             | Action                                                                                  |
| --------------------------------------------------- | --------------------------------------------------------------------------------------- |
| No go file                                          | Hard stop. Tell the user. Do not commit.                                                |
| Rebase conflict, push rejected, `gh` fails          | Set `status: waiting-user` with the reason. Ask in this tab.                            |
| Unclear comment, failed fix, conflict, failed check | Stop and ask (create-pr 9.8). Set `status: waiting-user`.                               |
| Merge fails 3 times, or no merge method allowed     | Stop and ask (create-pr 9.8).                                                           |
| An earlier PR in the merge order is closed          | Do not merge. Stop and ask the user.                                                    |
| Report file cannot be written                       | Soft. Set `status: done` with the reason.                                               |
| Watch ends at the time limit                        | Soft. Write the report, set `status: done`, and keep the tab open. Tell the user why.   |
| Tab cannot close                                    | Soft. Tell the user to close the tab.                                                   |
