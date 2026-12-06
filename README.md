# Vscode Copilot Kit

A collection of MD files that helps interact with VSCode Copilot agent.

## Installation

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
  version            Show the kit version
  help               Show this help message

Targets:
  copilot            Setup VSCode Copilot files (default)
  opencode           Setup Opencode files
  claude             Setup Claudecode files
  all                Setup all supported tools
```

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

That's it. You can start using the kit. Check the usage below to know how to use this kit.

### MCP Server

This kit will use MCP server to interact with external data resource. Suggest installing JIRA + Github MCP server in VSCode.

<details>
<summary>For example: VSCode copilot (Click to expand)</summary>

```json
{
  "inputs": [
    {
      "type": "promptString",
      "id": "github_token",
      "description": "GitHub Personal Access Token",
      "password": true
    },
    {
      "type": "promptString",
      "id": "atlassian_token",
      "description": "Atlassian API Token",
      "password": true
    }
  ],
  "servers": {
    "atlassian-mcp": {
      "command": "docker",
      "args": [
        "run",
        "-i",
        "--rm",
        "-e",
        "CONFLUENCE_URL",
        "-e",
        "CONFLUENCE_USERNAME",
        "-e",
        "CONFLUENCE_API_TOKEN",
        "-e",
        "JIRA_URL",
        "-e",
        "JIRA_USERNAME",
        "-e",
        "JIRA_API_TOKEN",
        "ghcr.io/sooperset/mcp-atlassian:latest"
      ],
      "env": {
        "CONFLUENCE_URL": "https://<org>.atlassian.net/wiki",
        "CONFLUENCE_USERNAME": "<username>@<org>.com", // replace your email
        "CONFLUENCE_API_TOKEN": "${env:ATLASSIAN_API_TOKEN}", // this one is configured below. Avoid hardcoding here
        "JIRA_URL": "https://<org>.atlassian.net",
        "JIRA_USERNAME": "<username>@<org>.com", // replace your email
        "JIRA_API_TOKEN": "${env:ATLASSIAN_API_TOKEN}" // this one is configured below. Avoid hardcoding here
      },
      "type": "stdio"
    },
    "playwright": {
      "command": "npx",
      "args": [
        "-y",
        "@playwright/mcp@latest",
        "install-browser",
        "chrome-for-testing"
      ]
    },
    "sequentialthinking-mcp": {
      "command": "docker",
      "args": ["run", "--rm", "-i", "mcp/sequentialthinking"]
    }
  }
}
```

</details>

<details>
<summary>For example: Opencode (Click to expand)</summary>

```json ~/.config/opencode/opencode.json
{
  "$schema": "https://opencode.ai/config.json",
  "mcp": {
    "atlassian-mcp": {
      "enabled": true,
      "type": "local",
      "command": [
        "docker",
        "run",
        "-i",
        "--rm",
        "-e",
        "CONFLUENCE_URL",
        "-e",
        "CONFLUENCE_USERNAME",
        "-e",
        "CONFLUENCE_API_TOKEN",
        "-e",
        "JIRA_URL",
        "-e",
        "JIRA_USERNAME",
        "-e",
        "JIRA_API_TOKEN",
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
    "sequentialthinking": {
      "type": "local",
      "command": ["docker", "run", "--rm", "-i", "mcp/sequentialthinking"]
    },
    "context7": {
      "type": "remote",
      "url": "https://mcp.context7.com/mcp",
      "headers": {
        "CONTEXT7_API_KEY": "{env:CONTEXT7_API_KEY}"
      },
      "enabled": true
    }
  }
}
```

</details>

<details>
<summary>For example: Claudecode (Click to expand)</summary>

```json ~/.claude.json
{
  "mcpServers": {
    "atlassian-mcp": {
      "command": "docker",
      "args": [
        "run",
        "-i",
        "--rm",
        "-e",
        "CONFLUENCE_URL",
        "-e",
        "CONFLUENCE_USERNAME",
        "-e",
        "CONFLUENCE_API_TOKEN",
        "-e",
        "JIRA_URL",
        "-e",
        "JIRA_USERNAME",
        "-e",
        "JIRA_API_TOKEN",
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
      "type": "stdio"
    },
    "sequentialthinking-mcp": {
      "command": "docker",
      "args": ["run", "--rm", "-i", "mcp/sequentialthinking"]
    },
    "context7-mcp": {
      "type": "http",
      "url": "https://mcp.context7.com/mcp",
      "headers": {
        "CONTEXT7_API_KEY": "${CONTEXT7_API_KEY}"
      }
    },
    "figma-mcp": {
      "url": "http://localhost:3845/mcp",
      "type": "http"
    }
  }
}
```

</details>

Make sure to setup your env var as well. For example, im using **zsh**:

```bash
echo 'export GH_TOKEN=<gh_token>' >> ~/.zshrc
echo 'export ATLASSIAN_API_KEY=<atlassian_api_key>' >> ~/.zshrc

source ~/.zshrc
```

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

## Vibeguard

Vibeguard puts placeholders like `__VG_<CATEGORY>_<12 hex chars>__` in place of secrets in tool output. The agent does not see the real values. The hook puts the real values back before a tool runs.

The built-in secret rules (API keys, tokens, private keys) are always on. You can add more rules in `~/.config/vscode-copilot-kit/vibeguard.config.json`. Setup creates this file with no extra rules. A `vibeguard.config.json` in the project folder, or the file in `$VIBEGUARD_CONFIG`, is used first.

Sample config:

```json
{
  "enabled": true,
  "debug": false,
  "block_unknown_placeholders": true,
  "session": {
    "ttl": "12h",
    "max_mappings": 100000
  },
  "patterns": {
    "keywords": [
      { "value": "my-api-key-123", "category": "API_KEY" },
      { "value": "secret keyword", "category": "SECRET" }
    ],
    "regex": [{ "pattern": "(?i)acme-[0-9]{6}", "category": "ACME_ID" }],
    "exclude": ["example.com", "localhost", "127.0.0.1", "0.0.0.0"]
  }
}
```

- `keywords`: exact text to mask.
- `regex`: patterns to mask. The `category` is used in the placeholder name.
- `exclude`: values that are never masked.
- `session.ttl`: how long a placeholder stays valid.
- `block_unknown_placeholders`: stop a tool call that has a placeholder with no known value.

The placeholder prefix is fixed at `__VG_`. You cannot change it.

> [!WARNING]
> **Limits**
>
> - Vibeguard stops accidental leaks in normal tool output. It does not stop an agent that tries to get a secret on purpose.
> - It masks only text that matches a rule. If a command changes how a secret looks before it prints it, the secret is not masked.
> - It checks only tool calls. Text that you type or paste, and files loaded at session start, are not masked.
> - Do not keep high-risk secrets where the agent can read them. Use a secret manager, or give the agent keys with low access.

## Agentignore

The agentignore guard stops agents from reading or writing protected files. It checks file tools and shell commands.

Global rules are in `~/.config/vscode-copilot-kit/.agentignore`. Setup creates this file from `.agentignore.example`. Patterns in the global file are relative to `$HOME`. A project can also have `.agentignore` files. Each one is relative to its own folder.

Syntax:

```text
<pattern> [ : read|write|both ]   default ops: both
!pattern                          exception, the last matching line wins
dir/                              matches directories only
/abs/path    ~/home/path          absolute and home-relative paths
%recursive=off                    turn off the recursive-read check
# comment                         (a comment must be on its own line)
```

Sample rules:

```text
# Agents can read the rules, but cannot change them.
.agentignore : write

# Block read and write. It holds secret keywords.
vibeguard.config.json

# Block a folder.
secrets/
```

Built-in defaults are always on. You can turn one off with a `!` line. They cover `.env` files, private keys and keystores, `.npmrc`, `.netrc`, `.ssh/`, `.aws/` and `.gnupg/`. Exceptions: `.env.example`, `.env.sample`, `.env.template`, `.env.dist` and `*.pub`.

> [!WARNING]
> **Limits**
>
> - The guard checks the command text before the command runs. It cannot see a file name that a command builds when it runs, for example from a variable or a script. The guard stops accidental access. It does not stop an agent that tries to get past it on purpose.
> - For strong protection, use OS file permissions, for example `chmod 444`, or the Claude Code sandbox.

## Workflows

Step-by-step guides for common development tasks:

- 🚀 [Feature Implementation Workflow](./docs/workflows/feature-implement-workflow.md) - Plan, implement, and deliver features
- 🔍 [Code Review Workflow](./docs/workflows/code-review-workflow.md) - Review local changes or PRs, incl. breaking changes and cross-service impact
- 📝 [Pull Request Workflow](./docs/workflows/pull-request-workflow.md) - Create and manage pull requests

## Docs

- Skills (source files in `.github/skills/`):
  - [code-review-ocr](./.github/skills/code-review-ocr/SKILL.md) - Review a diff with open-code-review, against the requirement.
  - [cook](./.github/skills/cook/SKILL.md) - Implement, test, review, and fix one task, with one subagent for each step.
  - [create-pr](./.github/skills/create-pr/SKILL.md) - Open a PR and watch it until it is ready to merge.
  - [deliver](./.github/skills/deliver/SKILL.md) - From a ticket to merged PRs, in one or more repos. See [Deliver](#deliver).
  - [developer](./.github/skills/developer/SKILL.md) - Backend conventions and Figma-to-code.
  - [git](./.github/skills/git/SKILL.md) - Commit messages, branch names, and PR rules.
  - [jira-ticket-analysis](./.github/skills/jira-ticket-analysis/SKILL.md) - Collect the requirements of a JIRA ticket.
  - [jira-to-spec](./.github/skills/jira-to-spec/SKILL.md) - Write a spec from a JIRA ticket.
  - [markdown](./.github/skills/markdown/SKILL.md) - Rules for Markdown files.
  - [planning](./.github/skills/planning/SKILL.md) - Requirements, design, and a task list before coding.
  - [review-pr-ocr](./.github/skills/review-pr-ocr/SKILL.md) - Review a PR against the requirement and conventions.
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
