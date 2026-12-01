#!/usr/bin/env bash
# Installs the programs the tracked configs assume are present.
# Safe to re-run: each step skips itself if already satisfied.
# macOS: Homebrew. WSL/Linux: apt where reliable, official release tarballs for
# lazygit and node (apt's are missing or stale).
# herdr (herdrup fork), treehouse, Codex and Claude Code use their own installers on both.
#
# Version policy: a new machine gets the LATEST of everything. Every pin or skip
# below is an exception recorded in programs/programs.md, never a default.
set -euo pipefail

OS="$(uname -s)"
ARCH="$(uname -m)"
LOCAL_BIN="$HOME/.local/bin"
REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export PATH="$LOCAL_BIN:$PATH"

have() { command -v "$1" >/dev/null 2>&1; }

# System glibc version, e.g. 2.31. Empty on macOS, which has no ldd.
glibc_version() {
	ldd --version 2>/dev/null | head -1 | awk '{print $NF}' | grep -E '^[0-9]+\.[0-9]+$' || true
}

# True when the system glibc is at least $1. An unknown version counts as new
# enough: better to attempt the install and fail loudly than to skip on a bad parse.
glibc_at_least() {
	local want="$1" got
	got="$(glibc_version)"
	if [ -z "$got" ]; then
		return 0
	fi
	[ "$(printf '%s\n%s\n' "$want" "$got" | sort -V | head -1)" = "$want" ]
}

if [ "$OS" = "Darwin" ]; then
	# shellcheck source=scripts/lib/macos.sh
	source "$REPO_DIR/scripts/lib/macos.sh"
	if ! load_homebrew; then
		echo "Homebrew is missing. Run ./scripts/bootstrap.sh on macOS." >&2
		exit 1
	fi
	for pkg in git gh ripgrep fd fzf jq lazygit node zsh zsh-autosuggestions zsh-syntax-highlighting; do
		if brew list --versions "$pkg" >/dev/null 2>&1; then
			echo "$pkg already installed"
		else
			echo "installing $pkg via Homebrew"
			brew install "$pkg"
		fi
	done

	install_macos_app() {
		local cask="$1" app="$2"
		# Recognize manual installs so Homebrew does not collide with an existing app.
		if [ -d "/Applications/$app.app" ] || [ -d "$HOME/Applications/$app.app" ]; then
			echo "$app already installed"
		else
			echo "installing $app via Homebrew cask"
			brew install --cask "$cask"
		fi
	}

	for app in "${MACOS_APPS[@]}"; do
		install_macos_app "${app%%:*}" "${app#*:}"
	done
