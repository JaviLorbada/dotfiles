# .dotfiles [![License MIT](https://img.shields.io/badge/license-MIT-blue.svg?style=flat)](https://github.com/JaviLorbada/dotfiles/blob/main/LICENSE)

Modern terminal dotfiles with zsh configuration, modern CLI tools, and sensible defaults.

## Features

- **Modern ZSH Configuration**: Enhanced oh-my-zsh setup with useful plugins
- **Modern CLI Tools**: Replacements for traditional Unix tools (eza, bat, fd, ripgrep, etc.)
- **Smart Navigation**: zoxide for intelligent directory jumping
- **Fuzzy Finding**: fzf for command history and file search
- **Git Integration**: Comprehensive git aliases and enhanced status display
- **macOS Optimized**: Finder shortcuts and system utilities
- **Secure**: Local secrets management with .zshrc.local
- **Agent skills**: Repo-managed skills linked for Codex (`~/.agents/skills`) and Claude Code (`~/.claude/skills`)

## Quick Start

On a new Mac (or to bring an existing one up to date):

```bash
xcode-select --install   # Command Line Tools, for git. Wait for it to finish.
git clone https://github.com/JaviLorbada/dotfiles ~/Documents/Workspace/dotfiles
~/Documents/Workspace/dotfiles/setup.sh
```

`setup.sh` is safe to run again. It skips what's already done, and:

