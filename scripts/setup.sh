#!/bin/bash
# Steps Nix does not cover. Runs on every `darwin-rebuild switch` (home-manager activation); safe to re-run.
set -euo pipefail
export PATH="/opt/homebrew/bin:$HOME/.local/bin:/usr/bin:/bin:/usr/sbin:/sbin"

DOTFILES="$(cd "$(dirname "$0")/.." && pwd)"
MCP="$DOTFILES/home/.cursor/mcp.json"
has() { command -v "$1" >/dev/null 2>&1; }

# Configs the apps rewrite themselves: copy once, never overwrite.
seed() {
  [ -e "$2" ] && return 0
  mkdir -p "$(dirname "$2")"
  cp "$DOTFILES/seed/$1" "$2"
  echo "seeded $2"
}
seed codex/config.toml "$HOME/.codex/config.toml"
seed openlogi/config.toml "$HOME/.config/openlogi/config.toml"

# MCP servers: Cursor reads home/.cursor/mcp.json; register the same list in Claude Code and Codex.
while IFS=$'\t' read -r name url; do
  if has claude && ! claude mcp get "$name" >/dev/null 2>&1; then
    claude mcp add --scope user --transport http "$name" "$url" >/dev/null && echo "claude: added MCP $name"
  fi
  if has codex && ! codex mcp get "$name" >/dev/null 2>&1; then
    codex mcp add "$name" --url "$url" >/dev/null && echo "codex: added MCP $name"
  fi
done < <(jq -r '.mcpServers | to_entries[] | [.key, .value.url] | @tsv' "$MCP")

# Bitwarden account is on the EU server; the CLI can only change it while logged out.
if has bw && [ "$(bw status 2>/dev/null | jq -r .serverUrl)" != "https://vault.bitwarden.eu" ] &&
  [ "$(bw status 2>/dev/null | jq -r .status)" = "unauthenticated" ]; then
  bw config server https://vault.bitwarden.eu >/dev/null
fi

# Skills hub (private). Needs the SSH key, so it is skipped until GitHub access works.
if [ ! -d "$HOME/.agents/.git" ]; then
  git clone -q git@github.com:rgllm/agents.git "$HOME/.agents" || echo "could not clone rgllm/agents yet"
fi

# Personal, non-developer apps for this Mac only (not in the repo)
if [ -f "$HOME/.Brewfile.local" ] && ! brew bundle check -q --file="$HOME/.Brewfile.local" >/dev/null 2>&1; then
  brew bundle install -q --file="$HOME/.Brewfile.local"
fi

if has uv && ! grep -q '^analytics-mcp ' <<<"$(uv tool list 2>/dev/null)"; then
  uv tool install -q analytics-mcp
fi

if has mise; then
  mise install -q -y
fi

"$DOTFILES/scripts/drift.sh" || true
