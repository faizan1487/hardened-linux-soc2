#!/usr/bin/env bash
# Run all three attack simulations in order.
set -euo pipefail
dir="$(dirname "$0")"
"$dir/ssh-bruteforce.sh"
"$dir/file-tamper.sh"
"$dir/new-user.sh"
