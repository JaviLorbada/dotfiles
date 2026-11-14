#!/usr/bin/env bats
# Behavior tests for bin/devclean
#
# Every test runs against a fake HOME in a temp folder, with xcrun, brew,
# pgrep and defaults replaced by stubs, so nothing real is touched.

load test_helper

setup() {
  setup_temp_dir
  DEVCLEAN="${DOTFILES_DIR}/bin/devclean"

  export HOME="${TEST_TEMP_DIR}/home"
  export DEVCLEAN_PROJECT_DIRS="${HOME}/Workspace"
  export DEVCLEAN_APPLICATIONS_DIRS="${HOME}/Applications"
  export STUB_LOG="${TEST_TEMP_DIR}/stubs.log"
  PROJECTS="${DEVCLEAN_PROJECT_DIRS}"
  mkdir -p "${PROJECTS}"
  touch "${STUB_LOG}"

  STUBS="${TEST_TEMP_DIR}/stubs"
  mkdir -p "${STUBS}"
  export PATH="${STUBS}:${PATH}"

  stub xcrun <<< 'echo "xcrun $*" >> "$STUB_LOG"'
  stub brew <<< 'echo "brew $*" >> "$STUB_LOG"'
  stub pgrep <<< 'exit 1'
  stub defaults <<< 'exit 1'
  stub xcode-select <<< 'exit 1'
}

teardown() {
  teardown_temp_dir
}

# Replaces a command with a script read from stdin
stub() {
  { echo '#!/bin/bash'; cat; } > "${STUBS}/$1"
  chmod +x "${STUBS}/$1"
}

# Creates a folder with a file in it, so it has a size
fill() {
  mkdir -p "$1"
  echo "data" > "$1/file"
}

# Creates a build folder with the output xcodebuild leaves behind
fill_xcode_build() {
  fill "$1/App.build"
  mkdir -p "$1/XCBuildData"
}

# Creates a fake Xcode app: make_xcode <path> <version> <build>
make_xcode() {
  mkdir -p "$1/Contents"
  printf '<?xml version="1.0" encoding="UTF-8"?>\n<plist version="1.0"><dict><key>%s</key><string>%s</string></dict></plist>\n' \
    CFBundleShortVersionString "$2" > "$1/Contents/Info.plist"
  printf '<?xml version="1.0" encoding="UTF-8"?>\n<plist version="1.0"><dict><key>%s</key><string>%s</string></dict></plist>\n' \
    ProductBuildVersion "$3" > "$1/Contents/version.plist"
}

# Makes xcrun report two runtimes: iOS 27.0 used today with two simulators,
# and iOS 17.5 last used in 2020 with none.
stub_runtimes() {
  cat > "${TEST_TEMP_DIR}/runtimes.json" <<EOF
{
  "RECENT-RUNTIME": {
    "build": "24A434", "version": "27.0", "sizeBytes": 8589934592,
    "runtimeIdentifier": "com.apple.CoreSimulator.SimRuntime.iOS-27-0",
    "lastUsedAt": "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  },
  "OLD-RUNTIME": {
    "build": "21F79", "version": "17.5", "sizeBytes": 7516192768,
    "runtimeIdentifier": "com.apple.CoreSimulator.SimRuntime.iOS-17-5",
    "lastUsedAt": "2020-01-01T00:00:00Z"
  }
}
EOF
  cat > "${TEST_TEMP_DIR}/devices.json" <<'EOF'
{ "devices": { "com.apple.CoreSimulator.SimRuntime.iOS-27-0": [ { "name": "iPhone" }, { "name": "iPad" } ] } }
EOF
  stub xcrun <<'EOF'
echo "xcrun $*" >> "$STUB_LOG"
case "$*" in
  "simctl runtime list -j") cat "$TEST_TEMP_DIR/runtimes.json" ;;
  "simctl list devices -j") cat "$TEST_TEMP_DIR/devices.json" ;;
esac
EOF
}

DERIVED_DATA_PATH="Library/Developer/Xcode/DerivedData"

# =============================================================================
# Options
# =============================================================================

@test "devclean --help explains usage" {
  run "$DEVCLEAN" --help
  [ "$status" -eq 0 ]
  [[ "$output" == *"Usage: devclean"* ]] || false
}

@test "devclean rejects unknown options" {
  run "$DEVCLEAN" --nope
  [ "$status" -ne 0 ]
  [[ "$output" == *"Unknown option: --nope"* ]] || false
}

@test "devclean rejects unknown --skip items" {
  run "$DEVCLEAN" --skip derived-data,nope
  [ "$status" -ne 0 ]
  [[ "$output" == *"Unknown item 'nope'"* ]] || false
}

# =============================================================================
# Reporting
# =============================================================================

@test "devclean reports without deleting by default" {
  fill "${HOME}/${DERIVED_DATA_PATH}/CompilationCache.noindex"
  fill "${HOME}/Library/Caches/org.swift.swiftpm/repositories"

  run "$DEVCLEAN"
  [ "$status" -eq 0 ]
  [[ "$output" == *"derived-data"* ]] || false
  [[ "$output" == *"swiftpm-cache"* ]] || false
  [[ "$output" == *"Nothing deleted"* ]] || false
  [ -d "${HOME}/${DERIVED_DATA_PATH}" ]
  [ -d "${HOME}/Library/Caches/org.swift.swiftpm" ]
}

