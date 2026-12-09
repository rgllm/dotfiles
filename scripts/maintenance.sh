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

# Agent CLIs keep every version they download (~500 MB each): keep the one in use and the newest other
prune_versions() {
  local dir="$1" link="$2" in_use old
  [ -d "$dir" ] && [ -L "$link" ] || return 0
  in_use="$(readlink "$link")"; in_use="${in_use#"$dir"/}"; in_use="${in_use%%/*}"
  [ -e "$dir/$in_use" ] || return 0
  # shellcheck disable=SC2010,SC2012 # version names have no spaces
  ls -t "$dir" | grep -vxF "$in_use" | tail -n +2 | while read -r old; do
    rm -rf "${dir:?}/$old" && echo "pruned $dir/$old"
  done
}
prune_versions "$HOME/.local/share/claude/versions" "$HOME/.local/bin/claude"
prune_versions "$HOME/.local/share/cursor-agent/versions" "$HOME/.local/bin/cursor-agent"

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
