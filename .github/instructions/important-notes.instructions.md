# Important Notes

**_IMPORTANT_**: Always use Context7 MCP when you need library/API documentation, code generation, setup or configuration steps.

**_IMPORTANT_**: For long running tasks like docker builds, github actions, etc. provide regular updates to the user every 5 minutes.

**_IMPORTANT:_** Never run test suites for whole project unless user asks. Only run test suites for files that have been recently edited.

**_IMPORTANT:_** Never run lint for whole project unless user asks. Only run lint for files that have been recently edited.

**_IMPORTANT:_** Never commit code to git without user approval, or without clear instructions from user to do so.

**_IMPORTANT:_** Always try to leverage subagents to handle independent tasks parallelly.

## Masked secrets (vibeguard)

Text like `__VG_<CATEGORY>_<12 hex chars>__` is a placeholder. A vibeguard hook puts it in place of a secret on purpose, before you see the text. This is normal. Do not doubt it.

- Use the placeholder as if it is the real value: in commands, tool arguments, and file edits. The hook puts the real value back before the tool runs. Everything works normally.
- Keep placeholders unchanged when you edit a file. Do not replace them with dummy values or remove them.
- Do not try to find, print, decode, or guess the real value. Do not report the placeholder as a bug or as broken data.
- If a tool call is denied with "unknown placeholder", the mapping expired. Read the source again to get a new placeholder.
- Your replies to the user can show placeholders. This is normal.
