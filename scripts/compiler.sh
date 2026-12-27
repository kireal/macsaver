# Shared compiler flags for build and test hosts. Source this at the project root.
export MACOSX_DEPLOYMENT_TARGET=13.0
export CARGO_TARGET_DIR="$PWD/target"
if ! command -v cargo >/dev/null && [[ -x "$PWD/.work/toolchain/bin/cargo" ]]; then
    export CARGO_HOME="$PWD/.work/cargo" PATH="$PWD/.work/toolchain/bin:$PATH"
fi
if ! command -v cargo >/dev/null; then
    echo "Install stable Rust 1.88+ and make cargo available on PATH." >&2
    exit 1
fi
if [[ -z "${RUSTFLAGS+x}" && -z "${CARGO_ENCODED_RUSTFLAGS+x}" ]]; then
    export CARGO_ENCODED_RUSTFLAGS="--remap-path-prefix=$PWD=macsaver"
fi
mkdir -p target dist
swift=(xcrun swiftc -swift-version 5 -target "$(uname -m)-apple-macos13.0" -O -whole-module-optimization)
# Some Command Line Tools upgrades leave an identical, obsolete SwiftBridging
# module map alongside the new one. Hide it for this invocation only.
headers="$(dirname "$(xcrun -find swiftc)")/../include/swift"
if [[ -f "$headers/module.modulemap" && -f "$headers/bridging.modulemap" ]] && \
    diff -q <(grep -v "^//" "$headers/module.modulemap") <(grep -v "^//" "$headers/bridging.modulemap") >/dev/null; then
    headers="$(cd "$headers" && pwd -P)"
    touch target/empty.modulemap
    printf '{"version":0,"roots":[{"type":"file","name":"%s/module.modulemap","external-contents":"%s/target/empty.modulemap"}]}\n' \
        "$headers" "$PWD" > target/swift-overlay.yaml
    swift+=(-vfsoverlay "$PWD/target/swift-overlay.yaml")
fi
common=(-import-objc-header native/Shared/Engine.h native/Shared/*.swift)
link=(target/release/libmacsaver.a -Xlinker -dead_strip)
