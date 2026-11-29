# shellcheck shell=bash
# Shared helpers. Source this from every setup script (after `set -euo pipefail`).

DOTFILES="${DOTFILES:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
# shellcheck source=../versions.env
source "$DOTFILES/versions.env"

# Where user-space tools land; needed before ~/.zshrc has ever been loaded.
export PATH="$HOME/.local/bin:$HOME/.cargo/bin:$PATH"

log()  { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m!!\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31mXX\033[0m %s\n' "$*" >&2; exit 1; }

# Say which line failed instead of exiting silently.
trap 'warn "failed: ${BASH_SOURCE[0]}:$LINENO: $BASH_COMMAND"' ERR

# `sudo bash setup.sh` would install everything into /root.
if (( EUID == 0 )) && [[ -n "${SUDO_USER:-}" && "$SUDO_USER" != root ]]; then
  die "run as your normal user, without sudo; the scripts ask for sudo themselves"
fi

as_root() {
  if (( EUID == 0 )); then "$@"; else sudo "$@"; fi
}

apt_update() {
  as_root env DEBIAN_FRONTEND=noninteractive apt-get update -y
}

apt_install() {
  as_root env DEBIAN_FRONTEND=noninteractive apt-get install -y "$@"
}

# apt_install_list <file>: one package per line, `#` comments.
apt_install_list() {
  local packages
  mapfile -t packages < <(sed -e 's/#.*//' -e 's/[[:space:]]//g' -e '/^$/d' "$1")
  apt_install "${packages[@]}"
}

# run_installer <url> <interpreter> [args...]
# Download the whole script before running it, so a cut connection never half-runs.
run_installer() {
  local url="$1" interpreter="$2" script status=0
  shift 2
  script="$(mktemp)"
  curl --proto '=https' --tlsv1.2 --retry 3 -fsSL "$url" -o "$script"
  "$interpreter" "$script" "$@" </dev/null || status=$?
  rm -f "$script"
  return "$status"
}
