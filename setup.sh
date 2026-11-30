#!/usr/bin/env bash
# Top-level entry point.
#
#   bash ~/.dotfiles/setup.sh            # core: zsh, p10k, links, apt basics, Claude CLI
#   bash ~/.dotfiles/setup.sh dev        # core + development toolchain
#   bash ~/.dotfiles/setup.sh universe   # clone ~/universe and its galaxies (after dev)
#   bash ~/.dotfiles/setup.sh k8s        # core + kubernetes client toolchain
#   bash ~/.dotfiles/setup.sh all        # core + dev + k8s
#   bash ~/.dotfiles/setup.sh node       # core + join this VM to a k3s cluster
#                                          over Tailscale (needs TS_AUTHKEY,
#                                          K3S_URL, K3S_TOKEN — see readme.md)
#   bash ~/.dotfiles/setup.sh check      # verify core + dev, changes nothing
#
# All sub-scripts are idempotent — safe to re-run after pulling repo updates.

set -euo pipefail

DOTFILES="$(cd "$(dirname "$0")" && pwd)"
export DOTFILES

run() { bash "$DOTFILES/shell/$1.sh" "${@:2}"; }

case "${1:-core}" in
  core)               run install ;;
  dev)                run install; run dev-setup ;;
  universe)           run universe-setup ;;
  k8s|kubernetes)     run install; run k8s-setup ;;
  all)                run install; run dev-setup; run k8s-setup ;;
  node)               run install; run tailscale-setup; run k3s-agent-setup ;;
  check)              run check "${@:2}" ;;
  *)
    echo "Unknown target: $1" >&2
    echo "Usage: $0 [core|dev|universe|k8s|all|node|check]" >&2
    exit 2
    ;;
esac
