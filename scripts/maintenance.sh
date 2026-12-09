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

# GitHub Actions pinned to a major (uses: owner/repo@vN): flag when a newer major is released
while read -r action major; do
  latest="$(gh release view -R "$action" --json tagName -q .tagName 2>/dev/null)" || continue
  latest="${latest#v}"; latest="${latest%%.*}"
  [[ $latest =~ ^[0-9]+$ ]] && [ "$latest" -gt "$major" ] && issues+=("$action v$latest is out (workflows use v$major)")
done < <(sed -nE 's/.*uses: ([^@ ]+)@v([0-9]+).*/\1 \2/p' "$DOTFILES"/.github/workflows/*.yml | sort -u)

[ ${#issues[@]} -eq 0 ] && { echo "all good"; exit 0; }
printf '%s\n' "${issues[@]}"
osascript - "$(printf '%s. ' "${issues[@]}")" <<'APPLESCRIPT' >/dev/null
on run argv
  display notification (item 1 of argv) with title "Mac maintenance"
end run
APPLESCRIPT
