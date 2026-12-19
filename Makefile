# Dotfiles Test Suite
# Run 'make help' for available commands

.PHONY: help test syntax shellcheck bats install-deps clean

# Default target
help:
	@echo "Dotfiles Test Commands:"
	@echo "  make test         - Run all tests"
	@echo "  make syntax       - Check shell syntax only"
	@echo "  make shellcheck   - Run ShellCheck static analysis"
	@echo "  make bats         - Run BATS unit tests"
	@echo "  make install-deps - Install test dependencies (macOS)"
	@echo ""
	@echo "Prerequisites:"
	@echo "  brew install shellcheck bats-core"

# Run all tests
test: syntax shellcheck bats
	@echo "All tests passed!"

# Shell scripts checked by `make syntax` and `make shellcheck` (CI runs both)
SHELL_SCRIPTS := install.sh setup.sh githooks/pre-commit githooks/pre-push bin/devclean \
	bin/agent-skills-link bin/skills-update bin/claude-memory-sync bin/notify-on-failure
PYTHON_SCRIPTS := bin/codex-config-sync bin/xcode-skills

# Syntax validation
syntax:
	@echo "==> Checking Zsh syntax..."
	@zsh -n .zshrc 2>/dev/null || echo "    (zsh not available, skipping)"
	@echo "==> Checking Bash syntax..."
	@for f in $(SHELL_SCRIPTS); do bash -n "$$f" || exit 1; done
	@echo "==> Checking Python syntax..."
	@for f in $(PYTHON_SCRIPTS); do python3 -c 'import ast, sys; ast.parse(open(sys.argv[1]).read(), sys.argv[1])' "$$f" || exit 1; done
	@echo "==> Syntax check passed!"

# ShellCheck static analysis
shellcheck:
	@echo "==> Running ShellCheck..."
	@if command -v shellcheck >/dev/null 2>&1; then \
		shellcheck $(SHELL_SCRIPTS); \
		echo "==> ShellCheck passed!"; \
	elif [ -n "$$CI" ]; then \
		echo "    ShellCheck is not installed" >&2; exit 1; \
	else \
		echo "    ShellCheck not installed, skipping (brew install shellcheck)"; \
	fi

# BATS unit tests
bats:
	@echo "==> Running BATS tests..."
	@if command -v bats >/dev/null 2>&1; then \
		bats test/; \
	else \
		echo "    BATS not installed, skipping (brew install bats-core)"; \
	fi

# Install test dependencies (macOS)
install-deps:
	@echo "==> Installing test dependencies..."
	brew install shellcheck bats-core
	@echo "==> Dependencies installed!"

# Clean any test artifacts
clean:
	@echo "==> Cleaning test artifacts..."
	@rm -rf test/*.log
	@echo "==> Clean complete!"
