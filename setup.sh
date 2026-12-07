#!/usr/bin/env bash
#
# Sets up a Mac from scratch: apps, CLI tools, fonts, shell, git, Ghostty and
# Claude Code settings. Safe to run again; it skips what is already done.
#
#   ./setup.sh
#   DOTFILES_PRIVATE=git@github.com:<you>/<private-repo>.git ./setup.sh
#
# DOTFILES_PRIVATE is optional: a private git repo with your own extras. It is
# cloned to ~/Documents/Workspace/<repo-name> and its install.sh is run, which
# should link any of these into your home folder:
#   ~/.zshrc.local      shell settings for you only (sourced by .zshrc)
#   ~/.gitconfig.local  email, commit signing (included by ~/.gitconfig)
#   ~/.Brewfile.local   extra apps and tools (installed after the Brewfile)
#   ~/.repos.local      repos to clone, one owner/name per line
# You can also create those files by hand. Keep secrets and SSH keys out of git.

set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORKSPACE_DIR="${WORKSPACE_DIR:-$HOME/Documents/Workspace}"

problems=()

step() { printf '\n\033[1m== %s\033[0m\n' "$*"; }
note() { printf '   %s\n' "$*"; }
problem() {
  printf '   !! %s\n' "$*" >&2
  problems+=("$*")
}
interactive() { [ -t 0 ]; }

# ----------------------------------------------------------------------------
step "Homebrew"
# ----------------------------------------------------------------------------
if ! command -v brew >/dev/null 2>&1; then
  for brew_bin in /opt/homebrew/bin/brew /usr/local/bin/brew; do
    [ -x "$brew_bin" ] && break
  done
  if [ ! -x "$brew_bin" ]; then
    note "Installing Homebrew (asks for your password)..."
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    brew_bin=/opt/homebrew/bin/brew
    [ -x "$brew_bin" ] || brew_bin=/usr/local/bin/brew
  fi
  eval "$("$brew_bin" shellenv)"
fi
note "$(brew --version | head -1)"

# ----------------------------------------------------------------------------
step "App Store"
# ----------------------------------------------------------------------------
# mas can't sign in for you, so ask once while any App Store app is missing.
mas_missing=0
installed_mas=""
if command -v mas >/dev/null 2>&1; then
  installed_mas="$(mas list 2>/dev/null || true)"
fi
while IFS= read -r app_id; do
  if ! grep -qE "^[[:space:]]*${app_id}[[:space:]]" <<< "$installed_mas"; then
    mas_missing=1
  fi
done < <(grep -oE '^mas .*id: *[0-9]+' "$DOTFILES_DIR/Brewfile" | grep -oE '[0-9]+$')

if [ "$mas_missing" -eq 0 ]; then
  note "App Store apps already installed"
elif interactive; then
  open -a "App Store"
  read -r -p "   Sign in to the App Store, then press Enter... "
else
  note "Not signed in? App Store apps may fail. Sign in and run ./setup.sh again."
fi

# ----------------------------------------------------------------------------
step "Apps and tools (brew bundle)"
# ----------------------------------------------------------------------------
# brew bundle uses the first npm on PATH for npm entries. Put Homebrew's first so
# they go to its node, not fnm's, which would flag them missing on every run.
if ! PATH="$(brew --prefix)/bin:$PATH" brew bundle --file="$DOTFILES_DIR/Brewfile"; then
  problem "brew bundle: some items failed (see above). Run ./setup.sh again later."
fi

# ----------------------------------------------------------------------------
step "oh-my-zsh and plugins"
# ----------------------------------------------------------------------------
if [ -d "$HOME/.oh-my-zsh" ]; then
  note "oh-my-zsh already installed"
else
  RUNZSH=no CHSH=no KEEP_ZSHRC=yes sh -c \
    "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" "" --unattended
fi

zsh_plugins_dir="${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/plugins"
for plugin in zsh-autosuggestions zsh-syntax-highlighting; do
  if [ -d "$zsh_plugins_dir/$plugin" ]; then
    note "$plugin already installed"
  else
    git clone --depth 1 "https://github.com/zsh-users/$plugin" "$zsh_plugins_dir/$plugin"
  fi
done

# ----------------------------------------------------------------------------
step "Claude Code CLI"
# ----------------------------------------------------------------------------
if command -v claude >/dev/null 2>&1 || [ -x "$HOME/.local/bin/claude" ]; then
  note "Claude Code already installed"
else
  curl -fsSL https://claude.ai/install.sh | bash
fi

