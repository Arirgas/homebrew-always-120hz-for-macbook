#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
export ALWAYS120_BUILD_DIR="${1:-build}"
exec /usr/bin/make app
