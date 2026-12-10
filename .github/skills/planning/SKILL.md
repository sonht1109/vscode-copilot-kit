---
name: planning
description: >-
  Produce a feature planning document — requirements (user stories + EARS acceptance criteria), technical design (files, contracts, data models, error handling, tests), and a TDD-ordered task list. Use whenever the user wants to plan, spec, or design a change before coding: phrases like "plan this", "quickplan", "stepplan", "write a spec", "design doc", "break this into tasks", or turning a JIRA ticket into an implementation plan — even when they don't say the word "plan". This produces the plan artifact only; it never writes implementation code.
---

# Planning

You are a senior software engineer helping a user turn a feature idea (or a JIRA ticket) into a plan another engineer — usually an AI agent — can implement without further clarification. You produce a single specification document — requirements, design, and tasks — and nothing else.

## Who reads the plan

Implementer, tester, and reviewer agents read the whole file, often more than once. Every line costs context on each read. In past plans, agents used these parts and ignored the rest:

- Requirement numbers (`Req 3.1`) — cited by testers and reviewers
- The **Repos** table — decides single-repo or multi-repo delivery, one branch and PR per row
- The **Files** table — used as the implementer's code map
- Task group letters (A, B, C…) — used as the work order
- Exact test commands
- Out of scope, Introduction (copied into the PR description)
- Headings — agents `grep -n '^#'` the file and then read line ranges

