#!/bin/bash
# Weekly (launchd, see nix/darwin.nix): upgrade packages, then notify only if something needs attention.
set -uo pipefail
export PATH="/opt/homebrew/bin:$HOME/.local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
DOTFILES="$(cd "$(dirname "$0")/.." && pwd)"

issues=()
echo "== $(date '+%F %T')"
brew update -q && brew upgrade -q || issues+=("brew upgrade failed")
mise upgrade -q || issues+=("mise upgrade failed")
"$DOTFILES/scripts/drift.sh" || issues+=("Brewfile drift: run scripts/drift.sh")

if git -C "$DOTFILES" fetch -q; then
  behind="$(git -C "$DOTFILES" rev-list --count 'HEAD..@{upstream}')"
  [ "$behind" -gt 0 ] && issues+=("dotfiles: $behind new commits; pull and run rebuild")
fi

[ ${#issues[@]} -eq 0 ] && { echo "all good"; exit 0; }
printf '%s\n' "${issues[@]}"
osascript - "$(printf '%s. ' "${issues[@]}")" <<'APPLESCRIPT' >/dev/null
on run argv
  display notification (item 1 of argv) with title "Mac maintenance"
end run
APPLESCRIPT
