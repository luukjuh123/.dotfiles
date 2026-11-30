#!/usr/bin/env bash
# Bootstrap a fresh VM with the dotfiles core setup.
#
#   bash ~/.dotfiles/shell/install.sh
#
# zsh, powerlevel10k, dotfile links, base apt packages and the Claude CLI.
# Idempotent: safe to re-run. Development toolchains: shell/dev-setup.sh.

set -euo pipefail

# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

P10K_DIR="$HOME/.powerlevel10k"
P10K_REPO=https://github.com/romkatv/powerlevel10k.git

# ---------------------------------------------------------------------------
# apt update + core packages
# ---------------------------------------------------------------------------
install_core_packages() {
  log "Installing core apt packages"
  apt_update
  apt_install_list "$DOTFILES/packages/apt-core.txt"
  # Debian names the binary fdfind.
  mkdir -p "$HOME/.local/bin"
  ln -sfn /usr/bin/fdfind "$HOME/.local/bin/fd"
}

# ---------------------------------------------------------------------------
# zsh as default shell
# ---------------------------------------------------------------------------
set_zsh_default() {
  local user zsh_bin
  user="$(id -un)"
  zsh_bin="$(command -v zsh)"
  if [[ "$(getent passwd "$user" | cut -d: -f7)" == */zsh ]]; then
    log "zsh is already the default shell"
    return
  fi
  log "Changing default shell to zsh for $user"
  if ! grep -qx "$zsh_bin" /etc/shells; then
    echo "$zsh_bin" | as_root tee -a /etc/shells >/dev/null
  fi
  as_root chsh -s "$zsh_bin" "$user"
}

# ---------------------------------------------------------------------------
# powerlevel10k, pinned to P10K_COMMIT
# ---------------------------------------------------------------------------
install_p10k() {
  [[ -d "$P10K_DIR/.git" ]] || git -c init.defaultBranch=main init -q "$P10K_DIR"
  if [[ "$(git -C "$P10K_DIR" rev-parse -q --verify HEAD || true)" != "$P10K_COMMIT" ]]; then
    log "Checking out powerlevel10k ${P10K_COMMIT:0:12} in $P10K_DIR"
    git -C "$P10K_DIR" fetch -q --depth 1 "$P10K_REPO" "$P10K_COMMIT"
    git -C "$P10K_DIR" checkout -q --detach "$P10K_COMMIT"
  else
    log "powerlevel10k already at ${P10K_COMMIT:0:12}"
  fi
  # Fetch the git status daemon now rather than on the first prompt.
  "$P10K_DIR/gitstatus/install" >/dev/null \
    || warn "gitstatusd download failed; powerlevel10k retries on the first prompt"
}

# ---------------------------------------------------------------------------
# Claude Code CLI (native installer, no Node needed, updates itself)
# ---------------------------------------------------------------------------
install_claude() {
  if [[ -x "$HOME/.local/bin/claude" ]]; then
    log "Claude Code already installed: $("$HOME/.local/bin/claude" --version)"
    return
  fi
  log "Installing Claude Code ($CLAUDE_VERSION)"
  run_installer https://claude.ai/install.sh bash "$CLAUDE_VERSION"
}

set_git_defaults() {
  git config --global --get init.defaultBranch >/dev/null \
    || git config --global init.defaultBranch main
  git config --global --get user.email >/dev/null \
    || warn "git identity not set: git config --global user.name ... && git config --global user.email ..."
}

# ---------------------------------------------------------------------------
# symlink dotfiles into $HOME
# ---------------------------------------------------------------------------
link_dotfile() {
  local src="$1" dst="$2"
  if [[ -L "$dst" ]]; then
    local current
    current="$(readlink "$dst")"
    [[ "$current" == "$src" ]] && return
  fi
  if [[ -e "$dst" && ! -L "$dst" ]]; then
    local backup
    backup="${dst}.backup.$(date +%Y%m%d-%H%M%S)"
    warn "Backing up existing $dst -> $backup"
    mv "$dst" "$backup"
  fi
  ln -sfn "$src" "$dst"
  log "Linked $dst -> $src"
}

link_dotfiles() {
  log "Linking dotfiles from $DOTFILES"
  link_dotfile "$DOTFILES/zsh/.zshrc"  "$HOME/.zshrc"
  link_dotfile "$DOTFILES/zsh/.p10k.zsh" "$HOME/.p10k.zsh"
  mkdir -p "$HOME/.config"
  link_dotfile "$DOTFILES/nvim" "$HOME/.config/nvim"
}

# ---------------------------------------------------------------------------
# JetBrains Mono font
# ---------------------------------------------------------------------------
install_fonts() {
  local font_zip="$DOTFILES/fonts/JetBrainsMono-2.242.zip"
  local font_dir="/usr/share/fonts/JetBrainsMono"
  if [[ -d "$font_dir" ]]; then
    log "JetBrains Mono already installed"
    return
  fi
  if [[ ! -f "$font_zip" ]]; then
    warn "Font zip not found at $font_zip — skipping font install"
    return
  fi
  log "Installing JetBrains Mono"
  as_root mkdir -p "$font_dir"
  as_root unzip -o "$font_zip" -d "$font_dir" >/dev/null
  as_root fc-cache -f >/dev/null 2>&1 || warn "fc-cache failed"
}

# ---------------------------------------------------------------------------
# scaffold a per-machine override file (not tracked in the repo)
# ---------------------------------------------------------------------------
seed_machine_label() {
  local local_rc="$HOME/.zshrc.local"
  if [[ -f "$local_rc" ]]; then
    log "$local_rc already exists — leaving it untouched"
    return
  fi
  log "Seeding $local_rc with a default MACHINE_LABEL (edit to rename)"
  cat > "$local_rc" <<EOF
# Per-machine zsh overrides. NOT tracked in the dotfiles repo.
# This file is sourced at the end of ~/.zshrc.

# Friendly name shown in the prompt — change per machine.
export MACHINE_LABEL="$(hostname -s)"
EOF
}

# ---------------------------------------------------------------------------
# main
# ---------------------------------------------------------------------------
main() {
  if [[ ! -d "$DOTFILES" ]]; then
    warn "Dotfiles repo not found at $DOTFILES"
    exit 1
  fi

  install_core_packages
  install_p10k
  link_dotfiles
  install_fonts
  seed_machine_label
  set_git_defaults
  install_claude
  set_zsh_default

  log "Core setup done. Start a new shell (exec zsh), then run: claude"
}

main "$@"
