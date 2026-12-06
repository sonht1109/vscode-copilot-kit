#!/usr/bin/env bash

set -euo pipefail

echo -e "\n🚀🚀🚀 Setting up Configuration files ...\n"

# Absolute path of this script
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

CONFIG_DIR="${KIT_CONFIG_DIR:-$HOME/.config/vscode-copilot-kit}"
VERSIONS_FILE="$SCRIPT_DIR/config-versions.json"
STATE_FILE="$CONFIG_DIR/kit-state.json"

mkdir -p "$CONFIG_DIR"

# Print the version of a key in a JSON file. Print 0 if the file or the key is missing or bad.
read_version() {
  node -e '
    try {
      const v = JSON.parse(require("fs").readFileSync(process.argv[1], "utf8"))[process.argv[2]];
      console.log(Number.isInteger(v) && v > 0 ? v : 0);
    } catch {
      console.log(0);
    }
  ' "$1" "$2"
}

write_version() {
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
  ' "$STATE_FILE" "$1" "$2" || echo "⚠️  Cannot save the $1 version in $STATE_FILE" >&2
}

# Copy a config file that has a version in config-versions.json.
# When the kit version is newer than the device version, back up the old file and replace it.
install_versioned() {
  local key="$1" src="$2" dest="$3"

  if ! command -v node >/dev/null 2>&1; then
    echo "⚠️  node is not found. $dest is not updated." >&2
    cp -n "$src" "$dest" || true
    return 0
  fi

  local want have backup
  want="$(read_version "$VERSIONS_FILE" "$key")"
  have="$(read_version "$STATE_FILE" "$key")"

  if [[ ! -e "$dest" ]]; then
    if ! cp "$src" "$dest"; then
      echo "❌ Cannot create $dest" >&2
      return 1
    fi
    write_version "$key" "$want"
    echo "📄 Created $dest (version $want)"
    return 0
  fi

  if (( have >= want )); then
    return 0
  fi

  backup="$dest.bak-$(date +%Y%m%d-%H%M%S)"
  if ! cp -p "$dest" "$backup"; then
    echo "❌ Cannot back up $dest. The file is not changed." >&2
    return 1
  fi
  if ! cp "$src" "$dest"; then
    echo "❌ Cannot replace $dest. Your old file is in $backup" >&2
    return 1
  fi
  write_version "$key" "$want"
  echo "⚠️  Replaced $dest with version $want (old version: $have)."
  echo "   Your old file is in $backup. Copy your own rules back from it."
}

install_versioned agentignore "$SCRIPT_DIR/.agentignore.example" "$CONFIG_DIR/.agentignore" || true

install_versioned vibeguard "$SCRIPT_DIR/vibeguard.config.json.example" "$CONFIG_DIR/vibeguard.config.json" || true
install_versioned model-tiers "$SCRIPT_DIR/model-tiers.conf.example" "$CONFIG_DIR/model-tiers.conf" || true
cp -n "$SCRIPT_DIR/.worktreeinclude.example" "$CONFIG_DIR/.worktreeinclude" || true
