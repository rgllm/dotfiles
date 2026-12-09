# dotfiles

My macOS developer setup as a nix-darwin + home-manager flake: shell, git, editor, terminal, AI agents, MCP servers, apps, macOS preferences and background jobs.

## New Mac

```sh
bash -c "$(curl -fsSL https://raw.githubusercontent.com/rgllm/dotfiles/trunk/bootstrap.sh)"
```

`bootstrap.sh` installs the Command Line Tools, Homebrew and Determinate Nix, clones this repo to `~/.dotfiles`, and runs the first `darwin-rebuild switch`. After that, apply changes with `rebuild` (alias for `sudo darwin-rebuild switch --flake ~/.dotfiles#mac`; Touch ID works for sudo). Every rebuild is a new generation, so `sudo darwin-rebuild --rollback` undoes one.

Then:

1. Bitwarden > Settings > Enable SSH agent. SSH keys live in the vault; `~/.ssh` only needs the `.pub` files, which also sign commits.
2. `bw login`, then `bw-unlock` so direnv can load project secrets.
3. Sign in to the App Store (Xcode and Transporter come from `mas`), then `rebuild` again.
4. `gh auth login`.
5. Raycast > Settings > Advanced > Import, using the `.rayconfig` export from the old Mac.

## Layout

| Path | What |
|------|------|
| `flake.nix`, `nix/darwin.nix` | macOS defaults, Touch ID sudo, Homebrew (from `Brewfile`), launchd jobs (skills-sync, weekly maintenance) |
| `nix/home.nix` | Links every file in `home/` into `~`. The links point at the repo, not the Nix store, so edits apply without a rebuild |
| `home/` | zsh, git, ssh, Ghostty, Starship, atuin, lazygit, Neovim, mise, direnv, gh, Claude Code (settings, notification hook), Cursor MCP list, `~/.local/bin` |
| `seed/` | Configs the apps rewrite themselves (Codex, OpenLogi): copied once by `scripts/setup.sh` |
| `Brewfile` | Developer CLIs, apps, fonts, App Store apps |
| `scripts/setup.sh` | Runs on every rebuild: seeds, MCP registration in Claude Code and Codex, skills hub clone, `~/.Brewfile.local`, mise tools, drift report |
| `scripts/maintenance.sh` | Weekly: `brew upgrade`, `mise upgrade`, drift check, new dotfiles commits, newer GitHub Actions majors, old Claude Code and cursor-agent versions pruned; notifies only when something needs you |
| `scripts/drift.sh` | Installed vs `Brewfile` + `~/.Brewfile.local` |
| `skills-sync/` | Keeps `~/.agents` in sync across Macs and linked into each agent |

Not in the repo, by design:

- `~/.zshrc.local`: machine-specific aliases.
- `~/.gitconfig.local`: machine-specific git settings, including the repos `git maintenance` runs on.
- `~/.Brewfile.local`: personal, non-developer apps for one Mac.
- Keys, tokens, auth files and `.env` files.

## Code

Every repo lives at `~/dev/<owner>/<repo>`; repos without a remote go in `~/dev/local/`. `clone <repo>` or `clone <owner>/<repo>` clones into place, registers it for background `git maintenance`, and `cd`s into it. Codex chats without a project work in `~/.codex/workspaces`.

## Secrets

Project secrets live in Bitwarden secure notes (`KEY=value` lines), not in `.env` files. In a project:

```sh
echo 'use bitwarden "env/<owner>/<repo>"' > .envrc && direnv allow
```

direnv exports them when you enter the folder. A note holds about 7 KB; split a larger file across items and list them all: `use bitwarden "env/a" "env/a/part-2"`. Item names must be unique, since lookups are by exact name. `bw-unlock` stores the vault session in the login keychain; `bw-lock` removes it.

## Shell

Plain zsh, no framework: Homebrew's zsh-autosuggestions and zsh-syntax-highlighting, mise for Node and Bun (it reads `.nvmrc`), direnv, zoxide, fzf. Startup is about 110 ms. Ghostty, Starship, fzf, bat, delta and lazygit share the One Dark palette.

