#!/usr/bin/env bash

# Show the state of the kit on this device. It changes no files.
#
# Usage: doctor.sh [-v|--verbose]
#   -v, --verbose  Also list each service folder that has kit files.
#
# Each check is a soft check. A failed check shows a warning and the next check runs.
# Exit code: 1 if a required part is missing (node, git, config folder). Else 0.

set -uo pipefail

KIT_ROOT="$(cd -P "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIR="${KIT_CONFIG_DIR:-$HOME/.config/vscode-copilot-kit}"
STATE_FILE="$CONFIG_DIR/kit-state.json"
CLAUDE_JSON="${CLAUDE_CONFIG_DIR:-$HOME}/.claude.json"
VERBOSE=0

for arg in "$@"; do
  case "$arg" in
    -v|--verbose) VERBOSE=1 ;;
    -h|--help)
      sed -n '3,8p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    *)
      echo "Error: unknown option: $arg" >&2
      exit 1
      ;;
  esac
done

# Each line: <tool name>|<tool folder>|<file that only a kit install has>
TOOLS=(
  "claude|.claude|.claude/scripts/hooks/dev-rules-reminder.js"
  "copilot|.github|.github/scripts/hooks/dev-rules-reminder.sh"
  "opencode|.opencode|.opencode/plugins/notifications.ts"
)

if [[ -t 1 && -z "${NO_COLOR:-}" ]]; then
  C_OK=$'\033[32m' C_WARN=$'\033[33m' C_BAD=$'\033[31m' C_DIM=$'\033[2m' C_BOLD=$'\033[1m' C_OFF=$'\033[0m'
else
  C_OK="" C_WARN="" C_BAD="" C_DIM="" C_BOLD="" C_OFF=""
fi

WARNINGS=0
PROBLEMS=0
HAS_NODE=0
command -v node >/dev/null 2>&1 && HAS_NODE=1

section() {
  printf '\n%s%s%s\n' "$C_BOLD" "$1" "$C_OFF"
}

# Usage: row <ok|warn|bad|info> <label> <value>
row() {
  local mark color
  case "$1" in
    ok) mark="✔" color="$C_OK" ;;
    warn) mark="!" color="$C_WARN"; WARNINGS=$((WARNINGS + 1)) ;;
    bad) mark="✘" color="$C_BAD"; PROBLEMS=$((PROBLEMS + 1)) ;;
    *) mark="-" color="$C_DIM" ;;
  esac
  printf '  %s%s%s %-22s %s\n' "$color" "$mark" "$C_OFF" "$2" "$3"
}

note() {
  printf '      %s%s%s\n' "$C_DIM" "$1" "$C_OFF"
}

real_dir() {
  (cd -P "$1" 2>/dev/null && pwd)
}

# Print the first line of a command output. Stop the command after 3 seconds.
first_line() {
  if command -v timeout >/dev/null 2>&1; then
    timeout 3 "$@" 2>/dev/null | head -n 1
  else
    "$@" 2>/dev/null | head -n 1
  fi
}

check_kit() {
  section "Kit"

  local version ref
  version="$(git -C "$KIT_ROOT" describe --tags --always 2>/dev/null)"
  row info "Version" "${version:-unknown}"
  row info "Root dir" "$KIT_ROOT"

  if git -C "$KIT_ROOT" symbolic-ref -q HEAD >/dev/null 2>&1; then
    ref="$(git -C "$KIT_ROOT" symbolic-ref --short HEAD 2>/dev/null)"
    row info "Install mode" "branch '$ref' (dev copy, no automatic update)"
  else
    row ok "Install mode" "release tag"
  fi

  if [[ "${KIT_AUTO_UPDATE:-1}" == "0" ]]; then
    row info "Automatic update" "off (KIT_AUTO_UPDATE=0)"
  else
    row ok "Automatic update" "on"
  fi

  local pending
  pending="$(cat "${XDG_CACHE_HOME:-$HOME/.cache}/vscode-copilot-kit/pending-version" 2>/dev/null)"
  [[ -n "$pending" ]] && row info "Pending update" "$pending (applies at the next session start)"

  if [[ -d "$CONFIG_DIR" ]]; then
    row ok "Config dir" "$CONFIG_DIR"
  else
    row bad "Config dir" "$CONFIG_DIR (not found). Run: vck setup"
  fi
}

