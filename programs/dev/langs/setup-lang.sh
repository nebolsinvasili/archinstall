#!/usr/bin/env bash

set -euo pipefail

for d in */; do
    if [[ -f "${d}setup.sh" ]]; then
        (cd "$d" && chmod +x setup.sh && ./setup.sh)
    fi
done