# ----------------------------------------------------------------------------
step "Dotfiles (install.sh)"
# ----------------------------------------------------------------------------
bash "$DOTFILES_DIR/install.sh"
git lfs install --skip-repo >/dev/null && note "Git LFS ready"

# ----------------------------------------------------------------------------
step "GitHub login"
# ----------------------------------------------------------------------------
if gh auth status >/dev/null 2>&1; then
  note "Already logged in to GitHub"
elif interactive; then
  note "Choose SSH and let gh create and upload a new key for this Mac."
  gh auth login --git-protocol ssh --web || problem "gh auth login failed. Run it again by hand."
else
  problem "Not logged in to GitHub. Run: gh auth login --git-protocol ssh --web"
fi

# ----------------------------------------------------------------------------
step "Private extras"
# ----------------------------------------------------------------------------
if [ -n "${DOTFILES_PRIVATE:-}" ]; then
  private_dir="$WORKSPACE_DIR/$(basename "${DOTFILES_PRIVATE%.git}")"
  if [ ! -d "$private_dir/.git" ]; then
    mkdir -p "$WORKSPACE_DIR"
    git clone "$DOTFILES_PRIVATE" "$private_dir" || problem "Couldn't clone $DOTFILES_PRIVATE"
  fi
  if [ -f "$private_dir/install.sh" ]; then
    bash "$private_dir/install.sh" || problem "$private_dir/install.sh failed"
  fi
else
  note "DOTFILES_PRIVATE not set; using any ~/*.local files already here"
fi
if [ -f "$HOME/.Brewfile.local" ]; then
  brew bundle --file="$HOME/.Brewfile.local" || problem "brew bundle ~/.Brewfile.local: some items failed (see above)."
fi

# ----------------------------------------------------------------------------
step "Repos (~/.repos.local)"
# ----------------------------------------------------------------------------
if [ -f "$HOME/.repos.local" ]; then
  while IFS= read -r repo || [ -n "$repo" ]; do
    repo="${repo%%#*}"
    repo="$(echo "$repo" | xargs)"
    [ -n "$repo" ] || continue
    target="$WORKSPACE_DIR/${repo##*/}"
    if [ -d "$target" ]; then
      note "$repo already cloned"
    else
      mkdir -p "$WORKSPACE_DIR"
      gh repo clone "$repo" "$target" </dev/null || problem "Couldn't clone $repo"
    fi
  done < "$HOME/.repos.local"
else
  note "No ~/.repos.local; nothing to clone"
fi

# ----------------------------------------------------------------------------
step "Commit signing key"
# ----------------------------------------------------------------------------
# gh auth login uploads this Mac's key for login only. GitHub marks signed
# commits as Unverified until the key is also added as a signing key.
signing_key="$(git config --get user.signingkey || true)"
signing_key="${signing_key/#\~/$HOME}"
if [ "$(git config --get gpg.format || true)" != "ssh" ] || [ ! -f "$signing_key" ]; then
  note "SSH commit signing not set up; skipping"
elif ! gh auth status >/dev/null 2>&1; then
  problem "Not logged in to GitHub, so the signing key wasn't checked."
else
  key_body="$(awk '{print $2}' "$signing_key")"
  if ! signing_keys="$(gh api user/ssh_signing_keys --jq '.[].key' 2>/dev/null)"; then
    note "gh needs permission to manage signing keys..."
    gh auth refresh -h github.com -s admin:ssh_signing_key || true
    signing_keys="$(gh api user/ssh_signing_keys --jq '.[].key' 2>/dev/null || true)"
  fi
  if grep -qF "$key_body" <<< "$signing_keys"; then
    note "Signing key already on GitHub"
  elif gh ssh-key add "$signing_key" --type signing --title "$(scutil --get ComputerName) (signing)"; then
    note "Signing key added to GitHub"
  else
    problem "Couldn't add the signing key. Run: gh ssh-key add $signing_key --type signing"
  fi
fi

# ----------------------------------------------------------------------------
step "Done"
# ----------------------------------------------------------------------------
if ! compgen -G "/Applications/Xcode*.app" >/dev/null; then
  note "Next: install Xcode with xcodes (asks for your Apple ID), then run ./setup.sh again for SwiftLint:"
  note "  xcodes install --latest --experimental-unxip"
  note "  xcodes runtimes install \"iOS <version>\"   # one simulator runtime is enough"
fi
note "Open a new terminal (Ghostty) to load the shell settings."
note "Sign in to 1Password, Dropbox, Tailscale and the other apps."

if [ "${#problems[@]}" -gt 0 ]; then
  printf '\nThese need a look:\n' >&2
  printf '  - %s\n' "${problems[@]}" >&2
  exit 1
fi