# Print the version state of one config key: "ok", "outdated <have> <want>" or "unknown".
config_version_state() {
  (( HAS_NODE )) || { echo unknown; return; }
  node -e '
    const fs = require("fs");
    const read = (f) => {
      try {
        const v = JSON.parse(fs.readFileSync(f, "utf8"));
        return v && typeof v === "object" ? v : {};
      } catch {
        return {};
      }
    };
    const [wantFile, haveFile, key] = process.argv.slice(1);
    const want = Number(read(wantFile)[key]) || 0;
    const have = Number(read(haveFile)[key]) || 0;
    console.log(have >= want ? "ok" : "outdated " + have + " " + want);
  ' "$KIT_ROOT/config-versions.json" "$STATE_FILE" "$1" 2>/dev/null || echo unknown
}

check_config_files() {
  section "Config files"

  local entry file key path state
  # Each entry: <file name>|<key in config-versions.json, or empty>
  for entry in "model-tiers.conf|model-tiers" ".worktreeinclude|"; do
    file="${entry%%|*}"
    key="${entry##*|}"
    path="$CONFIG_DIR/$file"
    if [[ ! -f "$path" ]]; then
      row warn "$file" "missing. Run: vck setup"
      continue
    fi
    if [[ -z "$key" ]]; then
      row ok "$file" "found"
      continue
    fi
    state="$(config_version_state "$key")"
    case "$state" in
      ok) row ok "$file" "found, version is current" ;;
      outdated*)
        # shellcheck disable=SC2086
        set -- $state
        row warn "$file" "found, old version ($2, kit has $3). Run: vck update"
        ;;
      *) row ok "$file" "found (version not checked)" ;;
    esac
  done
}

check_notify() {
  section "Notifications"

  local source=""
  if [[ "${VCK_NOTIFY:-}" == "1" ]]; then
    source="shell env"
  elif (( HAS_NODE )); then
    source="$(node -e '
      const fs = require("fs");
      const path = require("path");
      const files = [
        path.join(process.cwd(), ".claude", "settings.local.json"),
        path.join(process.cwd(), ".claude", "settings.json"),
        path.join(process.env.CLAUDE_CONFIG_DIR || path.join(require("os").homedir(), ".claude"), "settings.json"),
      ];
      for (const f of files) {
        try {
          if (JSON.parse(fs.readFileSync(f, "utf8")).env?.VCK_NOTIFY === "1") {
            console.log(f);
            break;
          }
        } catch {}
      }
    ' 2>/dev/null)"
  fi

  if [[ -n "$source" ]]; then
    row ok "VCK_NOTIFY" "on ($source)"
  else
    row info "VCK_NOTIFY" "off (set VCK_NOTIFY=1 to turn on)"
  fi

  local notifier=""
  if command -v terminal-notifier >/dev/null 2>&1; then
    notifier="terminal-notifier"
  elif command -v notify-send >/dev/null 2>&1; then
    notifier="notify-send"
  fi
  if [[ -n "$notifier" ]]; then
    row ok "Notifier tool" "$notifier"
  elif [[ -n "$source" ]]; then
    row warn "Notifier tool" "not found. Install terminal-notifier (macOS) or notify-send (Linux)"
  else
    row info "Notifier tool" "not installed"
  fi
}

