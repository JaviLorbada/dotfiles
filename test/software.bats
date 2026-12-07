#!/usr/bin/env bats
# software.md must list exactly what the Brewfile installs

load test_helper

brewfile_items() {
  grep -oE '^(brew|cask|mas|npm) "[^"]+"' "${DOTFILES_DIR}/Brewfile" \
    | sed -E 's/^[a-z]+ "([^"]+)"/\1/' | sort -u
}

software_md_items() {
  # Each entry names its Brewfile item in backticks: * **Name** (`item`): ...
  awk '/^## Installed by setup.sh/{on=1; next} /^## /{on=0} on' "${DOTFILES_DIR}/software.md" \
    | grep -oE '^\* \*\*[^*]+\*\* \(`[^`]+`\)' \
    | sed -E 's/.*\(`([^`]+)`\)$/\1/' | sort -u
}

@test "every Brewfile item is listed in software.md" {
  run comm -23 <(brewfile_items) <(software_md_items)
  [ "$status" -eq 0 ]
  if [ -n "$output" ]; then
    echo "Missing from software.md: $output"
    return 1
  fi
}

@test "software.md lists nothing the Brewfile doesn't install" {
  run comm -13 <(brewfile_items) <(software_md_items)
  [ "$status" -eq 0 ]
  if [ -n "$output" ]; then
    echo "Not in the Brewfile: $output"
    return 1
  fi
}
