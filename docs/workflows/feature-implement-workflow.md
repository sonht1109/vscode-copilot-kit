# Feature Workflow

## Overview
Plan, build, and deliver new features with clarity and speed.

## Prerequisite
- JIRA ticket (recommended)
- Git repo ready

## Example Workflows

### 1. Plan a Feature
```bash
# Generate a feature plan from JIRA
/planning IMP-1234
```
*Creates a step-by-step plan for your feature. Figma links from the ticket go next to each UI story. If the ticket has no Figma link, add it to the command: `/planning IMP-1234 figma: <url>`.*

### 2. Human Review the Plan
```bash
# Open and review the generated plan file
# Edit or add details as needed
```
*Ensures the plan is clear, complete, and ready for implementation.*

### 3. Implement the Plan
```bash
# Build the feature from the plan
/cook notes/specs/IMP-1234-feature-name.spec.md
```
*Agent works in the current folder. If you are on a protected branch (`develop`, `main`, ...), it makes a feature branch from `origin/<base>`. Add `--worktree` to work in a new worktree next to the repo (`../<repo>-<branch>`). Then it follows the plan, writes code, runs tests, reviews the diff with `code-review-ocr` (breaking changes and cross-service impact), fixes the feedback, and runs tests again. For UI changes with Figma links in the plan, it also compares the running app with the Figma screenshots (needs the Figma MCP, Playwright, and a running app).*

### 4. Deliver
```bash
# Only if you used --worktree: go to the worktree that cook made
cd ../<repo>-<branch>
# Create a pull request
/create-pr develop IMP-1234
```
*Commits, pushes, and opens a PR for your feature.*

### All in One
```bash
# Spec, implement, review, and open a PR in one flow
/deliver IMP-1234 develop
```
*Runs steps 1 to 4. The plan's `### Repos` table decides single-repo or multi-repo. For multi-repo, it builds each repo in its own folder in the table order, opens one PR per repo, and links the PRs. When a PR is ready, it merges the PR in the table order. Use `--no-auto-merge` to merge by hand. Stops when it needs you (blocking questions, spec approval, failed fix loops, rebase conflicts). Answer, and it continues. In a new session, run `/deliver IMP-1234` or `/deliver resume`. The state is in `notes/deliver/`.*

## Commands
- `/planning <JIRA_ticket>` – Generate feature plan
- `/cook <plan_file | JIRA_ticket> [--worktree] [--base=<branch>]` – Implement, test, review, and fix (in a new worktree with `--worktree`)
- `/worktree create <branch>` – Make a worktree at `../<repo>-<branch>`
- `/create-pr <branch> <JIRA_ticket>` – Create PR
- `/deliver <JIRA_ticket | plan_file> [branch] [--no-spec-gate] [--no-auto-merge]` – Spec, cook, create PR, and merge it when ready, with resume

---
See also: [Code Review Workflow](./code-review-workflow.md) | [Pull Request Workflow](./pull-request-workflow.md)