1. installs Homebrew
2. asks you to sign in to the App Store, then installs everything in the [Brewfile](Brewfile): apps, CLI tools and Nerd Fonts. [software.md](software.md) lists them. Every Mac gets the same list
3. installs oh-my-zsh with the `zsh-autosuggestions` and `zsh-syntax-highlighting` plugins, and the Claude Code CLI
4. runs `install.sh`, which links the shell, git, Ghostty and Claude Code settings into your home folder
5. runs `gh auth login`. Pick SSH and let it create and upload a new key for this Mac. Each Mac gets its own key; keys are never synced
6. adds your private extras and clones your repos (see [Private extras](#private-extras))
7. adds this Mac's SSH key to GitHub as a signing key, if you sign commits
8. lists what's left: install Xcode with `xcodes` (it needs your Apple ID), then run `setup.sh` again to get SwiftLint, which needs Xcode

Then open Ghostty. It uses JetBrainsMono Nerd Font, so `eza` shows icons. In another terminal, pick a Nerd Font in its settings.

### Private extras

This repo is public, so nothing private goes in it. The scripts read these files from your home folder when they exist:

| File | What it's for |
|---|---|
| `~/.zshrc.local` | Shell settings and secrets for one Mac. `.zshrc` sources it. Start from `.zshrc.local.template` |
| `~/.gitconfig.local` | Email and commit signing. `~/.gitconfig` includes it |
| `~/.Brewfile.local` | Extra apps and tools. `setup.sh` installs it after the Brewfile |
| `~/.repos.local` | Repos to clone, one `owner/name` per line, into `~/Documents/Workspace/<repo-name>` |

You can create them by hand, or keep them in a private git repo that has an `install.sh` linking them into `~`. Pass its URL and `setup.sh` clones it next to this one and runs that script:

```bash
DOTFILES_PRIVATE=git@github.com:<you>/<private-repo>.git ~/Documents/Workspace/dotfiles/setup.sh
```

Keep secrets (API tokens) and SSH keys out of git, even private repos. Copy tokens from your password manager into `~/.zshrc.local`.

### Git settings

`install.sh` links `.gitconfig` to `~/.config/git/config`, which git reads as global config. `~/.gitconfig` stays a plain file for this Mac only: `git config --global` and tools like `gh` write there, so they never change this repo. It includes `~/.gitconfig.local`.

## What's Included

### Modern CLI Tools

- **eza**: Modern replacement for `ls` with git integration and icons (requires Nerd Font)
- **bat**: Better `cat` with syntax highlighting
- **fd**: Faster, user-friendly alternative to `find`
- **ripgrep (rg)**: Faster grep alternative
- **fzf**: Fuzzy finder for command history and files
- **zoxide**: Smart directory navigation (tracks your most-used directories)
- **fnm**: Fast Node.js version manager
- **xcdiff**: Semantic diff for `.xcodeproj` files

### ZSH Plugins

- **git**: Git aliases and functions
- **zsh-autosuggestions**: Fish-like autosuggestions
- **zsh-syntax-highlighting**: Command syntax highlighting
- **docker**: Docker completions
- **kubectl**: Kubernetes completions
- **npm**: NPM completions
- **macos**: macOS-specific utilities

### Key Features

#### Enhanced History
- 50,000 command history with timestamps
- Shared history across all terminal sessions
- Duplicate removal and smart search

#### Directory Navigation
- `z <partial-path>`: Jump to frequently used directories
- `d`: Show directory stack
- `cdg`: Jump to git repository root
- `..` and `...`: Quick parent directory navigation

#### Git Shortcuts
- `g`: git
- `gs`: git status
- `gco`: git checkout
- `gcb`: git checkout -b
- `glog`: Beautiful git log graph
- `xpd`: Compare `.xcodeproj` across refs with xcdiff
- `xpdv`: Same as `xpd` with verbose output
- `xph`: Generate an HTML side-by-side xcodeproj diff report
- `xpdiff`: Same as `git xpdiff`
- `xpdiffv`: Same as `git xpdiffv`
- `xphtml`: Same as `git xphtml`
- And many more!

#### Xcode Project Diff Workflow
- `git xpdiff [ref1] [ref2] [path/to/App.xcodeproj]`: semantic compare (defaults to `HEAD~1` vs `HEAD`)
- `git xpdiffv [ref1] [ref2] [path/to/App.xcodeproj]`: verbose semantic compare
- `git xphtml [ref1] [ref2] [path/to/App.xcodeproj]`: writes a side-by-side HTML report to a temp file and prints its path
- `git-xcdiff [ref1] [ref2] [path/to/App.xcodeproj]`: direct helper command installed at `~/.local/bin/git-xcdiff`
- `git xptags`: list available xcdiff comparator tags
- Regular inline file diff for `project.pbxproj` is improved through a dedicated Git diff driver.

#### Developer Disk Cleanup (`devclean`)

Xcode, simulators and package managers quietly fill the disk: the Xcode compilation cache alone can grow by tens of GB in a few weeks. `devclean` shows where that space went and reclaims it. Everything it deletes is rebuilt or downloaded again when needed; the cost is slower first builds.

- `devclean`: report only, nothing is deleted. Every item is listed with where it looks, and `none` when it finds nothing
- `devclean --run`: delete the reported items (asks first; refuses while Xcode or Simulator is open)
- `devclean --run --skip swiftpm-cache,homebrew`: leave some items alone
- `devclean --help`: list every item it covers

It covers Xcode DerivedData (including the compilation cache), simulators whose iOS version is gone, the physical device install cache, Device Support symbols except the newest version for each device model (Xcode copies them again when that device connects), SwiftPM's cache and `.build` folders, Xcode `build` folders left by `xcodebuild`, Gradle `build` folders, npm, Homebrew, and CocoaPods/Carthage/Sourcery/Playwright/JetBrains Toolbox caches. It never touches Archives, working simulators, simulator runtimes, build folders tracked in git, or anything outside your home folder.

DerivedData is broken down into the shared compilation and module caches and each project's folder, with its last build date. Projects that no longer exist are flagged, since their folders never come back.

The report also lists what `--run` never deletes but is worth a look: installed Xcodes (with the selected one marked, since each Xcode keeps its own compilation cache) and simulator runtimes (size, last used, simulator count). Runtimes unused for 90+ days or without simulators are flagged with the command to remove them yourself.

A `build` folder only counts when it's clearly build output: next to a Gradle build file, or next to an Xcode project or `Package.swift` *and* holding Xcode's build output (`XCBuildData`, `*.build`, `*-iphoneos`...). Other folders that happen to be called `build` are left alone.

Build folders are searched for in `~/Developer`, `~/Development`, `~/dev`, `~/Documents/Workspace` and `~/Projects`. Point it elsewhere with `--projects ~/code:~/work` or `export DEVCLEAN_PROJECT_DIRS=~/code:~/work`.

`devclean` is a single self-contained script with no dependency on the rest of these dotfiles. To use it without installing them:

```bash
mkdir -p ~/.local/bin
curl -fsSL https://raw.githubusercontent.com/JaviLorbada/dotfiles/main/bin/devclean -o ~/.local/bin/devclean
chmod +x ~/.local/bin/devclean
```

(`~/.local/bin` must be on your `PATH`; otherwise run it as `~/.local/bin/devclean`.)

#### Keeping Work Details Out of This Repo

This repo is public, and `~/.claude/settings.json` links to `.claude/settings.json` here, so anything Claude Code saves to your user settings shows up as a change in this repo. (Git settings don't have this problem: see [Git settings](#git-settings).) A pre-commit hook in `githooks/` (enabled by `./install.sh`) refuses commits where:

- `.claude/settings.json` has an `autoMode` block. Auto mode's settings describe your work setup, and Claude Code reads them only from user settings, so they can't move to a project's own files either.
- an added line contains a term you've blocked. Add terms to this clone's own git config, so the list stays private:

  ```bash
  git config --add dotfiles.blockedTerm <term>
  ```

#### Modern Aliases
- `l`: List files with eza (icons + git status)
- `la`: List all files including hidden
- `lt`: Tree view
- `cat`: Uses bat with syntax highlighting
- `cd`: Uses zoxide for smart navigation

#### macOS Utilities
- `show`/`hide`: Toggle hidden files in Finder
- `showdesktop`/`hidedesktop`: Toggle desktop icons
- `ports`: Show listening ports
- `flush`: Flush DNS cache

## Optional Enhancements

### Powerlevel10k Theme (Recommended)

For a modern, fast, and beautiful prompt:

```bash
git clone --depth=1 https://github.com/romkatv/powerlevel10k.git ${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/themes/powerlevel10k
```

Then update `~/.zshrc`:
```bash
ZSH_THEME="powerlevel10k/powerlevel10k"
```

Run `p10k configure` to set up your prompt.

### Software

[software.md](software.md) lists everything `setup.sh` installs. Edit the [Brewfile](Brewfile) to change that, and update `software.md` too: the tests fail while they differ.

## File Structure

```
.
├── .config/
│   └── ghostty/
│       └── config            # Ghostty terminal configuration
├── bin/
│   ├── devclean              # Developer cache cleanup, linked into ~/.local/bin
│   ├── agent-skills-link     # Links a folder of skills for Codex and Claude Code
│   ├── claude-memory-sync    # Shares Claude Code project memory through a git repo
│   ├── codex-config-sync     # Merges shared Codex settings into ~/.codex/config.toml
│   ├── skills-update         # Refreshes skills listed in skills/sources.tsv from upstream
│   ├── xcode-skills          # Exports the agent skills that ship inside Xcode
│   └── notify-on-failure     # Notifies when a background job fails
├── launchd/
│   └── local.xcode-skills.plist  # Re-exports Xcode's skills after Xcode updates
├── githooks/
│   ├── pre-commit            # Keeps work details out of commits
│   └── pre-push              # Runs `make test` before every push
├── skills/
│   ├── sources.tsv           # Where the third-party skills come from
│   └── <skill-name>/         # Skills for Codex and Claude Code
├── test/                     # BATS tests, run by `make test` and CI
├── Makefile                  # make test / syntax / shellcheck / bats
├── .zshrc                    # Main ZSH configuration
├── .zshrc.local.template     # Template for local secrets
├── .git-xcdiff               # Helper script used by git xpdiff aliases
├── .gitconfig                # Shared git settings, linked to ~/.config/git/config
├── .gitignore                # Files to ignore in repo
├── Brewfile                  # Apps, CLI tools and fonts for every Mac
├── setup.sh                  # Sets up a new Mac; runs install.sh
├── install.sh                # Links the dotfiles into your home folder
├── README.md                 # This file
└── software.md               # What the Brewfile installs
```

## Customization

### Local Configuration

Put settings for one Mac, and secrets, in `~/.zshrc.local` (see [Private extras](#private-extras)):

```bash
# API tokens
export GITHUB_TOKEN=your_token_here

# Machine-specific aliases
alias work="cd ~/Work/projects"
```

### Adding Your Own Aliases

Edit `~/.zshrc` or add them to `~/.zshrc.local` for local-only aliases.

### Adding skills

Add a skill under `skills/<skill-name>/` and rerun `./install.sh`. `bin/agent-skills-link` links each skill into:

- `~/.agents/skills`, which Codex reads for every Codex account on the Mac
- `~/.claude/skills` for Claude Code, and `~/.claude-work/skills` if a second Claude Code account uses that folder

A skill folder with a `.codex-only` file in it is linked for Codex only. A real folder already in one of those places is moved to `~/.local/share/agent-skills-backup/` first, and a same-named skill in `~/.codex/skills` is moved out so Codex doesn't list it twice. The private extras can link their own skills the same way.

### Updating third-party skills

Skills copied from other repos are listed in `skills/sources.tsv` (name, repo, folder). `skills-update` replaces each one with the upstream folder's current contents, keeps the upstream `LICENSE` beside it, and writes the source commit to `.upstream`. Review the changes with `git diff`, commit, then `git pull` on other Macs. To add one, add a line to `skills/sources.tsv` and run `skills-update`.

### Apple's skills from Xcode

Xcode ships Apple-written agent skills (swiftui-specialist, app-intents-specialist, xctrace, modernize-tests and others) in its own format. `xcode-skills` rebuilds them as normal skill folders in `~/.local/share/xcode-skills` and links them with `agent-skills-link`, so Codex and Claude Code get the same version as the installed Xcode. `./install.sh` runs it and loads a launchd job (`launchd/local.xcode-skills.plist`) that runs it again whenever Xcode is updated. If a new Xcode drops a skill, the previous copy is kept. Log: `~/Library/Logs/xcode-skills.log`.

### Failure notifications

Background jobs run through `notify-on-failure <job> <command>`, which shows a macOS notification when the job starts failing (with the last line of its output), reminds you once a day while it keeps failing, and tells you when it works again. The output still goes to the job's log.

### Sharing Claude Code memory

`claude-memory-sync` moves the memory of projects under `~/Documents/Workspace` into a git repo (`~/.local/share/claude-memory` by default, or `CLAUDE_MEMORY_REPO`), links it back, then commits, merges and pushes. Run it on a schedule (the private extras use launchd) and every Mac shares the same project memory. macOS doesn't let launchd jobs read `~/Documents`, which is why the repo lives elsewhere and a scheduled job should run a copy of the script from outside it.

### Sharing Codex settings

`bin/codex-config-sync <shared.toml>` merges a file of shared Codex settings into `~/.codex/config.toml`. Each top-level key and each whole `[table]` in the shared file replaces the local one. Everything else, like what the Codex app manages, stays as each Mac has it. Use `--dry-run` to see the changes first.

## Testing

`make test` checks syntax, runs ShellCheck and runs the BATS tests in `test/`. GitHub Actions runs the same checks on every push. A pre-push hook (enabled by `./install.sh`) runs `make test` first and stops the push if anything fails; `make install-deps` installs `bats` and `shellcheck`. When you add a script, add it to `SHELL_SCRIPTS` in the Makefile and give it tests.

## Updating

To update your dotfiles:

```bash
cd ~/Documents/Workspace/dotfiles
git pull origin main
./setup.sh
```

## Security Note

**IMPORTANT**: Never commit API tokens, passwords, or other secrets to the repository. Always use `~/.zshrc.local` for sensitive information, which is automatically excluded from git.

## Troubleshooting

### Icons not showing in eza/ls output?

If you see `--` or boxes instead of proper file/folder icons:

1. **Install a Nerd Font** (if not already done):
   ```bash
   brew install --cask font-jetbrains-mono-nerd-font
   ```

2. **Configure your terminal** to use the Nerd Font:
   - Ghostty: Edit `~/.config/ghostty/config` and set `font-family`
   - iTerm2: `Cmd + ,` → Profiles → Text → Change Font
   - Terminal: Settings → Profiles → Text → Font
   - Select "JetBrainsMono Nerd Font" or any other Nerd Font

3. **Restart your terminal** completely (close all tabs/windows)

4. **Test**: Run `l` and you should see proper icons 📁 📄 🔧

### Plugins not loading?

Make sure you've cloned the plugin repositories and they're in the correct location:
```bash
ls ~/.oh-my-zsh/custom/plugins/
```

### Modern tools not working?

Check they're installed:
```bash
brew list | grep -E "eza|fzf|zoxide|bat|fd|ripgrep|xcdiff"
```

### `brew bundle` says "there is already an App"?

The app was installed outside Homebrew, for example by hand on a Mac set up before this Brewfile. Let Homebrew take it over once, then it updates it like the rest:

```bash
brew install --cask --adopt <cask>   # e.g. 1password; if the versions differ, use --force instead
```

### `gh` says "token invalid" over SSH?

When you're logged in over SSH (for example, to a Mac mini), macOS keeps the login keychain locked, so `gh` can't read its token. Git over SSH still works. Run `gh` commands from a session on the Mac itself, or unlock the keychain with `security unlock-keychain`.

### Symlinks not working?

Re-run the install script:
```bash
cd ~/Documents/Workspace/dotfiles
./install.sh
```

## Contact

- [Javi Lorbada](mailto:javi@javilorbada.com)
- Follow [@javilorbada](https://twitter.com/javilorbada) on Twitter
- https://javilorbada.com/

## License

MIT License - see [LICENSE](LICENSE) for details.
