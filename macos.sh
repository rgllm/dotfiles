#!/bin/bash
# macOS preferences. Safe to re-run; some take effect after logout.
set -euo pipefail

# Appearance and keyboard
defaults write NSGlobalDomain AppleInterfaceStyle -string Dark
defaults write NSGlobalDomain KeyRepeat -int 2
defaults write NSGlobalDomain InitialKeyRepeat -int 15

# No smart text substitutions: they corrupt pasted code (and smart dashes produce em dashes)
for key in NSAutomaticCapitalizationEnabled NSAutomaticPeriodSubstitutionEnabled \
  NSAutomaticQuoteSubstitutionEnabled NSAutomaticDashSubstitutionEnabled NSAutomaticSpellingCorrectionEnabled; do
  defaults write NSGlobalDomain "$key" -bool false
done

# Trackpad: tap to click
defaults write com.apple.AppleMultitouchTrackpad Clicking -bool true
defaults write com.apple.driver.AppleBluetoothMultitouch.trackpad Clicking -bool true
defaults -currentHost write NSGlobalDomain com.apple.mouse.tapBehavior -int 1

# Dock: no recent apps, bottom-right hot corner = Quick Note
defaults write com.apple.dock tilesize -int 47
defaults write com.apple.dock show-recents -bool false
defaults write com.apple.dock wvous-br-corner -int 14

# Finder: show hidden files, new windows open on Desktop
defaults write com.apple.finder AppleShowAllFiles -bool true
defaults write com.apple.finder NewWindowTarget -string PfDe

# Desktop: clicking the wallpaper does not hide windows; tiled windows have no margins
defaults write com.apple.WindowManager EnableStandardClickToShowDesktop -bool false
defaults write com.apple.WindowManager EnableTiledWindowMargins -bool false

killall Dock Finder SystemUIServer 2>/dev/null || true
echo "macOS preferences applied."
