#!/bin/bash
# Sync the skills hub (~/.agents, a git repo) with its remote, then link every
# hub skill into each assistant's skills folder listed in targets.conf.
#
#   skills-sync.sh             git sync + daily `npx skills update` PR + link
#   skills-sync.sh --link-only skip git
#   skills-sync.sh --dry-run   skip git, print what linking would change
set -euo pipefail
export PATH=/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin

REPO="${SKILLS_SYNC_REPO:-$HOME/.agents}"
HUB="$REPO/skills"
HERE="$(cd "$(dirname "$0")" && pwd)"
TARGETS="${SKILLS_SYNC_TARGETS:-$HERE/targets.conf}"
INSTRUCTIONS="${SKILLS_SYNC_INSTRUCTIONS:-$HERE/instructions.conf}"
LOCK="${TMPDIR:-/tmp}/skills-sync.lock"
UPDATE_EVERY="${SKILLS_SYNC_UPDATE_EVERY:-86400}"

dry_run=0
link_only=0
fetched=0
for arg in "$@"; do
  case "$arg" in
    --dry-run) dry_run=1; link_only=1 ;;
    --link-only) link_only=1 ;;
    *) echo "unknown argument: $arg" >&2; exit 2 ;;
  esac
done

log() { printf '%s %s\n' "$(date '+%F %T')" "$*"; }

notify() {
  /usr/bin/osascript -e "display notification \"$1\" with title \"skills-sync\"" >/dev/null 2>&1 || true
}

take_lock() {
  if mkdir "$LOCK" 2>/dev/null; then
    echo $$ >"$LOCK/pid"
    trap 'command rm -rf "$LOCK"' EXIT
    return 0
  fi
  local pid
  pid="$(cat "$LOCK/pid" 2>/dev/null || true)"
  if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then
    exit 0
  fi
  command rm -rf "$LOCK"
  take_lock
}

git_sync() {
  cd "$REPO"
  if [ -d .git/rebase-merge ] || [ -d .git/rebase-apply ]; then
    log "error: a rebase is in progress in $REPO; resolve it by hand"
    notify "Rebase in progress in ~/.agents. Resolve it by hand."
    exit 1
  fi

  git add -A
  if ! git diff --cached --quiet; then
    git commit -q -m "sync: $(hostname -s)"
    log "committed local changes"
  fi

  if ! git fetch -q origin 2>/dev/null; then
    log "fetch failed (offline or auth); skipping git this run"
    return 0
  fi
  fetched=1

  local branch
  branch="$(git symbolic-ref --short HEAD)"
  if [ "$(git rev-list --count "HEAD..origin/$branch")" -gt 0 ]; then
    if ! git rebase -q "origin/$branch" >/dev/null 2>&1; then
      git rebase --abort
      log "error: rebase onto origin/$branch conflicts; nothing changed"
      notify "Skills conflict between Macs. Run git pull --rebase in ~/.agents."
      exit 1
    fi
    log "pulled from origin/$branch"
  fi
  if [ "$(git rev-list --count "origin/$branch..HEAD")" -gt 0 ]; then
    git push -q origin "$branch"
    log "pushed to origin/$branch"
  fi
}

# Once a day, run `npx skills update` in a throwaway worktree of origin/<branch> (HOME points
# at it, so ~/.agents and the agents' skill folders stay untouched). Changes go to the
# `skills-update` branch and a pull request; nothing reaches the Macs until it is merged.
maybe_update() {
  local stamp="${XDG_CACHE_HOME:-$HOME/.cache}/skills-sync-updated" last=0 now
  now="$(date +%s)"
  [ -f "$stamp" ] && last="$(cat "$stamp" 2>/dev/null || echo 0)"
  [ $((now - last)) -ge "$UPDATE_EVERY" ] || return 0

  local base update="skills-update" tmp work url npm_cache="$HOME/.npm"
  base="$(git -C "$REPO" symbolic-ref --short HEAD)"
  tmp="$(mktemp -d)"
  work="$tmp/.agents"
  git -C "$REPO" worktree add -q -B "$update" "$work" "origin/$base"

  if ! (cd "$work" && HOME="$tmp" npm_config_cache="$npm_cache" timeout 600 npx -y skills update -g -y >/dev/null 2>&1); then
    log "npx skills update failed; will retry next run"
  else
    mkdir -p "$(dirname "$stamp")"
    echo "$now" >"$stamp"
    git -C "$work" add -A
    if git -C "$work" diff --cached --quiet; then
      log "skills are up to date"
    else
      git -C "$work" commit -q -m "chore(skills): update from upstream"
      git -C "$work" push -q -f origin "$update" 2>/dev/null
      url="$(cd "$work" && { gh pr view "$update" --json url -q .url 2>/dev/null ||
        gh pr create --head "$update" --base "$base" --title "chore(skills): update from upstream" \
          --body "Daily \`npx skills update\`. Review the diff; merging rolls it out to every Mac."; })" || true
      log "skill updates ready for review: ${url:-branch $update}"
      notify "Skill updates ready for review."
    fi
  fi
  git -C "$REPO" worktree remove --force "$work"
  command rm -rf "$tmp"
}

