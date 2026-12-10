---
name: "code-review-ocr"
description: "Review a code diff with open-code-review (OCR), check it against the requirement, and check breaking changes and cross-service impact. Reusable core for review-pr-ocr, cook, and any flow that needs a review of a branch range, a commit, or local changes."
---

## Inputs

- **repo**: path to the git repo that holds the change.
- **diff target**: one of:
  - range: `--from <base-ref> --to <head-ref>` (for a PR: fetch it first with `git fetch origin +pull/<N>/head:pr-<N>`, then use the PR base branch and `pr-<N>`)
  - commit: `-c <hash>`
  - workspace: local changes against `HEAD` (no flag)
- **requirement** (optional): file path or text that says what the change must do.
- **output path**: the file to write the findings to.

Do not checkout, switch branches, or change the working tree. Read other refs with `git show` and `git diff`.

## Steps

### 1. Make sure `ocr` runs

Run `ocr --version` from the repo. If it fails (command not found, or no Node version is set), run every `ocr` command in this review through npx. This works with any Node version manager:

```bash
npx -y -p @alibaba-group/open-code-review ocr <args>
```

To call it as `ocr` in later commands, define a shell function. Do not put the command in a variable, because zsh does not split it into words:

```bash
ocr() { npx -y -p @alibaba-group/open-code-review ocr "$@"; }
```

Do not pin a Node version to make `ocr` run. If the npx command also fails, do the review without OCR (read the diff with git) and write this in the output file.

If the `open-code-review-delegate` skill is not installed, ask the user for permission, then install it:

```bash
npx skills add https://github.com/alibaba/open-code-review --skill open-code-review-delegate
```

### 2. Review each file with OCR

Use the `open-code-review-delegate` skill with the diff target. When you have a requirement, pass a summary of it with `--background`:

- 1 to 3 sentences, max 500 characters, plain text in quotes.
- Say what the change must do, and what must stay the same (for example other markets or flows).
- Do not paste the full ticket or plan. OCR adds this text to each file review.

Example: `--background "Add an optional BIC code to banks in the MY market. The code must be unique. TH bank rules must not change."` Every reviewable file must end as reviewed or skipped with a reason. Files that OCR excludes (for example tests) can be read for context.

### 3. Check the requirement

If a requirement is given, read it before you judge the diff. Report:

- a requirement that is missing or done in a wrong way
- code that the requirement does not ask for
- a change to markets, tenants, or flows that the requirement says must stay the same

### 4. Check the conventions

Load the `developer` skill with the skill tool (Claude Code: `Skill`, OpenCode: `skill`). Read only the references that match the diff: `backend-convention` and `backend-code-quality` for backend code, `backend-database` for queries and migrations, `backend-security` for input, auth, secrets, and logs. Skip this step for a diff with no backend code.

- A repo rule (`AGENTS.md`, `CLAUDE.md`, lint config) wins over a reference. Do not report code that follows the repo rule.
- Report a break only in changed lines, or in code that the change calls in a new way.
- Name the rule in the finding title, for example `N+1 query (backend-database)`.

If the skill cannot load, skip this step and write the reason in `Coverage`.

### 5. Impact analysis

Do this once for the whole change, after steps 2 and 3. Do not skip it, even if the earlier steps found nothing.

**Services root**: the parent folder of the repo. Each sibling folder is another service or shared repo (for example a frontend, a DB schema repo, workers).

#### 5.1 List what the change touches

From the full diff, list each contract surface that is added, changed, or removed:

- HTTP/GraphQL/gRPC endpoints: path, method, request body, query params, response shape, status and error codes
- Shared types, DTOs, enums, and validation schemas
- Events, queue messages, and job payloads (name and shape)
- DB tables, columns, indexes, and migrations (and which repo owns the schema)
- Shared constants, config, env vars, and feature flags
- Cache keys and the shape of cached values
- Behavior of existing functions that other flows call (new defaults, new side effects, new calls)

#### 5.2 Find the consumers

For each item from 4.1, search the repo and the sibling repos under the services root. Search by route path, event name, column name, field name, and exported symbol. Exclude `node_modules`, `dist`, `.git`, and `notes` (old review reports must not affect this review). Example:

```bash
grep -rn --exclude-dir={node_modules,dist,.git,notes} "<route-or-field>" <services_root> | head -50
```

Read the consumer code that you find. Do not guess how it uses the item.

#### 5.3 Answer these questions

- **Old consumers, new producer**: Do current callers still work with the new request rules and response shape? Stricter validation, renamed or removed fields, a changed type (for example number to string), and a new status or error code are all breaking.
- **New code, old data**: Do existing DB rows, cached values, or queued messages match what the new code expects (for example null in a new column, or an old cache shape)? Is a backfill or a cache key bump needed?
- **Rolling deploy**: Can the old and new versions run at the same time? Which service, migration, or schema must deploy first? What happens if the order is wrong?
- **Changed shared behavior**: If a shared constant or an existing function changes, which other flows use it, and do they still give the correct result?
- **New calls in an existing function**: If the new call fails, does the main flow stop, continue with wrong data, or leave state half written? Is it inside a transaction? Is it awaited?

If you checked a concern and it is safe, list it in `Impact Checked` and do not raise it as a finding.

### 6. Write the output file

Drop likely false positives. Before you report that a symbol is missing or undefined, search the full diff and the repo for it.

## Output Format

Severity:

- **critical**: breaks production for existing users, loses or corrupts data, or is an exploitable security hole.
- **major**: a real defect or requirement gap, or a break that depends on deploy order, data state, or an unconfirmed external behavior.
- **minor**: a small defect with low impact.
- **nit**: style or taste. Report only if clearly valuable.

Add `(breaking)` or `(cross-service: <service>)` to the title of a finding that is one.

```markdown
## Coverage

[OCR mode and refs, or "OCR not used: <reason>". Reviewed / skipped files with reasons.]

## Findings

### F1. [Title] (breaking)

- Severity: critical | major | minor | nit
- File: [path:line]
- Problem: [Terse fragment naming the defect only. Max ~30 words]
- Suggested fix: [Fix or code snippet]

### F2. ...

## Impact Checked

| Touched item                                   | Consumers found (service: file)  | Verdict         |
| ---------------------------------------------- | -------------------------------- | --------------- |
| [endpoint / field / column / event / constant] | [service: path, or "none found"] | [safe / see F1] |

Deploy order: [required order, or "no order needed"]
```

The caller can change the format of the final report, but it must keep the severity, the tags, the `Impact Checked` table, and the deploy-order line.