check_tool() {
  # Usage: check_tool <command> <required|optional> [version args...]
  local cmd="$1" need="$2" version=""
  shift 2
  if ! command -v "$cmd" >/dev/null 2>&1; then
    if [[ "$need" == "required" ]]; then
      row bad "$cmd" "not installed (required)"
    else
      row info "$cmd" "not installed"
    fi
    return
  fi
  (( $# > 0 )) && version="$(first_line "$cmd" "$@")"
  row ok "$cmd" "${version:-installed} ${C_DIM}($(command -v "$cmd"))${C_OFF}"
}

check_tools() {
  section "Tools"

  check_tool node required --version
  check_tool git required --version
  check_tool rex optional --version
  check_tool tmux optional -V
  check_tool jq optional --version
  check_tool claude optional --version
  check_tool opencode optional --version

  if [[ -n "${REX_BLOCK:-}" ]]; then
    row info "Current terminal" "rex"
  elif [[ -n "${TMUX:-}" ]]; then
    row info "Current terminal" "tmux"
  else
    row info "Current terminal" "no rex or tmux (deliver cannot open worker tabs)"
  fi
}

check_credentials() {
  section "Credentials"

  # gh prints a masked token in its status. Show only the "Logged in" line.
  if ! command -v gh >/dev/null 2>&1; then
    row info "gh auth" "gh is not installed"
  else
    local out login
    if command -v timeout >/dev/null 2>&1; then
      out="$(timeout 10 gh auth status 2>&1)"
    else
      out="$(gh auth status 2>&1)"
    fi
    if [[ $? -eq 0 ]]; then
      login="$(sed -n 's/^.*Logged in to \([^ ]*\) \(account\|as\) \([^ ]*\).*$/\1 as \3/p' <<<"$out" | head -n 1)"
      row ok "gh auth" "logged in${login:+ ($login)}"
    else
      row warn "gh auth" "not logged in. Run: gh auth login (or set GH_TOKEN)"
    fi
  fi

  # Show only if the variable is set. Never show the value.
  if [[ -n "${ATLASSIAN_API_KEY:-}" ]]; then
    row ok "ATLASSIAN_API_KEY" "set"
  else
    row warn "ATLASSIAN_API_KEY" "not set (the Atlassian MCP server needs it)"
  fi

  if [[ -n "${CONTEXT7_API_KEY:-}" ]]; then
    row ok "CONTEXT7_API_KEY" "set"
  else
    row warn "CONTEXT7_API_KEY" "not set (the Context7 MCP server needs it)"
  fi
}

# Print one service folder on each line. Folders can repeat.
discover_repos() {
  if (( HAS_NODE )) && [[ -f "$CLAUDE_JSON" ]]; then
    node -e '
      try {
        const data = JSON.parse(require("fs").readFileSync(process.argv[1], "utf8"));
        for (const p of Object.keys(data.projects || {})) console.log(p);
      } catch {}
    ' "$CLAUDE_JSON" 2>/dev/null
  fi

  local root tool marker
  local IFS_OLD="$IFS"
  IFS=':'
  for root in ${KIT_MIGRATE_ROOTS:-}; do
    IFS="$IFS_OLD"
    [[ -d "$root" ]] || continue
    for tool in "${TOOLS[@]}"; do
      marker="${tool##*|}"
      find "$root" -maxdepth 8 \( -name node_modules -o -name .git \) -prune -o \
        -path "*/$marker" -print 2>/dev/null | sed "s|/$marker\$||"
    done
    IFS=':'
  done
  IFS="$IFS_OLD"

  pwd
}

# Print "linked", "copied" or "none" for one tool in one folder.
tool_state() {
  local repo="$1" marker="$2" dir
  [[ -f "$repo/$marker" ]] || { echo none; return; }
  dir="$(real_dir "$(dirname "$repo/$marker")")"
  case "$dir" in
    "$KIT_ROOT"/*) echo linked ;;
    *) echo copied ;;
  esac
}

check_repos() {
  section "Service folders"

  local home_real repo real tool name marker state
  local total=0 copied_total=0 list=""
  local n_claude=0 n_copilot=0 n_opencode=0
  home_real="$(real_dir "$HOME")"

  while IFS= read -r repo; do
    [[ -n "$repo" ]] || continue
    real="$(real_dir "$repo")" || continue
    # The home folder holds the user config of each tool. It is not a service folder.
    [[ "$real" == "$home_real" ]] && continue
    case "$real" in
      "$KIT_ROOT" | "$KIT_ROOT"/*) continue ;;
    esac

    local found="" has_copy=0
    for tool in "${TOOLS[@]}"; do
      name="${tool%%|*}"
      marker="${tool##*|}"
      state="$(tool_state "$real" "$marker")"
      [[ "$state" == "none" ]] && continue
      found="$found $name:$state"
      [[ "$state" == "copied" ]] && has_copy=1
      if [[ "$state" == "linked" ]]; then
        case "$name" in
          claude) n_claude=$((n_claude + 1)) ;;
          copilot) n_copilot=$((n_copilot + 1)) ;;
          opencode) n_opencode=$((n_opencode + 1)) ;;
        esac
      fi
    done
    [[ -n "$found" ]] || continue

    total=$((total + 1))
    (( has_copy )) && copied_total=$((copied_total + 1))
    list="$list$real |$found"$'\n'
  done < <(discover_repos | sort -u)

  row info "With kit files" "$total"
  row info "Linked" "claude $n_claude, copilot $n_copilot, opencode $n_opencode"
  if (( copied_total > 0 )); then
    row warn "Copied (old setup)" "$copied_total. Run: vck migrate"
  else
    row ok "Copied (old setup)" "0"
  fi
  note "Searched: Claude projects list ($CLAUDE_JSON), KIT_MIGRATE_ROOTS, current folder."

  if (( VERBOSE )) && [[ -n "$list" ]]; then
    printf '%s' "$list" | while IFS= read -r line; do
      note "$line"
    done
  fi
}

main() {
  printf '%svck doctor%s\n' "$C_BOLD" "$C_OFF"

  check_kit
  check_config_files
  check_notify
  check_tools
  check_credentials
  check_repos

  printf '\n'
  if (( PROBLEMS > 0 )); then
    printf '%s✘ %d problem(s), %d warning(s).%s\n' "$C_BAD" "$PROBLEMS" "$WARNINGS" "$C_OFF"
    return 1
  elif (( WARNINGS > 0 )); then
    printf '%s! %d warning(s). No problems.%s\n' "$C_WARN" "$WARNINGS" "$C_OFF"
  else
    printf '%s✔ All checks passed.%s\n' "$C_OK" "$C_OFF"
  fi
}

# Run the checks in the background and show a spinner on stderr while they run.
# The spinner shows only when stderr is a terminal. Output stays clean in pipes.
OUT_FILE="$(mktemp 2>/dev/null)" || OUT_FILE=""
if [[ -z "$OUT_FILE" ]]; then
  main
  exit $?
fi

JOB_PID=""
cleanup() {
  [[ -n "$JOB_PID" ]] && kill "$JOB_PID" 2>/dev/null
  [[ -t 2 ]] && printf '\r\033[K' >&2
  rm -f "$OUT_FILE"
}
trap cleanup EXIT
trap 'exit 130' INT TERM

main >"$OUT_FILE" 2>&1 &
JOB_PID=$!

if [[ -t 2 ]]; then
  case "${LC_ALL:-${LC_CTYPE:-${LANG:-}}}" in
    *[Uu][Tt][Ff]*) FRAMES=('⠋' '⠙' '⠹' '⠸' '⠼' '⠴' '⠦' '⠧' '⠇' '⠏') ;;
    *) FRAMES=('|' '/' '-' '\') ;;
  esac
  i=0
  while kill -0 "$JOB_PID" 2>/dev/null; do
    printf '\r%s Checking the kit ...' "${FRAMES[i % ${#FRAMES[@]}]}" >&2
    i=$((i + 1))
    sleep 0.1
  done
fi

wait "$JOB_PID"
STATUS=$?
JOB_PID=""
[[ -t 2 ]] && printf '\r\033[K' >&2
cat "$OUT_FILE"
exit "$STATUS"