@test "devclean says so when there is nothing to clean" {
  run "$DEVCLEAN"
  [ "$status" -eq 0 ]
  [[ "$output" == *"Nothing to clean"* ]] || false
}

@test "devclean lists every item and where it looks, even when empty" {
  run "$DEVCLEAN"
  [ "$status" -eq 0 ]
  for id in derived-data simulators device-installs swiftpm-cache swiftpm-builds \
            xcode-builds gradle-builds npm-cache homebrew tool-caches; do
    [[ "$output" == *"$id"* ]] || false
  done
  [[ "$output" == *"~/Library/Developer/Xcode/DerivedData"* ]] || false
  [[ "$output" == *"~/Library/Caches/org.swift.swiftpm"* ]] || false
  [[ "$(grep -c ' none$' <<< "$output")" -ge 10 ]] || false
}

@test "devclean shows which project folders it searches" {
  export DEVCLEAN_PROJECT_DIRS="${HOME}/Workspace:${HOME}/Missing"

  run "$DEVCLEAN"
  [ "$status" -eq 0 ]
  [[ "$output" == *"Project folders: ~/Workspace (not found: ~/Missing)"* ]] || false
}

@test "devclean says when no project folder exists" {
  run "$DEVCLEAN" --projects "${HOME}/Nope"
  [ "$status" -eq 0 ]
  [[ "$output" == *"Project folders: none found (looked for ~/Nope)"* ]] || false
  [[ "$output" == *"--projects"* ]] || false
}

@test "devclean skips items with --skip in the report too" {
  run "$DEVCLEAN" --skip homebrew
  [ "$status" -eq 0 ]
  [[ "$output" != *"homebrew"* ]] || false
}

@test "devclean expands ~ in DEVCLEAN_PROJECT_DIRS" {
  export DEVCLEAN_PROJECT_DIRS='~/Workspace'
  touch "${PROJECTS}/Package.swift"
  fill "${PROJECTS}/.build"

  run "$DEVCLEAN"
  [ "$status" -eq 0 ]
  [[ "$output" == *"swiftpm-builds"* ]] || false
}

@test "devclean --projects overrides the project folders" {
  mkdir -p "${HOME}/Code"
  touch "${HOME}/Code/Package.swift"
  fill "${HOME}/Code/.build"

  run "$DEVCLEAN" --projects "${HOME}/Code"
  [ "$status" -eq 0 ]
  [[ "$output" == *"SwiftPM .build folders (1)"* ]] || false
}

# =============================================================================
# Deleting
# =============================================================================

@test "devclean --run --yes deletes caches" {
  fill "${HOME}/${DERIVED_DATA_PATH}/CompilationCache.noindex"
  fill "${HOME}/Library/Containers/com.apple.CoreDevice.CoreDeviceService/Data/Library/Caches/AppInstallationBinaryDeltas"
  fill "${HOME}/Library/Caches/org.swift.swiftpm"
  fill "${HOME}/.npm/_cacache"
  fill "${HOME}/Library/Caches/CocoaPods"

  run "$DEVCLEAN" --run --yes
  [ "$status" -eq 0 ]
  [[ "$output" == *"Done. Free space:"* ]] || false
  [ ! -e "${HOME}/${DERIVED_DATA_PATH}" ]
  [ ! -e "${HOME}/Library/Containers/com.apple.CoreDevice.CoreDeviceService/Data/Library/Caches/AppInstallationBinaryDeltas" ]
  [ ! -e "${HOME}/Library/Caches/org.swift.swiftpm" ]
  [ ! -e "${HOME}/.npm/_cacache" ]
  [ ! -e "${HOME}/Library/Caches/CocoaPods" ]
  [ -d "${HOME}/.npm" ]
}

@test "devclean --run refuses to delete without a terminal or --yes" {
  fill "${HOME}/${DERIVED_DATA_PATH}"

  run bash -c "'$DEVCLEAN' --run < /dev/null"
  [ "$status" -ne 0 ]
  [[ "$output" == *"--yes"* ]] || false
  [ -d "${HOME}/${DERIVED_DATA_PATH}" ]
}

@test "devclean --run refuses while Xcode is running" {
  stub pgrep <<< '[ "$2" = "Xcode" ]'
  fill "${HOME}/${DERIVED_DATA_PATH}"

  run "$DEVCLEAN" --run --yes
  [ "$status" -ne 0 ]
  [[ "$output" == *"Quit Xcode"* ]] || false
  [ -d "${HOME}/${DERIVED_DATA_PATH}" ]
}

@test "devclean --skip leaves items alone" {
  fill "${HOME}/${DERIVED_DATA_PATH}"
  fill "${HOME}/Library/Caches/org.swift.swiftpm"

  run "$DEVCLEAN" --run --yes --skip derived-data
  [ "$status" -eq 0 ]
  [ -d "${HOME}/${DERIVED_DATA_PATH}" ]
  [ ! -e "${HOME}/Library/Caches/org.swift.swiftpm" ]
}

