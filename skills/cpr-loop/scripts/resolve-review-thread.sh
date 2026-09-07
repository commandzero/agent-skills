#!/usr/bin/env bash
set -euo pipefail
script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
# Target arguments are now required to prevent cross-PR resolution.
exec "$script_dir/copilot-review.sh" resolve "$@"
