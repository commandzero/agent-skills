#!/usr/bin/env bash
set -euo pipefail
script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
# Observe automatic reviews before requesting once.
exec "$script_dir/copilot-review.sh" ensure "$@"