# =============================================================================
# Build folders
# =============================================================================

@test "devclean only deletes .build folders next to a Package.swift" {
  mkdir -p "${PROJECTS}/App/Packages/Core"
  touch "${PROJECTS}/App/Packages/Core/Package.swift"
  fill "${PROJECTS}/App/Packages/Core/.build"
  fill "${PROJECTS}/Other/.build"

  run "$DEVCLEAN" --run --yes
  [ "$status" -eq 0 ]
  [ ! -e "${PROJECTS}/App/Packages/Core/.build" ]
  [ -d "${PROJECTS}/Other/.build" ]
}

@test "devclean only deletes build folders next to a Gradle file" {
  mkdir -p "${PROJECTS}/android/app"
  touch "${PROJECTS}/android/app/build.gradle.kts"
  fill "${PROJECTS}/android/app/build"
  fill "${PROJECTS}/website/build"

  run "$DEVCLEAN" --run --yes
  [ "$status" -eq 0 ]
  [ ! -e "${PROJECTS}/android/app/build" ]
  [ -d "${PROJECTS}/website/build" ]
}

@test "devclean deletes Xcode build folders next to a project or package" {
  mkdir -p "${PROJECTS}/App/App.xcodeproj" "${PROJECTS}/App/Packages/Domain"
  fill_xcode_build "${PROJECTS}/App/build"
  touch "${PROJECTS}/App/Packages/Domain/Package.swift"
  fill "${PROJECTS}/App/Packages/Domain/build/Debug-iphoneos"

  run "$DEVCLEAN" --run --yes
  [ "$status" -eq 0 ]
  [[ "$output" == *"Xcode build folders (2)"* ]] || false
  [ ! -e "${PROJECTS}/App/build" ]
  [ ! -e "${PROJECTS}/App/Packages/Domain/build" ]
  [ -d "${PROJECTS}/App/App.xcodeproj" ]
}

@test "devclean keeps build folders next to a package that hold no Xcode output" {
  mkdir -p "${PROJECTS}/Worksheets"
  touch "${PROJECTS}/Worksheets/Package.swift"
  mkdir -p "${PROJECTS}/Worksheets/build"
  echo "pdf" > "${PROJECTS}/Worksheets/build/worksheet.pdf"

  run "$DEVCLEAN" --run --yes
  [ "$status" -eq 0 ]
  [ -f "${PROJECTS}/Worksheets/build/worksheet.pdf" ]
}

@test "devclean keeps Xcode output that isn't next to a project or package" {
  fill_xcode_build "${PROJECTS}/Loose/build"

  run "$DEVCLEAN" --run --yes
  [ "$status" -eq 0 ]
  [ -d "${PROJECTS}/Loose/build/XCBuildData" ]
}

@test "devclean counts a build folder next to both Gradle and Xcode files once" {
  mkdir -p "${PROJECTS}/Multiplatform"
  touch "${PROJECTS}/Multiplatform/build.gradle.kts" "${PROJECTS}/Multiplatform/Package.swift"
  fill_xcode_build "${PROJECTS}/Multiplatform/build"

  run "$DEVCLEAN"
  [ "$status" -eq 0 ]
  [[ "$output" == *"Gradle build folders (1)"* ]] || false
  [[ "$output" != *"Xcode build folders (1)"* ]] || false
}

@test "devclean keeps build folders tracked in git" {
  mkdir -p "${PROJECTS}/Tracked"
  touch "${PROJECTS}/Tracked/Package.swift"
  fill "${PROJECTS}/Tracked/.build"
  git -C "${PROJECTS}/Tracked" init -q
  git -C "${PROJECTS}/Tracked" add -f .build/file

  run "$DEVCLEAN" --run --yes
  [ "$status" -eq 0 ]
  [ -f "${PROJECTS}/Tracked/.build/file" ]
}

@test "devclean handles folder names with spaces" {
  mkdir -p "${PROJECTS}/My App"
  touch "${PROJECTS}/My App/Package.swift"
  fill "${PROJECTS}/My App/.build"

  run "$DEVCLEAN" --run --yes
  [ "$status" -eq 0 ]
  [ ! -e "${PROJECTS}/My App/.build" ]
  [ -f "${PROJECTS}/My App/Package.swift" ]
}

@test "devclean does not follow symlinked build folders" {
  fill "${TEST_TEMP_DIR}/outside"
  mkdir -p "${PROJECTS}/Linked"
  touch "${PROJECTS}/Linked/Package.swift"
  ln -s "${TEST_TEMP_DIR}/outside" "${PROJECTS}/Linked/.build"

  run "$DEVCLEAN" --run --yes
  [ "$status" -eq 0 ]
  [ -f "${TEST_TEMP_DIR}/outside/file" ]
}

# =============================================================================
# Xcode and tools
# =============================================================================

@test "devclean uses a custom DerivedData folder inside the home folder" {
  fill "${HOME}/Custom/DerivedData"
  stub defaults <<< "echo '${HOME}/Custom/DerivedData'"

  run "$DEVCLEAN" --run --yes
  [ "$status" -eq 0 ]
  [ ! -e "${HOME}/Custom/DerivedData" ]
}

