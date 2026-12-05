#!/bin/bash
# Report differences between the Brewfile (plus ~/.Brewfile.local) and what is installed on this Mac.
set -euo pipefail
DOTFILES="$(cd "$(dirname "$0")/.." && pwd)"
BREWFILE="$(mktemp)"
trap 'rm -f "$BREWFILE"' EXIT
cat "$DOTFILES/Brewfile" "$HOME/.Brewfile.local" 2>/dev/null >"$BREWFILE" || true

status=0
missing="$(brew bundle check --file="$BREWFILE" --verbose 2>&1 | sed -n 's/^→ /  /p' || true)"
if [ -n "$missing" ]; then
  printf 'In the Brewfile but not installed:\n%s\n' "$missing"
  status=1
fi
extra="$(brew bundle cleanup --file="$BREWFILE" 2>/dev/null | awk '/^Would `brew cleanup`/{exit} !/^Would /' | sed 's/^/  /' || true)"
if [ -n "$extra" ]; then
  printf 'Installed but not in a Brewfile (add them or uninstall them):\n%s\n' "$extra"
  status=1
fi
[ "$status" = 0 ] && echo "Brewfile matches this Mac."
exit "$status"
