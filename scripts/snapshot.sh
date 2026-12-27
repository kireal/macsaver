#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/compiler.sh
cp native/Shared/Strokes.metal target/
"${swift[@]}" -D SNAPSHOT -parse-as-library "${common[@]}" native/Gallery/*.swift \
    tests/snapshot.swift "${link[@]}" -o target/snapshot
target/snapshot
