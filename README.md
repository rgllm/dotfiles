# dotfiles

My macOS developer setup: shell, git, editor, terminal, AI agents, MCP servers, apps and macOS preferences.

## New Mac

```sh
bash -c "$(curl -fsSL https://raw.githubusercontent.com/rgllm/dotfiles/trunk/bootstrap.sh)"
```

`bootstrap.sh` installs the Xcode Command Line Tools and Homebrew, clones this repo to `~/.dotfiles`, then runs `install.sh` and `macos.sh`. Re-run it (or `~/.dotfiles/install.sh`) any time; every step is idempotent.

Then:

1. Bitwarden > Settings > Enable SSH agent. SSH keys live in the vault; `~/.ssh` only needs the `.pub` files, which also sign commits.
2. Sign in to the App Store (Xcode and Transporter come from `mas`).
3. `gh auth login`.
4. Raycast > Settings > Advanced > Import, using the `.rayconfig` export from the old Mac.

## Layout

| Path | What | How it is applied |
|------|------|-------------------|
| `home/` | Files that mirror `$HOME`: zsh, git, ssh, Ghostty, Neovim, mise, gh, Claude Code, `~/.local/bin` | Symlinked one file at a time; a real file in the way is moved to `~/.dotfiles-backup/<time>/` |
| `seed/` | Configs the apps rewrite themselves (Codex, OpenLogi) | Copied only when missing |
| `home/.cursor/mcp.json` | The MCP servers, one list for every agent | Cursor reads it; `install.sh` registers it in Claude Code and Codex |
| `Brewfile` | Developer CLIs, apps, fonts, App Store apps | `brew bundle` |
| `skills-sync/` | Keeps `~/.agents` in sync across Macs and links skills into each agent | launchd job every 15 min |
| `macos.sh` | `defaults write` for Dock, Finder, keyboard, trackpad, text substitutions | Run by `bootstrap.sh`; re-run by hand |
| `scripts/drift.sh` | Lists what is installed but not in the Brewfile, and the reverse | End of `install.sh` |

Not in the repo, by design:

- `~/.zshrc.local`: machine-specific aliases and secrets, sourced by `.zshrc`.
- `~/.Brewfile.local`: personal, non-developer apps for one Mac. `install.sh` and `drift.sh` read it too.
- Keys, tokens and auth files.

## Shell

Plain zsh, no framework: Starship prompt, brew's zsh-autosuggestions and zsh-syntax-highlighting, and mise for Node and Bun (it reads `.nvmrc`). Startup is about 80 ms. Profile with `zsh -i -c 'zmodload zsh/zprof; source ~/.zshrc; zprof'`.

## Git

Commits and tags are signed with SSH keys (`gpg.format = ssh`). Remotes under `rgllm/` use `~/.gitconfig-personal`. Register each `.pub` as a signing key on GitHub (`gh ssh-key add --type signing`) so commits show as Verified.

## AI agents

Claude Code, Codex, Cursor, Antigravity and T3 Code.

`~/.agents` is a clone of the private repo `rgllm/agents`: `AGENTS.md` (the global instructions for every agent), `skills/` and `.skill-lock.json`. It stays private and separate, because skills-sync commits and pushes it on its own.

Every 15 minutes `skills-sync/skills-sync.sh`:

1. commits local changes in `~/.agents` (`sync: <host>`), rebases on the remote and pushes,
2. once a day runs `npx skills update` in a throwaway worktree and opens (or updates) a pull request from the `skills-update` branch. Upstream skill changes reach the Macs only after you review and merge it,
3. links every skill into each folder in `skills-sync/targets.conf` and prunes links to deleted skills,
4. links each agent's global instructions file (`skills-sync/instructions.conf`) to `~/.agents/AGENTS.md`.

| Agent | Skills | Global instructions |
|-------|--------|---------------------|
| Claude Code | `~/.claude/skills` (links) | `~/.claude/CLAUDE.md` (link) |
| Codex | reads `~/.agents/skills` | `~/.codex/AGENTS.md` (link) |
| Antigravity | `~/.gemini/config/skills` (links) | `~/.gemini/AGENTS.md` (link) |
| Cursor | `~/.cursor/skills` (links) | - |

| Task | Command |
|------|---------|
| Add a skill | `npx skills add <owner/repo> -g` |
| Sync now | `launchctl kickstart gui/$(id -u)/dev.skills-sync` |
| Preview linking | `~/.dotfiles/skills-sync/skills-sync.sh --dry-run` |
| Log | `~/Library/Logs/skills-sync.log` |

Project-specific skills live in their project (`<repo>/.agents/skills`), not in the hub.

## Not installable with Homebrew

- Setapp: Bartender, CleanShot X, CleanMyMac, Amie.
- Cursor and T3 Code (Nightly) update themselves (the `cursor` cask now installs Grok Build).

## Keeping it honest

- Run `scripts/drift.sh` after installing or removing anything. Add the package to `Brewfile` (developer) or `~/.Brewfile.local` (personal), or uninstall it.
- CI runs shellcheck and actionlint on every push.
