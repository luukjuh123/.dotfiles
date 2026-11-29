#!/usr/bin/env bash
# Runs inside the throwaway container started by container.sh. Not for real hosts.
set -euo pipefail

[[ -f /.dockerenv ]] || { echo "inside.sh only runs inside a container" >&2; exit 1; }

if (( EUID == 0 )); then
  export DEBIAN_FRONTEND=noninteractive
  apt-get update -qq
  apt-get install -y -qq sudo git ca-certificates </dev/null >/dev/null
  useradd -m -s /bin/bash tester
  echo 'tester ALL=(ALL) NOPASSWD:ALL' >/etc/sudoers.d/tester
  cp -r /src /home/tester/.dotfiles
  chown -R tester:tester /home/tester/.dotfiles
  exec su - tester -c "TARGETS='$TARGETS' bash /home/tester/.dotfiles/test/inside.sh"
fi

cd ~/.dotfiles
before="$(git status --porcelain)"

for round in 1 2; do
  for target in $TARGETS; do
    echo "### round $round: setup.sh $target"
    bash setup.sh "$target" </dev/null
  done
done

# shellcheck disable=SC2086
bash setup.sh check core $TARGETS </dev/null

# Third-party installers love to append to ~/.zshrc, which is a link into this repo.
if [[ "$(git status --porcelain)" != "$before" ]]; then
  echo "FAIL: the installers modified the dotfiles repo:" >&2
  git diff >&2
  exit 1
fi

echo CONTAINER_TEST_PASS
