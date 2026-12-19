#!/usr/bin/env bats
# Runs the agent tools in bin/ against a throwaway home folder.

load test_helper

setup() {
  setup_temp_dir
  export HOME="$TEST_TEMP_DIR/home"
  mkdir -p "$HOME"
  # Keep the user's git config (URL rewrites, signing) out of the tests.
  export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
  export GIT_AUTHOR_NAME=Test GIT_AUTHOR_EMAIL=test@example.com
  export GIT_COMMITTER_NAME=Test GIT_COMMITTER_EMAIL=test@example.com
}

teardown() {
  teardown_temp_dir
}

make_skill() { # make_skill <dir> <name>
  mkdir -p "$1/$2"
  printf -- '---\nname: %s\n---\n' "$2" > "$1/$2/SKILL.md"
}

has_tomllib() {
  python3 -c 'import tomllib' 2>/dev/null
}

# =============================================================================
# agent-skills-link
# =============================================================================

@test "agent-skills-link links skills for Codex and Claude Code" {
  src="$TEST_TEMP_DIR/skills"
  make_skill "$src" alpha
  mkdir -p "$src/not-a-skill"

  run "${DOTFILES_DIR}/bin/agent-skills-link" "$src"
  [ "$status" -eq 0 ]
  [ "$(readlink "$HOME/.agents/skills/alpha")" = "$src/alpha" ]
  [ "$(readlink "$HOME/.claude/skills/alpha")" = "$src/alpha" ]
  [ ! -e "$HOME/.agents/skills/not-a-skill" ]
  [ ! -e "$HOME/.claude-work/skills" ]
}

@test "agent-skills-link links a second Claude account when it exists" {
  src="$TEST_TEMP_DIR/skills"
  make_skill "$src" alpha
  mkdir -p "$HOME/.claude-work"

  run "${DOTFILES_DIR}/bin/agent-skills-link" "$src"
  [ "$status" -eq 0 ]
  [ "$(readlink "$HOME/.claude-work/skills/alpha")" = "$src/alpha" ]
}

@test "agent-skills-link keeps .codex-only skills out of Claude Code" {
  src="$TEST_TEMP_DIR/skills"
  make_skill "$src" codex-thing
  touch "$src/codex-thing/.codex-only"

  run "${DOTFILES_DIR}/bin/agent-skills-link" "$src"
  [ "$status" -eq 0 ]
  [ -L "$HOME/.agents/skills/codex-thing" ]
  [ ! -e "$HOME/.claude/skills/codex-thing" ]
}

@test "agent-skills-link moves real folders aside instead of deleting them" {
  src="$TEST_TEMP_DIR/skills"
  make_skill "$src" alpha
  mkdir -p "$HOME/.claude/skills/alpha" "$HOME/.codex/skills/alpha"
  echo keep > "$HOME/.claude/skills/alpha/notes.md"

  run "${DOTFILES_DIR}/bin/agent-skills-link" "$src"
  [ "$status" -eq 0 ]
  [ -L "$HOME/.claude/skills/alpha" ]
  [ ! -e "$HOME/.codex/skills/alpha" ]
  run find "$HOME/.local/share/agent-skills-backup" -name notes.md
  [ -n "$output" ]
}

@test "agent-skills-link is safe to run twice" {
  src="$TEST_TEMP_DIR/skills"
  make_skill "$src" alpha
  "${DOTFILES_DIR}/bin/agent-skills-link" "$src"
  run "${DOTFILES_DIR}/bin/agent-skills-link" "$src"
  [ "$status" -eq 0 ]
  [ "$(readlink "$HOME/.agents/skills/alpha")" = "$src/alpha" ]
  [ ! -e "$HOME/.local/share/agent-skills-backup" ]
}

# =============================================================================
# codex-config-sync
# =============================================================================

