#!/bin/bash
# Fresh Mac: bash -c "$(curl -fsSL https://raw.githubusercontent.com/rgllm/dotfiles/trunk/bootstrap.sh)"
# Installs Xcode Command Line Tools and Homebrew, clones this repo, then runs install.sh and macos.sh.
set -euo pipefail

DOTFILES="${DOTFILES:-$HOME/.dotfiles}"

if ! xcode-select -p >/dev/null 2>&1; then
  xcode-select --install
  echo "Finish the Command Line Tools install, then run this again."
  exit 1
fi

if ! command -v brew >/dev/null 2>&1; then
  NONINTERACTIVE=1 /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
fi
eval "$(/opt/homebrew/bin/brew shellenv)"

if [ ! -d "$DOTFILES/.git" ]; then
  git clone https://github.com/rgllm/dotfiles.git "$DOTFILES"
fi

"$DOTFILES/install.sh"
"$DOTFILES/macos.sh"
