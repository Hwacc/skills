#!/usr/bin/env bash
# Entry point: install selected skills from this repo into the Magpie Library and tick agents.
# See README.md, or run: ./install.sh --help
set -euo pipefail

DIR="$(cd "$(dirname "$0")" && pwd)"
exec bash "$DIR/scripts/install-skills.sh" "$@"
