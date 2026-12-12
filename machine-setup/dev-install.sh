#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
BRAIN="${BRAIN:-$(cd "$REPO_ROOT/.." && pwd)/brain}"
DOTFILES="$SCRIPT_DIR/dotfiles"

# shellcheck source=lib.sh
. "$SCRIPT_DIR/lib.sh"

if [[ -d "/opt/homebrew" ]]; then
  BREW_PREFIX="/opt/homebrew"
else
  BREW_PREFIX="/usr/local"
fi

install_xcode_tools() {
  if ! xcode-select -p >/dev/null 2>&1; then
    xcode-select --install
    echo 'Finish the Command Line Tools installer, then rerun this script.' >&2
    return 1
  fi
}
required_step "Xcode command line tools" install_xcode_tools

# Every step below records a failure and moves on, so one package that a
# locked-down machine refuses does not stop the rest. The list prints at the end.
run_script "Homebrew sync" "$SCRIPT_DIR/brew-sync.sh"

# Rex, Link Opener, Mail Notifier and MeetingNotifier are not in Homebrew.
run_script "Apps from Sparkle feeds" "$SCRIPT_DIR/sparkle-apps.sh"

mkdir -p "$HOME/.zshrc.d" "$HOME/.nvm" "$HOME/.ssh" "$HOME/.config/zed" "$HOME/.config/rex"

BACKUP="$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)"

link_dotfile() {
  local src="$1" dst="$2"
  if [[ -L "$dst" ]]; then
    rm "$dst"
  elif [[ -e "$dst" ]]; then
    mkdir -p "$BACKUP/$(dirname "${dst#"$HOME"/}")"
    mv "$dst" "$BACKUP/${dst#"$HOME"/}"
    echo "Backed up $dst to $BACKUP/${dst#"$HOME"/}"
  fi
  ln -s "$src" "$dst"
}

link_all_dotfiles() {
  link_dotfile "$DOTFILES/remote-hosts.zsh" "$HOME/.zshrc.d/remote-hosts.zsh"
  link_dotfile "$DOTFILES/.zprofile" "$HOME/.zprofile"
  link_dotfile "$DOTFILES/dev-tools.zsh" "$HOME/.zshrc.d/dev-tools.zsh"
  link_dotfile "$DOTFILES/.zshrc"                   "$HOME/.zshrc"
  link_dotfile "$DOTFILES/.bash_profile"            "$HOME/.bash_profile"
  link_dotfile "$DOTFILES/.gitconfig"               "$HOME/.gitconfig"
  link_dotfile "$DOTFILES/config"                   "$HOME/.ssh/config"
  link_dotfile "$DOTFILES/zed/settings.json"        "$HOME/.config/zed/settings.json"
  link_dotfile "$DOTFILES/rex/init.lua"             "$HOME/.config/rex/init.lua"
  link_dotfile "$DOTFILES/rex/rex-layout.sh"        "$HOME/.config/rex/rex-layout.sh"
}
step "Shell, git, ssh, zed and rex dotfiles" link_all_dotfiles

step "Claude Code config" "$REPO_ROOT/claude/setup.sh"

if [[ -d "$BRAIN" ]]; then
  link_brain() { ln -sfn ../dotfiles/claude/work-prompts "$BRAIN/work-prompts"; }
  step "Brain repo work-prompts" link_brain
  step "Codex mirror" "$SCRIPT_DIR/link-codex.sh"
else
  fail "Brain repo not found at $BRAIN"
  record_failure "Brain repo links (repo not found)"
  note "  Clone it beside dotfiles and re-run to link skills and prompts."
fi

export NVM_DIR="$HOME/.nvm"
# shellcheck source=/dev/null
if [ -s "$BREW_PREFIX/opt/nvm/nvm.sh" ]; then . "$BREW_PREFIX/opt/nvm/nvm.sh"; fi

setup_node() {
  nvm install 24
  nvm alias default "$(nvm current)"
  nvm use default
}
step "Node LTS via nvm" setup_node

setup_pnpm() {
  npm install --global pnpm@11.1.0
}
step "pnpm 11.1.0 for project lockfiles" setup_pnpm

step "pipx path" pipx ensurepath

run_script "macOS settings" "$SCRIPT_DIR/macos-defaults.sh"

echo
version "node    " node -v
version "pnpm    " pnpm -v
version "python  " python3 --version
version "gh      " gh --version
version "supabase" supabase --version
version "vercel  " vercel --version
version "doppler " doppler --version
version "stripe  " stripe --version

echo
note "Setup finished. Open a new terminal or run: source ~/.zshrc"

note "Next: run ./machine-setup/setup-mobile.sh and ./machine-setup/prepare-projects.sh after account setup. See machine-setup/MAC-MINI.md."

report_failures
