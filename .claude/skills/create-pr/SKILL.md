---
name: "create-pr"
description: "Create a pull request for the changes made in the codebase. User has to provide a target branch for the PR. Also user may provide related JIRA ticket. JIRA ticket may start with IMP- or IOS-. If user provides JIRA ticket, include it in the PR title and description."
---

## Arguments

- $target_branch: The target branch for the PR. If not provided, use `develop`
- $requirement: (optional) The requirement or context for the PR. If provided, no need to analyze JIRA ticket to get requirement.
- $jira_ticket: (optional) The related JIRA ticket. If provided, it may start with IMP- or IOS-. If user doenst not provide, check current branch name, it might have.

## Core Guidelines

1. Extract code changes
2. Get JIRA ticket detail to understand what the changes are about (if provided)
3. Commit any uncommitted changes
4. Rebase the branch onto the target branch
5. Push the rebased branch to remote
6. Prepare PR title and description
7. Create the Pull Request
8. Provide PR link to the user

## Detailed steps

### 1. Extract code changes

Analyze the most recent code changes made in the repository.

1.1. Stage all changes:

```bash
git add -A && \
echo "=== STAGED FILES ===" && \
git diff --cached --stat && \
echo "=== METRICS ===" && \
git diff --cached --shortstat | awk '{ins=$4; del=$6; print "LINES:"(ins+del)}' && \
git diff --cached --name-only | awk 'END {print "FILES:"NR}'
```

1.2. Get context of all code changes:

```bash
git diff --cached -U5 | head -500
```

If there is no current changes, retrieve by comparing target_branch and HEAD:

```bash
git diff <target_branch>..HEAD | head -500
```

1.3. Summarize the key changes made in the codebase.

### 2. Understand requirements

If requirement is provided, use it to understand the context of the changes. Otherwise, try to extract JIRA ticket from current branch name. If JIRA tickets is found, delegate to `jira-ticket-analyzer` agent to get ticket details. Provide argument to the agent:

- **JIRA_ticket**: The JIRA ticket ID.

**_IMPORTANT_** Tell the agent not to fetch any linked documents.

### 3. Commit any uncommitted changes

If there are any uncommitted changes in the working directory, use the #tool:execute to commit those changes before creating the PR. Run command:

```bash
git add . && git commit -m "<commit_message>"
```

### 4. Rebase the branch onto the target branch

Use the #tool:execute to rebase the current branch onto the target branch provided by the user. If the user did not provide a target branch, use `develop` as the default target.

```bash
git fetch origin && git rebase origin/<target_branch>
```

### 5. Push the rebased branch to remote

Use the #tool:execute to push the rebased branch to the remote repository.

```bash
git push origin HEAD
```

### 6. Prepare PR title and description

Prepare a PR title and description using the following guidelines:

- PR title format: the commit message format used in step 3.
- PR description MUST follow the template below. Fill in the relevant sections based on the code changes and JIRA ticket details (if provided). For example:

```md
# Description

**JIRA Ticket:** [<JIRA_ticket?>](https://<org>.atlassian.net/browse/<JIRA_ticket?>)]

**Related Documentations:**
<PR_desc>

## Type of change

- [<tick_1>] Bug fix (non-breaking change which fixes an issue)
- [<tick_2>] New feature/chore (non-breaking change which adds functionality)
- [<tick_3>] Breaking change (fix or feature that would cause existing functionality to not work as expected)
- [ ] This change requires a documentation update

# Test Results (if any):

<test_results>

<test_images?>

# Checklist:

- [<tick_4>] My code follows the style guidelines of this project
- [ ] I have performed a self-review of my code
- [<tick_5>] I have commented my code, particularly in hard-to-understand areas
- [ ] I have made corresponding changes to the documentation
- [<tick_6>] My changes generate no new warnings
- [<tick_7>] I have added tests that prove my fix is effective or that my feature works
- [<tick_8>] New and existing unit tests pass locally with my changes
- [ ] Any dependent changes have been merged and published in downstream modules
```

Where PR_desc is a short description of the changes made, extracted from the JIRA ticket description (if provided) and the code changes summary from step 1. PR_desc format:

```md
- 🎯 **Business Requirements**:
  <business_requirements_extracted_from_JIRA_ticket_description>
- ⚒️ **Implementation Overview**:
  <summary_of_core_changes_from_step_1>
```

**_IMPORTANT_**: Keep PR_desc as short as possible. summary_of_core_changes_from_step_1 must only cover changes that carry business/functional impact (new behavior, bug fix, API/data flow changes, logic changes). Explicitly EXCLUDE from the summary: formatting/style-only diffs, renames, comments, tests, lint fixes, and other non-functional changes — do not mention them at all, even to say they were skipped. Prefer short bullet points over paragraphs. Include a mermaid data flow diagram only if the change alters a data flow and it meaningfully aids understanding.

**_IMPORTANT_**: If changes contain API changes, include the API spec changes (path, body, request, response) as part of the Implementation Overview bullets.

Where test_results is the test evidence for this PR. See "Test results section" below. If no test result is available, remove the whole "Test Results" heading and its placeholder.

#### Test results section

Show the best evidence that the change works. Prefer real test results over unit test results.

