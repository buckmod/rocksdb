#!/usr/bin/env bash
set -euo pipefail
exe=$(realpath "$1")
shift
# Each program may destroy its database at startup or leave a WAL behind.
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd "$work"
export TEST_TMPDIR="$work"
"$exe" "$@"