@test "devclean ignores a custom DerivedData folder outside the home folder" {
  fill "${TEST_TEMP_DIR}/elsewhere/DerivedData"
  stub defaults <<< "echo '${TEST_TEMP_DIR}/elsewhere/DerivedData'"

  run "$DEVCLEAN" --run --yes
  [ "$status" -eq 0 ]
  [ -f "${TEST_TEMP_DIR}/elsewhere/DerivedData/file" ]
}

@test "devclean deletes unavailable simulators through simctl" {
  stub xcrun <<'EOF'
echo "xcrun $*" >> "$STUB_LOG"
if [ "$1 $2 $3" = "simctl list devices" ]; then
  echo "-- Unavailable: com.apple.CoreSimulator.SimRuntime.iOS-26-2 --"
  echo "    iPad Pro (M5) (F3062B90-F7DB-4DBF-A21D-9AF6BC6EC06D) (Shutdown) (unavailable, runtime profile not found)"
fi
EOF
  fill "${HOME}/Library/Developer/CoreSimulator/Devices/F3062B90-F7DB-4DBF-A21D-9AF6BC6EC06D"

  run "$DEVCLEAN" --run --yes
  [ "$status" -eq 0 ]
  [[ "$output" == *"Simulators without a runtime (1)"* ]] || false
  grep -q "xcrun simctl delete unavailable" "$STUB_LOG"
}

@test "devclean reports and runs Homebrew cleanup" {
  stub brew <<'EOF'
echo "brew $*" >> "$STUB_LOG"
case "$*" in
  *--dry-run*) echo "==> This operation would free approximately 1.5GB of disk space." ;;
esac
EOF

  run "$DEVCLEAN" --run --yes
  [ "$status" -eq 0 ]
  [[ "$output" == *"1.5 GB"* ]] || false
  grep -qx "brew cleanup --prune=all" "$STUB_LOG"
}

# =============================================================================
# Xcodes and simulator runtimes (listed, never deleted)
# =============================================================================

@test "devclean lists installed Xcodes and marks the selected one" {
  make_xcode "${HOME}/Applications/Xcode.app" 27.0 27A266a
  make_xcode "${HOME}/Applications/Xcode-27.1.app" 27.1 27A9269
  stub xcode-select <<< "echo '${HOME}/Applications/Xcode.app/Contents/Developer'"

  run "$DEVCLEAN"
  [ "$status" -eq 0 ]
  [[ "$output" == *"Xcode 27.0 (27A266a)"* ]] || false
  [[ "$output" == *"Xcode 27.1 (27A9269)"* ]] || false
  [[ "$(grep -c 'selected' <<< "$output")" -eq 1 ]] || false
  [[ "$(grep 'Xcode 27.0' <<< "$output")" == *"selected"* ]] || false
  [[ "$output" == *"Each Xcode keeps its own compilation cache"* ]] || false
}

@test "devclean only mentions the compilation cache with more than one Xcode" {
  make_xcode "${HOME}/Applications/Xcode.app" 27.0 27A266a

  run "$DEVCLEAN"
  [ "$status" -eq 0 ]
  [[ "$output" == *"Xcode 27.0 (27A266a)"* ]] || false
  [[ "$output" != *"Each Xcode keeps its own compilation cache"* ]] || false
}

@test "devclean lists simulator runtimes and flags unused ones" {
  stub_runtimes

  run "$DEVCLEAN"
  [ "$status" -eq 0 ]
  [[ "$output" == *"iOS 27.0 (24A434)"*"8.6 GB"*"used $(date -u +%Y-%m-%d), 2 simulators"* ]] || false
  [[ "$output" == *"iOS 17.5 (21F79)"*"used 2020-01-01, 0 simulators"* ]] || false
  [[ "$output" == *"no simulators. Remove with: xcrun simctl runtime delete OLD-RUNTIME"* ]] || false
  [[ "$output" != *"delete RECENT-RUNTIME"* ]] || false
}

@test "devclean says when no runtime looks unused" {
  stub_runtimes
  cat > "${TEST_TEMP_DIR}/runtimes.json" <<JSON
{ "RECENT-RUNTIME": { "build": "24A434", "version": "27.0", "sizeBytes": 1024,
  "runtimeIdentifier": "com.apple.CoreSimulator.SimRuntime.iOS-27-0",
  "lastUsedAt": "$(date -u +%Y-%m-%dT%H:%M:%SZ)" } }
JSON

  run "$DEVCLEAN"
  [ "$status" -eq 0 ]
  [[ "$output" == *"None look unused"* ]] || false
}

@test "devclean never deletes Xcodes or runtimes" {
  make_xcode "${HOME}/Applications/Xcode.app" 27.0 27A266a
  make_xcode "${HOME}/Applications/Xcode-27.1.app" 27.1 27A9269
  stub_runtimes
  fill "${HOME}/${DERIVED_DATA_PATH}"

  run "$DEVCLEAN" --run --yes
  [ "$status" -eq 0 ]
  [ -d "${HOME}/Applications/Xcode.app" ]
  [ -d "${HOME}/Applications/Xcode-27.1.app" ]
  [ -z "$(grep "runtime delete" "$STUB_LOG")" ]
  [[ "$output" != *"Xcode versions"* ]] || false
}