Order of preference:

1. **Real test result** (preferred): proof from the real running system. Examples: an API call with its real response (curl or the project API test tool), a CLI run with its output, a UI flow with a screenshot, or a query that shows the real data change. Use it only if the app can run safely in a local or dev environment. Never use a production system.
2. **Unit test result** (fallback): use it if a real test is not possible, or to add to the real test result.

Rules for a real test result:

- Run the real scenario for the changed behavior. Include the happy path. Include one important error case if it is cheap to run.
- Put the request or command and the real output in a fenced code block. Add one line before it that names what you ran.
- Keep only the useful part of the output. Cut long logs.
- If the real test changes data, use test data only. Do not run it on shared or production data.
- If the real test cannot run (app does not start, missing credentials, missing tools), this is a soft failure. Use the unit test result instead.

Rules for a unit test result:

- Run only the test files related to the changed files. Never run the whole test suite.
- Use the project test command (for example `yarn test <file>` or `go test ./<pkg>/...`).
- Keep only the useful part of the output: pass/fail summary, test counts, and coverage of changed files (if available). Cut long logs.
- Put the output in a fenced code block. Add one line before it that names the command.

#### Test images (optional)

Attach images to prove the test result. Use `gh` `--attach`. This works only with `gh` version 2.99.0 or newer.

1. Check the version:

```bash
gh --version | head -1
```

2. If the version is lower than 2.99.0, skip this section. This is a soft failure. Do not stop PR creation. Do not write image links in the PR body.
3. Attach at most 3 images. Pick the images that prove the behavior best. Examples: a UI screenshot, a terminal screenshot of a CLI run, or a screenshot of a data change.
4. Save the images in a temporary folder outside the repository (for example `/tmp/pr_images/`). Never commit them.
5. In the PR body, put one image reference per image, with a short alt text:

```md
![<alt_text>](/tmp/pr_images/<file>.png)
```

6. Pass each image to `gh pr create` with `--attach '<path>#<alt_text>'` (see step 7). The CLI uploads the file and rewrites the reference in the body.
7. Mask sensitive information in each image before you attach it (see the masking rule below). If you cannot mask a value in an image, do not attach that image.
8. If no image can be made, remove `<test_images?>`. If an upload fails, the PR is still created. Tell the user which image failed.

General rules:

- If a test fails, show the failure as it is. Do not hide it. Do not tick tick_8.
- If no test can run (no test setup, missing tools, or an error), this is a soft failure. Do not stop PR creation. Remove the "Test Results" section.

**_IMPORTANT_**: Mask all sensitive information before you write test output into the PR body or attach an image. Replace each value with `***`. This covers:

- Passwords, API keys, tokens, secrets, and connection strings
- Authorization headers and cookies
- Emails, phone numbers, national IDs, bank accounts, and other personal data
- Internal hostnames, IP addresses, and account IDs

Read the final output again before you use it. If you are not sure that a value is safe, mask it.

Tick tick_1 if the PR is fixing a bug.
Tick tick_2 if the PR is adding a new feature or chore.
Tick tick_3 if the PR is introducing breaking changes.
Tick tick_4 if the code follows the style guidelines of the project. Evaluate your self code and tick it if it follows the style guidelines, otherwise leave it unticked and provide a brief explanation in the PR description about which style guideline is not followed and why.
Tick tick_5 if jsdocs/comment is added.
Tick tick_6 if the changes generate no new warnings. Use eslint to check on code changes.
Tick tick_7, tick_8 if tests are added to prove the fix is effective or the feature works.

Then write PR body into `/tmp/pr_body.md` file. Run command:

```bash
cat > /tmp/pr_body.md << EOF
<PR_body>
EOF
echo "Success"
```

If its failed to write file, write into <cwd>/notes/pr_body.md instead, but remember to delete the file after finishing PR creation.

### 7. Create the Pull Request

Run command to create PR:

```bash
gh pr create --title "<title>" --body-file /tmp/pr_body.md --base <base> --head $(git rev-parse --abbrev-ref HEAD) && echo "Success" || echo "Failed"
```

If you have test images (gh 2.99.0 or newer only), add one `--attach` flag for each image (up to 3):

```bash
gh pr create --title "<title>" --body-file /tmp/pr_body.md --base <base> --head $(git rev-parse --abbrev-ref HEAD) \
  --attach '/tmp/pr_images/<file1>.png#<alt_text_1>' \
  --attach '/tmp/pr_images/<file2>.png#<alt_text_2>' && echo "Success" || echo "Failed"
```

Where:

- **title**: The PR title you created at step 6
- **base**: The $target_branch provided by the user or `develop` if not provided
- **alt_text**: Must match the alt text in the PR body reference

Delete `/tmp/pr_images/` after the PR is created.

### 8. Provide PR link to the user

After creating the pull request, provide the link to the user along with a brief summary of the changes made in the PR.

## Tips

- Load and use `/git` skills to perform git operations.
- If there are any issue during the process (e.g., merge conflicts during rebase), inform the user with clear instructions on how to resolve the issue manually.
- If tools are not found, inform the user about the missing tools and suggest adding them to the repository instead of suggesting alternative tools.