- Prompt (`home/.config/starship.toml`): `<owner>/<repo>` with the repo name in bold, branch, a `wt` badge inside git worktrees, file counts and `+added -deleted` lines (what an agent has touched), a lock when direnv loaded Bitwarden secrets, toolchain versions on the right, duration of commands over 3 s, and the host only over SSH.
- History: Ctrl-R is atuin (fuzzy, with each command's folder, duration and exit code; in a repo it cycles to "only this repo"); Up still searches by the typed prefix. `atuin stats` charts your most used commands. History stays local: set `auto_sync = true` after `atuin register` to share it with the Air.
- Tab completion is fzf-tab (from `nix/home.nix`; Homebrew does not package it): fuzzy menu with previews of folders, files, branch logs, diffs and processes; `<` and `>` switch groups.
- fzf: Ctrl-T previews files with bat, Alt-C previews folders with eza; Ctrl-/ toggles the preview.
- `repo [query]`: fuzzy-jump to any repo in `~/dev`, previewing its latest commits. `y`: yazi file manager with image/PDF/video previews in Ghostty; you land where you quit.
- `lg`: lazygit, with delta diffs. Git pages through delta (syntax highlighting, line numbers, `n`/`N` between files).
- `top` is btop; `dust` shows what fills a folder.
- Ghostty notifies when a command of 30 s or more finishes in a pane you are not looking at, and asks before a program reads the clipboard.

## Git

Signed with SSH keys (`gpg.format = ssh`). Remotes under `rgllm/` use `~/.gitconfig-personal`. Also on: histogram diffs, rerere, prune on fetch, branches sorted by recent commit. Register each `.pub` on GitHub as a signing key (`gh ssh-key add --type signing`) so commits show as Verified.

## AI agents

Claude Code, Codex, Cursor, Antigravity and T3 Code. Claude Code sends a macOS notification when it finishes or needs input (unless Ghostty is in front); Codex uses its built-in TUI notifications.

`~/.agents` is the private repo `rgllm/agents`: `AGENTS.md` (global instructions for every agent), `skills/` and `.skill-lock.json`. Every 15 minutes `skills-sync/skills-sync.sh`:

1. commits local changes in `~/.agents`, rebases on the remote and pushes,
2. once a day runs `npx skills update` in a throwaway worktree and opens (or updates) a pull request from the `skills-update` branch. Upstream skill changes reach the Macs only after you merge it,
3. links every skill into each folder in `skills-sync/targets.conf` and prunes links to deleted skills,
4. links each agent's global instructions file (`skills-sync/instructions.conf`) to `~/.agents/AGENTS.md`.

| Agent | Skills | Global instructions |
|-------|--------|---------------------|
| Claude Code | `~/.claude/skills` (links) | `~/.claude/CLAUDE.md` (link) |
| Codex | reads `~/.agents/skills` | `~/.codex/AGENTS.md` (link) |
| Antigravity | `~/.gemini/config/skills` (links) | `~/.gemini/AGENTS.md` (link) |
| Cursor | `~/.cursor/skills` (links) | - |

MCP servers: one list in `home/.cursor/mcp.json`. Cursor reads it; `scripts/setup.sh` registers it in Claude Code and Codex.

## Updates

- `flake.lock`: a weekly workflow runs `nix flake update`, builds the system on macOS, and commits to `trunk` only if the build passes. The maintenance job then reports the new commit; `rebuild` applies it.
- GitHub Actions versions: the weekly maintenance job notifies when a newer major of an action is released.
- Skills: the `skills-update` pull request on `rgllm/agents`.
- Homebrew and mise: the weekly maintenance job.

CI runs shellcheck and actionlint, and builds the full nix-darwin system on a macOS runner (free for public repos).

## Not installable with Homebrew

- Setapp: Bartender, CleanShot X, CleanMyMac, Amie.
- Cursor and T3 Code (Nightly) update themselves (the `cursor` cask now installs Grok Build).
