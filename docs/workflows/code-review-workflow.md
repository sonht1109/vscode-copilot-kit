# Code Review Workflow

## Overview
Review code for requirement gaps, bugs, breaking changes, and cross-service impact before commit or merge.

Both commands use the `code-review-ocr` skill. It reviews each file with [open-code-review](https://github.com/alibaba/open-code-review) (OCR), checks the diff against the requirement, and checks which sibling services use the changed endpoints, fields, events, and columns.

## Prerequisite
- Atlassian MCP Server (to read linked Jira tickets)
- `ocr` CLI. If it does not run, the skill uses `npx -y -p @alibaba-group/open-code-review ocr`.
- The other service repos cloned next to the repo under review (for the cross-service check)

## Example Workflows

### 1. Self Review
```bash
# Review local changes that are not committed
/code-review-ocr review my local changes in account-api against IMP-1234

# Review a commit or a branch range
/code-review-ocr review account-api from origin/develop to HEAD
```
*Finds issues before you open a PR.*

### 2. Team Review
```bash
# Review teammate's PR
/review-pr-ocr <PR_URL>
# Address feedback as needed
```
*Writes the report to `notes/review/<PR_number>-code-review-feedback.md`. It never posts to the PR.*

## Commands
- `/code-review-ocr` – Review local changes, a commit, or a branch range
- `/review-pr-ocr <PR_URL>` – Review a pull request

---
See also: [Feature Workflow](./feature-implement-workflow.md) | [Pull Request Workflow](./pull-request-workflow.md)
