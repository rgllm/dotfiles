#!/bin/bash
# Fresh Mac: bash -c "$(curl -fsSL https://raw.githubusercontent.com/rgllm/dotfiles/trunk/bootstrap.sh)"
# Installs the Command Line Tools, Homebrew and Determinate Nix, clones this repo,
# then applies the flake with nix-darwin. Safe to re-run.
set -euo pipefail

DOTFILES="$HOME/.dotfiles"

if ! xcode-select -p >/dev/null 2>&1; then
  xcode-select --install
  echo "Finish the Command Line Tools install, then run this again."
  exit 1
fi

if [ ! -x /opt/homebrew/bin/brew ]; then
  NONINTERACTIVE=1 /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
fi

if [ ! -x /nix/var/nix/profiles/default/bin/nix ]; then
  curl -fsSL https://install.determinate.systems/nix | sh -s -- install --determinate --no-confirm
fi
export PATH="/nix/var/nix/profiles/default/bin:/opt/homebrew/bin:$PATH"

if [ ! -d "$DOTFILES/.git" ]; then
  git clone https://github.com/rgllm/dotfiles.git "$DOTFILES"
fi

# nix-darwin refuses to replace shell files it did not write
for f in /etc/zshrc /etc/zshenv /etc/bashrc; do
  if [ -f "$f" ] && [ ! -L "$f" ]; then
    sudo mv "$f" "$f.before-nix-darwin"
  fi
done

if command -v darwin-rebuild >/dev/null 2>&1; then
  sudo darwin-rebuild switch --flake "$DOTFILES#mac"
else
  sudo nix run nix-darwin/master#darwin-rebuild -- switch --flake "$DOTFILES#mac"
fi
