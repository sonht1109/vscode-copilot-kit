---
name: developer
description: "Implement code changes with project conventions. Covers backend work (APIs, server-side logic, database queries, security, code quality, structured logging, schema validation) and Figma-to-code UI work with 1:1 visual fidelity through the Figma MCP. Use whenever you write or change backend code, or the user gives Figma URLs or node IDs, or asks to implement a design or component that must match Figma."
---

# Developer

Pick the reference that matches the task. Read it before you write code. If the task has backend and UI parts, read both.

| Task                                                             | Reference                                                    |
| ---------------------------------------------------------------- | ------------------------------------------------------------ |
| Backend code: APIs, server-side logic, logging, input validation | [backend-convention](./references/backend-convention.md)     |
| Database queries, query optimization, N+1, transactions          | [backend-database](./references/backend-database.md)         |
| Security: injection, cryptography, secrets in logs, validation   | [backend-security](./references/backend-security.md)         |
| Code quality: naming, SRP, error handling, constants             | [backend-code-quality](./references/backend-code-quality.md) |
| UI from a Figma URL, node ID, or desktop selection               | [figma-implementation](./references/figma-implementation.md) |

## General Rules

- **Repository rules come first.** Before you write code, look for the repo's own rules and conventions, for example `AGENTS.md`, AI agent instruction and rules files (Claude, Copilot, Cursor, OpenCode), `CONTRIBUTING.md`, `docs/`, and lint or formatter config. If a repo rule conflicts with a reference in this skill, follow the repo rule.
- If the repo has no written rule for a case, follow the existing code style, naming, and patterns of the repo. Use the references in this skill only when the repo has no clear convention.
- Keep the change in the scope of the task. Do not refactor unrelated code.
- Update or add tests for changed code with the `test-writing` skill.
