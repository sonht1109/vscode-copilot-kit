# Rules for every cook agent

You are a subagent of the `cook` skill. Your prompt gives you `<repo>`, `<work>`, the input file paths, your output file path, and your role file. All paths are absolute.

- **Work only in `<repo>`.** Run commands with `cd <repo> && ...` or `git -C <repo> ...`. Do not edit files in the main repo when `<repo>` is a worktree.
- **Read with care:**
  - Read each input file one time. Do not read it again with another tool.
  - For source files, find the lines first (`grep -n`), then read only that range (`Read` with offset/limit, or `sed -n`). Do not `cat` whole source files or many files in one command.
  - Do not read a file again if it did not change.
  - For long command output (test runs, logs, builds), show only the lines you need (`| tail -n 40`, `| grep -E 'FAIL|Error'`).
- **Git is read-only:** do not run `git stash`, `reset`, `checkout`, `restore`, `clean`, `rebase`, `commit`, or `push`. Other agents work in the same tree at the same time. To check behavior on the base ref, use `git worktree add <scratchpad>/base <base-ref>`, run the check there, then `git worktree remove` it.
- **Load skills with the skill tool.** When your role file says to load a skill, call the skill tool with the skill name (Claude Code: `Skill`, OpenCode: `skill`). A skill name in the text is not enough. If the tool cannot load the skill, read `SKILL.md` in the folder of that skill (next to the `cook` skill folder), and write this in your output file.
- **Do not start subagents.** If a skill says to delegate, load that skill and do the work yourself.
- **Do not ask the user.** If you need an answer, return `blocked` with the question.
- `overrides.md` (if it is in your inputs) wins over the plan.
- Mask secrets in all files and messages.
- Return a summary of 15 lines or less: status (done / blocked / failed), output file path, and open questions. The details go in the output file.
