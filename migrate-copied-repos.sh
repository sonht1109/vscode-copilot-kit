#!/usr/bin/env bash

# Old setup copied the kit files into service folders. Copies do not get kit updates.
# This file replaces each copied kit item with a symbolic link to the kit.
#
# Usage: migrate-copied-repos.sh [--dry-run] [--force] [folder ...]
#   --dry-run  Show the changes. Do not change files.
#   --force    Run again, also when kit-state.json marks the migration as done.
#   folder     Check only these folders. Implies --force. The done mark is not written.
#
# Without folders, it finds service folders in:
#   - the projects list of Claude Code (~/.claude.json)
#   - KIT_MIGRATE_ROOTS: a ":" list of root folders to search (for Copilot and OpenCode)
#
# A copied item moves to ~/.cache/vscode-copilot-kit/migrate-backup/<time>/.
# A copied item that the kit does not have now (old agents, commands, ...) also moves there.
# Files that git tracks are never changed.
# It marks the migration as done only when all items are linked.

set -uo pipefail

KIT_ROOT="$(cd -P "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIR="${KIT_CONFIG_DIR:-$HOME/.config/vscode-copilot-kit}"
STATE_FILE="$CONFIG_DIR/kit-state.json"
STATE_KEY="migrate-copied-repos"
STATE_VERSION=1
BACKUP_ROOT="${XDG_CACHE_HOME:-$HOME/.cache}/vscode-copilot-kit/migrate-backup/$(date +%Y%m%d-%H%M%S)"
CLAUDE_JSON="${CLAUDE_CONFIG_DIR:-$HOME}/.claude.json"

# Each line: <tool folder>|<file that only a kit install has>|<kit items>
TOOLS=(
  ".claude|.claude/scripts/hooks/dev-rules-reminder.js|agents commands skills scripts settings.json rules templates"
  ".github|.github/scripts/hooks/dev-rules-reminder.sh|instructions prompts skills hooks scripts agents templates"
  ".opencode|.opencode/plugins/notifications.ts|agents commands skills rules plugins templates"
)

DRY_RUN=0
FORCE=0
ARG_REPOS=()
LINKED=0
FAILED=0

for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY_RUN=1 ;;
    --force) FORCE=1 ;;
    -h|--help)
      sed -n '3,17p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    -*)
      echo "Error: unknown option: $arg" >&2
      exit 1
      ;;
    *) ARG_REPOS+=("$arg") ;;
  esac
done

