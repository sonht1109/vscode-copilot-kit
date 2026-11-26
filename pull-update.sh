#!/usr/bin/env bash

set -euo pipefail

KIT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BRANCH="master"

git_kit() {
  git -C "$KIT_ROOT" "$@"
}

echo "Fetching latest changes for the kit at $KIT_ROOT..."

if ! git_kit fetch origin "$BRANCH"; then
  echo "Error: cannot fetch origin/$BRANCH. Check your network and git access." >&2
  exit 1
fi

echo "Discarding all local changes and moving to $BRANCH..."

# Ignored files stay. User *.local.* files and *-local/ folders are ignored.
if ! git_kit checkout -f -B "$BRANCH" "origin/$BRANCH" \
  || ! git_kit reset --hard "origin/$BRANCH" \
  || ! git_kit clean -fd; then
  echo "Error: cannot reset the kit to origin/$BRANCH." >&2
  exit 1
fi

echo "✅ Kit is now at $(git_kit log -1 --format='%h %s')"
