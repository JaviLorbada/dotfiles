#!/bin/bash
# Dotfiles installation script: links these dotfiles into your home folder.
# Safe to run again. ./setup.sh runs it for you on a new Mac.

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Dotfiles linked into your home folder. Add new ones here.
LINKED_FILES=(.zshrc .gitignore_global .gitattributes)

for file in "${LINKED_FILES[@]}"; do
    link_from="$DOTFILES_DIR/$file"
    link_to="$HOME/$file"
    ln -sf "$link_from" "$link_to"
    echo "Linked: $file"
done

# ============================================================================
# Git configuration
# ============================================================================
# The shared settings in .gitconfig are linked to ~/.config/git/config, which git
# reads as global config. ~/.gitconfig stays a plain file for this Mac only:
# `git config --global` and tools like gh write there, not into this repo.
# It includes ~/.gitconfig.local (email, commit signing) when that file exists.
GIT_XDG_CONFIG="$HOME/.config/git/config"
GIT_HOME_CONFIG="$HOME/.gitconfig"

echo "Setting up git configuration..."
mkdir -p "$HOME/.config/git"
ln -sf "$DOTFILES_DIR/.gitconfig" "$GIT_XDG_CONFIG"
echo "Linked: .gitconfig -> $GIT_XDG_CONFIG"

# Older installs linked ~/.gitconfig to this repo; replace that link with a real file.
if [ -L "$GIT_HOME_CONFIG" ]; then
    rm "$GIT_HOME_CONFIG"
fi
if [ ! -e "$GIT_HOME_CONFIG" ]; then
    printf '# Git settings for this Mac only. Shared settings: %s\n' "$GIT_XDG_CONFIG" > "$GIT_HOME_CONFIG"
    echo "Created $GIT_HOME_CONFIG"
fi
# shellcheck disable=SC2088  # git expands the ~ itself
if ! git config --file "$GIT_HOME_CONFIG" --get-all include.path | grep -qxF '~/.gitconfig.local'; then
    git config --file "$GIT_HOME_CONFIG" --add include.path '~/.gitconfig.local'
    echo "$GIT_HOME_CONFIG now includes ~/.gitconfig.local"
fi

LOCAL_BIN_DIR="$HOME/.local/bin"

# ============================================================================
# Xcode project diff helper
# ============================================================================
GIT_XCDIFF_SOURCE="$DOTFILES_DIR/.git-xcdiff"
GIT_XCDIFF_TARGET="$LOCAL_BIN_DIR/git-xcdiff"

if [ -f "$GIT_XCDIFF_SOURCE" ]; then
    echo "Setting up git-xcdiff helper..."
    mkdir -p "$LOCAL_BIN_DIR"
    ln -sf "$GIT_XCDIFF_SOURCE" "$GIT_XCDIFF_TARGET"
    chmod +x "$GIT_XCDIFF_SOURCE"
    echo "git-xcdiff linked to $GIT_XCDIFF_TARGET"
fi

# ============================================================================
# devclean (developer cache cleanup)
# ============================================================================
DEVCLEAN_SOURCE="$DOTFILES_DIR/bin/devclean"
DEVCLEAN_TARGET="$LOCAL_BIN_DIR/devclean"

if [ -f "$DEVCLEAN_SOURCE" ]; then
    echo "Setting up devclean..."
    mkdir -p "$LOCAL_BIN_DIR"
    ln -sf "$DEVCLEAN_SOURCE" "$DEVCLEAN_TARGET"
    chmod +x "$DEVCLEAN_SOURCE"
    echo "devclean linked to $DEVCLEAN_TARGET"
fi

# ============================================================================
# Git hooks (keep work details out of this public repo)
# ============================================================================
if [ -f "$DOTFILES_DIR/githooks/pre-commit" ]; then
    echo "Setting up git hooks..."
    git -C "$DOTFILES_DIR" config core.hooksPath githooks
    echo "Git hooks enabled from githooks/"
fi

# ============================================================================
# Ghostty Configuration
# ============================================================================
GHOSTTY_CONFIG_DIR="$HOME/.config/ghostty"
GHOSTTY_SOURCE_DIR="$DOTFILES_DIR/.config/ghostty"

