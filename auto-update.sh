#!/usr/bin/env bash

# Session start hooks run this file. It prints one line for the user, or nothing.
# It must be fast and it must never stop the session start. It always exits 0.
#
# Flow, one step for each session start:
#   1. Fetch the tags in the background (at most once in KIT_UPDATE_INTERVAL_MIN minutes).
#   2. A newer local tag is found: tell the user. Apply it at the next session start.
#   3. Apply the newer tag.
#
# Set KIT_AUTO_UPDATE=0 to stop this check.

KIT_ROOT="$(cd -P "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/vscode-copilot-kit"
PENDING_FILE="$CACHE_DIR/pending-version"
FETCH_STAMP="$CACHE_DIR/last-fetch"
LOCK_DIR="$CACHE_DIR/update.lock"
LOG_FILE="$CACHE_DIR/update.log"
FETCH_INTERVAL_MIN="${KIT_UPDATE_INTERVAL_MIN:-1440}"

git_kit() {
  git -C "$KIT_ROOT" "$@"
}

fetch_in_background() {
  if [[ -n "$(find "$FETCH_STAMP" -mmin "-$FETCH_INTERVAL_MIN" 2>/dev/null)" ]]; then
    return 0
  fi
  touch "$FETCH_STAMP" 2>/dev/null || return 0

  # No prompt and short timeouts, so a bad network cannot hang the job.
  (
    export GIT_TERMINAL_PROMPT=0
    export GIT_SSH_COMMAND="${GIT_SSH_COMMAND:-ssh -o BatchMode=yes -o ConnectTimeout=10}"
    git_kit -c http.lowSpeedLimit=1000 -c http.lowSpeedTime=20 \
      fetch --tags --force --quiet origin
  ) </dev/null >/dev/null 2>&1 &
}

main() {
  [[ "${KIT_AUTO_UPDATE:-1}" == "0" ]] && return 0
  command -v git >/dev/null 2>&1 || return 0

  # A kit on a branch is a dev copy. Only a kit on a release tag updates itself.
  git_kit symbolic-ref -q HEAD >/dev/null 2>&1 && return 0
  local current
  current="$(git_kit describe --tags --exact-match --match 'v[0-9]*' HEAD 2>/dev/null)" || return 0

  mkdir -p "$CACHE_DIR" 2>/dev/null || return 0

  # Two sessions can start at the same time. Only one does the check.
  if ! mkdir "$LOCK_DIR" 2>/dev/null; then
    [[ -n "$(find "$LOCK_DIR" -maxdepth 0 -mmin +10 2>/dev/null)" ]] || return 0
    rm -rf "$LOCK_DIR"
    mkdir "$LOCK_DIR" 2>/dev/null || return 0
  fi
  trap 'rm -rf "$LOCK_DIR"' EXIT

  local latest pending
  latest="$(git_kit tag -l 'v[0-9]*' --sort=-v:refname | sed -n 1p)"
  pending="$(cat "$PENDING_FILE" 2>/dev/null)"

  if [[ -z "$latest" || "$latest" == "$current" ]]; then
    rm -f "$PENDING_FILE"
  elif [[ -n "$pending" ]]; then
    if bash "$KIT_ROOT/pull-update.sh" --no-fetch >"$LOG_FILE" 2>&1; then
      rm -f "$PENDING_FILE"
      local note=""
      if grep -q "Replaced" "$LOG_FILE" 2>/dev/null; then
        note=" Some config files were replaced. Copy your own rules back from the backups. See $LOG_FILE"
      fi
      if grep -q "Linked copied" "$LOG_FILE" 2>/dev/null; then
        note="$note Copied kit files in service folders are now links to the kit. See $LOG_FILE"
      fi
      if grep -q "copied kit items are not linked" "$LOG_FILE" 2>/dev/null; then
        note="$note Some copied kit files are not linked. Run: vck migrate"
      fi
      echo "Agent kit updated: $current -> $latest.$note"
    else
      echo "Agent kit update to $latest failed. See $LOG_FILE, then run: vck update"
    fi
  else
    echo "$latest" >"$PENDING_FILE"
    echo "Agent kit $latest is available (current: $current). It will be applied at the next session start."
  fi

  fetch_in_background
}

# Bash reads a script while it runs it. The update replaces this file, so read all of it first.
main "$@"
exit 0
