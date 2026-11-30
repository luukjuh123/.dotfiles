#!/usr/bin/env bash
# Restore the ~/universe workspace: clone it, clone every galaxy in its repo map
# and install its quality tools. Needs `setup.sh dev` and a GitHub SSH key.
#
#   bash ~/.dotfiles/setup.sh universe
#
# Optional env vars: UNIVERSE (default ~/universe), UNIVERSE_REPO.
# Idempotent: existing checkouts are never touched.

set -euo pipefail

# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

export UNIVERSE="${UNIVERSE:-$HOME/universe}"
UNIVERSE_REPO="${UNIVERSE_REPO:-git@github.com:luukjuh123/universe.git}"

for tool in git ssh uv cargo fd; do
  command -v "$tool" >/dev/null || die "$tool is missing: run bash $DOTFILES/setup.sh dev first"
done

if [[ ! -d "$UNIVERSE/.git" ]]; then
  log "Cloning the workspace into $UNIVERSE"
  git clone "$UNIVERSE_REPO" "$UNIVERSE" \
    || die "clone failed: run 'gh auth login' (SSH), then 'ssh -T git@github.com', and retry"
fi

map_script="$UNIVERSE/.claude/scripts/universe-map.sh"
[[ -f "$map_script" ]] || die "$UNIVERSE has no universe-map.sh: is it a complete workspace checkout?"

# --sync stops at the first failed clone; the check below lists everything still missing.
log "Cloning missing galaxies"
bash "$map_script" --sync \
  || warn "a clone failed, later galaxies were not attempted: fix that repository or its map row, then re-run"

report="$(bash "$map_script" --check)"
incomplete="$(grep -v '^ok ' <<<"$report" || true)"

log "Installing workspace quality tools"
bash "$UNIVERSE/.claude/scripts/install-quality-tools.sh"

if [[ -n "$incomplete" ]]; then
  printf '%s\n' "$incomplete" >&2
  die "some galaxies are missing or have another remote; fix them and re-run"
fi
log "Workspace restored: $(wc -l <<<"$report") galaxies present"
