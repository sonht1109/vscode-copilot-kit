# Deliver — Phase 1: Spec (orchestrator)

Skip if `spec` is set and the file exists. Put the subagent rules of SKILL.md in each prompt, and set the model of each subagent from its tier (see "Model routing" in SKILL.md).

## 1a. Draft (subagent, tier `main`)

Tell the agent to use the `jira-to-spec` skill (it loads `planning`) for the ticket or raw requirement, with these changes:

- Write the facts it found (with `file:line` references) to `<dwork>/spec-facts.md`.
- If there are **blocking** questions: write them to `<dwork>/questions.md`, labeled `Q1`, `Q2`, …, each with a proposed answer and a short reason. Do not write the spec. Return `blocked`.
- If there are no blocking questions: write the spec to `notes/specs/<ticket>-<subject>.spec.md`. Return the path.

## 1b. Ask (main thread)

If the agent returns `blocked`: show the questions from `questions.md` to the user, with the proposals. Ask the user to answer by label. Set `status: waiting-user` and `pending`. **Stop.**

On resume: add the answers under each question in `questions.md` (`**Answer:** ...`).

## 1c. Write (new subagent, tier `main`)

Only if `questions.md` has answers and the spec does not exist. Give the agent `spec-facts.md`, `questions.md`, and the input. Tell it to use the `planning` skill to write the spec from these files. It must not gather facts again unless a fact is missing. Write the spec to `notes/specs/<ticket>-<subject>.spec.md`.

If the writer finds new blocking questions, go back to 1b. After 2 rounds of questions, stop and tell the user to finish the spec by hand.

Set `spec`, then `phase: spec-gate` (or `phase: repos` if `spec_gate: false`).

## 1d. Spec gate (main thread)

Tell the user:

- The spec path and a 3–5 line summary. Get the summary from the section headings and the requirement titles only (`grep -n '^#'`).
- The `### Repos` table rows: **single-repo** or **multi-repo**, which repo gets which task groups, and the order.

Ask the user to approve, or to edit the file and then say "continue". Set `status: waiting-user`. **Stop.**

On resume: if the user asks for changes in the message, start a new subagent (tier `standard`) to apply them to the spec, then ask again. If the user approves, set `phase: repos`.