# =============================================================================
# Safety regressions
# =============================================================================

@test "devclean never deletes through a symlinked parent folder that leads outside home" {
  fill "${TEST_TEMP_DIR}/outside-caches/org.swift.swiftpm"
  mkdir -p "${HOME}/Library"
  ln -s "${TEST_TEMP_DIR}/outside-caches" "${HOME}/Library/Caches"

  run "$DEVCLEAN" --run --yes
  [ "$status" -eq 0 ]
  [ -f "${TEST_TEMP_DIR}/outside-caches/org.swift.swiftpm/file" ]
}

@test "devclean ignores a custom DerivedData path that climbs out of home with .." {
  fill "${TEST_TEMP_DIR}/victim/DerivedData"
  stub defaults <<< "echo '${HOME}/../victim/DerivedData'"

  run "$DEVCLEAN" --run --yes
  [ "$status" -eq 0 ]
  [ -f "${TEST_TEMP_DIR}/victim/DerivedData/file" ]
}

@test "devclean leaves a DerivedData folder that is itself a symlink alone" {
  fill "${TEST_TEMP_DIR}/external/DerivedData"
  mkdir -p "${HOME}/Library/Developer/Xcode"
  ln -s "${TEST_TEMP_DIR}/external/DerivedData" "${HOME}/${DERIVED_DATA_PATH}"

  run "$DEVCLEAN" --run --yes
  [ "$status" -eq 0 ]
  [ -L "${HOME}/${DERIVED_DATA_PATH}" ]
  [ -f "${TEST_TEMP_DIR}/external/DerivedData/file" ]
}

@test "devclean skips project folders that lead outside home" {
  mkdir -p "${TEST_TEMP_DIR}/external-code/App"
  touch "${TEST_TEMP_DIR}/external-code/App/Package.swift"
  fill "${TEST_TEMP_DIR}/external-code/App/.build"
  ln -s "${TEST_TEMP_DIR}/external-code" "${HOME}/Code"

  run "$DEVCLEAN" --run --yes --projects "${HOME}/Code"
  [ "$status" -eq 0 ]
  [[ "$output" == *"outside your home folder, skipped: ~/Code"* ]] || false
  [ -f "${TEST_TEMP_DIR}/external-code/App/.build/file" ]
}

@test "devclean checks each path again right before deleting it" {
  fill "${HOME}/Library/Developer/CoreSimulator/Devices/F3062B90-F7DB-4DBF-A21D-9AF6BC6EC06D"
  fill "${HOME}/Library/Caches/org.swift.swiftpm"
  # Deleting simulators runs before the SwiftPM cache. Use that moment to swap
  # ~/Library/Caches for a symlink to a folder outside home.
  stub xcrun <<'STUB'
case "$*" in
  "simctl list devices unavailable")
    echo "    Old (F3062B90-F7DB-4DBF-A21D-9AF6BC6EC06D) (Shutdown) (unavailable, runtime profile not found)"
    ;;
  "simctl delete unavailable")
    mv "$HOME/Library/Caches" "$TEST_TEMP_DIR/moved-caches"
    ln -s "$TEST_TEMP_DIR/moved-caches" "$HOME/Library/Caches"
    ;;
esac
STUB

  run "$DEVCLEAN" --run --yes
  [ "$status" -eq 0 ]
  [[ "$output" == *"changed since the scan"* ]] || false
  [ -f "${TEST_TEMP_DIR}/moved-caches/org.swift.swiftpm/file" ]
}

@test "devclean keeps build folders when git can't tell whether they're tracked" {
  mkdir -p "${PROJECTS}/Broken"
  touch "${PROJECTS}/Broken/Package.swift"
  fill "${PROJECTS}/Broken/.build"
  git -C "${PROJECTS}/Broken" init -q
  git -C "${PROJECTS}/Broken" add -f .build/file
  echo "corrupt" > "${PROJECTS}/Broken/.git/index"

  run "$DEVCLEAN" --run --yes
  [ "$status" -eq 0 ]
  [[ "$output" == *"couldn't check whether git tracks it"* ]] || false
  [ -f "${PROJECTS}/Broken/.build/file" ]
}

@test "devclean still deletes untracked build folders inside a healthy git repo" {
  mkdir -p "${PROJECTS}/Healthy"
  touch "${PROJECTS}/Healthy/Package.swift"
  fill "${PROJECTS}/Healthy/.build"
  git -C "${PROJECTS}/Healthy" init -q

  run "$DEVCLEAN" --run --yes
  [ "$status" -eq 0 ]
  [ ! -e "${PROJECTS}/Healthy/.build" ]
}

