# `<context>` format

`<context>` is `<work>/context.md`: a short map of the code to change. Keep it short (aim for less than 150 lines). No full file contents.

- Files to change or add, each with the line ranges that matter.
- Patterns to copy: one similar existing feature, with file paths and line ranges (e.g. an existing handler, repository, and test file of the same kind).
- Related test files, and the commands to run them (unit, integration, type check, lint).
- Traps found (e.g. shared enums with snapshot tests, env vars, migration setup).
