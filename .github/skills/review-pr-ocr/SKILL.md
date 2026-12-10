---
name: "review-pr-ocr"
description: "Review pull requests to ensure they meet business requirements and coding conventions, including breaking changes and cross-service impact. For more than one PR, start one session per PR, each in the local clone of its repo."
---

## Arguments

- **PR_link**: URL of the pull request to review. The PR describes the proposed code changes and the requirements they address. The user can give more than one link. Then do `Multiple PRs` below.
- **Report path** (optional): where to save the report. Default: `<cwd>/notes/review/<PR_number>-code-review-feedback.md`.

## Multiple PRs

If the user gives two or more PR links, do not review them in this session. Start one Claude session per PR in a new terminal tab. Each session reviews one PR in the local clone of the PR repo. This session only starts the sessions and collects the results. One small context per PR gives a better review than one large context for all PRs.

`<skill>` is the absolute base folder of this skill. `<home>` is the cwd of this session.

1. **Find the terminal tool (`mux`).**

   | Case                                                             | `mux` |
   | ---------------------------------------------------------------- | ----- |
   | `claude` is not on `PATH` (`command -v claude`)                  | none  |
   | `REX_BLOCK` is set and `rex whoami --json` works                 | rex   |
   | Else `TMUX` is set and `tmux display -p '#{session_name}'` works | tmux  |
   | Else                                                             | none  |

   If `mux` is none, tell the user why in one line. Then review the PRs one at a time in this session with `Steps`. This is a soft failure.

2. **Find the local clone of each PR repo.** Get `<owner>/<repo>` and `<PR_number>` from the link. Look at the cwd repo, then at each sibling folder of it (the folders in the parent folder of the cwd repo). A folder is the clone if `git -C <dir> remote get-url origin` contains `<owner>/<repo>`. If no folder matches, use `<home>` and set the clone to `none`. The session then reviews from `gh pr diff` (Steps, step 2). This is a soft failure.

3. **Start one session per PR.** Start each session without focus, in the clone folder (or `<home>` if the clone is `none`). Two PRs of the same repo can use the same clone, because the review does not checkout.
   - Tab name: `review-<repo>-<PR_number>`.
   - Report path: `<home>/notes/review/<repo>-<PR_number>-code-review-feedback.md`.
   - Prompt: `Read <skill>/SKILL.md and do it for one PR: <PR_link>. Local clone: <clone folder or none>. Report path: <report path>.` Give the skill by its absolute path, because the kit skills are not global in other repos.

   | `mux` | Command                                                                                     | Save as `pane`      |
   | ----- | ------------------------------------------------------------------------------------------- | ------------------- |
   | rex   | `rex window new <tab> -c <dir> --focus=false --json -- zsh -ic 'claude "<prompt>"'`         | `.block_ids[0]`     |
   | tmux  | `tmux new-window -d -P -F '#{pane_id}' -n <tab> -c <dir> "zsh -ic \"claude '<prompt>'\""` | the printed pane ID |

   Start `claude` through an interactive zsh (`zsh -ic`). Then `~/.zshrc` runs and the session gets `GH_TOKEN` and the other env of the user's terminal. If a start fails, retry once. If it fails again, review that PR in this session after the other sessions start. This is a soft failure.

4. **Tell the user** the tab names, and that each tab can ask for permission. The tabs stay open after the review, so the user can ask for follow-up work there (for example "fix C1").

5. **Wait.** Run a background poll (every 60 s) that ends when each report file exists or its pane is gone (rex: `rex block inspect <pane>` fails; tmux: the ID is not in `tmux list-panes -a -F '#{pane_id}'`). Give the user a short progress line about every 5 minutes.

6. **Summarize.** For each PR, give the PR link, the report path, the overall assessment, and the number of `C` and `M` issues. Read only these parts of each report. If a pane is gone and its report does not exist, tell the user, and offer to review that PR again in a new session or in this session.

## Steps

1. **Understand the requirements**: Read the PR description and any linked tickets to learn the context and goals of the change. If a Jira ticket is linked, use the `jira-ticket-analysis` skill to analyze it.

2. **Get the PR ref**: Get the base branch with `gh pr view <PR_number> --repo <owner>/<repo> --json baseRefName`. In the local clone of the PR repo, run `git fetch origin <base-branch> +pull/<PR_number>/head:pr-<PR_number>`, so that `origin/<base-branch>` is up to date. Do not checkout or switch branches. If the fetch fails on a git lock (another review session can fetch in the same clone), wait 10 s and retry once. If the repo is not cloned locally, say so in the report, and review the diff from `gh pr diff` without OCR.

3. **Review the code changes**: Use the `code-review-ocr` skill with:
   - repo: the local clone of the PR repo
   - diff target: range `--from origin/<base-branch> --to pr-<PR_number>`
   - requirement: the result of step 1
   - output path: a temp file in the scratchpad

4. **Report feedback**: Convert the findings from step 3 to the format in `Output Format` below:
   - critical → `C` issues
   - major → `M` issues
   - minor and nit → leave out

   Keep the `(breaking)` and `(cross-service: <service>)` tags, the `Impact Checked` table, and the deploy-order line. Save the report to the report path (see `Arguments`). Never post comments to the PR directly.

## Output Format

Label each issue with a severity prefix and a number: `C1`, `C2`, ... for critical issues, and `M1`, `M2`, ... for medium issues. Restart the number in each section. Use the label as the issue heading so the user can refer to an issue by its label (e.g. "fix C1 and M2").

```markdown
### Overall Assessment

[Summary of overall assessment. No more than 3 sentences.]

### ❌ Critical Issues

C1. [Issue title] (breaking)

- File: [File path and line]
- Description: [Terse fragment naming the defect only. Max ~30 words]
- Suggested fix: [Fix or code snippet]

C2. ...

### ⚠️ Medium Issues

M1. [Issue title] (cross-service: <service>)

- File: [File path and line]
- Description: [Terse fragment naming the defect only. Max ~30 words]
- Suggested fix: [Fix or code snippet]

M2. ...

### 🔗 Impact Checked

| Touched item                                   | Consumers found (service: file)  | Verdict                  |
| ---------------------------------------------- | -------------------------------- | ------------------------ |
| [endpoint / field / column / event / constant] | [service: path, or "none found"] | [safe / see C1 / see M2] |

Deploy order: [required order, or "no order needed"]
```