else
	mkdir -p "$LOCAL_BIN"

	# apt-provided tools: collect the missing ones, then one update + install
	apt_need=()
	have curl                 || apt_need+=(curl)
	have rg                   || apt_need+=(ripgrep)
	have fd || have fdfind    || apt_need+=(fd-find)
	have fzf                  || apt_need+=(fzf)
	have jq                   || apt_need+=(jq)
	have zsh                  || apt_need+=(zsh)
	[ -r /usr/share/zsh-autosuggestions/zsh-autosuggestions.zsh ] || apt_need+=(zsh-autosuggestions)
	[ -r /usr/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh ] || apt_need+=(zsh-syntax-highlighting)

	if [ ${#apt_need[@]} -gt 0 ]; then
		echo "installing via apt: ${apt_need[*]}"
		sudo apt-get update
		sudo apt-get install -y "${apt_need[@]}"
	else
		echo "apt tools already installed"
	fi

	# On Debian/Ubuntu fd ships as fdfind; expose it under the expected name.
	if ! have fd && have fdfind; then
		ln -sf "$(command -v fdfind)" "$LOCAL_BIN/fd"
		echo "linked fd -> fdfind"
	fi

	# lazygit: not packaged for older Ubuntu, install the release binary.
	if have lazygit; then
		echo "lazygit already installed"
	else
		case "$ARCH" in
			x86_64) lg_arch="x86_64" ;;
			aarch64 | arm64) lg_arch="arm64" ;;
			*) lg_arch="" ;;
		esac
		if [ -z "$lg_arch" ]; then
			echo "skipping lazygit: unsupported arch $ARCH"
		else
			echo "installing lazygit from GitHub release"
			ver="$(curl -fsSL https://api.github.com/repos/jesseduffield/lazygit/releases/latest | grep -Po '"tag_name": *"v\K[^"]*')"
			tmp="$(mktemp -d)"
			curl -fsSL "https://github.com/jesseduffield/lazygit/releases/download/v${ver}/lazygit_${ver}_Linux_${lg_arch}.tar.gz" -o "$tmp/lazygit.tar.gz"
			tar -xzf "$tmp/lazygit.tar.gz" -C "$tmp" lazygit
			install -m 755 "$tmp/lazygit" "$LOCAL_BIN/lazygit"
			rm -rf "$tmp"
		fi
	fi

	# node: apt's is stale, install the newest LTS tarball into ~/.local/node.
	# The Windows npm leaks in through interop, so test the Linux node binary itself.
	# npm's global prefix is ~/.local/node too, so `npm i -g` bins land on the PATH
	# entry .zshrc adds, with no sudo and no ~/.npmrc.
	if [ -x "$HOME/.local/node/bin/node" ]; then
		echo "node already installed: $("$HOME/.local/node/bin/node" --version)"
	else
		case "$ARCH" in
			x86_64) node_arch="x64" ;;
			aarch64 | arm64) node_arch="arm64" ;;
			*) node_arch="" ;;
		esac
		if [ -z "$node_arch" ]; then
			echo "skipping node: unsupported arch $ARCH"
		else
			ver="$(curl -fsSL https://nodejs.org/dist/index.json | jq -r '[.[] | select(.lts)][0].version')"
			echo "installing node $ver (latest LTS) from nodejs.org"
			tmp="$(mktemp -d)"
			curl -fsSL "https://nodejs.org/dist/${ver}/node-${ver}-linux-${node_arch}.tar.gz" -o "$tmp/node.tar.gz"
			tar -xzf "$tmp/node.tar.gz" -C "$tmp"
			rm -rf "$HOME/.local/node"
			mv "$tmp/node-${ver}-linux-${node_arch}" "$HOME/.local/node"
			rm -rf "$tmp"
		fi
	fi
	export PATH="$HOME/.local/node/bin:$PATH"

	# Chrome for chrome-devtools-axi: WSL has none and cannot drive the Windows one
	# reliably. Installing the .deb through apt pulls its shared libs and adds
	# Google's apt repo, so later apt upgrades keep it current.
	if have google-chrome-stable; then
		echo "chrome already installed: $(google-chrome-stable --version)"
	elif [ "$(dpkg --print-architecture 2>/dev/null)" != amd64 ]; then
		echo "skipping chrome: Google ships Linux builds for amd64 only"
	else
		echo "installing google-chrome-stable from dl.google.com"
		tmp="$(mktemp -d)"
		curl -fsSL https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb -o "$tmp/chrome.deb"
		sudo apt-get install -y "$tmp/chrome.deb"
		rm -rf "$tmp"
	fi
fi