@test "devclean asks git about build folders when GIT_DIR and GIT_WORK_TREE are set" {
  local work_tree="${PROJECTS}/Detached" git_dir="${TEST_TEMP_DIR}/metadata.git"
  mkdir -p "$work_tree"
  touch "${work_tree}/Package.swift"
  fill "${work_tree}/.build"
  git --git-dir="$git_dir" --work-tree="$work_tree" init -q
  git -C "$work_tree" --git-dir="$git_dir" --work-tree="$work_tree" add -f .build/file
  [ ! -e "${work_tree}/.git" ]
  export GIT_DIR="$git_dir" GIT_WORK_TREE="$work_tree"

  run "$DEVCLEAN" --run --yes
  [ "$status" -eq 0 ]
  # Kept because git answered "tracked", not because the query failed
  [[ "$output" != *"couldn't check whether git tracks it"* ]] || false
  [ -f "${work_tree}/.build/file" ]
}

@test "devclean keeps build folders when .git is a symlink to a missing disk" {
  mkdir -p "${PROJECTS}/External"
  touch "${PROJECTS}/External/Package.swift"
  fill "${PROJECTS}/External/.build"
  ln -s "${TEST_TEMP_DIR}/unplugged-disk/External.git" "${PROJECTS}/External/.git"

  run "$DEVCLEAN" --run --yes
  [ "$status" -eq 0 ]
  [[ "$output" == *"couldn't check whether git tracks it"* ]] || false
  [ -f "${PROJECTS}/External/.build/file" ]
}

@test "devclean --skip accepts spaces after the commas" {
  fill "${HOME}/${DERIVED_DATA_PATH}"
  fill "${HOME}/Library/Caches/org.swift.swiftpm"

  run "$DEVCLEAN" --run --yes --skip 'derived-data, swiftpm-cache'
  [ "$status" -eq 0 ]
  [ -d "${HOME}/${DERIVED_DATA_PATH}" ]
  [ -f "${HOME}/Library/Caches/org.swift.swiftpm/file" ]
}

# =============================================================================
# Device Support
# =============================================================================

IOS_DEVICE_SUPPORT="Library/Developer/Xcode/iOS DeviceSupport"

# Creates a Device Support folder modified at a touch -t time (default 2026-01-01)
make_device_support() {
  fill "$1"
  touch -t "${2:-202601010000}" "$1"
}

@test "devclean deletes older Device Support but keeps the newest per device model" {
  local ds="${HOME}/${IOS_DEVICE_SUPPORT}"
  make_device_support "$ds/iPhone15,2 27.0 (24A435)"
  make_device_support "$ds/iPhone15,2 26.6.1 (23G80)"
  make_device_support "$ds/iPhone17,1 26.4 (23E244)"

  run "$DEVCLEAN" --run --yes
  [ "$status" -eq 0 ]
  [[ "$output" == *"Old Device Support (1)"* ]] || false
  [ ! -e "$ds/iPhone15,2 26.6.1 (23G80)" ]
  [ -d "$ds/iPhone15,2 27.0 (24A435)" ]
  [ -d "$ds/iPhone17,1 26.4 (23E244)" ]
}

@test "devclean compares Device Support versions as numbers" {
  local ds="${HOME}/${IOS_DEVICE_SUPPORT}"
  make_device_support "$ds/iPhone9,1 9.3 (13E233)"
  make_device_support "$ds/iPhone9,1 10.0 (14A346)"

  run "$DEVCLEAN" --run --yes
  [ "$status" -eq 0 ]
  [ ! -e "$ds/iPhone9,1 9.3 (13E233)" ]
  [ -d "$ds/iPhone9,1 10.0 (14A346)" ]
}

@test "devclean handles Device Support names without a device and arch copies" {
  local ds="${HOME}/${IOS_DEVICE_SUPPORT}"
  make_device_support "$ds/16.4 (20E247) arm64e"
  make_device_support "$ds/16.4 (20E247)"
  make_device_support "$ds/15.5 (19F77)"

  run "$DEVCLEAN" --run --yes
  [ "$status" -eq 0 ]
  [ ! -e "$ds/15.5 (19F77)" ]
  [ -d "$ds/16.4 (20E247) arm64e" ]
  [ -d "$ds/16.4 (20E247)" ]
}

@test "devclean keeps Device Support it can't parse and handles each OS separately" {
  local xcode="${HOME}/Library/Developer/Xcode"
  make_device_support "${xcode}/iOS DeviceSupport/Some Folder"
  make_device_support "${xcode}/iOS DeviceSupport/iPhone15,2 Beta"
  make_device_support "${xcode}/watchOS DeviceSupport/Watch6,1 11.0 (22R349)"
  make_device_support "${xcode}/watchOS DeviceSupport/Watch6,1 10.5 (21T576)"
  make_device_support "${xcode}/macOS DeviceSupport/15.0"
  make_device_support "${xcode}/macOS DeviceSupport/14.5"

  run "$DEVCLEAN" --run --yes
  [ "$status" -eq 0 ]
  [ -d "${xcode}/iOS DeviceSupport/Some Folder" ]
  [ -d "${xcode}/iOS DeviceSupport/iPhone15,2 Beta" ]
  [ ! -e "${xcode}/watchOS DeviceSupport/Watch6,1 10.5 (21T576)" ]
  [ -d "${xcode}/watchOS DeviceSupport/Watch6,1 11.0 (22R349)" ]
  [ ! -e "${xcode}/macOS DeviceSupport/14.5" ]
  [ -d "${xcode}/macOS DeviceSupport/15.0" ]
}

