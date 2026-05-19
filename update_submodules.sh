#!/bin/bash
# Pull every submodule to the latest of its tracked branch (set in .gitmodules).
# Then show what moved so you can decide whether to commit the new pins.
set -e
cd "$(dirname "$0")"

git submodule update --init --remote --recursive

echo
echo "=== Submodule status (pin vs HEAD) ==="
git submodule status --recursive

echo
echo "If anything moved, record it with:"
echo "  git commit -am 'bump submodules'"
echo "  git push"
