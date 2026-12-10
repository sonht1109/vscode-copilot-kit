# Vscode Copilot Kit

A collection of MD files that helps interact with VSCode Copilot agent.

## Quick start: ask AI to set it up

You do not need to set up the kit by hand. Let your AI tool do it. Open Claude Code, OpenCode, or VS Code Copilot (Agent mode) in any terminal or folder. Paste the prompt below. The AI reads the [AI setup guide](https://github.com/sonht1109/vscode-copilot-kit/blob/master/docs/ai-setup.md), asks you what to set up, installs the kit, sets the env vars, installs the MCP servers, and checks the result.

```text
Set up vscode-copilot-kit on this device. Read this guide and follow it step by step:
https://raw.githubusercontent.com/sonht1109/vscode-copilot-kit/master/docs/ai-setup.md

If you cannot open the URL, and ~/vscode-copilot-kit exists, read its docs/ai-setup.md file.
Always use absolute paths for files. Replace ~ with my home folder path first.
Ask me the questions in Step 1 of the guide before you change anything.
```

> [!WARNING]
> The guide lets you paste a key in the chat, or add it to your shell profile yourself. A pasted key goes to the AI provider. Add it yourself if your company does not allow this. The kit does not mask secrets. To mask them, install [agent-guards](#agent-guards-recommended).

## Manual installation

> [!NOTE]
> 💡 **Available tools supported:**
>
> - VSCode Copilot
> - Opencode
> - Claudecode

### Common Repo Setup

#### 1. First time setup

Clone the repo and move it to the latest release:

```bash
cd ~ && git clone git@github.com:sonht1109/vscode-copilot-kit.git
~/vscode-copilot-kit/bin/vck update
```

> [!IMPORTANT]
> A new clone is on the `master` branch. The automatic update does not change a kit on a branch. Run `update` once after the clone to move the kit to the latest release tag.

Expose the kit subcommand from `bin`:

```bash
# add the kit bin folder to PATH
echo 'export PATH="$HOME/vscode-copilot-kit/bin:$PATH"' >> ~/.zshrc
source ~/.zshrc
```

Then `cd` into your service and run the subcommand:

```bash
cd project && vck setup

# setup for opencode
cd project && vck setup opencode

# setup for claudecode
cd project && vck setup claude

# setup all supported tools
cd project && vck setup all
```

Setup always creates symbolic links to the kit files. It does not copy files.

Available options:

```bash
Usage:
  vck <command> [target]

Commands:
  setup [target]     Link kit files into the current folder
  update             Move the kit to the latest release (v* tag)
  migrate [opts]     Link kit files that old setup copied into service folders
                     Options: --dry-run, --force, or folder paths
  doctor [-v]        Show the kit state: dirs, rules, notify, tools, folders
                     Option: -v lists each service folder
  version            Show the kit version
  help               Show this help message

Targets:
  copilot            Setup VSCode Copilot files (default)
  opencode           Setup Opencode files
  claude             Setup Claudecode files
  all                Setup all supported tools
```

To check the kit on your device, run `vck doctor`. See [Doctor](#doctor).

#### 2. Update the kit

The kit updates itself. At session start, Claude Code, Copilot, and OpenCode check for a new release tag (at most one time each day) and apply it at the next session start. To update now, run this from any folder:

```bash
vck update
```

Update moves the kit to the latest `v*` tag and discards local changes in the kit. Ignored files stay, for example `*.local.*` files and `*-local/` folders. Service folders use symbolic links, so you do not need to run setup again.

> [!NOTE]
>
> - The automatic update runs only when the kit is on a release tag. A kit on a branch is not changed.
> - When a config file in `config-versions.json` has a new version, update backs up your file as `<file>.bak-<date>` and replaces it. Copy your own rules back from the backup.
> - If an update fails, see `~/.cache/vscode-copilot-kit/update.log`.
> - Old setup copied the kit files into service folders. The first update after this change replaces those copies with links, one time only. It finds the folders in the Claude Code projects list (`~/.claude.json`) and in the root folders of `KIT_MIGRATE_ROOTS` (a `:` list, for Copilot and OpenCode). Copies move to `~/.cache/vscode-copilot-kit/migrate-backup/`. Files that git tracks do not change. To run it again, use `vck migrate`. To see the changes first, use `vck migrate --dry-run`.

> [!TIP]
> To stop the automatic update, set `export KIT_AUTO_UPDATE=0`. To change how often the kit fetches, set `KIT_UPDATE_INTERVAL_MIN` (default: `1440`).

#### 3. Upgrade from an old kit version

Old kit versions are on the `master` branch, and some of them copied the kit files into service folders. Those versions do not update themselves. Run this command one time, from any folder:

```bash
KIT="$(cd "$(dirname "$(command -v vck)")/.." && pwd)" && cd "$KIT" \
  && git fetch --tags --force origin \
  && git checkout -f --detach "$(git tag -l 'v[0-9]*' --sort=-v:refname | head -n 1)" \
  && bash post-update.sh
```

It moves the kit to the latest release tag and discards local changes in the kit. Then it replaces the copied kit files in your service folders with links (see the notes in step 2). You do not need to run setup again. After this, the kit updates itself.

> [!NOTE]
> The command finds the kit from `vck` on your `PATH`. If `vck` is not on your `PATH`, replace the first line with `KIT=~/vscode-copilot-kit && cd "$KIT" \`.

That's it. You can start using the kit. Check the usage below to know how to use this kit.

### MCP Server

The kit skills call these MCP servers. Install them in each tool that you use. Keep the server names as shown. The skills call the tools by these names.

| Server          | Used for                                    | Needs                                     |
| --------------- | ------------------------------------------- | ----------------------------------------- |
| `atlassian-mcp` | JIRA and Confluence                         | Docker, `ATLASSIAN_API_KEY`               |
| `context7-mcp`  | Library docs                                | `CONTEXT7_API_KEY`                        |
| `sonarqube`     | SonarQube Cloud quality gates and issues    | Sign in in the browser (OAuth)            |
| `playwright`    | Browser tests of a UI                       | Node (`npx`)                              |
| `figma-mcp`     | Figma to code                               | Sign in in the browser (OAuth)            |

#### 1. Set the env vars

The Atlassian and Context7 servers read their keys from your shell env. Do not write a key in a config file. Add the keys to your shell profile. For example, with **zsh**:

```bash
echo 'export ATLASSIAN_API_KEY=<atlassian_api_key>' >> ~/.zshrc
echo 'export CONTEXT7_API_KEY=<context7_api_key>' >> ~/.zshrc
echo 'export GH_TOKEN=<gh_token>' >> ~/.zshrc

source ~/.zshrc
```

- `ATLASSIAN_API_KEY`: create an API token at <https://id.atlassian.com/manage-profile/security/api-tokens>.
- `CONTEXT7_API_KEY`: create a key on <https://context7.com>.
- `GH_TOKEN`: used by the `gh` CLI.

> [!IMPORTANT]
> A running tool does not see a new variable. Close it and start it again from a terminal where the variable is set. For VS Code, start it with `code .` from that terminal.

Run `vck doctor` to check that `ATLASSIAN_API_KEY` and `CONTEXT7_API_KEY` are set. See [Doctor](#doctor).

#### 2. Install the servers in your tool

Do the steps for each tool that you use. In the Atlassian config, replace `<org>` and `<username>@<org>.com` with your own values. Docker must be running for `atlassian-mcp`.

<details>
<summary>Claudecode (Click to expand)</summary>

Claude Code keeps MCP servers in `~/.claude.json`. Use the `claude mcp` command. It writes the file for you. `--scope user` makes the server available in all your projects.

Run each command in a normal terminal. Keep the single quotes. They stop the shell from reading `${...}`. Claude Code reads the variable when it starts the server.

```bash
# Atlassian (JIRA + Confluence)
claude mcp add-json --scope user atlassian-mcp '{
  "type": "stdio",
  "command": "docker",
  "args": [
    "run", "-i", "--rm",
    "-e", "CONFLUENCE_URL", "-e", "CONFLUENCE_USERNAME", "-e", "CONFLUENCE_API_TOKEN",
    "-e", "JIRA_URL", "-e", "JIRA_USERNAME", "-e", "JIRA_API_TOKEN",
    "ghcr.io/sooperset/mcp-atlassian:latest"
  ],
  "env": {
    "CONFLUENCE_URL": "https://<org>.atlassian.net/wiki",
    "CONFLUENCE_USERNAME": "<username>@<org>.com",
    "CONFLUENCE_API_TOKEN": "${ATLASSIAN_API_KEY}",
    "JIRA_URL": "https://<org>.atlassian.net",
    "JIRA_USERNAME": "<username>@<org>.com",
    "JIRA_API_TOKEN": "${ATLASSIAN_API_KEY}"
  }
}'

# Context7
claude mcp add-json --scope user context7-mcp '{
  "type": "http",
  "url": "https://mcp.context7.com/mcp",
  "headers": { "CONTEXT7_API_KEY": "${CONTEXT7_API_KEY}" }
}'

# SonarQube Cloud
claude mcp add --scope user --transport http sonarqube https://api.sonarcloud.io/mcp

# Playwright
claude mcp add --scope user playwright -- npx @playwright/mcp@latest

# Figma
claude mcp add --scope user --transport http figma-mcp https://mcp.figma.com/mcp
```

Check the result:

```bash
claude mcp list
```

Then start `claude`, run `/mcp`, select `sonarqube` and `figma-mcp`, and sign in.

</details>

<details>
<summary>Opencode (Click to expand)</summary>

Add the servers to `~/.config/opencode/opencode.json`. Merge the `mcp` key into your existing file. OpenCode reads `{env:NAME}` from your shell env.

```json ~/.config/opencode/opencode.json
{
  "$schema": "https://opencode.ai/config.json",
  "mcp": {
    "servers": {
      "atlassian-mcp": {
        "type": "local",
        "command": [
          "docker", "run", "-i", "--rm",
          "-e", "CONFLUENCE_URL", "-e", "CONFLUENCE_USERNAME", "-e", "CONFLUENCE_API_TOKEN",
          "-e", "JIRA_URL", "-e", "JIRA_USERNAME", "-e", "JIRA_API_TOKEN",
          "ghcr.io/sooperset/mcp-atlassian:latest"
        ],
        "environment": {
          "CONFLUENCE_URL": "https://<org>.atlassian.net/wiki",
          "CONFLUENCE_USERNAME": "<username>@<org>.com",
          "CONFLUENCE_API_TOKEN": "{env:ATLASSIAN_API_KEY}",
          "JIRA_URL": "https://<org>.atlassian.net",
          "JIRA_USERNAME": "<username>@<org>.com",
          "JIRA_API_TOKEN": "{env:ATLASSIAN_API_KEY}"
        }
      },
      "context7-mcp": {
        "type": "remote",
        "url": "https://mcp.context7.com/mcp",
        "oauth": false,
        "headers": { "CONTEXT7_API_KEY": "{env:CONTEXT7_API_KEY}" }
      },
      "sonarqube": {
        "type": "remote",
        "url": "https://api.sonarcloud.io/mcp"
      },
      "playwright": {
        "type": "local",
        "command": ["npx", "@playwright/mcp@latest"]
      },
      "figma-mcp": {
        "type": "remote",
        "url": "https://mcp.figma.com/mcp"
      }
    }
  }
}
```

Sign in to the OAuth servers:

```bash
opencode mcp auth sonarqube
opencode mcp auth figma-mcp
```

> [!NOTE]
> Older OpenCode versions put the server names directly under `mcp`, without the `servers` key. Use the format that your version accepts.

</details>

<details>
<summary>VSCode Copilot (Click to expand)</summary>

Add the servers to `~/.copilot/mcp-config.json`. This file is for all your workspaces. If `COPILOT_HOME` is set, the file is `$COPILOT_HOME/mcp-config.json`. Create the file if it does not exist. Copilot reads `${NAME}` from the env of VS Code.

To add a server with the UI, run **Chat: Open Customizations** and select **MCP Servers**, then **Add Server**, then **Global**.

```json ~/.copilot/mcp-config.json
{
  "mcpServers": {
    "atlassian-mcp": {
      "type": "stdio",
      "command": "docker",
      "args": [
        "run", "-i", "--rm",
        "-e", "CONFLUENCE_URL", "-e", "CONFLUENCE_USERNAME", "-e", "CONFLUENCE_API_TOKEN",
        "-e", "JIRA_URL", "-e", "JIRA_USERNAME", "-e", "JIRA_API_TOKEN",
        "ghcr.io/sooperset/mcp-atlassian:latest"
      ],
      "env": {
        "CONFLUENCE_URL": "https://<org>.atlassian.net/wiki",
        "CONFLUENCE_USERNAME": "<username>@<org>.com",
        "CONFLUENCE_API_TOKEN": "${ATLASSIAN_API_KEY}",
        "JIRA_URL": "https://<org>.atlassian.net",
        "JIRA_USERNAME": "<username>@<org>.com",
        "JIRA_API_TOKEN": "${ATLASSIAN_API_KEY}"
      },
      "tools": ["*"]
    },
    "context7-mcp": {
      "type": "http",
      "url": "https://mcp.context7.com/mcp",
      "headers": { "CONTEXT7_API_KEY": "${CONTEXT7_API_KEY}" },
      "tools": ["*"]
    },
    "sonarqube": {
      "type": "http",
      "url": "https://api.sonarcloud.io/mcp",
      "tools": ["*"]
    },
    "playwright": {
      "type": "stdio",
      "command": "npx",
      "args": ["@playwright/mcp@latest"],
      "tools": ["*"]
    },
    "figma-mcp": {
      "type": "http",
      "url": "https://mcp.figma.com/mcp",
      "tools": ["*"]
    }
  }
}
```

Restart VS Code, then open **Chat: Open Customizations** > **MCP Servers**. Start `sonarqube` and `figma-mcp`, and sign in when VS Code asks.

> [!NOTE]
> Older VS Code versions use `.vscode/mcp.json` or the profile `mcp.json`, with a `servers` key and `${input:...}` prompts. New setups must use the native file above.

</details>

#### 3. SonarQube MCP (SonarQube Cloud)

Add the SonarQube MCP server if your team uses **SonarQube Cloud**. It lets the agent read quality gates, issues, security hotspots, and coverage.

- The server is hosted by Sonar and uses OAuth. You do not need Docker, a token, or an env var.
- The hosted MCP URL is `https://api.sonarcloud.io/mcp`.
- Sign in when your client asks. In Claude Code, run `/mcp`, select `sonarqube`, and authenticate.
- Sign in again when the OAuth token expires.
- Do not set an organization in the config. The agent calls `list_organizations` and passes the org key to each tool.
- OAuth works only with SonarQube Cloud. For SonarQube Server (self-hosted), use the Docker server with a token. See the SonarQube MCP Server docs.

## Doctor

`vck doctor` shows the state of the kit on your device. Use it first when something does not work, for example when a hook does not run. It changes no files. It shows a spinner while it works.

```bash
vck doctor       # show the report
vck doctor -v    # also list each service folder
```

| Section         | What it shows                                                                                                      |
| --------------- | ------------------------------------------------------------------------------------------------------------------ |
| Kit             | Version, root dir, config dir, install mode (release tag or branch), automatic update, pending update               |
| Config files    | Which files are in the config dir, and whether each file has the current kit version                               |
| Notifications   | `VCK_NOTIFY` on or off and where it is set, the notifier tool                                                      |
| Tools           | node, git, rex, tmux, jq, claude, opencode, and whether the current terminal is rex or tmux                        |
| Credentials     | `gh` login status, and whether `ATLASSIAN_API_KEY` and `CONTEXT7_API_KEY` are set                                  |
| Service folders | How many folders have kit files, how many are linked for each tool, how many still have copied files              |

Sample output (short):

```text
Credentials
  ✔ gh auth              logged in (github.com as <account>)
  ! ATLASSIAN_API_KEY    not set (the Atlassian MCP server needs it)
  ! CONTEXT7_API_KEY     not set (the Context7 MCP server needs it)
```

Marks: `✔` is good, `!` is a warning, `✘` is a problem, `-` is information only.

> [!NOTE]
>
> - The doctor never prints secret values. It shows `ATLASSIAN_API_KEY` and `CONTEXT7_API_KEY` as set or not set.
> - It sees only the environment of your shell. A variable that you set only in `.claude/settings.json` shows as not set.
> - The service folder count covers the Claude Code projects list (`~/.claude.json`), the folders in `KIT_MIGRATE_ROOTS`, and the current folder. If it shows copied folders, run `vck migrate`.
> - The exit code is 1 only if node, git, or the config dir is missing. Warnings do not change the exit code.

## Notifications

The kit can show a desktop notification when a session completes or when the agent asks for permission. This works in Claude Code and OpenCode.

Install the notifier tool for your OS:

- **macOS**: install `terminal-notifier`.

  ```bash
  brew install terminal-notifier
  ```

- **Linux**: install `notify-send`.

  ```bash
  # Debian / Ubuntu
  sudo apt install libnotify-bin
  # Fedora
  sudo dnf install libnotify
  # Arch
  sudo pacman -S libnotify
  ```

Notifications are off by default. To turn them on, set `VCK_NOTIFY=1` in your shell profile:

```bash
export VCK_NOTIFY=1
```

For Claude Code only, you can set it in `.claude/settings.local.json`:

```json
{
  "env": {
    "VCK_NOTIFY": "1"
  }
}
```

## Agent guards (recommended)

The kit has no guard hooks. For guards, install the `@sonht1109/agent-guards` package from the [agent-plugins](https://github.com/sonht1109/agent-plugins) repo. It works with Claude Code, GitHub Copilot, OpenCode, and Pi.

| Guard         | What it does                                                         |
| ------------- | -------------------------------------------------------------------- |
| `agentignore` | Stops agents from reading or writing protected files.                |
| `secretmask`  | Puts placeholders in place of secrets, so the model does not see them. |

Install:

```bash
npm i -g @sonht1109/agent-guards
agent-guards init            # create the global config files
agent-guards install all     # or: claude | copilot | opencode | pi
agent-guards doctor          # check the setup
```

For the config, the rules, and the limits, read the [agent-guards README](https://github.com/sonht1109/agent-plugins/tree/main/packages/agent-guards#readme).

> [!NOTE]
> **Move from the old kit guards**
>
> - Old kit versions had the `agentignore` and `vibeguard` hooks. The kit update removes them.
> - The package does not read the old files in `~/.config/vscode-copilot-kit/`. Copy your rules to `~/.config/agent-guards/`:
>   - `.agentignore` to `.agentignore`.
>   - `vibeguard.config.json` to `secretmask.config.json`.
> - Then delete the old files. `vibeguard.config.json` can hold secret keywords.
> - The placeholder prefix is now `__SECRET_`. Old `__VG_` placeholders do not work.

## Workflows

Step-by-step guides for common development tasks:

- 🚀 [Feature Implementation Workflow](./docs/workflows/feature-implement-workflow.md) - Plan, implement, and deliver features
- 🔍 [Code Review Workflow](./docs/workflows/code-review-workflow.md) - Review local changes or PRs, incl. breaking changes and cross-service impact
- 📝 [Pull Request Workflow](./docs/workflows/pull-request-workflow.md) - Create and manage pull requests

## Docs

- Skills (source files in `.github/skills/`):
  - [code-review-ocr](./.github/skills/code-review-ocr/SKILL.md) - Review a diff with open-code-review, against the requirement.
  - [confluence](./.github/skills/confluence/SKILL.md) - Read and edit Confluence pages without broken lists or dashes.
  - [cook](./.github/skills/cook/SKILL.md) - Implement, test, review, and fix one task, with one subagent for each step.
  - [create-pr](./.github/skills/create-pr/SKILL.md) - Open a PR and watch it until it is ready to merge.
  - [deliver](./.github/skills/deliver/SKILL.md) - From a ticket to merged PRs, in one or more repos. See [Deliver](#deliver).
  - [developer](./.github/skills/developer/SKILL.md) - Backend conventions and Figma-to-code.
  - [doc-writing](./.github/skills/doc-writing/SKILL.md) - Style, dash, and Markdown rules for docs (RFC, spec, README, wiki).
  - [git](./.github/skills/git/SKILL.md) - Commit messages, branch names, and PR rules.
  - [jira-ticket-analysis](./.github/skills/jira-ticket-analysis/SKILL.md) - Collect the requirements of a JIRA ticket.
  - [jira-to-spec](./.github/skills/jira-to-spec/SKILL.md) - Write a spec from a JIRA ticket.
  - [planning](./.github/skills/planning/SKILL.md) - Requirements, design, and a task list before coding.
  - [review-pr-ocr](./.github/skills/review-pr-ocr/SKILL.md) - Review a PR against the requirement and conventions. For more than one PR, it opens one session per PR (rex or tmux tab), each in the local clone of its repo.
  - [sentry](./.github/skills/sentry/SKILL.md) - Use the Sentry CLI to read issues and events.
  - [test-writing](./.github/skills/test-writing/SKILL.md) - Write tests that cover happy, error, and edge cases.
  - [worktree](./.github/skills/worktree/SKILL.md) - Make a git worktree for parallel work.

## Deliver

`/deliver <ticket | spec file | raw requirement | resume>` takes one task to PRs in one or more repos. It runs `jira-to-spec`, then `cook`, then `create-pr`. It keeps its progress in a state file (`notes/deliver/<ticket>-<subject>/state.md`), so you can stop and say `resume deliver` later, also in a new session.

### How it works

1. **Spec.** A subagent writes the spec. If it has blocking questions, deliver asks you. Then you approve the spec (the spec gate). The `### Repos` table of the spec decides if the task is single-repo or multi-repo.
2. **Build.** `cook` implements, tests, reviews, and fixes each repo.
   - Multi-repo: one **cook worker** session for each repo, in its own terminal tab. The repos cook at the same time. A cook worker closes its tab when its repo is cooked.
   - Single-repo: cook runs in your current session.
   - If one repo finds a wrong contract (API, queue, DB) that another repo must fix, it writes it to `cross-repo.md`. Deliver asks you, then sends the change to the other repo.
3. **PR.** When all repos are cooked, deliver starts one **PR worker** session for each repo, in a new tab named `<repo>-pr`. The PR worker opens the PR and watches it. It fixes review comments and failed checks, and merges the PR in the Repos table order (unless you use `--no-auto-merge`). Then it writes a report and closes its tab.
4. **Done.** Deliver gives a summary: the PR links, test results, review findings, and open items.

Why separate sessions: a PR watch can take days and many wake-ups, and each wake-up reads the full context again. A PR worker starts with a small context, so the watch costs much less than in the large context of the cook session.

Options: `--no-spec-gate`, `--no-auto-merge`, `--worktree`, `--sequential`, a target branch (default `develop`), and extra instructions that change the plan.

### Run deliver in rex or tmux

Deliver opens worker tabs only if your Claude session runs inside **rex** or **tmux**. We recommend it:

| Your terminal            | What deliver does                                                                                                                                                                                |
| ------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| rex (`REX_BLOCK` is set) | Recommended. Cook workers and PR workers open as rex tabs.                                                                                                                                       |
| tmux (`TMUX` is set)     | Same as rex, with tmux windows.                                                                                                                                                                  |
| Neither                  | Multi-repo: deliver asks you to install rex or tmux, or to cook all repos one by one in this session. Single-repo: works, but the PR watch runs in your large current session, which costs more. |

- Use rex if you already work in the Rex terminal. Else use tmux.
- Start `claude` inside a rex or tmux tab, so that the session sees `REX_BLOCK` or `TMUX`.
- Workers start with `zsh -ic`, so they get the env of your `~/.zshrc` (for example `GH_TOKEN`). Make sure that `gh` works in a new terminal tab.
- Answer the questions of a worker in its own tab. Do not close a worker tab yourself. If a tab closes too early, say `resume deliver` in the first session. It starts the worker again from its status file.

## Model routing

Skills do not name a model. They give each subagent a **model tier**. When a skill starts a subagent, it reads the tier file of your device and sets that model.

The tier file is `~/.config/vscode-copilot-kit/model-tiers.conf` (or `$KIT_CONFIG_DIR/model-tiers.conf`). Setup and update create it from [`model-tiers.conf.example`](./model-tiers.conf.example). Edit it to change the models. No setup is needed after an edit.

| Tier       | Use for                                          | Claude Code (default) | OpenCode      |
| ---------- | ------------------------------------------------ | --------------------- | ------------- |
| `light`    | Mechanical work (for example links in PR bodies) | `haiku`               | default model |
| `standard` | Tests, code search, PR creation, spec edits      | `sonnet`              | default model |
| `main`     | Design, implementation, review, fixes            | `inherit`             | default model |

- `inherit`, an empty value, or no line: the skill sets no model, so the subagent uses the model of the main session.
- If the file is missing, the skill tells you once and sets no models.
- A tool that cannot set a model for one subagent call ignores the file.

## Use your local MD

In case you want to use your local MD files along with the kit, you can create files with `*.local.*` in name or `*-local/` folders.

Eg:

```markdown
.github/agents/code-reviewer.local.agent.md
.claude/skills/project-local/SKILL.md
.opencode/commands/command.local.md
```

These files/folders will be preserved during the setup process and won't be overwritten by the kit.

## How to contribute

Contributions are welcome! To contribute, please fork the repository, make your changes in a new branch, and submit a pull request. Follow these steps:

1. Fork the repository and clone it to your local machine and checkout a new branch.
2. If you desire to add new prompts/skills/instructions, please make sure to add them into `.github/` folder first. This is very **_important_** Then run scripts to sync to other tools like opencode and claudecode:

```bash
bash ./migrate-tools.sh
```

In a skill, give each subagent a model tier (`light`, `standard`, or `main`), not a model name. See [Model routing](#model-routing).

3. If you desire to add other things which are specific to a tool, like `.github/hooks`, `.claude/settings.json`, `.opencode/plugins`, etc., please add them into the corresponding folder and make sure to update the setup scripts if needed.

4. Commit and create PR
