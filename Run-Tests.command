#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
for suite in logic menu order alignment; do
    cc -std=c11 -Wall -Wextra -Werror -ISources/Probe/include Sources/Probe/Logic.c Sources/Probe/Ink.c "Checks/$suite.c" -lm -o "$tmp/$suite"
    "$tmp/$suite"
    echo "PASS: $suite"
done
if [[ $(uname -s) == Darwin ]]; then
    swift build -c debug
    bin=$(swift build -c debug --show-bin-path)
    "$bin/MacGauge" --self-test-menu
else
    echo "Native macOS AppKit rendering and mouse events still require a Mac."
fi
