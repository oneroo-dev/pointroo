#!/bin/bash
# Updates the installed Pointroo in one step: newest code, build, swap and relaunch. Usage: bash scripts/update.sh
# Run scripts/dev-cert.sh once first, so the macOS permissions stay allowed across updates.
set -euo pipefail
cd "$(dirname "$0")/.."
git pull --ff-only
bash scripts/build.sh
# Right after the swap macOS can refuse the first open (error -600), so try up to five times.
tries=1
until open /Applications/Pointroo.app; do
  if [ "$tries" -ge 5 ]; then
    echo "Pointroo is installed but did not open. Open it from Applications." >&2
    exit 1
  fi
  tries=$((tries + 1))
  sleep 1
done
echo "Pointroo is updated and open."
