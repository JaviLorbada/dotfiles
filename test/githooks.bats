#!/usr/bin/env bats
# Tests for githooks/pre-commit, run against throwaway repos

load test_helper

setup() {
  setup_temp_dir
  HOOK="${DOTFILES_DIR}/githooks/pre-commit"
  REPO="${TEST_TEMP_DIR}/repo"
  git init -q "$REPO"
  mkdir -p "$REPO/.claude"
  cd "$REPO"
}

teardown() {
  teardown_temp_dir
}

# Stages .claude/settings.json with the given JSON
stage_settings() {
  echo "$1" > .claude/settings.json
  git add .claude/settings.json
}

@test "pre-commit hook is executable" {
  [ -x "$HOOK" ]
}

@test "pre-commit blocks Claude settings with an autoMode block" {
  stage_settings '{ "autoMode": { "environment": ["Org: Example"] } }'

  run "$HOOK"
  [ "$status" -ne 0 ]
  [[ "$output" == *'"autoMode" block'* ]] || false
}

@test "pre-commit allows Claude settings without autoMode" {
  stage_settings '{ "editorMode": "vim" }'

  run "$HOOK"
  [ "$status" -eq 0 ]
}

@test "pre-commit allows anything when settings.json isn't part of the commit" {
  echo "notes" > notes.md
  git add notes.md

  run "$HOOK"
  [ "$status" -eq 0 ]
}

@test "pre-commit blocks added lines with a blocked term, ignoring case" {
  git config --add dotfiles.blockedTerm acme-internal
  echo "Deploys go through ACME-Internal tooling" > notes.md
  git add notes.md

  run "$HOOK"
  [ "$status" -ne 0 ]
  [[ "$output" == *"notes.md adds a line with a blocked term"* ]] || false
}

@test "pre-commit checks every blocked term" {
  git config --add dotfiles.blockedTerm first-term
  git config --add dotfiles.blockedTerm second-term
  echo "mentions second-term only" > notes.md
  git add notes.md

  run "$HOOK"
  [ "$status" -ne 0 ]
}

@test "pre-commit allows removing a line with a blocked term" {
  printf 'keep\nacme-internal detail\n' > notes.md
  git add notes.md
  git -c user.name=Test -c user.email=test@example.com commit -q -m "Add notes" --no-verify
  git config --add dotfiles.blockedTerm acme-internal
  echo "keep" > notes.md
  git add notes.md

  run "$HOOK"
  [ "$status" -eq 0 ]
}

@test "pre-commit allows everything when no terms are configured" {
  echo "acme-internal detail" > notes.md
  git add notes.md

  run "$HOOK"
  [ "$status" -eq 0 ]
}

@test "install.sh enables the hooks from githooks/" {
  run grep -F 'config core.hooksPath githooks' "${DOTFILES_DIR}/install.sh"
  [ "$status" -eq 0 ]
}

# Runs githooks/pre-push in the throwaway repo, whose Makefile `test` target
# exits with the given status. bats and shellcheck are stubbed unless $2 says no.
run_pre_push() {
  printf 'test:\n\t@echo running tests; exit %s\n' "$1" > Makefile
  local bin="${TEST_TEMP_DIR}/bin"
  mkdir -p "$bin"
  if [ "${2:-yes}" = yes ]; then
    printf '#!/bin/sh\n' > "$bin/bats"; cp "$bin/bats" "$bin/shellcheck"
    chmod +x "$bin/bats" "$bin/shellcheck"
    run env PATH="$bin:$PATH" TMPDIR="$TEST_TEMP_DIR" "${DOTFILES_DIR}/githooks/pre-push"
  else
    run env PATH="$bin:/usr/bin:/bin" TMPDIR="$TEST_TEMP_DIR" "${DOTFILES_DIR}/githooks/pre-push"
  fi
}

@test "pre-push hook is executable" {
  [ -x "${DOTFILES_DIR}/githooks/pre-push" ]
}

@test "pre-push allows the push when the tests pass" {
  run_pre_push 0
  [ "$status" -eq 0 ]
  [[ "$output" == *"all tests passed"* ]]
}

@test "pre-push stops the push when the tests fail" {
  run_pre_push 1
  [ "$status" -ne 0 ]
  [[ "$output" == *"push stopped"* ]]
}

@test "pre-push stops the push when bats or shellcheck is missing" {
  run_pre_push 0 no
  [ "$status" -ne 0 ]
  [[ "$output" == *"make install-deps"* ]]
}
