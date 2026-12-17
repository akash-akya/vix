#!/usr/bin/env bash
set -euo pipefail

nif=$1
readelf -lW "$nif" | grep GNU_RELRO
readelf -d "$nif" | grep BIND_NOW
nm -D "$nif" | grep __stack_chk_fail

exports=$(nm -D --defined-only --format=just-symbols "$nif")
if [[ "$exports" != nif_init ]]; then
    echo "Expected only nif_init, found: $exports" >&2
    exit 1
fi
