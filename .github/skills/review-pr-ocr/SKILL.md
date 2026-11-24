---
name: "review-pr-ocr"
description: "Review pull requests to ensure they meet business requirements and coding conventions, including breaking changes and cross-service impact."
---

## Arguments

- **PR_link**: URL of the pull request to review. The PR describes the proposed code changes and the requirements they address.

## Steps

1. **Understand the requirements**: Read the PR description and any linked tickets to learn the context and goals of the change. If a Jira ticket is linked, use the `jira-ticket-analysis` skill to analyze it.

2. **Get the PR ref**: Get the base branch with `gh pr view <PR_number> --repo <owner>/<repo> --json baseRefName`. In the local clone of the PR repo, run `git fetch origin <base-branch> +pull/<PR_number>/head:pr-<PR_number>`, so that `origin/<base-branch>` is up to date. Do not checkout or switch branches. If the repo is not cloned locally, say so in the report, and review the diff from `gh pr diff` without OCR.

3. **Review the code changes**: Use the `code-review-ocr` skill with:
   - repo: the local clone of the PR repo
   - diff target: range `--from origin/<base-branch> --to pr-<PR_number>`
   - requirement: the result of step 1
   - output path: a temp file in the scratchpad

4. **Report feedback**: Convert the findings from step 3 to the format in `Output Format` below:
   - critical → `C` issues
   - major → `M` issues
   - minor and nit → leave out

   Keep the `(breaking)` and `(cross-service: <service>)` tags, the `Impact Checked` table, and the deploy-order line. Save the report to `<cwd>/notes/review/<PR_number>-code-review-feedback.md`. Never post comments to the PR directly.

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
