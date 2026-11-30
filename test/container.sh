#!/usr/bin/env bash
# Prove the installer works on a fresh machine: a clean Ubuntu container, a
# normal sudo user, every target run twice (idempotency), then `setup.sh check`.
#
#   bash test/container.sh                 # targets: dev k8s
#   bash test/container.sh core            # one target
#   IMAGE=ubuntu:24.04 bash test/container.sh
set -euo pipefail

repo="$(cd "$(dirname "$0")/.." && pwd)"

docker run --rm \
  -v "$repo:/src:ro" \
  -e TARGETS="${*:-dev k8s}" \
  "${IMAGE:-ubuntu:26.04}" bash /src/test/inside.sh
