#!/usr/bin/env bash

# Move the kit to the latest release tag (v*).
# Usage: pull-update.sh [--no-fetch]
#   --no-fetch  Use only the tags that are already on this device.

set -euo pipefail

KIT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FETCH=1

for arg in "$@"; do
  case "$arg" in
    --no-fetch) FETCH=0 ;;
    *)
      echo "Error: unknown option: $arg" >&2
      exit 1
      ;;
  esac
done

git_kit() {
  git -C "$KIT_ROOT" "$@"
}

if (( FETCH )); then
  echo "Fetching release tags for the kit at $KIT_ROOT..."
  if ! git_kit fetch --tags --force origin; then
    echo "Error: cannot fetch from origin. Check your network and git access." >&2
    exit 1
  fi
fi

TAG="$(git_kit tag -l 'v[0-9]*' --sort=-v:refname | sed -n 1p)"
if [[ -z "$TAG" ]]; then
  echo "Error: no release tag (v*) found." >&2
  exit 1
fi

echo "Discarding all local changes and moving to $TAG..."

# Ignored files stay. User *.local.* files and *-local/ folders are ignored.
if ! git_kit checkout -f --detach "$TAG" || ! git_kit clean -fd; then
  echo "Error: cannot move the kit to $TAG." >&2
  exit 1
fi

echo "✅ Kit is now at $TAG"

# Run the post-update file from the new kit, not from this old copy.
if [[ -f "$KIT_ROOT/post-update.sh" ]]; then
  bash "$KIT_ROOT/post-update.sh"
fi
