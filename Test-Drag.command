#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
bash Run-Tests.command
bin=$(swift build -c debug --show-bin-path)
echo "Drag RAM above CPU. Check the order in the menu bar. Press Command-Q to finish."
exec "$bin/MacGauge" --test-drag
