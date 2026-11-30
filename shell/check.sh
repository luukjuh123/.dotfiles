#!/usr/bin/env bash
# Verify an installed machine. Changes nothing; exits 1 if anything is missing.
#
#   bash ~/.dotfiles/setup.sh check               # core + dev
#   bash ~/.dotfiles/setup.sh check core dev k8s

set -euo pipefail

# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
trap - ERR

export NVM_DIR="$HOME/.nvm"
failures=0

# expect <label> <command...>: passes when the command succeeds.
expect() {
  local label="$1"
  shift
  if "$@" >/dev/null 2>&1; then
    printf '  ok    %s\n' "$label"
  else
    printf '  FAIL  %s\n' "$label"
    failures=$((failures + 1))
  fi
}

# Look commands up the way an interactive shell on this machine would.
in_zsh() { script -qec "zsh -ic '$1'" /dev/null </dev/null; }

expect_commands() {
  local name
  for name in "$@"; do
    expect "$name" in_zsh "command -v $name"
  done
}

linked() { [[ "$(readlink -f "$1")" == "$(readlink -f "$2")" ]]; }
login_shell_is_zsh() { [[ "$(getent passwd "$(id -un)" | cut -d: -f7)" == */zsh ]]; }
p10k_pinned() { [[ "$(git -C "$HOME/.powerlevel10k" rev-parse HEAD)" == "$P10K_COMMIT" ]]; }
zsh_starts_cleanly() {
  local output
  output="$(in_zsh exit 2>&1)" || return 1
  ! grep -Eiq 'command not found|no such file|parse error|ERROR' <<<"$output"
}

check_core() {
  echo "core"
  expect_commands zsh git curl jq rg fd fzf nvim tmux make gcc claude
  expect "claude runs" claude --version
  expect "login shell is zsh" login_shell_is_zsh
  expect ".zshrc linked" linked "$HOME/.zshrc" "$DOTFILES/zsh/.zshrc"
  expect ".p10k.zsh linked" linked "$HOME/.p10k.zsh" "$DOTFILES/zsh/.p10k.zsh"
  expect "nvim config linked" linked "$HOME/.config/nvim" "$DOTFILES/nvim"
  expect "powerlevel10k pinned" p10k_pinned
  expect "zsh starts without errors" zsh_starts_cleanly
}

check_dev() {
  echo "dev"
  expect_commands gh docker node npm pnpm uv cargo rustc cargo-clippy rustfmt rust-analyzer tailscale sqlite3 ffmpeg pkg-config
  expect "docker compose" docker compose version
  expect "node $NODE_VERSION" in_zsh "node --version | grep -qx v$NODE_VERSION"
  expect "postgresql $POSTGRES_VERSION" test -x "/usr/lib/postgresql/$POSTGRES_VERSION/bin/pg_ctl"
  expect "docker group" grep -qE "^docker:.*[:,]$(id -un)(,|$)" /etc/group
}

check_k8s() {
  echo "k8s"
  expect_commands kubectl helm kubectx kubens k9s
  expect "krew" test -x "${KREW_ROOT:-$HOME/.krew}/bin/kubectl-krew"
}

(( $# )) || set -- core dev
profiles=()
for arg in "$@"; do
  case "$arg" in
    core|dev|k8s) profiles+=("$arg") ;;
    kubernetes) profiles+=(k8s) ;;
    all) profiles+=(core dev k8s) ;;
    *) die "unknown profile: $arg (core, dev, k8s, all)" ;;
  esac
done
mapfile -t profiles < <(printf '%s\n' "${profiles[@]}" | awk '!seen[$0]++')

for profile in "${profiles[@]}"; do
  "check_$profile"
done

(( failures == 0 )) || die "$failures check(s) failed"
log "All checks passed"
