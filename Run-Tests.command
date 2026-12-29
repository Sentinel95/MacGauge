#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
swift test
bin=$(swift build --show-bin-path)
"$bin/MacGauge" --self-test-menu