(( ${#ARG_REPOS[@]} > 0 )) && FORCE=1

if ! command -v node >/dev/null 2>&1; then
  echo "⚠️  node is not found. Copied service folders are not checked." >&2
  exit 1
fi

read_state() {
  node -e '
    try {
      const v = JSON.parse(require("fs").readFileSync(process.argv[1], "utf8"))[process.argv[2]];
      console.log(Number.isInteger(v) && v > 0 ? v : 0);
    } catch {
      console.log(0);
    }
  ' "$STATE_FILE" "$STATE_KEY"
}

write_state() {
  mkdir -p "$CONFIG_DIR" 2>/dev/null
  node -e '
    const fs = require("fs");
    const [file, key, value] = process.argv.slice(1);
    let state = {};
    try {
      state = JSON.parse(fs.readFileSync(file, "utf8"));
    } catch {}
    if (!state || typeof state !== "object" || Array.isArray(state)) state = {};
    state[key] = Number(value);
    fs.writeFileSync(file, JSON.stringify(state, null, 2) + "\n");
  ' "$STATE_FILE" "$STATE_KEY" "$STATE_VERSION"
}

real_dir() {
  (cd -P "$1" 2>/dev/null && pwd)
}

# Print one folder on each line. Folders can repeat.
discover_repos() {
  if (( ${#ARG_REPOS[@]} > 0 )); then
    printf '%s\n' "${ARG_REPOS[@]}"
    return 0
  fi

  if [[ -f "$CLAUDE_JSON" ]]; then
    node -e '
      try {
        const data = JSON.parse(require("fs").readFileSync(process.argv[1], "utf8"));
        for (const p of Object.keys(data.projects || {})) console.log(p);
      } catch {
        console.error("⚠️  Cannot read the projects list in " + process.argv[1]);
      }
    ' "$CLAUDE_JSON"
  fi

  local root tool marker
  local IFS_OLD="$IFS"
  IFS=':'
  for root in ${KIT_MIGRATE_ROOTS:-}; do
    IFS="$IFS_OLD"
    [[ -d "$root" ]] || { echo "⚠️  Root folder not found: $root" >&2; continue; }
    for tool in "${TOOLS[@]}"; do
      marker="$(echo "$tool" | cut -d'|' -f2)"
      find "$root" -maxdepth 8 \( -name node_modules -o -name .git \) -prune -o \
        -path "*/$marker" -print 2>/dev/null | sed "s|/$marker\$||"
    done
    IFS=':'
  done
  IFS="$IFS_OLD"
}

# True when git tracks a file at this path or under it.
git_tracks() {
  local repo="$1" rel="$2"
  [[ -n "$(git -C "$repo" ls-files -- "$rel" 2>/dev/null | head -n 1)" ]]
}

# The kit does not have this item now. Move the old copy to the backup, the same as setup does.
retire_item() {
  local repo="$1" rel="$2"
  local target="$repo/$rel" backup="$BACKUP_ROOT$repo/$rel"

  if git_tracks "$repo" "$rel"; then
    echo "⏭️  Git tracks $target. Not changed."
    return 0
  fi

  if (( DRY_RUN )); then
    echo "Would remove old copied $target (backup: $backup)"
    return 0
  fi

  if ! mkdir -p "$(dirname "$backup")" || ! mv "$target" "$backup"; then
    echo "❌ Cannot move $target to the backup. Not changed." >&2
    FAILED=$((FAILED + 1))
    return 0
  fi
  echo "🗑️  Removed old copied $target (backup: $backup)"
}

# Copy *.local.* files and *-local/ folders from the backup into the kit item.
# setup.sh does the same. A file that is already in the kit stays.
restore_local_files() {
  local backup="$1" src="$2" entry name
  [[ -d "$backup" ]] || return 0
  for entry in "$backup"/*.local.* "$backup"/*-local; do
    [[ -e "$entry" ]] || continue
    name="$(basename "$entry")"
    if [[ -e "$src/$name" ]]; then
      echo "   ⚠️  $src/$name exists. Not replaced. Your file is in $entry"
      continue
    fi
    if cp -R "$entry" "$src/$name"; then
      echo "   ♻️  Restored $name to $src"
    else
      echo "   ⚠️  Cannot restore $name. Your file is in $entry" >&2
    fi
  done
}

link_item() {
  local repo="$1" rel="$2"
  local target="$repo/$rel" src="$KIT_ROOT/$rel"
  local backup="$BACKUP_ROOT$repo/$rel"

  if [[ -e "$target" ]] && git_tracks "$repo" "$rel"; then
    echo "⏭️  Git tracks $target. Not changed."
    return 0
  fi

  if (( DRY_RUN )); then
    if [[ -e "$target" ]]; then
      echo "Would link copied $target (backup: $backup)"
    else
      echo "Would link missing $target"
    fi
    return 0
  fi

  if [[ -e "$target" ]]; then
    if ! mkdir -p "$(dirname "$backup")" || ! mv "$target" "$backup"; then
      echo "❌ Cannot move $target to the backup. Not changed." >&2
      FAILED=$((FAILED + 1))
      return 0
    fi
  fi

  if ! ln -s "$src" "$target"; then
    echo "❌ Cannot link $target." >&2
    if [[ -e "$backup" ]] && ! mv "$backup" "$target"; then
      echo "   Your copy is in $backup" >&2
    fi
    FAILED=$((FAILED + 1))
    return 0
  fi

  LINKED=$((LINKED + 1))
  if [[ -e "$backup" ]]; then
    echo "🔗 Linked copied $target (backup: $backup)"
    restore_local_files "$backup" "$src"
  else
    echo "🔗 Linked missing $target"
  fi
}

migrate_repo() {
  local repo="$1" tool dir marker items item

  for tool in "${TOOLS[@]}"; do
    dir="$(echo "$tool" | cut -d'|' -f1)"
    marker="$(echo "$tool" | cut -d'|' -f2)"
    items="$(echo "$tool" | cut -d'|' -f3)"

    # Only a copied kit install has the marker file as a real file, not through a link to the kit.
    [[ -f "$repo/$marker" ]] || continue
    case "$(real_dir "$(dirname "$repo/$marker")")" in
      "$KIT_ROOT"/*) continue ;;
    esac

    echo "Copied $dir kit files found in $repo"
    for item in $items; do
      [[ -L "$repo/$dir/$item" ]] && continue
      if [[ -e "$KIT_ROOT/$dir/$item" ]]; then
        link_item "$repo" "$dir/$item"
      elif [[ -e "$repo/$dir/$item" ]]; then
        retire_item "$repo" "$dir/$item"
      fi
    done
  done
}

main() {
  local done_version
  done_version="$(read_state 2>/dev/null)"
  [[ "$done_version" =~ ^[0-9]+$ ]] || done_version=0
  if (( ! FORCE && done_version >= STATE_VERSION )); then
    return 0
  fi

  echo "Checking service folders for copied kit files..."

  local home_real repo real
  home_real="$(real_dir "$HOME")"
  while IFS= read -r repo; do
    [[ -n "$repo" ]] || continue
    real="$(real_dir "$repo")" || continue
    # The home folder holds the user config of each tool, not a service.
    [[ "$real" == "$home_real" ]] && continue
    case "$real" in
      "$KIT_ROOT" | "$KIT_ROOT"/*) continue ;;
    esac
    migrate_repo "$real"
  done < <(discover_repos | sort -u)

  if (( DRY_RUN )); then
    echo "Dry run. No files changed."
    return 0
  fi

  echo "Copied kit items linked: $LINKED. Failed: $FAILED."
  if (( FAILED > 0 )); then
    return 1
  fi

  if (( ${#ARG_REPOS[@]} == 0 )) && ! write_state; then
    echo "⚠️  Cannot save the migration state in $STATE_FILE. It runs again at the next update." >&2
  fi
}

main
