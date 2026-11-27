#!/bin/bash
# notify.sh
# Usage: notify.sh -title TITLE [-subtitle SUBTITLE] -message MESSAGE

# Notifications are off by default. Set VCK_NOTIFY=1 to turn them on.
[ "$VCK_NOTIFY" = "1" ] || exit 0

BASH_SOURCE_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
ICON="$BASH_SOURCE_DIR/opencode-logo.svg"

if command -v terminal-notifier >/dev/null 2>&1; then
  terminal-notifier "$@" \
    -sound default \
    -appIcon "file://$ICON" \
    -sender "com.apple.Terminal"
elif command -v notify-send >/dev/null 2>&1; then
  # notify-send does not accept the terminal-notifier options.
  # Read them and send the title and body as arguments.
  TITLE=""
  SUBTITLE=""
  MESSAGE=""
  while [ $# -gt 0 ]; do
    case "$1" in
      -title) TITLE="$2"; shift 2 ;;
      -subtitle) SUBTITLE="$2"; shift 2 ;;
      -message) MESSAGE="$2"; shift 2 ;;
      *) shift ;;
    esac
  done
  BODY="$MESSAGE"
  [ -n "$SUBTITLE" ] && BODY="$SUBTITLE"$'\n'"$MESSAGE"
  notify-send --icon="$ICON" "$TITLE" "$BODY"
fi

exit 0
