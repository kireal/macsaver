#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
stage="$(mktemp -d "$PWD/target/archive.XXXXXX")"
trap 'rm -rf "$stage"' EXIT
arch="$(uname -m)"
if [[ "$arch" == arm64 ]]; then arch=apple-silicon; fi
archive="MacSaver-$arch.zip"
mkdir "$stage/MacSaver"
for extension in app saver; do
    ditto --norsrc --noextattr "dist/MacSaver.$extension" "$stage/MacSaver/MacSaver.$extension"
done
cp LICENSE "Quick Start.txt" "$stage/MacSaver/"
ditto -c -k --norsrc --noextattr --keepParent "$stage/MacSaver" "$stage/$archive"
ditto -x -k "$stage/$archive" "$stage/check"
for bundle in MacSaver.app MacSaver.saver MacSaver.app/Contents/Resources/MacSaver.saver; do
    path="$stage/check/MacSaver/$bundle"
    codesign --verify --strict --deep "$path"
    lipo "$path/Contents/MacOS/MacSaver" -verify_arch "$(uname -m)"
    diff -qr "dist/$bundle" "$path"
done
mv "$stage/$archive" dist/
cd dist
shasum -a 256 "$archive" > SHA256SUMS.txt
echo "Verified dist/$archive"
