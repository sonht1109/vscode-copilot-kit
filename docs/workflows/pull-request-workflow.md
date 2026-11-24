# Pull Request Workflow

## Overview
Create, review, and merge pull requests with ease.

## Prerequisite
- GitHub repo with changes
- Target branch (e.g. develop, main)

## Example Workflows

```bash
# Create a PR (auto-commit if needed)
/create-pr develop IMP-1234

# Review a PR
/review-pr-ocr <PR_URL>
```

## Commands
- `/create-pr <branch> <JIRA_ticket>` – Create PR
- `/review-pr-ocr <PR_URL>` – Review PR (see [Code Review Workflow](./code-review-workflow.md))

---
See also: [Feature Workflow](./feature-implement-workflow.md) | [Code Review Workflow](./code-review-workflow.md)