@test "codex-config-sync merges shared settings and keeps local ones" {
  has_tomllib || skip "python3 has no tomllib"
  shared="$TEST_TEMP_DIR/shared.toml"
  local_cfg="$TEST_TEMP_DIR/config.toml"
  cat > "$shared" <<'EOF'
model = "shared-model"

[mcp_servers.docs]
url = "https://example.com/mcp"
EOF
  cat > "$local_cfg" <<'EOF'
model = "old-model"
notify = ["local"]

[mcp_servers.docs]
url = "https://old.example.com"

[desktop]
path = "/Applications/Local.app"
EOF

  run "${DOTFILES_DIR}/bin/codex-config-sync" "$shared" "$local_cfg"
  [ "$status" -eq 0 ]
  run python3 - "$local_cfg" <<'EOF'
import sys, tomllib
c = tomllib.load(open(sys.argv[1], "rb"))
assert c["model"] == "shared-model", c
assert c["notify"] == ["local"], c
assert c["mcp_servers"]["docs"]["url"] == "https://example.com/mcp", c
assert c["desktop"]["path"] == "/Applications/Local.app", c
EOF
  [ "$status" -eq 0 ]
  grep -q 'old-model' "$local_cfg.before-sync"
}

@test "codex-config-sync --dry-run changes nothing" {
  has_tomllib || skip "python3 has no tomllib"
  printf 'model = "new"\n' > "$TEST_TEMP_DIR/shared.toml"
  printf 'model = "old"\n' > "$TEST_TEMP_DIR/config.toml"

  run "${DOTFILES_DIR}/bin/codex-config-sync" --dry-run "$TEST_TEMP_DIR/shared.toml" "$TEST_TEMP_DIR/config.toml"
  [ "$status" -eq 0 ]
  [[ "$output" == *'+model = "new"'* ]]
  [ "$(cat "$TEST_TEMP_DIR/config.toml")" = 'model = "old"' ]
}

@test "codex-config-sync writes through a symlinked config" {
  has_tomllib || skip "python3 has no tomllib"
  printf 'model = "new"\n' > "$TEST_TEMP_DIR/shared.toml"
  printf 'model = "old"\n' > "$TEST_TEMP_DIR/config.toml"
  ln -s "$TEST_TEMP_DIR/config.toml" "$TEST_TEMP_DIR/link.toml"

  run "${DOTFILES_DIR}/bin/codex-config-sync" "$TEST_TEMP_DIR/shared.toml" "$TEST_TEMP_DIR/link.toml"
  [ "$status" -eq 0 ]
  [ -L "$TEST_TEMP_DIR/link.toml" ]
  grep -q '"new"' "$TEST_TEMP_DIR/config.toml"
}

@test "codex-config-sync refuses invalid shared TOML" {
  has_tomllib || skip "python3 has no tomllib"
  printf 'model = \n' > "$TEST_TEMP_DIR/shared.toml"
  printf 'model = "old"\n' > "$TEST_TEMP_DIR/config.toml"

  run "${DOTFILES_DIR}/bin/codex-config-sync" "$TEST_TEMP_DIR/shared.toml" "$TEST_TEMP_DIR/config.toml"
  [ "$status" -ne 0 ]
  [ "$(cat "$TEST_TEMP_DIR/config.toml")" = 'model = "old"' ]
}

# =============================================================================
# skills-update
# =============================================================================

