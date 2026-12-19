#!/usr/bin/env bats
# Install script tests for dotfiles

load test_helper

setup() {
  setup_temp_dir
}

teardown() {
  teardown_temp_dir
}

# =============================================================================
# Install Script Validation
# =============================================================================

@test "install.sh exists and is readable" {
  [ -f "${DOTFILES_DIR}/install.sh" ]
  [ -r "${DOTFILES_DIR}/install.sh" ]
}

@test "install.sh has valid bash syntax" {
  run bash -n "${DOTFILES_DIR}/install.sh"
  [ "$status" -eq 0 ]
}

@test "install.sh defines LINKED_FILES array" {
  run grep -E "^LINKED_FILES=" "${DOTFILES_DIR}/install.sh"
  [ "$status" -eq 0 ]
}

@test "install.sh never links .git, .DS_Store or .config into home" {
  run grep -E "^LINKED_FILES=" "${DOTFILES_DIR}/install.sh"
  [[ "$output" != *".git "* ]]
  [[ "$output" != *".DS_Store"* ]]
  [[ "$output" != *".config"* ]]
}

# =============================================================================
# Symlink Logic Tests
# =============================================================================

@test "install.sh creates symlinks to home directory" {
  run grep "ln -sf" "${DOTFILES_DIR}/install.sh"
  [ "$status" -eq 0 ]
}

@test "install.sh links to home directory correctly" {
  run grep 'link_to="\$HOME/' "${DOTFILES_DIR}/install.sh"
  [ "$status" -eq 0 ]
}

@test "install.sh works from any folder" {
  run grep -F '$(pwd)' "${DOTFILES_DIR}/install.sh"
  [ "$status" -ne 0 ]
}

# =============================================================================
# Required Files Exist
# =============================================================================

@test "all expected dotfiles exist" {
  local required_files=(
    ".zshrc"
    ".gitconfig"
    ".gitignore_global"
  )

  for file in "${required_files[@]}"; do
    [ -f "${DOTFILES_DIR}/${file}" ]
  done
}

@test ".zshrc.local.template exists for secrets" {
  [ -f "${DOTFILES_DIR}/.zshrc.local.template" ]
}

# =============================================================================
# Ghostty Configuration Tests
# =============================================================================

@test "Ghostty config directory exists" {
  [ -d "${DOTFILES_DIR}/.config/ghostty" ]
}

@test "Ghostty config file exists" {
  [ -f "${DOTFILES_DIR}/.config/ghostty/config" ]
}

@test "install.sh handles Ghostty configuration" {
  run grep "GHOSTTY_CONFIG_DIR" "${DOTFILES_DIR}/install.sh"
  [ "$status" -eq 0 ]
}

@test "install.sh creates Ghostty symlink" {
  run grep -E "ln -s.*GHOSTTY" "${DOTFILES_DIR}/install.sh"
  [ "$status" -eq 0 ]
}

@test "Ghostty config specifies font-family" {
  run grep "font-family" "${DOTFILES_DIR}/.config/ghostty/config"
  [ "$status" -eq 0 ]
  [[ "$output" == *"Nerd Font"* ]]
}

@test "Ghostty config enables shell integration" {
  run grep "shell-integration" "${DOTFILES_DIR}/.config/ghostty/config"
  [ "$status" -eq 0 ]
}

# =============================================================================
# devclean Tests
# =============================================================================

@test "devclean script exists in dotfiles" {
  [ -f "${DOTFILES_DIR}/bin/devclean" ]
}

@test "install.sh links devclean into ~/.local/bin" {
  run grep 'ln -sf "\$DEVCLEAN_SOURCE" "\$DEVCLEAN_TARGET"' "${DOTFILES_DIR}/install.sh"
  [ "$status" -eq 0 ]
  run grep 'DEVCLEAN_TARGET="\$LOCAL_BIN_DIR/devclean"' "${DOTFILES_DIR}/install.sh"
  [ "$status" -eq 0 ]
}

# =============================================================================
# Codex Skills Tests
# =============================================================================

@test "Etsy statement skill exists in dotfiles" {
  [ -f "${DOTFILES_DIR}/skills/etsy-statement-workflow/SKILL.md" ]
  [ -f "${DOTFILES_DIR}/skills/etsy-statement-workflow/agents/openai.yaml" ]
  [ -f "${DOTFILES_DIR}/skills/etsy-statement-workflow/scripts/extract_fee_rows.py" ]
}

@test "install.sh links the agent tools into ~/.local/bin" {
  for tool in agent-skills-link codex-config-sync skills-update claude-memory-sync xcode-skills notify-on-failure; do
    grep -q "$tool" "${DOTFILES_DIR}/install.sh"
    [ -x "${DOTFILES_DIR}/bin/$tool" ]
  done
}

@test "install.sh links the dotfiles skills for every agent" {
  run grep 'agent-skills-link" "$DOTFILES_DIR/skills"' "${DOTFILES_DIR}/install.sh"
  [ "$status" -eq 0 ]
}

@test "install.sh sets up the Xcode skills launchd job from launchd/" {
  grep -q 'launchd/local.xcode-skills.plist' "${DOTFILES_DIR}/install.sh"
  plutil -lint "${DOTFILES_DIR}/launchd/local.xcode-skills.plist"
}
