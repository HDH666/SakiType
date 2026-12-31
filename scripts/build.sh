#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
bash scripts/native.sh
export BLOOD_TOOLCHAIN=local MACOSX_DEPLOYMENT_TARGET=15.0
# Pin the local signing identity across rebuilds, including clean builds.
if [[ $# -gt 1 || ( $# -eq 1 && "$1" != --unsigned ) ]]; then
    echo 'usage: scripts/build.sh' >&2
    exit 2
fi
identity_file="$HOME/Library/Application Support/Hex Cloud/signing-identity"
identity=""
if [[ ${1:-} != --unsigned && -f "$identity_file" ]]; then
    identity=$(cat "$identity_file")
    if [[ ! "$identity" =~ ^[[:xdigit:]]{40}$ ]]; then
        echo 'Hex Cloud 本地签名证书指纹无效，已保留原应用。' >&2
        exit 1
    fi
fi
if [[ ! -x .toolchain/blood-0.0.28 || ! -d pkg/ui || ! -f pkg/snappy/package.blood || ! -f pkg/proto/package.blood ]]; then
    bash scripts/install-toolchain.sh
    bash scripts/bootstrap.sh
fi
mkdir -p .build libs/hex_host/vendor
.toolchain/blood-0.0.28 build hex_cmd.main -o .build/hex-cloud
stage=$(mktemp -d .build/bundle.XXXXXX)
trap 'rm -rf "$stage"' EXIT
app="$stage/Hex Cloud.app"
res="$app/Contents/Resources"
mkdir -p "$app/Contents/MacOS" "$res"
cp .build/hex-cloud "$app/Contents/MacOS/hex-cloud"
cp resources/Info.plist "$app/Contents/"
cp resources/BloodHex.icns resources/icons/menubar*.png shaders/hex_hud.metal pkg/ui/mac/{ui_types,shaders}.metal.inc "$res/"
cp LICENSE THIRD_PARTY_NOTICES.md libs/hex_host/vendor/{Opus,OpenSSL}-LICENSE "$res/"
cp libs/voice/VoiceBuddy-LICENSE "$res/"
plutil -lint "$app/Contents/Info.plist"
if [[ -n "$identity" ]]; then
    /usr/bin/codesign --force --options runtime --sign "$identity" --timestamp=none "$app"
    /usr/bin/codesign --verify --strict --verbose=2 \
        -R="identifier \"app.hexcloud.dictation\" and certificate leaf = H\"$identity\"" "$app"
fi
out=".build/Hex Cloud.app"
if [[ "${HEX_CLOUD_TEST_BUILD:-0}" == 1 ]]; then
    mkdir -p .build/test
    out=".build/test/Hex Cloud.app"
fi
if [[ -d "$out" ]]; then mv "$out" "$stage/old.app"; fi
mv "$app" "$out"
echo "$out"
