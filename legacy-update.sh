#!/usr/bin/env bash

# Old CLI versions ran "setup --copy" or "setup --link" in the current folder after they pulled the kit.
# Those versions do not run post-update.sh. The setup files call this file when they get one of those flags.
# It finishes the update: it moves the kit to a release tag, runs the post-update steps,
# and links the copied kit files in the current folder.

set -uo pipefail

KIT_ROOT="$(cd -P "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "An old kit version started this update. Setup always uses links now. Finishing the update..."

status=0
if ! bash "$KIT_ROOT/post-update.sh"; then
  echo "❌ The post-update steps failed. Run 'vck update' again." >&2
  status=1
fi

# The current folder can be missing from the projects list. Check it too.
if [[ "$(pwd -P)" != "$KIT_ROOT" ]]; then
  bash "$KIT_ROOT/migrate-copied-repos.sh" "$(pwd -P)" || status=1
fi

echo "To link the kit in a new folder, run: vck setup [copilot|claude|opencode|all]"
exit "$status"
