#!/usr/bin/env bash
# Development toolchain on top of shell/install.sh:
# apt dev packages, Docker, PostgreSQL, Node (nvm) + pnpm, uv, Rust, Tailscale.
#
#   bash ~/.dotfiles/setup.sh dev
#
# Idempotent. Versions are pinned in versions.env. Nothing here edits shell rc
# files: ~/.zshrc (this repo) already puts every tool on PATH.

set -euo pipefail

# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

export NVM_DIR="$HOME/.nvm"

install_dev_packages() {
  log "Installing development apt packages"
  apt_update
  apt_install_list "$DOTFILES/packages/apt-dev.txt"
}

# Binaries and headers only: projects start their own throwaway clusters or use Docker,
# so no system cluster is created to compete for port 5432.
install_postgres() {
  local conf=/etc/postgresql-common/createcluster.d/dotfiles.conf
  if [[ -x "/usr/lib/postgresql/$POSTGRES_VERSION/bin/pg_ctl" ]]; then
    log "PostgreSQL $POSTGRES_VERSION already installed"
    return
  fi
  log "Installing PostgreSQL $POSTGRES_VERSION from apt.postgresql.org"
  as_root mkdir -p "$(dirname "$conf")"
  echo 'create_main_cluster = false' | as_root tee "$conf" >/dev/null
  as_root /usr/share/postgresql-common/pgdg/apt.postgresql.org.sh -y
  apt_install "postgresql-$POSTGRES_VERSION"
}

allow_docker_without_sudo() {
  local user
  user="$(id -un)"
  if id -nG "$user" | grep -qw docker; then
    log "$user is already in the docker group"
    return
  fi
  log "Adding $user to the docker group (takes effect at next login)"
  as_root usermod -aG docker "$user"
}

install_node() {
  if [[ ! -s "$NVM_DIR/nvm.sh" ]]; then
    log "Installing nvm $NVM_VERSION"
    mkdir -p "$NVM_DIR"
    PROFILE=/dev/null run_installer \
      "https://raw.githubusercontent.com/nvm-sh/nvm/$NVM_VERSION/install.sh" bash
  fi
  log "Installing Node $NODE_VERSION"
  # nvm is not written for `set -eu`.
  set +eu
  # shellcheck source=/dev/null
  source "$NVM_DIR/nvm.sh" --no-use
  nvm install "$NODE_VERSION" && nvm alias default "$NODE_VERSION" && nvm use default
  local status=$?
  set -eu
  (( status == 0 )) || die "nvm could not install Node $NODE_VERSION"

  if [[ "$("$HOME/.local/bin/pnpm" --version 2>/dev/null || true)" != "$PNPM_VERSION" ]]; then
    log "Installing pnpm $PNPM_VERSION"
    npm install --global --prefix "$HOME/.local" "pnpm@$PNPM_VERSION"
  fi
}

install_uv() {
  if [[ "$("$HOME/.local/bin/uv" --version 2>/dev/null || true)" == "uv $UV_VERSION "* ]]; then
    log "uv $UV_VERSION already installed"
    return
  fi
  log "Installing uv $UV_VERSION"
  UV_NO_MODIFY_PATH=1 run_installer "https://astral.sh/uv/$UV_VERSION/install.sh" sh
}

install_rust() {
  if [[ ! -x "$HOME/.cargo/bin/rustup" ]]; then
    log "Installing rustup"
    run_installer https://sh.rustup.rs sh -y --no-modify-path \
      --profile minimal --default-toolchain "$RUST_TOOLCHAIN"
  fi
  log "Installing Rust $RUST_TOOLCHAIN with clippy, rustfmt and rust-analyzer"
  rustup toolchain install "$RUST_TOOLCHAIN" --profile minimal \
    --component clippy --component rustfmt --component rust-analyzer
}

main() {
  install_dev_packages
  install_postgres
  allow_docker_without_sudo
  install_node
  install_uv
  install_rust
  # Installs only, unless TS_AUTHKEY is set.
  bash "$DOTFILES/shell/tailscale-setup.sh"

  cat <<'EOF'

Development setup done. These need you (log out and in first):
  1. gh auth login            GitHub; choose SSH and let it upload a key
  2. ssh -T git@github.com    accept GitHub's host key
  3. claude                   sign in to Claude
  4. sudo tailscale up        join the tailnet
  5. bash ~/.dotfiles/setup.sh universe
EOF
}

main "$@"