# A link belongs to us when its text points into a .agents/skills folder.
is_hub_link() {
  case "$(readlink "$1")" in
    "$HUB"/* | */.agents/skills/*) return 0 ;;
    *) return 1 ;;
  esac
}

link_target() {
  local dir="$1" linked=0 pruned=0 skipped=0 entry name dest
  # Only assistants that are installed: their config folder must exist.
  [ -d "$(dirname "$dir")" ] || return 0
  [ "$dry_run" = 1 ] || mkdir -p "$dir"

  for entry in "$HUB"/*/; do
    name="$(basename "$entry")"
    [ -f "$HUB/$name/SKILL.md" ] || continue
    dest="$dir/$name"
    if [ -L "$dest" ] && [ -e "$dest" ]; then
      continue
    elif [ -e "$dest" ]; then
      skipped=$((skipped + 1))
      [ "$dry_run" = 1 ] && log "skip $dest (real folder, not ours)"
      continue
    elif [ -L "$dest" ]; then
      is_hub_link "$dest" || { skipped=$((skipped + 1)); continue; }
      [ "$dry_run" = 1 ] || command rm -f "$dest"
    fi
    if [ "$dry_run" = 1 ]; then log "link $dest"; else ln -s "$HUB/$name" "$dest"; fi
    linked=$((linked + 1))
  done

  for dest in "$dir"/*; do
    if [ ! -L "$dest" ] || [ -e "$dest" ] || ! is_hub_link "$dest"; then continue; fi
    if [ "$dry_run" = 1 ]; then log "prune $dest"; else command rm -f "$dest"; fi
    pruned=$((pruned + 1))
  done

  if [ $((linked + pruned)) -gt 0 ] || [ "$dry_run" = 1 ]; then
    log "$dir: linked $linked, pruned $pruned, skipped $skipped"
  fi
}

# Print the paths in a conf file: one per line, `#` comments, `~` expanded.
conf_paths() {
  local line
  while IFS= read -r line || [ -n "$line" ]; do
    line="${line%%#*}"
    line="$(printf '%s' "$line" | tr -d '[:space:]')"
    [ -n "$line" ] && printf '%s\n' "${line/#\~/$HOME}"
  done <"$1"
}

link_all() {
  local dir
  while IFS= read -r dir; do link_target "$dir"; done < <(conf_paths "$TARGETS")
}

# Point each harness's global instructions file at the hub's AGENTS.md.
# A real file is left alone: merge it into ~/.agents/AGENTS.md, delete it,
# and the next run links it.
link_instructions() {
  local src="$REPO/AGENTS.md" dest
  [ -f "$src" ] || return 0
  while IFS= read -r dest; do
    [ -d "$(dirname "$dest")" ] || continue
    if [ -L "$dest" ] && [ "$(readlink "$dest")" = "$src" ]; then
      continue
    elif [ -e "$dest" ] || [ -L "$dest" ]; then
      [ "$dry_run" = 1 ] && log "skip $dest (own file; merge it into $src, then delete it)"
      continue
    fi
    if [ "$dry_run" = 1 ]; then log "link $dest"; else ln -s "$src" "$dest"; log "linked $dest"; fi
  done < <(conf_paths "$INSTRUCTIONS")
}

take_lock
[ -d "$REPO/.git" ] || { log "error: $REPO is not a git repo; run install.sh"; exit 1; }
if [ "$link_only" = 0 ]; then
  git_sync
  [ "$fetched" = 1 ] && maybe_update
fi
link_all
link_instructions
