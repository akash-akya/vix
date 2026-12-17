#!/usr/bin/env bash
set -euo pipefail

nif=$1
readelf -lW "$nif" | grep GNU_RELRO
readelf -d "$nif" | grep BIND_NOW
nm -D "$nif" | grep __stack_chk_fail

# The musl toolchains also export the ELF startup and shutdown hooks.
exports=$(nm -D --defined-only --format=just-symbols "$nif" | sed -E '/^_(init|fini)$/d')
if [[ "$exports" != nif_init ]]; then
    echo "Expected only nif_init after excluding ELF hooks, found: $exports" >&2
    exit 1
fi
