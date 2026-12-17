#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
python3 Scripts/dictionary.py
swift run Checks
for name in Selection Visual; do
  swiftc -parse-as-library "Sources/TapGloss/${name}Reader.swift" "Tests/${name}Checks.swift" -o ".build/${name}Checks"
  ".build/${name}Checks"
done
Scripts/check-interface.sh
