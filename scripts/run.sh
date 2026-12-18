#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
build_dir="${BUILD_DIR:-$root/build}"
binary="$build_dir/cpp-academy"

if [[ ! -x "$binary" ]]; then
    "$root/scripts/build.sh"
fi

exec "$binary" "$@"
