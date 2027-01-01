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
identity_file="$HOME/Library/Application Support/SakiType/signing-identity"
identity=""
if [[ ${1:-} != --unsigned && -f "$identity_file" ]]; then
    identity=$(cat "$identity_file")
    if [[ ! "$identity" =~ ^[[:xdigit:]]{40}$ ]]; then
        echo 'SakiType 本地签名证书指纹无效，已保留原应用。' >&2
        exit 1
    fi
fi
if [[ ! -x .toolchain/blood-0.0.29 || ! -f pkg/.sha256 || ! -d pkg/ui || ! -f pkg/snappy/package.blood || ! -f pkg/proto/package.blood ]]; then
    bash scripts/bootstrap.sh
fi
mkdir -p .build libs/host/vendor
.toolchain/blood-0.0.29 build sakitype.main -o .build/SakiType
stage=$(mktemp -d .build/bundle.XXXXXX)
trap 'rm -rf "$stage"' EXIT
app="$stage/SakiType.app"
res="$app/Contents/Resources"
mkdir -p "$app/Contents/MacOS" "$res"
cp .build/SakiType "$app/Contents/MacOS/SakiType"
cp resources/Info.plist "$app/Contents/"
cp resources/SakiType.icns shaders/hud.metal pkg/ui/mac/{ui_types,shaders}.metal.inc "$res/"
cp resources/ci-signing.sha1 LICENSE THIRD_PARTY_NOTICES.md libs/host/vendor/OpenSSL-LICENSE "$res/"
cp libs/cloud_asr/VoiceBuddy-LICENSE "$res/"
plutil -lint "$app/Contents/Info.plist"
if [[ -n "$identity" ]]; then
    local_signing="$(dirname "$identity_file")/local-signing"
    if [[ -d "$local_signing" ]]; then
        "$local_signing/rcodesign" sign --timestamp-url none --p12-file "$local_signing/signing.p12" \
            --p12-password-file "$local_signing/password" "$app"
    else
        /usr/bin/codesign --force --options runtime --sign "$identity" --timestamp=none "$app"
    fi
    /usr/bin/codesign --verify --strict --verbose=2 \
        -R="identifier \"app.sakitype.dictation\" and certificate leaf = H\"$identity\"" "$app"
fi
out=".build/SakiType.app"
if [[ "${SAKITYPE_TEST_BUILD:-0}" == 1 ]]; then
    mkdir -p .build/test
    out=".build/test/SakiType.app"
fi
if [[ -d "$out" ]]; then mv "$out" "$stage/old.app"; fi
mv "$app" "$out"
echo "$out"
