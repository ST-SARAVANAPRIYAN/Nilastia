#!/usr/bin/env bash
set -euo pipefail
exec bash -c 'curl -fsSL "https://st-saravanapriyan.github.io/Nilastia/install.sh" | bash -s -- "$@"' _ "$@"
