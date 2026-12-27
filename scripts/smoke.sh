#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/compiler.sh
xcrun clang -Wall -Werror -fobjc-arc -framework AppKit -framework ScreenSaver \
    -framework Metal -framework QuartzCore tests/host.m -o target/check-saver
target/check-saver "$PWD/dist/MacSaver.saver"
"${swift[@]}" -parse-as-library "${common[@]}" tests/inspect.swift "${link[@]}" -o target/inspect
target/inspect
