#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
source scripts/compiler.sh
if [[ "${1:-}" == --check ]]; then
    cargo fmt --check
    cargo clippy --locked --release --all-targets -- -D warnings
    cargo test --locked --release -- --include-ignored
fi
cargo build --locked --release
work="$(mktemp -d "$PWD/target/package.XXXXXX")"
trap 'rm -rf "$work"' EXIT
app="$work/MacSaver.app"
saver="$work/MacSaver.saver"
for bundle in "$saver" "$app"; do
    mkdir -p "$bundle/Contents/"{MacOS,Resources}
    cp LICENSE native/Shared/Strokes.metal "$bundle/Contents/Resources/"
done
cp native/Saver/Info.plist "$saver/Contents/"
cp native/Saver/thumbnail*.png "$saver/Contents/Resources/"
cp native/Gallery/Info.plist "$app/Contents/"
"${swift[@]}" -parse-as-library -module-name NocturneSaver "${common[@]}" native/Saver/*.swift \
    -Xlinker -bundle "${link[@]}" -o "$saver/Contents/MacOS/MacSaver"
"${swift[@]}" -parse-as-library -module-name MacSaver "${common[@]}" native/Gallery/*.swift \
    "${link[@]}" -o "$app/Contents/MacOS/MacSaver"
mkdir "$work/MacSaver.iconset"
"${swift[@]}" scripts/icons.swift -o "$work/icons"
"$work/icons" "$work/MacSaver.iconset"
iconutil -c icns "$work/MacSaver.iconset" -o "$app/Contents/Resources/MacSaver.icns"
for bundle in "$saver" "$app"; do
    plutil -lint "$bundle/Contents/Info.plist"
    codesign --force --sign "${SIGN_IDENTITY:--}" --options runtime "$bundle"
    codesign --verify --strict --deep --verbose=2 "$bundle"
    if [[ "$bundle" == "$saver" ]]; then
        ditto "$saver" "$app/Contents/Resources/MacSaver.saver"
    fi
done
for name in MacSaver.app MacSaver.saver; do
    rm -rf "dist/$name"
    mv "$work/$name" dist/
done
echo "Built dist/MacSaver.app and dist/MacSaver.saver"
