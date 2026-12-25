#!/usr/bin/env bash
# Compatibility entry point for existing installations.
set -euo pipefail
script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
exec "$script_dir/review-thread-resolve.sh" "$@"