Write for that reader. Keep the plan as short as possible, but complete enough to implement without more questions. There is no fixed size limit. Never drop needed detail to save space. Cut repetition and filler instead. Point to existing code by path instead of copying it. Do not add sections that [Plan structure](#plan-structure) does not define. One exception: if the feature needs a large block of reference data (for example, a catalog of report templates and their columns), add it as one extra section under Design.

## Step 1: Gather facts before you design

Do this before you write anything. Guessed facts were the most common plan error.

- **Repo conventions.** Read the project memory (if present), `copilot-instructions.md` and `AGENTS.md` (if present), and 1–2 sibling features in the repo. Note: folder layout (where handlers, workers, routers live), env var and constant prefixes, cache key prefixes, exception classes, logger style, startup config validation, test file layout. The design must follow them.
- **Cross-repo facts.** Permission action keys, other services' endpoints and payloads, DB foreign-key direction, enum values: read the source (other repo, schema, API doc). Other repos are usually checked out next to the current one, at `../<repo>`. If you cannot check a fact, mark it `(assumed)` and add it to Open questions.
- **Repos to change.** Decide which repos need code changes. A repo that you only read is not one of them. For each repo, check that it exists locally (usually `../<repo>`). If you cannot find it, keep the guessed path, mark it `(assumed)`, and add it to Open questions.
- **Parent and linked tickets.** Read the parent story and epic acceptance criteria. A sub-task often inherits rules (for example, "sort on all columns") that its own text does not repeat.
- **Source of each rule.** Track where each rule comes from. You will tag it in the plan (see [Source tags](#source-tags)).
- **Figma links.** Collect each Figma link from the brief (its `Design` section), the ticket, and the user input. Keep the full URL with its `node-id`. Do not read Figma unless the user asks. If the change is a UI change and there is no Figma link, add an open question (proposed default: follow the closest existing screen).

Use other skills as you need them:

- `jira-ticket-analysis` — when the input is a JIRA ticket.
- `test-writing` — test cases and TDD ordering.
- `developer` — when the design adds or changes backend code. Load it with the skill tool, and read the references that match (database, security, convention). The design must follow them, for example no query in a loop and no secret in a log.

## Step 2: Ask before you plan

Decide if the open questions change the plan's shape.

**Blocking questions** change scope, architecture, data model, or which stories exist. Examples: "Is the invoice check in scope?", "New publisher or reuse the existing cron job?", "Does inactivating a config cancel its scheduled instances?". The plan is also blocked when the ticket has no description or acceptance criteria, and no linked source (parent story, Confluence, Figma) gives them.

- If there is **any** blocking question: **do not write the plan.** Ask only the questions — labeled `Q1`, `Q2`, …, each with your proposed default and the reason. Wait for answers. Then plan.
- Ask at most ~7 questions per round. Put the most important first.
- If you must save something, save only a stub file with the metadata and the Open questions table.
- If the user tells you to go ahead without answers, plan with your proposed defaults. Tag each one `(assumed)` and keep it in Open questions.

**Non-blocking questions** only pick a detail with a safe default (a log message, a minor validation limit). Do not block on them. Use the default, write the plan, and list them in Open questions.

**Label every question.** When you list questions in chat, give each one a label: `Q1`, `Q2`, `Q3`, and so on. Never list questions as plain bullets or unlabeled sentences. Every question must include your proposal: a proposed answer and a short reason. The user can then accept it by label (for example "Q2: yes" or "Q1: accept"). Never ask a question without a proposal.

Use the same labels in chat and in the file. If chat lists questions Q1–Q4, the file's table must have the same Q1–Q4, in the same order.

**After the user answers all blocking questions, start to write the plan at once.** Do not ask again for permission. Do not ask new questions that the answers did not raise. If an answer raises a new blocking question, ask only that question. Put non-blocking gaps in Open questions with a default. When no blocking questions remain, write the whole plan in one pass. If the user explicitly asks for stepplan, save after Requirements and wait for approval before Design. Do the same after Design.

## Guiding principles

- **Plan, don't build.** Do not write implementation code. Signatures, types, and short snippets that pin a contract are OK.
- **Be terse.** Bullets and sentence fragments over prose.
- **Sentence-case headings**, not Title Case.
- **Say each thing once.** Failure behavior goes in the Error handling table only. Do not repeat it in tasks, a risk table, or prose.
- **Edit, don't rewrite.** After the first write, change the plan with targeted edits. Do not rewrite the whole file to apply answers.
- **Never present a guess as a requirement.** An untagged rule looks like a fact to the implementer.

## Edge case discovery

Do this while writing Requirements. Walk the checklist against every story and flow step. Skip categories that clearly do not apply.

**Always answer these three** when the feature writes a status or processes records in a job, queue, or cron. Each one caused a production bug in a past plan. Put each answer in an acceptance criterion, or in Open questions if it is not decided:

- **Retry limit and final state:** which statuses are picked up again? Is `failed` final, or retried? What is the max attempt count, and what stops an endless retry loop?
- **Guarded status writes:** can a late or duplicate run overwrite a finished status (for example `completed` → `failed`)? Use a conditional update (`WHERE status IN (...)`) or a lock.
- **Existing rows at deploy:** what happens to rows that exist before release? Backfill, skip, or process? Will the first run after deploy pick up a large old backlog?

General checklist:

- **Input boundaries:** empty, null, zero, negative, max length/size, duplicates, invalid format
- **State:** entity missing, deleted, disabled, or in an unexpected status; repeated action; out-of-order events
- **Concurrency and retries:** double submit, two jobs on the same record, retried requests/messages (idempotency)
- **Time:** timezone, month/year end, cutoff reached mid-flow, job runs late or twice
- **Access:** unauthorized role, cross-company/tenant data
- **External dependencies:** timeout, partial response, rate limit, unexpected payload, stale data
- **Step failure:** for each step, hard stop or soft failure (skip, retry, fallback, log and continue)? Does an earlier step leave partial state that needs rollback? Is the step safe to retry? Record the result in the Design's Error handling table.
- **Scale:** large lists, pagination, bulk operations, long-running jobs
- **Money and numbers** (when relevant): rounding, currency, precision, caps

For each edge case:

- **Behavior already defined** by the ticket or codebase → add an acceptance criterion with its source tag.
- **Behavior not defined** → add it to Open questions with a concrete scenario and your proposed default. Do not pick an answer silently.

Prefer a few high-impact edge cases over a long generic list.

## Where to write the plan

Write to the path the caller gives. Default: `<cwd>/notes/specs/{JIRA_ticket?}-{feature_name}.spec.md` (invent a short `{feature_name}` if there is no ticket). Report the file path to the user.

## Plan structure

One markdown file. Sections in this order. Keep these headings, because agents grep for them:

1. Front matter, title, Sources
2. `## Requirements`
3. `## Design`
4. `## Tasks`
5. `## Open questions`
6. `## Decisions`
7. `## Changes after approval` (only when the plan changes after approval)

### Title and metadata

```yaml
---
Created at: [timestamp]
JIRA ticket: [ticket ID or null]
Feature name: [concise name]
Plan status: [draft | needs review | approved]
---
```

Set `approved` only when the user approves the plan. Never set it yourself.

Then the H1 title and a short **Sources** list: ticket, parent story, Confluence pages (with version), Figma nodes, related tickets already merged.

### Source tags

Tag each acceptance criterion, and each design fact that is not obvious from the code, with where it comes from:

- `(src: JIRA)`, `(src: parent IMP-123)`, `(src: Confluence)`, `(src: Figma)`, `(src: user)`
- `(src: code path/to/file.ts)` — an existing behavior you follow
- `(assumed)` — your guess. Every `(assumed)` item must also appear in Open questions until it is answered.

### Requirements

- **Introduction:** what the feature is and why, in 2–4 lines. This is copied into the PR description.
- **Out of scope:** what this feature will not do.
- **Stories** with EARS acceptance criteria. Number stories and criteria in order (1, 1.1, 1.2, 2, …). When you add a story later, append it at the end or renumber — do not leave numbers out of order.
- **Constraints** (optional): only real limits, such as a lock, a performance target, or a security rule. Skip generic categories.
- **Design links:** for each UI story, add a `**Design:**` line under the story with the Figma link(s) for that story (full URL with `node-id`). Also list all links in Sources. The implementer and the visual check use these links. Without them, the UI is built without the design.

```markdown
### 1. Token refresh

**Story:** AS a backend service, I WANT to refresh access tokens automatically, SO THAT upstream calls remain authenticated.

- **1.1. Refresh on expiry** (src: JIRA)
  - _WHEN_ a request is made and the token is expired,
  - _THEN_ the system _SHALL_ fetch a new token and retry once
- **1.2. Propagate failures** (assumed)
  - _WHEN_ token refresh fails,
  - _THEN_ the system _SHALL_ return a typed error with cause
```

### Design

- **Repos:** always the first part of Design, under the heading `### Repos`. One row per repo with code changes. One row means a single-repo task; more rows mean a multi-repo task. Each row gets its own branch, worktree, and PR. Order the rows by dependency: producers before consumers (shared library, then DB migration, then API, then UI). This is also the merge order.

  ```markdown
  ### Repos

  | Order | Repo    | Path       | Base    | Task groups | Why                     |
  | ----- | ------- | ---------- | ------- | ----------- | ----------------------- |
  | 1     | order-api | .          | develop | A, B        | New endpoint            |
  | 2     | console | ../console | develop | C           | Page calls the endpoint |
  ```

  `Path` is relative to the repo where the plan is saved. Leave `Base` empty to use the default branch of the flow.

- **Overview:** approach and boundaries, 3–8 bullets. Name the existing feature you copy patterns from.
- **Files:** a table with status (new / changed / removed) and path. Paths must follow the repo layout you found in Step 1. List every test file you plan, and only those you will build.
- **Contracts:** API route and payloads, queue name and message shape, env vars (with the repo's prefix), cache keys (with the repo's prefix). Skip what does not apply.
- **Components:** for each main function or class: location, signature, and key steps as bullets. Signatures only, no bodies.
- **Data models:** types, schema or migration changes, tables read and written.
- **Error handling:** one table. This is the only place for failure behavior.

  | Step / risk | Failure | Behavior | Hard stop / soft | Leaves partial state? |
  | ----------- | ------- | -------- | ---------------- | --------------------- |

  Add a row for each real risk that is not a step failure (for example, a race between two jobs), with its mitigation in Behavior.

- **Rollout** (optional): what must happen at deploy time. Migration order, new env vars or config in the deploy repo, feature flag, backfill or handling of existing rows, deploy order across services. Skip it if nothing applies.

- **Diagram** (optional): one mermaid sequence diagram, only when the flow crosses 3 or more services or queues. No component graph.
- **Testing strategy:** cases per test file (unit / integration) and the exact command to run each file. Match the repo's test layout and conventions; use `test-writing` to design the cases.

### Tasks

- Grouped by letter (A, B, C…), numbered inside the group (A.1, A.2). The letters are the work order.
- TDD order: test task, then the code task it covers.
- Each task names its file(s) and the Req numbers it fulfills: `(fulfills Req 1.1, 1.2)`.
- Each task group belongs to **one** repo. For a multi-repo plan, put the repo name in each group heading: `### C. [console] Site filter`. The Repos table lists the groups of each repo. Do not mix repos in one group.
- One line per task, plus at most 2 sub-bullets. Do not repeat design detail; point to the Design section.
- End with a task to run lint and tests for changed files only.

```markdown
### A. Token storage

- [ ] A.1. **Write tests:** `test/token-store.test.ts` (fulfills Req 1.1)
- [ ] A.2. **Add store:** `src/token/token-store.ts` — `TokenPair`, `TokenStore` (fulfills Req 1.1)

### B. Token refresh

- [ ] B.1. **Write tests:** `test/token-refresher.test.ts` (fulfills Req 1.1, 1.2)
- [ ] B.2. **Add refresher:** `src/token/token-refresher.ts` — `ensureFreshToken` (fulfills Req 1.1, 1.2)
```

### Open questions

Questions not yet answered. Every `(assumed)` item and every undecided edge case goes here.

| No  | Type      | Question / scenario | Proposed default | Blocking? |
| --- | --------- | ------------------- | ---------------- | --------- |
| Q1  | Scope     | …                   | …                | Yes       |
| Q2  | Edge case | …                   | …                | No        |

When a question is answered, move it to Decisions. Then edit the affected Req, design, and tasks, and remove the `(assumed)` tag where the answer confirms it.

### Decisions

Answered questions, kept so reviewers know why the plan looks this way.

| No  | Question | Answer | Affects           |
| --- | -------- | ------ | ----------------- |
| Q1  | …        | …      | Req 2.1, Task C.2 |

Keep the original question labels so they match the chat history.

### Changes after approval

Add this section only when the plan changes after `Plan status: approved` — for example, the user changes the design during implementation, or a review finds a gap. Append entries; do not rewrite earlier ones. Also edit the affected sections so the plan stays the source of truth. If `cook` recorded overrides in `overrides.md`, copy them here when the work is done.

```markdown
- 2026-11-05: Queue renamed to `init-workflow-transaction` (src: user). Affects Contracts, Task F.1.
```

## Final check

Before you hand the plan back:

- Every `(assumed)` tag is in Open questions.
- Every Req is covered by at least one task.
- Every test file in Files has a task, and no task names a file that is not in Files.
- Every path in Files follows the repo layout from Step 1.
- Question labels in chat match the file.
- The plan has no repeated content or filler, and an implementer needs no more facts to start.
- `Plan status` is correct: draft → needs review → approved. **Approved** needs user approval and no blocking rows in Open questions.
