#!/usr/bin/env bats
# setup.sh, the Brewfile, and install.sh run against a throwaway home folder

load test_helper

setup() {
  setup_temp_dir
}

teardown() {
  teardown_temp_dir
}

@test "setup.sh exists and is executable" {
  [ -x "${DOTFILES_DIR}/setup.sh" ]
}

@test "setup.sh has valid bash syntax" {
  run bash -n "${DOTFILES_DIR}/setup.sh"
  [ "$status" -eq 0 ]
}

@test "setup.sh runs install.sh from its own folder" {
  run grep -F 'bash "$DOTFILES_DIR/install.sh"' "${DOTFILES_DIR}/setup.sh"
  [ "$status" -eq 0 ]
}

@test "Brewfile parses" {
  command_exists brew || skip "Homebrew not installed"
  HOMEBREW_NO_AUTO_UPDATE=1 run brew bundle list --all --file="${DOTFILES_DIR}/Brewfile"
  [ "$status" -eq 0 ]
  [[ "$output" == *"ghostty"* ]]
}

@test "Brewfile has no email or IP addresses" {
  run grep -nE '[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}|[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+' "${DOTFILES_DIR}/Brewfile"
  [ "$status" -ne 0 ]
}

run_install() {
  HOME="$TEST_TEMP_DIR" bash "${DOTFILES_DIR}/install.sh" >/dev/null 2>&1
}

@test "install.sh links only the listed dotfiles" {
  run_install
  [ -L "$TEST_TEMP_DIR/.zshrc" ]
  [ -L "$TEST_TEMP_DIR/.gitignore_global" ]
  [ ! -e "$TEST_TEMP_DIR/.DS_Store" ]
  [ ! -e "$TEST_TEMP_DIR/.config/.config" ]
  [ ! -e "$TEST_TEMP_DIR/.zshrc.local.template" ]
}

@test "install.sh links .gitconfig to ~/.config/git/config" {
  run_install
  [ "$(readlink "$TEST_TEMP_DIR/.config/git/config")" = "${DOTFILES_DIR}/.gitconfig" ]
}

@test "install.sh makes ~/.gitconfig a plain file that includes ~/.gitconfig.local" {
  run_install
  [ -f "$TEST_TEMP_DIR/.gitconfig" ]
  [ ! -L "$TEST_TEMP_DIR/.gitconfig" ]
  run git config --file "$TEST_TEMP_DIR/.gitconfig" --get-all include.path
  [ "$output" = "~/.gitconfig.local" ]
}

@test "install.sh replaces an old ~/.gitconfig link to this repo" {
  ln -s "${DOTFILES_DIR}/.gitconfig" "$TEST_TEMP_DIR/.gitconfig"
  run_install
  [ ! -L "$TEST_TEMP_DIR/.gitconfig" ]
  [ -f "$TEST_TEMP_DIR/.gitconfig" ]
}

@test "install.sh keeps ~/.gitconfig settings and adds the include only once" {
  printf '[coderabbit]\n\tmachineId = test\n' > "$TEST_TEMP_DIR/.gitconfig"
  run_install
  run_install
  run git config --file "$TEST_TEMP_DIR/.gitconfig" --get coderabbit.machineId
  [ "$output" = "test" ]
  run git config --file "$TEST_TEMP_DIR/.gitconfig" --get-all include.path
  [ "$output" = "~/.gitconfig.local" ]
}

@test "git reads the shared .gitconfig through ~/.config/git/config" {
  run_install
  run env HOME="$TEST_TEMP_DIR" XDG_CONFIG_HOME="$TEST_TEMP_DIR/.config" git config --global --includes --get user.name
  [ "$status" -eq 0 ]
  run env HOME="$TEST_TEMP_DIR" XDG_CONFIG_HOME="$TEST_TEMP_DIR/.config" git config --get user.name
  [ "$output" = "JaviLorbada" ]
}
