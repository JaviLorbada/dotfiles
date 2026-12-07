# Everything a Mac gets from ./setup.sh. One list for every Mac.
# Apps in this file are listed in software.md too (test/software.bats checks it).
# Extras for one Mac only go in ~/.Brewfile.local, which setup.sh also installs.

tap "lokalise/cli-2", trusted: true

# Shell (used by .zshrc)
brew "bat"
brew "eza"
brew "fd"
brew "fzf"
brew "ripgrep"
brew "zoxide"
brew "fnm"
brew "coreutils"
brew "shellcheck"
brew "mole"

# Git
brew "gh"
brew "git-lfs"
brew "git-filter-repo"
brew "pre-commit"
brew "xcdiff"

# iOS
brew "mint"
brew "rbenv"
brew "swiftformat"
brew "xcbeautify"
brew "xcode-build-server"
brew "lokalise/cli-2/lokalise2", trusted: true
brew "xcodes"
# SwiftLint needs the full Xcode. Install Xcode with xcodes, then run ./setup.sh again.
brew "swiftlint" if Dir.glob("/Applications/Xcode*.app").any?

# Kotlin Multiplatform needs a JDK
brew "openjdk@17"

# Node
brew "node"
npm "xcodebuildmcp"

# Fonts
cask "font-jetbrains-mono-nerd-font"
cask "font-fira-code-nerd-font"
cask "font-meslo-lg-nerd-font"

# Apps
cask "1password"
cask "alfred"
cask "chatgpt"
cask "claude"
cask "cleanshot"
cask "codex"
cask "codexbar"
cask "daisydisk"
cask "dropbox"
cask "ghostty"
cask "istat-menus"
cask "proxyman"
cask "sf-symbols"
cask "sublime-text"
# Skipped where Tailscale already runs as the Homebrew background service.
cask "tailscale-app" unless File.exist?("/opt/homebrew/bin/tailscaled")

# App Store (sign in to the App Store first; setup.sh asks)
brew "mas"
mas "Craft", id: 1487937127
mas "RocketSim", id: 1504940162
mas "The Unarchiver", id: 425424353
