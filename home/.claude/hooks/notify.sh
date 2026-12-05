#!/bin/bash
# Claude Code Stop/Notification hook: macOS notification unless the terminal is already in front.
set -euo pipefail
input="$(cat)"
front="$(lsappinfo info -only name "$(lsappinfo front)" 2>/dev/null || true)"
case "$front" in *Ghostty*) exit 0 ;; esac

project="$(basename "$(jq -r '.cwd // empty' <<<"$input")")"
case "$(jq -r '.hook_event_name' <<<"$input")" in
  Notification) message="$(jq -r '.message // "Needs your input"' <<<"$input")" ;;
  *) message="Finished" ;;
esac
osascript - "$message" "Claude Code${project:+ - $project}" <<'APPLESCRIPT' >/dev/null
on run argv
  display notification (item 1 of argv) with title (item 2 of argv) sound name "Glass"
end run
APPLESCRIPT
