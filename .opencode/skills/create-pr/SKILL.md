---
name: "create-pr"
description: "Create a pull request for the changes made in the codebase. User has to provide a target branch for the PR. Also user may provide related JIRA ticket. JIRA ticket may start with IMP- or IOS-. If user provides JIRA ticket, include it in the PR title and description."
---

## Arguments

- $target_branch: The target branch for the PR. If not provided, use `develop`
- $requirement: (optional) The requirement or context for the PR. If provided, no need to analyze JIRA ticket to get requirement.
- $jira_ticket: (optional) The related JIRA ticket. If provided, it may start with IMP- or IOS-. If user doenst not provide, check current branch name, it might have.
- $test_results: (optional) Paths to test result files from an earlier step (for example from `cook`). If provided, use them as the test evidence. Do not run the same tests again.
- $watch: (optional) `true` or `false`. Default `true`. If `true`, do step 9 after the PR is created. If `false`, stop after step 8.
- $pr_url: (optional) The URL of a PR that already exists. If provided, do only step 9 for this PR (watch mode). Skip steps 1 to 8.
- $auto_merge: (optional) `true` or `false`. Default `true`. If `true`, step 9 merges the PR and deletes the branch when the PR is ready. It uses "squash and merge" if the repo allows it. Else it uses a different method that the repo allows (9.7.1). If `false`, step 9 stops at ready to merge and asks the user to merge.

## Core Guidelines

1. Extract code changes
2. Get JIRA ticket detail to understand what the changes are about (if provided)
3. Commit any uncommitted changes
4. Rebase the branch onto the target branch
5. Push the rebased branch to remote
6. Prepare PR title and description
7. Create the Pull Request
8. Provide PR link to the user
9. Watch the PR: assess and fix review comments, fix failed checks and conflicts, until the PR is mergeable and all review threads are resolved. Then merge it (squash if allowed), delete the branch, and tell the user (if `$auto_merge` is `true`).

## Detailed steps

### 1. Extract code changes

Analyze the most recent code changes made in the repository.

1.1. Stage all changes:

