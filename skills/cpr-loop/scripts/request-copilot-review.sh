#!/usr/bin/env bash
set -euo pipefail
script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
# Legacy entry point now observes automatic reviews before requesting once.
exec "$script_dir/copilot-review.sh" ensure "$@"