@test "devclean keeps the most recently used build when a version has several" {
  local ds="${HOME}/${IOS_DEVICE_SUPPORT}"
  make_device_support "$ds/iPhone15,2 27.0 (24A5264n)" 202609010000
  make_device_support "$ds/iPhone15,2 27.0 (24A435)" 202609200000

  run "$DEVCLEAN" --run --yes
  [ "$status" -eq 0 ]
  [ ! -e "$ds/iPhone15,2 27.0 (24A5264n)" ]
  [ -d "$ds/iPhone15,2 27.0 (24A435)" ]
}

# =============================================================================
# DerivedData breakdown
# =============================================================================

# Creates a DerivedData project folder:
# make_derived_data <folder> <workspace path> <last accessed, ISO 8601>
make_derived_data() {
  fill "$1"
  printf '<?xml version="1.0" encoding="UTF-8"?>\n<plist version="1.0"><dict><key>LastAccessedDate</key><date>%s</date><key>WorkspacePath</key><string>%s</string></dict></plist>\n' \
    "$3" "$2" > "$1/info.plist"
}

@test "devclean breaks DerivedData down into shared caches and projects" {
  local dd="${HOME}/${DERIVED_DATA_PATH}"
  fill "$dd/CompilationCache.noindex"
  fill "$dd/ModuleCache.noindex"
  fill "$dd/SymbolCache.noindex"
  mkdir -p "${PROJECTS}/App/App.xcodeproj"
  make_derived_data "$dd/App-abcdefghijklmnopqrstuvwxyz" "${PROJECTS}/App/App.xcodeproj" 2026-09-30T10:00:00Z
  make_derived_data "$dd/Old-bcdefghijklmnopqrstuvwxyza" "${PROJECTS}/Old/Old.xcodeproj" 2026-03-02T10:00:00Z

  run "$DEVCLEAN"
  [ "$status" -eq 0 ]
  grep -qE '^ {21}Compilation cache, all projects +[0-9]' <<< "$output"
  grep -qE '^ {21}Module cache, all projects +[0-9]' <<< "$output"
  grep -qE '^ {21}App/App +built 2026-09-30 +[0-9]' <<< "$output"
  grep -qE '^ {21}Old/Old +project gone +[0-9]' <<< "$output"
  grep -qE '^ {21}Other +[0-9]' <<< "$output"
  [[ "$output" == *"Each part comes back as you build"* ]] || false
  [ -d "$dd/App-abcdefghijklmnopqrstuvwxyz" ]
}

@test "devclean shows the five biggest DerivedData projects and sums the rest" {
  local dd="${HOME}/${DERIVED_DATA_PATH}" n
  for n in 1 2 3 4 5 6 7; do
    mkdir -p "${PROJECTS}/P${n}/P${n}.xcodeproj"
    make_derived_data "$dd/P${n}-abcdefghijklmnopqrstuvwxyz" "${PROJECTS}/P${n}/P${n}.xcodeproj" 2026-09-30T10:00:00Z
  done
  dd if=/dev/zero of="$dd/P7-abcdefghijklmnopqrstuvwxyz/big" bs=1024 count=2048 2>/dev/null

  run "$DEVCLEAN"
  [ "$status" -eq 0 ]
  grep -qE '^ {21}P7/P7 +built 2026-09-30 +2 MB$' <<< "$output"
  grep -qE '^ {21}2 more projects +[0-9]' <<< "$output"
  [ "$(grep -cE '^ {21}P[0-9]/P[0-9] ' <<< "$output")" -eq 5 ]
}

# =============================================================================
# Locale
# =============================================================================

@test "devclean reads and prints sizes the same in a comma-decimal locale" {
  export LC_ALL=es_ES.UTF-8
  stub brew <<'STUB'
case "$*" in
  *--dry-run*) echo "==> This operation would free approximately 1.5GB of disk space." ;;
esac
STUB

  run "$DEVCLEAN"
  [ "$status" -eq 0 ]
  [[ "$output" == *"1.5 GB"* ]] || false
}

# =============================================================================
# Default project folders
# =============================================================================

@test "devclean looks in ~/Development and ~/dev by default" {
  unset DEVCLEAN_PROJECT_DIRS
  mkdir -p "${HOME}/Development" "${HOME}/dev/App"
  touch "${HOME}/dev/App/Package.swift"
  fill "${HOME}/dev/App/.build"

  run "$DEVCLEAN"
  [ "$status" -eq 0 ]
  [[ "$output" == *"Project folders: ~/Development, ~/dev (not found: ~/Developer, ~/Documents/Workspace, ~/Projects)"* ]] || false
  [[ "$output" == *"SwiftPM .build folders (1)"* ]] || false
}

# =============================================================================
# Sizes and free space as Finder shows them
# =============================================================================

# Makes xcrun report runtimes from runtimes.json, with no simulators
stub_runtime_list() {
  echo '{ "devices": {} }' > "${TEST_TEMP_DIR}/devices.json"
  stub xcrun <<'STUB'
case "$*" in
  "simctl runtime list -j") cat "$TEST_TEMP_DIR/runtimes.json" ;;
  "simctl list devices -j") cat "$TEST_TEMP_DIR/devices.json" ;;
