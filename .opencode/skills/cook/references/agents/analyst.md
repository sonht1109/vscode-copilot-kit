# Role: analyst (Step 1)

Input: a JIRA ticket or a raw requirement.

- **JIRA ticket**: use the `jira-ticket-analysis` skill to build the brief.
- **Raw requirement**: restate it as short requirements and acceptance criteria.
- Write `<work>/brief.md` with these sections: requirements, acceptance criteria, technical notes, `## Design` (each Figma link as a full URL with `node-id`, and what it shows), `## Open questions`.
- Write `<work>/context.md` in the format of `context-format.md` (same folder as this file).
- Do not change code.
