# Software

Everything `./setup.sh` installs on a Mac, from the [Brewfile](Brewfile). Every Mac gets the same list.
When you add or remove something in the Brewfile, update this page too: `make bats` fails while they differ.

## Installed by setup.sh

### Apps

* **1Password** (`1password`): <https://1password.com/>
* **Alfred** (`alfred`): <https://www.alfredapp.com/> (launcher; the free version is enough)
* **ChatGPT** (`chatgpt`): <https://openai.com/chatgpt/mac/>
* **Claude** (`claude`): <https://claude.ai/download>
* **CleanShot X** (`cleanshot`): <https://cleanshot.com/> (screenshots and recordings)
* **Codex** (`codex`): <https://openai.com/codex/>
* **CodexBar** (`codexbar`): <https://github.com/steipete/CodexBar> (AI usage limits in the menu bar)
* **DaisyDisk** (`daisydisk`): <https://daisydiskapp.com/> (disk space analyzer)
* **Dropbox** (`dropbox`): <https://www.dropbox.com/>
* **Ghostty** (`ghostty`): <https://ghostty.org/> (terminal; its config is in `.config/ghostty/`)
* **iStat Menus** (`istat-menus`): <https://bjango.com/mac/istatmenus/>
* **Proxyman** (`proxyman`): <https://proxyman.io/> (HTTP debugging proxy)
* **SF Symbols** (`sf-symbols`): <https://developer.apple.com/sf-symbols/>
* **Sublime Text** (`sublime-text`): <https://www.sublimetext.com/>
* **Tailscale** (`tailscale-app`): <https://tailscale.com/> (skipped on a Mac that runs Tailscale as a Homebrew background service)

### App Store

* **Craft** (`Craft`): <https://www.craft.do/>
* **RocketSim** (`RocketSim`): <https://www.rocketsim.app/> (iOS Simulator tools)
* **The Unarchiver** (`The Unarchiver`): <https://theunarchiver.com/>
* **mas** (`mas`): <https://github.com/mas-cli/mas> (installs the App Store apps above)

### Fonts

* **JetBrains Mono Nerd Font** (`font-jetbrains-mono-nerd-font`): Ghostty's font
* **Fira Code Nerd Font** (`font-fira-code-nerd-font`)
* **Meslo LG Nerd Font** (`font-meslo-lg-nerd-font`)

### Shell

* **bat** (`bat`): `cat` with syntax highlighting
* **eza** (`eza`): modern `ls` with git status and icons
* **fd** (`fd`): faster, friendlier `find`
* **fzf** (`fzf`): fuzzy finder for history and files
* **ripgrep** (`ripgrep`): faster `grep`
* **zoxide** (`zoxide`): jump to frequent folders with `z`
* **fnm** (`fnm`): Node.js version manager
* **coreutils** (`coreutils`): GNU file, shell and text tools
* **ShellCheck** (`shellcheck`): lints shell scripts
* **Mole** (`mole`): <https://github.com/tw93/Mole> (Mac cleanup)

### Git

* **GitHub CLI** (`gh`): <https://cli.github.com/>
* **Git LFS** (`git-lfs`): large file storage
* **git-filter-repo** (`git-filter-repo`): rewrites git history
* **pre-commit** (`pre-commit`): <https://pre-commit.com/> (git hooks framework)
* **xcdiff** (`xcdiff`): <https://github.com/bloomberg/xcdiff> (semantic diff for `.xcodeproj`)

### iOS

* **Mint** (`mint`): <https://github.com/yonaskolb/Mint> (runs Swift command-line packages)
* **rbenv** (`rbenv`): Ruby version manager (for Bundler and fastlane)
* **SwiftFormat** (`swiftformat`): <https://github.com/nicklockwood/SwiftFormat>
* **xcbeautify** (`xcbeautify`): <https://github.com/cpisciotta/xcbeautify> (readable `xcodebuild` output)
* **xcode-build-server** (`xcode-build-server`): Xcode projects in sourcekit-lsp editors
* **Lokalise CLI** (`lokalise/cli-2/lokalise2`): <https://lokalise.com/> (localization)
* **xcodes** (`xcodes`): <https://github.com/XcodesOrg/xcodes> (installs Xcode and simulator runtimes)
* **SwiftLint** (`swiftlint`): <https://github.com/realm/SwiftLint> (needs Xcode, so it installs on the run after Xcode)

### Other development tools

* **OpenJDK 17** (`openjdk@17`): JDK for Kotlin Multiplatform builds
* **Node.js** (`node`): <https://nodejs.org/>
* **XcodeBuildMCP** (`xcodebuildmcp`): <https://github.com/cameroncooke/XcodeBuildMCP> (lets AI agents build and run Xcode projects)

## Installed separately

* **Xcode**: with `xcodes install --latest`, plus one simulator runtime (`xcodes runtimes install "iOS <version>"`)
* **Claude Code CLI**: `setup.sh` runs the official installer, which keeps it updated
* **oh-my-zsh** and its plugins: `setup.sh` installs them
* **T3 Code** and **DevSweep**: copy them from another Mac