@test "skills/sources.tsv lists existing skills with three tab-separated fields" {
  while IFS= read -r line; do
    [[ -z "$line" || "$line" == \#* ]] && continue
    [ "$(printf '%s' "$line" | awk -F'\t' '{print NF}')" -eq 3 ]
    name="${line%%$'\t'*}"
    [ -f "${DOTFILES_DIR}/skills/$name/SKILL.md" ]
  done < "${DOTFILES_DIR}/skills/sources.tsv"
}

@test "skills-update copies a skill from a git repo and records the commit" {
  upstream="$TEST_TEMP_DIR/upstream"
  make_skill "$upstream/skills" fancy
  echo MIT > "$upstream/LICENSE"
  git -C "$upstream" init -q
  git -C "$upstream" add -A
  git -C "$upstream" commit -qm init

  dir="$TEST_TEMP_DIR/skills"
  mkdir -p "$dir/fancy"
  echo stale > "$dir/fancy/old.md"
  printf 'fancy\tfile://%s\tskills/fancy\n' "$upstream" > "$dir/sources.tsv"

  run "${DOTFILES_DIR}/bin/skills-update" "$dir"
  [ "$status" -eq 0 ]
  [ -f "$dir/fancy/SKILL.md" ]
  [ -f "$dir/fancy/LICENSE" ]
  [ ! -e "$dir/fancy/old.md" ]
  grep -q "commit: $(git -C "$upstream" rev-parse HEAD)" "$dir/fancy/.upstream"
}

@test "skills-update leaves a skill alone when upstream is missing" {
  dir="$TEST_TEMP_DIR/skills"
  make_skill "$dir" fancy
  printf 'fancy\tfile://%s/nope\tskills/fancy\n' "$TEST_TEMP_DIR" > "$dir/sources.tsv"

  run "${DOTFILES_DIR}/bin/skills-update" "$dir"
  [ "$status" -eq 0 ]
  [[ "$output" == *"left fancy as it is"* ]]
  [ -f "$dir/fancy/SKILL.md" ]
}

# =============================================================================
# claude-memory-sync
# =============================================================================

workspace_key() { # the Claude Code project folder name for a Workspace project
  printf '%s' "$HOME/Documents/Workspace/$1" | tr '/' '-'
}

@test "claude-memory-sync moves memory into the repo and links it back" {
  export CLAUDE_MEMORY_REPO="$TEST_TEMP_DIR/memory-repo"
  git init -q "$CLAUDE_MEMORY_REPO"
  key="$(workspace_key app)"
  mem="$HOME/.claude/projects/$key/memory"
  mkdir -p "$mem"
  echo "- [Fact](fact.md)" > "$mem/MEMORY.md"
  echo fact > "$mem/fact.md"

  run "${DOTFILES_DIR}/bin/claude-memory-sync" --no-git
  [ "$status" -eq 0 ]
  [ -L "$mem" ]
  [ "$(cat "$CLAUDE_MEMORY_REPO/projects/$key/fact.md")" = fact ]
}

@test "claude-memory-sync merges MEMORY.md lines and keeps both versions of other files" {
  export CLAUDE_MEMORY_REPO="$TEST_TEMP_DIR/memory-repo"
  key="$(workspace_key app)"
  repo_mem="$CLAUDE_MEMORY_REPO/projects/$key"
  mkdir -p "$repo_mem"
  git init -q "$CLAUDE_MEMORY_REPO"
  printf -- '- shared\n- from repo\n' > "$repo_mem/MEMORY.md"
  echo repo > "$repo_mem/fact.md"

  mem="$HOME/.claude/projects/$key/memory"
  mkdir -p "$mem"
  printf -- '- shared\n- from this mac\n' > "$mem/MEMORY.md"
  echo local > "$mem/fact.md"

  run "${DOTFILES_DIR}/bin/claude-memory-sync" --no-git
  [ "$status" -eq 0 ]
  [ "$(grep -c -- '- shared' "$repo_mem/MEMORY.md")" -eq 1 ]
  grep -q -- '- from repo' "$repo_mem/MEMORY.md"
  grep -q -- '- from this mac' "$repo_mem/MEMORY.md"
  [ "$(cat "$repo_mem/fact.md")" = repo ]
  [ "$(cat "$repo_mem"/fact.from-*.md)" = local ]
}

@test "claude-memory-sync links repo projects into ~/.claude-work only when that account has them" {
  export CLAUDE_MEMORY_REPO="$TEST_TEMP_DIR/memory-repo"
  git init -q "$CLAUDE_MEMORY_REPO"
  used="$(workspace_key used)"
  unused="$(workspace_key unused)"
  mkdir -p "$CLAUDE_MEMORY_REPO/projects/$used" "$CLAUDE_MEMORY_REPO/projects/$unused"
  mkdir -p "$HOME/.claude-work/projects/$used"

  run "${DOTFILES_DIR}/bin/claude-memory-sync" --no-git
  [ "$status" -eq 0 ]
  [ -L "$HOME/.claude/projects/$used/memory" ]
  [ -L "$HOME/.claude/projects/$unused/memory" ]
  [ -L "$HOME/.claude-work/projects/$used/memory" ]
  [ ! -e "$HOME/.claude-work/projects/$unused" ]
}

@test "claude-memory-sync commits and pushes to the remote" {
  remote="$TEST_TEMP_DIR/remote.git"
  git init -q --bare "$remote"
  export CLAUDE_MEMORY_REPO="$TEST_TEMP_DIR/memory-repo"
  git init -q "$CLAUDE_MEMORY_REPO"
  git -C "$CLAUDE_MEMORY_REPO" remote add origin "$remote"
  mem="$HOME/.claude/projects/$(workspace_key app)/memory"
  mkdir -p "$mem"
  echo fact > "$mem/fact.md"

  run "${DOTFILES_DIR}/bin/claude-memory-sync"
  [ "$status" -eq 0 ]
  run git -C "$remote" log --format=%s main
  [[ "$output" == "Memory from "* ]]

  # Nothing changed, so a second run makes no new commit.
  run "${DOTFILES_DIR}/bin/claude-memory-sync"
  [ "$status" -eq 0 ]
  [ "$(git -C "$remote" rev-list --count main)" -eq 1 ]
}

@test "claude-memory-sync fails without a repo" {
  export CLAUDE_MEMORY_REPO="$TEST_TEMP_DIR/missing"
  run "${DOTFILES_DIR}/bin/claude-memory-sync" --no-git
  [ "$status" -ne 0 ]
}

@test "agent-skills-link removes links to skills that were removed" {
  src="$TEST_TEMP_DIR/skills"
  make_skill "$src" alpha
  make_skill "$src" beta
  "${DOTFILES_DIR}/bin/agent-skills-link" "$src"
  rm -rf "$src/beta"
  other="$TEST_TEMP_DIR/elsewhere"
  ln -s "$other/gone" "$HOME/.claude/skills/not-ours"

  run "${DOTFILES_DIR}/bin/agent-skills-link" "$src"
  [ "$status" -eq 0 ]
  [ -L "$HOME/.claude/skills/alpha" ]
  [ ! -L "$HOME/.claude/skills/beta" ]
  [ ! -L "$HOME/.agents/skills/beta" ]
  [ -L "$HOME/.claude/skills/not-ours" ]
}

# =============================================================================
# xcode-skills
# =============================================================================

# Builds a fake Xcode.app with one packaged skill, one prompt template that isn't
# a skill, and modernize-tests compiled into a binary. $1 is the version.
make_xcode() {
  app="$TEST_TEMP_DIR/Xcode.app"
  res="$app/Contents/PlugIns/IDEIntelligenceChat.framework/Versions/A/Resources"
  bin="$app/Contents/PlugIns/IDETestPlanEditor.framework/Versions/A"
  mkdir -p "$res" "$bin"
  printf '<?xml version="1.0" encoding="UTF-8"?>\n<plist version="1.0"><dict><key>CFBundleShortVersionString</key><string>%s</string></dict></plist>\n' "$1" > "$app/Contents/Info.plist"
  printf -- '---\nname: swift-tips\ndescription: >-\n  Tips.\n---\nRead references/one.md.' > "$res/swift-tips.idechatprompttemplate"
  printf 'Reference one' > "$res/swift-tips-ref-one.md.packaged"
  printf 'You are a helpful assistant.' > "$res/BasicSystemPrompt.idechatprompttemplate"
  printf 'junk\0Modernize test suites.\0\0\0\0# Modernize Tests\n\nBody.\0more' > "$bin/IDETestPlanEditor"
  export XCODE_APP="$app" XCODE_SKILLS_DIR="$TEST_TEMP_DIR/xcode-skills"
}

@test "xcode-skills exports Xcode's skills and links them" {
  make_xcode 27.2
  run "${DOTFILES_DIR}/bin/xcode-skills"
  [ "$status" -eq 0 ]
  out="$XCODE_SKILLS_DIR"
  grep -q '^name: swift-tips' "$out/swift-tips/SKILL.md"
  [ "$(cat "$out/swift-tips/references/one.md")" = "Reference one" ]
  [ ! -e "$out/BasicSystemPrompt" ]
  grep -q '^description: "Modernize test suites."' "$out/modernize-tests/SKILL.md"
  grep -q '^# Modernize Tests' "$out/modernize-tests/SKILL.md"
  [ "$(readlink "$HOME/.claude/skills/swift-tips")" = "$out/swift-tips" ]
  [ -L "$HOME/.agents/skills/modernize-tests" ]
}

@test "xcode-skills does nothing until Xcode changes" {
  make_xcode 27.2
  "${DOTFILES_DIR}/bin/xcode-skills" --no-link
  run "${DOTFILES_DIR}/bin/xcode-skills" --no-link
  [ "$status" -eq 0 ]
  [ -z "$output" ]

  make_xcode 27.3
  run "${DOTFILES_DIR}/bin/xcode-skills" --no-link
  [[ "$output" == *"27.3"* ]]
}

@test "xcode-skills keeps a skill that a newer Xcode no longer has" {
  make_xcode 27.2
  "${DOTFILES_DIR}/bin/xcode-skills" --no-link
  make_xcode 27.3
  printf 'no skill here\0' > "$bin/IDETestPlanEditor"

  run "${DOTFILES_DIR}/bin/xcode-skills" --no-link
  [ "$status" -eq 0 ]
  [[ "$output" == *"keeping the previous copy"* ]]
  [ -f "$XCODE_SKILLS_DIR/modernize-tests/SKILL.md" ]
}

@test "xcode-skills is fine without Xcode" {
  export XCODE_APP="$TEST_TEMP_DIR/missing.app" XCODE_SKILLS_DIR="$TEST_TEMP_DIR/xcode-skills"
  run "${DOTFILES_DIR}/bin/xcode-skills"
  [ "$status" -eq 0 ]
  [ ! -e "$XCODE_SKILLS_DIR" ]
}

# =============================================================================
# notify-on-failure
# =============================================================================

# Records notifications in $TEST_TEMP_DIR/notifications instead of showing them.
use_fake_notifier() {
  export NOTIFY_COMMAND="$TEST_TEMP_DIR/notify"
  printf '#!/bin/sh\necho "$1 | $2" >> "%s/notifications"\n' "$TEST_TEMP_DIR" > "$NOTIFY_COMMAND"
  chmod +x "$NOTIFY_COMMAND"
}

notifications() {
  cat "$TEST_TEMP_DIR/notifications" 2>/dev/null
}

@test "notify-on-failure stays quiet when the job works" {
  use_fake_notifier
  run "${DOTFILES_DIR}/bin/notify-on-failure" job echo hello
  [ "$status" -eq 0 ]
  [ "$output" = hello ]
  [ -z "$(notifications)" ]
}

@test "notify-on-failure notifies with the job's last line and keeps its exit code" {
  use_fake_notifier
  run "${DOTFILES_DIR}/bin/notify-on-failure" job sh -c 'echo working; echo "fatal: 403" >&2; exit 3'
  [ "$status" -eq 3 ]
  [[ "$output" == *"fatal: 403"* ]]
  [[ "$(notifications)" == "job failed | fatal: 403 Log: ~/Library/Logs/job.log" ]]
}

@test "notify-on-failure notifies once while a job keeps failing, then when it recovers" {
  use_fake_notifier
  "${DOTFILES_DIR}/bin/notify-on-failure" job false || true
  "${DOTFILES_DIR}/bin/notify-on-failure" job false || true
  [ "$(notifications | wc -l | tr -d ' ')" -eq 1 ]

  "${DOTFILES_DIR}/bin/notify-on-failure" job true
  [ "$(notifications | wc -l | tr -d ' ')" -eq 2 ]
  [[ "$(notifications | tail -1)" == "job is working again | "* ]]

  "${DOTFILES_DIR}/bin/notify-on-failure" job true
  [ "$(notifications | wc -l | tr -d ' ')" -eq 2 ]
}

@test "notify-on-failure reminds again after a day of failures" {
  use_fake_notifier
  "${DOTFILES_DIR}/bin/notify-on-failure" job false || true
  echo $(( $(date +%s) - 90000 )) > "$HOME/.local/state/notify-on-failure/job"
  "${DOTFILES_DIR}/bin/notify-on-failure" job false || true
  [ "$(notifications | wc -l | tr -d ' ')" -eq 2 ]
}

@test "claude-memory-sync fails when the push fails, so the job can report it" {
  export CLAUDE_MEMORY_REPO="$TEST_TEMP_DIR/memory-repo"
  git init -q "$CLAUDE_MEMORY_REPO"
  git -C "$CLAUDE_MEMORY_REPO" remote add origin "$TEST_TEMP_DIR/no-such-remote.git"
  mem="$HOME/.claude/projects/$(workspace_key app)/memory"
  mkdir -p "$mem"
  echo fact > "$mem/fact.md"

  run "${DOTFILES_DIR}/bin/claude-memory-sync"
  [ "$status" -ne 0 ]
}