# AXI CLIs (see programs/programs.md): token-efficient, agent-first wrappers the
# global AGENTS.md points agents at. gh-axi wraps gh, chrome-devtools-axi wraps
# chrome-devtools-mcp. Not pinned: both upgrade with `<name> update`.
# A Windows npm reached through WSL interop would install into the Windows profile.
npm_path="$(command -v npm || true)"
if [ -z "$npm_path" ] || [[ "$npm_path" == /mnt/* ]]; then
	echo "skipping AXI CLIs: no native npm found"
else
	for pkg in gh-axi chrome-devtools-axi; do
		if have "$pkg"; then
			echo "$pkg already installed"
		else
			echo "installing $pkg via npm"
			npm install -g "$pkg"
		fi
	done
fi

# herdr: the herdrup fork, a prebuilt binary in ~/.local/bin on macOS and WSL/Linux.
# Upstream herdr (herdr.dev, brew) lacks `herdr pair` and `herdr gram`, which the
# herdrup phone app needs, so an upstream binary is replaced, not kept.
# Not pinned: the fork's `herdr update` follows the fork's own release channel.
if have herdr && herdr pair --help >/dev/null 2>&1; then
	echo "herdr (herdrup fork) already installed: $(herdr --version)"
else
	echo "installing herdr (herdrup fork) from herdrup.app/install.sh"
	curl -fsSL https://herdrup.app/install.sh | sh
fi

# treehouse: reusable git worktree pool for parallel AI agent sessions.
# Official installer drops a prebuilt binary into ~/.local/bin on both platforms.
# Not pinned: treehouse updates itself with `treehouse update`.
# Every upstream Linux build links GLIBC_2.34 (the release that folded libpthread
# into libc), so on Ubuntu 20.04 (focal, glibc 2.31) none of them load, back to
# v1.0.0. No older release clears it, so skip outright rather than pin. `have` only proves the file exists, and a binary the
# loader rejects still passes it, so check that it actually runs.
if have treehouse && treehouse --version >/dev/null 2>&1; then
	echo "treehouse already installed: $(treehouse --version)"
elif ! glibc_at_least 2.34; then
	echo "skipping treehouse: needs glibc 2.34+, this system has $(glibc_version)"
	if have treehouse; then
		echo "  a treehouse that cannot load is on PATH, remove it with: rm $(command -v treehouse)"
	fi
else
	echo "installing treehouse from kunchenguid.github.io/treehouse/install.sh"
	curl -fsSL https://kunchenguid.github.io/treehouse/install.sh | sh
fi

# codex: OpenAI's agentic coding CLI, signs in with a ChatGPT plan via `codex login`.
# Official installer on both platforms: a checksum verified static binary into
# ~/.local/bin, so no Node and no glibc floor. ~/.local/bin is already on PATH,
# so the installer leaves the tracked .zshrc alone. Non interactive skips its
# prompts. Not pinned: codex updates itself.
if have codex; then
	echo "codex already installed: $(codex --version)"
else
	echo "installing codex from chatgpt.com/codex/install.sh"
	curl -fsSL https://chatgpt.com/codex/install.sh | CODEX_NON_INTERACTIVE=1 sh
fi

# Native installation keeps Claude Code current without a Node dependency.
if have claude; then
	echo "Claude Code already installed: $(claude --version)"
else
	echo "installing Claude Code from claude.ai/install.sh"
	curl -fsSL https://claude.ai/install.sh | bash -s -- latest
fi

# VS Code: a GUI app, so it is installed per host, not per shell.
# On macOS the cask provides both the app and the `code` CLI. On WSL the editor
# lives on the Windows host and `code` reaches the distro through PATH interop
# (the Remote-WSL extension), so installing a Linux build inside WSL is wrong.
vscode_app="/Applications/Visual Studio Code.app"
vscode_cli="$vscode_app/Contents/Resources/app/bin/code"
if [ "$OS" = "Darwin" ]; then
	if [ ! -d "$vscode_app" ] && [ -d "$HOME/Applications/Visual Studio Code.app" ]; then
		vscode_app="$HOME/Applications/Visual Studio Code.app"
		vscode_cli="$vscode_app/Contents/Resources/app/bin/code"
	fi

	# Link the CLI ourselves instead of trusting the cask's binary symlink: the app
	# may have been drag-installed outside brew, which leaves no `code` on PATH.
	# ~/.local/bin is already first on PATH in .zshrc, so this works either way.
	if [ -x "$vscode_cli" ]; then
		mkdir -p "$LOCAL_BIN"
		ln -sf "$vscode_cli" "$LOCAL_BIN/code"
		echo "linked code -> $vscode_cli"
	else
		echo "skipping code CLI: $vscode_cli not found"
	fi
elif have code; then
	echo "VS Code reachable as 'code' (Windows host via WSL interop)"
else
	echo "VS Code not on PATH: install it on the Windows host, see programs/vscode.md"
fi

# Make zsh the default login shell. WezTerm opens the login shell (the WSL
# domain on Windows, the native shell on macOS), so this is what makes both
# machines start in zsh. Safe to re-run: skips when zsh is already default.
if have zsh; then
	zsh_path="$(command -v zsh)"
	if [ "$(basename "${SHELL:-}")" = zsh ]; then
		echo "zsh already the default shell"
	else
		# Only touch /etc/shells when we are actually about to chsh: it needs sudo,
		# and on macOS command -v finds Homebrew's zsh while the default stays
		# /bin/zsh, so registering unconditionally means a sudo prompt on every run.
		if ! grep -qxF "$zsh_path" /etc/shells 2>/dev/null; then
			echo "registering $zsh_path in /etc/shells"
			echo "$zsh_path" | sudo tee -a /etc/shells >/dev/null
		fi
		echo "setting zsh as the default shell (you may be prompted for your password)"
		if chsh -s "$zsh_path"; then
			echo "default shell set to zsh, restart your terminal to pick it up"
		else
			echo "chsh failed, set it manually with: chsh -s \"$zsh_path\""
		fi
	fi
fi

echo
echo "For WezTerm's config copy step and Windows installation, follow programs/wezterm.md."
