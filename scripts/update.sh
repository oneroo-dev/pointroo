#!/bin/bash
# Updates the installed Pointroo in one step: newest code, build, swap and relaunch. Usage: bash scripts/update.sh
# Run scripts/dev-cert.sh once first, so the macOS permissions stay allowed across updates.
set -euo pipefail
cd "$(dirname "$0")/.."
git pull --ff-only
bash scripts/build.sh
open /Applications/Pointroo.app
echo "Pointroo is updated and open."