if [ -d "$GHOSTTY_SOURCE_DIR" ]; then
    echo "Setting up Ghostty configuration..."
    mkdir -p "$HOME/.config"
    if [ -L "$GHOSTTY_CONFIG_DIR" ]; then
        echo "Ghostty config symlink already exists, skipping..."
    elif [ -d "$GHOSTTY_CONFIG_DIR" ]; then
        echo "Ghostty config directory exists, backing up to $GHOSTTY_CONFIG_DIR.backup"
        mv "$GHOSTTY_CONFIG_DIR" "$GHOSTTY_CONFIG_DIR.backup"
        ln -s "$GHOSTTY_SOURCE_DIR" "$GHOSTTY_CONFIG_DIR"
        echo "Ghostty config linked successfully"
    else
        ln -s "$GHOSTTY_SOURCE_DIR" "$GHOSTTY_CONFIG_DIR"
        echo "Ghostty config linked successfully"
    fi
fi

# ============================================================================
# Claude Code Configuration
# ============================================================================
CLAUDE_CONFIG_DIR="$HOME/.claude"
CLAUDE_SOURCE_DIR="$DOTFILES_DIR/.claude"

if [ -d "$CLAUDE_SOURCE_DIR" ]; then
    echo "Setting up Claude Code configuration..."
    mkdir -p "$CLAUDE_CONFIG_DIR"
    ln -sf "$CLAUDE_SOURCE_DIR/settings.json" "$CLAUDE_CONFIG_DIR/settings.json"
    echo "Claude Code settings linked successfully"
fi

# ============================================================================
# Agent skills and Codex settings
# ============================================================================
# agent-skills-link links a folder of skills for Codex and Claude Code.
# codex-config-sync merges shared Codex settings into ~/.codex/config.toml.
# skills-update refreshes skills that come from another repo (skills/sources.tsv).
# claude-memory-sync shares Claude Code project memory through a git repo.
# xcode-skills exports the skills that ship inside Xcode and links them.
# notify-on-failure shows a notification when a background job fails.
# They're linked into ~/.local/bin so the private extras can use them too.
for tool in agent-skills-link codex-config-sync skills-update claude-memory-sync xcode-skills notify-on-failure; do
    mkdir -p "$LOCAL_BIN_DIR"
    chmod +x "$DOTFILES_DIR/bin/$tool"
    ln -sf "$DOTFILES_DIR/bin/$tool" "$LOCAL_BIN_DIR/$tool"
    echo "$tool linked to $LOCAL_BIN_DIR/$tool"
done

if [ -d "$DOTFILES_DIR/skills" ]; then
    echo "Setting up agent skills..."
    "$DOTFILES_DIR/bin/agent-skills-link" "$DOTFILES_DIR/skills"
fi

# Apple's skills ship inside Xcode and change with it. A launchd job re-exports
# them after Xcode updates. launchd can't read ~/Documents, so the job runs
# copies of the scripts in ~/.local/libexec.
XCODE_APP="$(xcode-select -p 2>/dev/null | sed 's#/Contents/Developer$##')"
case "$XCODE_APP" in *.app) ;; *) XCODE_APP="/Applications/Xcode.app" ;; esac
if [ "$(uname)" = Darwin ] && [ -d "$XCODE_APP" ]; then
    echo "Setting up Xcode's agent skills..."
    mkdir -p "$HOME/.local/libexec" "$HOME/Library/LaunchAgents"
    install -m 755 "$DOTFILES_DIR/bin/xcode-skills" "$DOTFILES_DIR/bin/agent-skills-link" \
        "$DOTFILES_DIR/bin/notify-on-failure" "$HOME/.local/libexec/"
    "$HOME/.local/libexec/xcode-skills" --force
    XCODE_AGENT="$HOME/Library/LaunchAgents/local.xcode-skills.plist"
    sed -e "s#__HOME__#$HOME#g" -e "s#__XCODE__#$XCODE_APP#g" \
        "$DOTFILES_DIR/launchd/local.xcode-skills.plist" > "$XCODE_AGENT"
    launchctl bootout "gui/$(id -u)" "$XCODE_AGENT" 2>/dev/null || true
    launchctl bootstrap "gui/$(id -u)" "$XCODE_AGENT"
fi
