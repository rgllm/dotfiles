#!/bin/bash
# Apply the dotfiles to this Mac. Safe to re-run.
#   ./install.sh            everything
#   ./install.sh --no-brew  skip `brew bundle`
set -euo pipefail

DOTFILES="$(cd "$(dirname "$0")" && pwd)"
BACKUP="$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)"
AGENTS_REMOTE="git@github.com:rgllm/agents.git"
MCP="$DOTFILES/home/.cursor/mcp.json"

log() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
has() { command -v "$1" >/dev/null 2>&1; }

brew_bundle() {
  log "brew bundle"
  brew bundle install --file="$DOTFILES/Brewfile"
  # Personal, non-developer apps for this Mac only (not in the repo)
  [ -f "$HOME/.Brewfile.local" ] && brew bundle install --file="$HOME/.Brewfile.local"
  return 0
}

# Symlink every file under home/ to the same path in $HOME. Real files are moved to $BACKUP.
link_home() {
  log "linking home/ into ~"
  local src rel dest
  while IFS= read -r -d '' src; do
    rel="${src#"$DOTFILES/home/"}"
    dest="$HOME/$rel"
    [ "$(readlink "$dest" 2>/dev/null)" = "$src" ] && continue
    mkdir -p "$(dirname "$dest")"
    if [ -L "$dest" ]; then
      rm -f "$dest"
    elif [ -e "$dest" ]; then
      mkdir -p "$(dirname "$BACKUP/$rel")"
      mv "$dest" "$BACKUP/$rel"
    fi
    ln -s "$src" "$dest"
    echo "  $rel"
  done < <(find "$DOTFILES/home" -type f ! -name .DS_Store -print0)
}

# Configs the apps rewrite themselves: copy once, never overwrite.
seed() {
  local src="$DOTFILES/seed/$1" dest="$2"
  [ -e "$dest" ] && return 0
  mkdir -p "$(dirname "$dest")"
  cp "$src" "$dest"
  log "seeded $dest"
}

# Register the MCP servers from home/.cursor/mcp.json (Cursor reads it directly) in Claude Code and Codex.
mcp_servers() {
  log "MCP servers"
  local name url
  while IFS=$'\t' read -r name url; do
    if has claude && ! claude mcp get "$name" >/dev/null 2>&1; then
      claude mcp add --scope user --transport http "$name" "$url" >/dev/null && echo "  claude: $name"
    fi
    if has codex && ! codex mcp get "$name" >/dev/null 2>&1; then
      codex mcp add "$name" --url "$url" >/dev/null && echo "  codex: $name"
    fi
  done < <(jq -r '.mcpServers | to_entries[] | [.key, .value.url] | @tsv' "$MCP")

}

# ~/.agents is the private skills hub (rgllm/agents); skills-sync keeps it in sync across Macs.
agents() {
  if [ ! -d "$HOME/.agents/.git" ]; then
    log "cloning skills hub into ~/.agents"
    git clone -q "$AGENTS_REMOTE" "$HOME/.agents"
  fi
  local label="dev.skills-sync" plist="$HOME/Library/LaunchAgents/dev.skills-sync.plist"
  local script="$DOTFILES/skills-sync/skills-sync.sh" log_file="$HOME/Library/Logs/skills-sync.log"
  mkdir -p "$(dirname "$plist")"
  cat >"$plist.tmp" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$label</string>
  <key>ProgramArguments</key>
  <array><string>/bin/bash</string><string>$script</string></array>
  <key>StartInterval</key><integer>900</integer>
  <key>RunAtLoad</key><true/>
  <key>ProcessType</key><string>Background</string>
  <key>LowPriorityIO</key><true/>
  <key>StandardOutPath</key><string>$log_file</string>
  <key>StandardErrorPath</key><string>$log_file</string>
</dict>
</plist>
EOF
  if cmp -s "$plist.tmp" "$plist" && launchctl print "gui/$(id -u)/$label" >/dev/null 2>&1; then
    rm "$plist.tmp"
    return 0
  fi
  mv "$plist.tmp" "$plist"
  launchctl bootout "gui/$(id -u)/$label" 2>/dev/null || true
  # bootout returns before the job is gone; bootstrap fails with error 5 until then
  for _ in 1 2 3 4 5 6 7 8 9 10; do
    launchctl print "gui/$(id -u)/$label" >/dev/null 2>&1 || break
    sleep 0.5
  done
  launchctl bootstrap "gui/$(id -u)" "$plist"
  log "skills-sync installed (every 15 min, log: $log_file)"
}

tools() {
  has uv || return 0
  grep -q '^analytics-mcp ' <<<"$(uv tool list 2>/dev/null)" || uv tool install -q analytics-mcp
}

main() {
  [ "${1:-}" = "--no-brew" ] || brew_bundle
  link_home
  seed codex/config.toml "$HOME/.codex/config.toml"
  seed openlogi/config.toml "$HOME/.config/openlogi/config.toml"
  mcp_servers
  agents
  tools
  [ -d "$BACKUP" ] && log "replaced files were moved to $BACKUP"
  "$DOTFILES/scripts/drift.sh" || true
}

main "$@"
