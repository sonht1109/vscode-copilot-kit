# AI setup guide

This guide is for an AI agent. The user asked you to set up vscode-copilot-kit on this device. Follow the steps in order. Do not skip a step.

The kit repo is `git@github.com:sonht1109/vscode-copilot-kit.git`. The default kit folder is `~/vscode-copilot-kit`.

File tools need absolute paths. Before you read or edit a file, replace `~` with the home folder path of the user. Run `echo "$HOME"` to get it. For example, the kit README is `$HOME/vscode-copilot-kit/README.md`, written as a full path.

If you cannot read the kit README on the device, get it with: `gh api repos/sonht1109/vscode-copilot-kit/contents/README.md -H "Accept: application/vnd.github.raw"`

## Step 1. Ask the user first

Put all the questions in one message. Wait for the answers.

- Which tools to set up: claude, opencode, copilot, or all?
- Which service folders (absolute paths) need `vck setup`? The user can say none.
- Which shell profile to use: `~/.zshrc` or `~/.bashrc`?
- Which MCP servers to install: `atlassian-mcp`, `context7-mcp`, `sonarqube`, `playwright`, `figma-mcp`? The user can say all.
- For `atlassian-mcp`: the Atlassian org name and the Atlassian email.
- Does the user already have `ATLASSIAN_API_KEY` and `CONTEXT7_API_KEY`? If not, tell the user where to create them:
  - `ATLASSIAN_API_KEY`: <https://id.atlassian.com/manage-profile/security/api-tokens>
  - `CONTEXT7_API_KEY`: <https://context7.com>

## Step 2. Install the kit

1. If `~/vscode-copilot-kit` does not exist, run: `git clone git@github.com:sonht1109/vscode-copilot-kit.git ~/vscode-copilot-kit`
2. Run: `~/vscode-copilot-kit/bin/vck update`
3. Add `~/vscode-copilot-kit/bin` to `PATH` in the shell profile. Do not add it two times.
4. For each service folder the user gave, run `vck setup <tool>` in that folder.

If the clone fails, the user may have no access to the repo or no SSH key for GitHub. Tell the user. Stop the kit steps and go on with the checks in Step 5 that still work.

## Step 3. Set the env vars

Read the section "MCP Server" in `~/vscode-copilot-kit/README.md`. Follow it for the rest of the steps.

For `ATLASSIAN_API_KEY` and `CONTEXT7_API_KEY`, ask the user how to give each key:

- **(a)** The user pastes the key in the chat. Then you add the `export` line to the shell profile.
- **(b)** The user adds the line. Give the user the exact line and wait until the user says it is done.

Key rules:

- Never print a key back to the user. Show only "set" or "not set".
- Never write a key in a config file. Config files must use env references only (`${NAME}` or `{env:NAME}`).
- Do not add a line two times. Check the profile first.

## Step 4. Install the MCP servers

Install the servers the user chose, in each tool the user chose.

- Use the exact commands and config from the README. Replace `<org>` and `<username>@<org>.com` with the user's answers.
- If a config file already exists, merge into it. Do not overwrite the user's other servers.
- Show the user the change before you write to a config file that already exists.
- Keep the server names as the README shows. The kit skills call the tools by these names.

## Step 5. Check the result

1. Run `vck doctor`.
2. Run `claude mcp list` or `opencode mcp list` for the tools the user chose.
3. Tell the user what to do by hand:
   - Close the tool and start it again, from a terminal where the env vars are set.
   - Sign in to `sonarqube` and `figma-mcp` (OAuth). In Claude Code, run `/mcp`. In OpenCode, run `opencode mcp auth <name>`.

## Rules

- If a step fails, show the user the error. Go on with the next step that does not depend on it.
- Do not try the same failed step more than 3 times.
- Do not run `git commit` or `git push`.
- At the end, give the user a short list: what is done, what failed, what the user must do by hand.
