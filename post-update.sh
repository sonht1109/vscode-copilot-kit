#!/usr/bin/env bash

# pull-update.sh runs this file after the pull, so this is always the new version.
# Put new update steps here. Do not change pull-update.sh for them.

set -euo pipefail

KIT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Old versions of pull-update.sh move the kit to the main branch.
# Move the kit to the latest release tag. pull-update.sh runs this file again from that tag.
if git -C "$KIT_ROOT" symbolic-ref -q HEAD >/dev/null 2>&1; then
  echo "Moving the kit from a branch to the latest release tag..."
  if bash "$KIT_ROOT/pull-update.sh"; then
    exit 0
  fi
  echo "⚠️  Cannot move the kit to a release tag. The kit stays on its branch." >&2
fi

echo "Running post-update steps..."

# Compare kit-state.json with config-versions.json and replace old config files.
if ! bash "$KIT_ROOT/setup-config.sh"; then
  echo "❌ Cannot update the config files. Run 'bash $KIT_ROOT/post-update.sh' again." >&2
  exit 1
fi

# Link the kit items in service folders that old setup copied. A failure does not stop the update.
if ! bash "$KIT_ROOT/migrate-copied-repos.sh"; then
  echo "⚠️  Some copied kit items are not linked. Run 'vck migrate' again." >&2
fi

echo "✅ Post-update steps are done."