```bash
git add -A -- . ':(exclude)notes/' && \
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

If requirement is provided, use it to understand the context of the changes. Otherwise, try to extract JIRA ticket from current branch name. If JIRA tickets is found, delegate to a subagent that uses the `jira-ticket-analysis` skill to get ticket details. If you cannot start a subagent, load the skill and do it yourself. Provide argument to the agent:

- **JIRA_ticket**: The JIRA ticket ID.

**_IMPORTANT_** Tell the agent not to fetch any linked documents.

### 3. Commit any uncommitted changes

If there are any uncommitted changes in the working directory, use the #tool:execute to commit those changes before creating the PR. Run command:

```bash
git add -A -- . ':(exclude)notes/' && git commit -m "<commit_message>"
```

Do not commit files under `notes/`. They are agent work files (specs, reports).

### 4. Rebase the branch onto the target branch

Use the #tool:execute to rebase the current branch onto the target branch provided by the user. If the user did not provide a target branch, use `develop` as the default target.

```bash
git fetch origin && git rebase origin/<target_branch>
```

If the rebase has a conflict, fix it as in "Fix a rebase conflict" (9.6).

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

If `$test_results` is provided, take the evidence from those files first. Run a test yourself only to add a real test result that the files do not have.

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

After creating the pull request, provide the link to the user along with a brief summary of the changes made in the PR. Then go to step 9. Tell the user that you will watch the PR for comments and checks.

### 9. Watch the PR until it is ready to merge

Skip this step if `$watch` is `false`.

A call of this skill is a clear request from the user to commit, push, fix conflicts, and reply to review threads on this PR in this step. If `$auto_merge` is `true`, it is also a clear request to merge the PR with a method that the repo allows (squash first) and delete its branch when the PR is ready (9.7). If `$auto_merge` is `false`, never merge the PR. Do not approve it. Do not change its base branch, title, or reviewers. Never bypass branch protection (no `--admin`).

#### 9.1. Prepare

1. Get the PR number, owner, and repo:

```bash
gh pr view <pr> --json number,url,headRefName,baseRefName,state -q '.'
gh repo view --json owner,name -q '.owner.login + "/" + .name'
gh api user -q .login
```

2. Make sure that the current branch is the PR head branch (`headRefName`). If not, stop and tell the user. Do not switch branches without approval.
3. Get the requirement. Use `$requirement` or the JIRA details from step 2. In watch mode (`$pr_url`), read the PR body ("Business Requirements"). If the body has a JIRA ticket, get its details as in step 2.
4. Open the state file `notes/pr-watch/<pr_number>.json`. Make it if it does not exist:

```json
{
  "handled": { "<comment_id>": "fixed|rejected|asked" },
  "tries": { "<comment_id>": 0 },
  "ci_reruns": {},
  "last_sig": ""
}
```

Use it to skip comments that are already handled. Do not commit it (`notes/` is not committed).

#### 9.2. Wait for a change

Use the same wait method as the Claude Code `/ship` and `/steward` commands. Do not poll in the foreground. Start a background watcher that ends when the PR changes. The tool wakes you when it ends.

The watcher polls the PR every 60 seconds and prints one line when the PR changes:

```bash
pr=<pr_number>; owner=<owner>; repo=<repo>; prev='<last_sig>'
while :; do
  sig=$(gh pr view $pr --json state,mergeable,mergeStateStatus,reviewDecision,headRefOid,comments,reviews,statusCheckRollup \
    -q '[.state,.mergeable,.mergeStateStatus,(.reviewDecision // ""),.headRefOid,(.comments|length),(.reviews|length),([.statusCheckRollup[]?|(.conclusion // .status // .state // "")]|join(","))]|join("|")')
  open=$(gh api graphql -F owner=$owner -F repo=$repo -F n=$pr -f query='
    query($owner:String!,$repo:String!,$n:Int!){repository(owner:$owner,name:$repo){pullRequest(number:$n){
      reviewThreads(first:100){nodes{isResolved}}}}}' \
    -q '[.data.repository.pullRequest.reviewThreads.nodes[]|select(.isResolved|not)]|length')
  [ -n "$sig" ] && [ -n "$open" ] && sig="$sig|$open"
  [ -n "$sig" ] && [ "$sig" != "$prev" ] && { echo "CHANGED $sig"; exit 0; }
  sleep 60
done
```

The last field of `sig` is the number of unresolved review threads. Then a reviewer who resolves a thread also wakes you.

How to run it:

- **Claude Code**: run the watcher with `Monitor` (or `Bash` with `run_in_background`). You are woken when it prints `CHANGED`. Also set a fallback wake-up with `ScheduleWakeup` (1800 seconds) in case the watcher stops with no output. On each wake-up, check that the watcher still runs. If not, start it again.
- **Other tools** (no background feature): run the same loop in the shell with an end time of 5 minutes (`end=$((SECONDS+300))` and `while [ $SECONDS -lt $end ]`). Then run it again.

Rules:

- On the first run, do 9.3 at once. Do not wait. Comments can already exist.
- Save `sig` as `last_sig` in the state file.
- After each wake-up, give the user a one-line status (checks, review decision, open threads).
- Stop the watcher before you push. Start a new one after the push, with the new `last_sig`.

#### 9.3. Read the PR status

```bash
gh pr view <pr> --json state,mergeable,mergeStateStatus,reviewDecision,statusCheckRollup
```

Get the unresolved review threads:

```bash
gh api graphql -F owner=<owner> -F repo=<repo> -F n=<pr_number> -f query='
query($owner:String!,$repo:String!,$n:Int!){repository(owner:$owner,name:$repo){pullRequest(number:$n){
  reviewThreads(first:100){nodes{id isResolved isOutdated path line
    comments(first:50){nodes{databaseId author{login} body url createdAt}}}}}}}'
```

Get the general comments and the review bodies:

```bash
gh api repos/<owner>/<repo>/issues/<pr_number>/comments --paginate -q '.[] | {id, user: .user.login, body, html_url}'
gh api repos/<owner>/<repo>/pulls/<pr_number>/reviews --paginate -q '.[] | select(.body != "") | {id, user: .user.login, state, body}'
```

A comment is **new** if all of these are true:

- Its ID is not in `handled`.
- Its author is not you (the `gh api user` login).
- It is in an unresolved thread, or it is a general comment or review body that asks for a change or asks a question.

Skip bot comments that only report status (for example coverage summaries, deploy previews, CI bots). Assess review bots (for example Copilot or CodeRabbit) like a person.

Then go to 9.4 for new comments, 9.6 for failed checks, and 9.7 for the exit check.

#### 9.4. Assess each new comment

Assess each comment from facts. **Do not guess.** Use two sources:

- **Requirement**: the requirement from 9.1. Is the comment in the scope of the requirement? Does it agree with it?
- **Implementation**: the real code. Read the file and line of the comment, the code around it, and the callers. Check the claim: run a related test, a type check, or a small command if this helps. Read the library docs if the claim is about a library API.

Give each comment one verdict:

| Verdict        | When                                                                                                 | Action                                                                  |
| -------------- | ---------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------- |
| `valid`        | The code shows the problem, and the fix agrees with the requirement.                                 | Fix it (9.5).                                                           |
| `invalid`      | The code or the requirement shows that the claim is wrong, or the change is already done.            | Do not change code. Reply with the evidence (file:line, requirement).   |
| `out-of-scope` | The claim may be true, but the fix is not in the requirement (new feature, wide refactor).           | Do not change code. Reply that it is out of scope. Suggest a follow-up. |
| `unclear`      | You cannot prove or disprove it, the comment is not clear, or it needs a product or design decision. | Do not change code. Stop and ask the user (9.8).                        |

If the evidence is not strong, the verdict is `unclear`. Do not pick `valid` or `invalid` to keep the loop going.

#### 9.5. Fix, commit, and push

1. Before the first code fix of this watch, load the `developer` skill with the skill tool (Claude Code: `Skill`, OpenCode: `skill`). Read the references that match the code you fix. Then fix all `valid` comments of this round together. Change only what the comment needs. Do not make a fix that breaks a rule of the skill.
2. Run the tests and lint only for the edited files. Never run the whole suite.
3. If a test fails, fix it. After 3 failed tries for the same comment, stop and tell the user (9.8). Add 1 to `tries` for the comment each round.
4. Commit with the commit message format of step 3 (use the `git` skill). Do not commit `notes/`:

```bash
git add -A -- . ':(exclude)notes/' && git commit -m "<commit_message>" && git push origin HEAD
```

5. If the push is rejected, run `git fetch origin` and `git rebase origin/<head_branch>`, then push again. If there is a conflict, run `git rebase --abort`. Stop and tell the user (9.8).
6. Reply in each thread. Use short, plain sentences. No emoji. Mask secrets.
   - `valid`: `Fixed in <short_sha>: <what changed>.`
   - `invalid` / `out-of-scope`: the reason and the evidence.

```bash
gh api repos/<owner>/<repo>/pulls/<pr_number>/comments/<comment_id>/replies -f body='<reply>'
# For a general comment or review body:
gh pr comment <pr> --body '<reply>'
```

7. Resolve a thread only if you fixed it (`valid`). Leave `invalid` and `out-of-scope` threads open for the reviewer.

```bash
gh api graphql -F id=<thread_id> -f query='mutation($id:ID!){resolveReviewThread(input:{threadId:$id}){thread{isResolved}}}'
```

8. Write the verdict of each comment into `handled`. Go back to 9.2.

If a reply or resolve call fails, this is a soft failure. Log it, tell the user in the next status line, and continue.

#### 9.6. Failed checks and conflicts

- **Failed check**: read the failed log (`gh run view <run_id> --log-failed`, cut long logs). Assess it like a comment:
  - The change causes it: fix it as in 9.5.
  - A flaky test or an infra error (timeout, network, runner): run it again one time (`gh run rerun <run_id> --failed`). Save it in `ci_reruns`. If it fails again, stop and tell the user (9.8).
  - Not related to the change, and not flaky (for example the base branch is broken): stop and tell the user (9.8).
- **Pending check**: wait (9.2).
- **Conflict** (`mergeable: CONFLICTING`, or `mergeStateStatus: BEHIND` when the branch must be up to date): stop the watcher. Rebase onto the target branch as in step 4. If the rebase has a conflict, fix it (see below). Then run the related tests and lint, and push:

```bash
git push --force-with-lease origin HEAD
```

  Tell the user in the next status line that you rebased, and which files had a conflict. Start the watcher again (9.2).

##### Fix a rebase conflict

1. List the conflicted files: `git diff --name-only --diff-filter=U`.
2. For each file, read both sides and the base. Find what each side changed: `git log -p origin/<target_branch> -- <file>` for the target side, and the PR commit for our side.
3. Keep the intent of both sides. Keep the changes from the target branch, and apply the PR change on top of them. Do not drop a change from either side to make the conflict go away.
4. Remove all conflict markers. Check with `git diff --check` and `grep -rn '^<<<<<<<\|^>>>>>>>' <files>`.
5. For a lock file (`yarn.lock`, `package-lock.json`, `go.sum`), take the target side, then run the install command again to update it.
6. Run `git add <files>` and `GIT_EDITOR=true git rebase --continue`. Do the same for each commit that has a conflict.
7. Run the type check, the tests, and the lint for the conflicted files and the PR files. If they fail because of the merge, fix them in the same way (max 3 tries).

Stop and ask the user (9.8) if one of these is true. Run `git rebase --abort` first:

- The two sides change the same logic in different ways, and the requirement does not tell which one is correct.
- The fix needs a product or design decision.
- The tests still fail after 3 tries.

#### 9.7. Exit check

Stop the loop and the watcher, and tell the user, when one of these is true:

- **Ready to merge**: all of these are true:
  - `state: OPEN`, `mergeable: MERGEABLE`, and `mergeStateStatus: CLEAN` (or `UNSTABLE`, where only checks that are not required fail).
  - `reviewDecision` is `APPROVED` or empty.
  - All review threads are resolved (no thread with `isResolved: false` in 9.3).
  - No new comment is open.

  If `$auto_merge` is `false`: tell the user that the PR is ready to merge, the link, and a short list of comments with the verdict of each. Ask the user to merge it. If `UNSTABLE`, name the failed checks.

  If `$auto_merge` is `true`: merge the PR (9.7.1).

- **Merged or closed** by someone else: tell the user. Stop.
- **Time limit**: 7 days with no ready-to-merge state (the same limit as `/ship`). Tell the user the current status and what blocks it.

Keep waiting (9.2) in these cases:

- `mergeStateStatus` is `BLOCKED` only because a review is required.
- `reviewDecision` is `REVIEW_REQUIRED` or `CHANGES_REQUESTED`, and all comments are handled.
- Threads are still open after your reply (`invalid` or `out-of-scope`). The reviewer must reply or resolve them. A reply from the reviewer is a new comment: assess it (9.4).

##### 9.7.1. Merge

1. Do not merge if `mergeStateStatus` is `UNSTABLE`. A failed check must be fixed first (9.6). If the failed check is not related to the change, stop and ask the user (9.8).
2. Find the merge methods that the base branch allows. Read three sources:

```bash
# Repo settings
gh repo view --json squashMergeAllowed,mergeCommitAllowed,rebaseMergeAllowed -q '.'
# Ruleset rules on the base branch
gh api repos/<owner>/<repo>/rules/branches/<base_branch> \
  -q '[.[] | select(.type=="pull_request" or .type=="merge_queue" or .type=="required_linear_history") | {type, parameters}]'
# Merge queue and classic branch protection
gh api graphql -F owner=<owner> -F repo=<repo> -F n=<pr_number> -f query='
query($owner:String!,$repo:String!,$n:Int!){repository(owner:$owner,name:$repo){pullRequest(number:$n){
  isMergeQueueEnabled baseRef{branchProtectionRule{requiresLinearHistory}}}}}'
```

   Make the list of allowed methods:

   - Start with the methods that are `true` in the repo settings: `squash`, `merge`, `rebase`.
   - If a `pull_request` rule has `allowed_merge_methods`, keep only the methods in that list. If more than one rule has it, keep only the methods that are in all lists.
   - If a `required_linear_history` rule exists, or `requiresLinearHistory` is `true`, remove `merge`.

   If a ruleset or a GraphQL call fails (for example 403 or 404), this is a soft failure. Use the sources that worked.

3. Pick the method:

   - **Merge queue** (`isMergeQueueEnabled` is `true`, or a `merge_queue` rule exists): do not pick a method. The queue uses its own `merge_method`. Go to step 4 with no method flag.
   - Else pick the first allowed method in this order: `squash`, `merge`, `rebase`.
   - If no method is allowed, stop and ask the user (9.8).

4. Merge and delete the branch.

   | Method      | Command                                                                                     |
   | ----------- | ------------------------------------------------------------------------------------------- |
   | squash      | `gh pr merge <pr> --squash --delete-branch --subject "<pr_title> (#<pr_number>)"`           |
   | merge       | `gh pr merge <pr> --merge --delete-branch`                                                  |
   | rebase      | `gh pr merge <pr> --rebase --delete-branch`                                                 |
   | merge queue | `gh pr merge <pr>` (adds the PR to the queue, or turns on auto-merge if checks are not done) |

   If the command fails with an error that says the method is not allowed, remove that method from the list and go back to step 3. Do not count this as a failed merge.

5. Check the result:

```bash
gh pr view <pr> --json state,mergedAt,mergeCommit -q '.'
git ls-remote --heads origin <head_branch>
```

   - `state` must be `MERGED`. For a merge queue, the PR stays `OPEN` while it is in the queue. Wait with the watcher (9.2) until the state is `MERGED`. If the queue removes the PR (for example a check fails in the merge group), read the status again (9.3).
   - If the merge fails for another reason (for example a new commit on the base branch, or a required check is not done), go back to 9.3 and read the status again. After 3 failed merges, stop and ask the user (9.8).
   - When the state is `MERGED` and the remote branch still exists, delete it: `git push origin --delete <head_branch>`. If this fails, this is a soft failure. Tell the user.
   - `--delete-branch` also deletes the local branch and checks out the base branch. For a merge queue, or if the local delete fails (for example in a worktree, or with uncommitted files), the local branch is left. This is a soft failure. Delete it with `git branch -D <head_branch>` only if it is not checked out. Else tell the user which local branch is left.

6. Delete the state file `notes/pr-watch/<pr_number>.json`.
7. Tell the user:
   - The PR is merged. Give the link, the merge method (or "merge queue"), and the merge commit SHA.
   - If the method is not `squash`, say why (for example "squash merge is not allowed by a ruleset").
   - The branch is deleted (remote and local), or which one is left.
   - A short list of comments with the verdict of each.
   - Conflicts that you fixed, if any.

#### 9.8. Stop and ask

Stop the loop and ask the user when:

- A comment is `unclear`.
- A fix fails 3 times.
- A rebase conflict cannot be fixed with confidence (see "Fix a rebase conflict"), or a push fails after a rebase.
- A merge fails 3 times, or the base branch allows no merge method.
- A check fails again after a rerun, or fails for a reason not related to the change.
- `gh` fails 3 times in a row (auth, network, rate limit).

Give the user: the PR link, the problem, the comment links, your evidence, and the options. Save the state file first. When the user answers, continue at 9.2 with the same state file (call this skill with `$pr_url`).

## Tips

- Load and use `/git` skills to perform git operations.
- If there is an issue that you cannot fix during the process, inform the user with clear instructions on how to resolve the issue manually.
- Merge only in 9.7.1, only with a method that the repo allows, and only when `$auto_merge` is `true` and the PR is ready. Never merge with `--admin`.
- If tools are not found, inform the user about the missing tools and suggest adding them to the repository instead of suggesting alternative tools.