esac
STUB
}

# One runtimes.json entry: runtime_json <id> <version> <sizeBytes> <path> [parentImagePath]
runtime_json() {
  printf '"%s": { "build": "%s", "version": "%s", "sizeBytes": %s, "path": "%s", %s"runtimeIdentifier": "com.apple.CoreSimulator.SimRuntime.iOS-%s", "lastUsedAt": "%s" }' \
    "$1" "$1" "$2" "$3" "$4" "${5:+\"parentImagePath\": \"$5\", }" "${2//./-}" "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
}

@test "devclean shows sizes in thousands, rounded, like Finder" {
  stub_runtime_list
  printf '{ %s, %s, %s }\n' \
    "$(runtime_json KB1 21.0 1024 /nowhere/a)" \
    "$(runtime_json MB1 20.0 50000000 /nowhere/b)" \
    "$(runtime_json GB1 19.0 12345678901 /nowhere/c)" > "${TEST_TEMP_DIR}/runtimes.json"

  run "$DEVCLEAN"
  [ "$status" -eq 0 ]
  grep -qE '^  iOS 21\.0 \(KB1\) +1 KB ' <<< "$output"
  grep -qE '^  iOS 20\.0 \(MB1\) +50 MB ' <<< "$output"
  grep -qE '^  iOS 19\.0 \(GB1\) +12\.3 GB ' <<< "$output"
}

@test "devclean counts the download macOS keeps for a runtime in its size" {
  local assets="${TEST_TEMP_DIR}/AssetsV2"
  stub_runtime_list
  mkdir -p "$assets/own.asset/AssetData" "$assets/shared.asset/AssetData" "$assets/busy.asset/AssetData"
  for folder in own shared busy; do
    dd if=/dev/zero of="$assets/$folder.asset/AssetData/image.dmg" bs=1024 count=2048 2>/dev/null
  done
  # OWN keeps a download no one else uses. SHARED1 and SHARED2 name the same
  # one. BUSY names a folder that holds HOLDER's own files.
  printf '{ %s, %s, %s, %s, %s }\n' \
    "$(runtime_json OWN 21.0 100000000 /cryptex/own.dmg "$assets/own.asset/AssetData/image.dmg")" \
    "$(runtime_json SHARED1 20.0 100000000 /cryptex/shared1.dmg "$assets/shared.asset/AssetData/image.dmg")" \
    "$(runtime_json SHARED2 19.0 100000000 /cryptex/shared2.dmg "$assets/shared.asset/AssetData/image.dmg")" \
    "$(runtime_json BUSY 18.0 100000000 /cryptex/busy.dmg "$assets/busy.asset/AssetData/image.dmg")" \
    "$(runtime_json HOLDER 17.0 100000000 "$assets/busy.asset/AssetData")" > "${TEST_TEMP_DIR}/runtimes.json"

  run "$DEVCLEAN"
  [ "$status" -eq 0 ]
  grep -qE '^  iOS 21\.0 \(OWN\) +102 MB ' <<< "$output"
  grep -qE '^  iOS 20\.0 \(SHARED1\) +100 MB ' <<< "$output"
  grep -qE '^  iOS 19\.0 \(SHARED2\) +100 MB ' <<< "$output"
  grep -qE '^  iOS 18\.0 \(BUSY\) +100 MB ' <<< "$output"
  grep -qE '^  iOS 17\.0 \(HOLDER\) +100 MB ' <<< "$output"
}

@test "devclean doesn't count a download folder that holds the runtime's own files" {
  local assets="${TEST_TEMP_DIR}/AssetsV2"
  stub_runtime_list
  mkdir -p "$assets/self.asset/AssetData"
  dd if=/dev/zero of="$assets/self.asset/AssetData/image.dmg" bs=1024 count=2048 2>/dev/null
  # SELF's own files live in the same .asset folder as its parentImagePath, so
  # sizeBytes already covers them.
  printf '{ %s }\n' \
    "$(runtime_json SELF 21.0 100000000 "$assets/self.asset/AssetData/Restore/self.dmg" "$assets/self.asset/AssetData/image.dmg")" \
    > "${TEST_TEMP_DIR}/runtimes.json"

  run "$DEVCLEAN"
  [ "$status" -eq 0 ]
  grep -qE '^  iOS 21\.0 \(SELF\) +100 MB ' <<< "$output"
}

@test "devclean reports free space the way Finder does" {
  stub osascript <<< 'echo 123456789012'
  fill "${HOME}/${DERIVED_DATA_PATH}"

  run "$DEVCLEAN"
  [ "$status" -eq 0 ]
  grep -qE '^  Free space now +123\.5 GB$' <<< "$output"

  run "$DEVCLEAN" --run --yes
  [ "$status" -eq 0 ]
  [[ "$output" == *"Done. Free space: 123.5 GB -> 123.5 GB"* ]] || false
}

@test "devclean falls back to df for free space when Finder's figure isn't available" {
  stub osascript <<< 'exit 1'

  run "$DEVCLEAN"
  [ "$status" -eq 0 ]
  grep -qE '^  Free space now +[0-9.]+ (GB|MB|KB)$' <<< "$output"
}
