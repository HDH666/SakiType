#!/bin/bash
# Package a copy of the tested app. Never re-sign the development installation.
set -euo pipefail
cd "$(dirname "$0")/.."
source_app=".build/test/SakiType.app"
version=$(plutil -extract CFBundleShortVersionString raw "$source_app/Contents/Info.plist")
[[ "$version" =~ ^[0-9]+\.[0-9]+(\.[0-9]+)?$ ]]
if [[ $# != 1 || "$1" != "v$version" ]]; then
    echo "版本标签应为 v$version" >&2
    exit 1
fi
stage=$(mktemp -d .build/release.XXXXXX)
trap 'rm -rf "$stage"' EXIT
mkdir "$stage/image"
app="$stage/image/SakiType.app"
ditto "$source_app" "$app"
[[ "$(lipo -archs "$app/Contents/MacOS/SakiType")" == arm64 ]]
[[ "$(plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist")" == app.sakitype.dictation ]]
if [[ "${GITHUB_ACTIONS:-}" == true ]]; then
    [[ "$GITHUB_EVENT_NAME" == push && "$GITHUB_REF" == "refs/tags/v$version" ||
       "$GITHUB_EVENT_NAME" == workflow_dispatch && "$GITHUB_REF" == refs/heads/main ]]
    fingerprint=$(cat resources/ci-signing.sha1)
    [[ "$fingerprint" =~ ^[A-F0-9]{40}$ ]]
    codesign --verify -R="identifier \"app.sakitype.dictation\" and certificate leaf = H\"$fingerprint\"" "$app"
    codesign -dr - "$app"
elif [[ -f "$HOME/Library/Application Support/SakiType/signing-identity" ]]; then
    identity=$(cat "$HOME/Library/Application Support/SakiType/signing-identity")
    [[ "$identity" =~ ^[[:xdigit:]]{40}$ ]]
    codesign --verify -R="identifier \"app.sakitype.dictation\" and certificate leaf = H\"$identity\"" "$app"
else
    codesign --force --sign - --timestamp=none "$app"
fi
codesign --verify --deep --strict --verbose=2 "$app"
ln -s /Applications "$stage/image/Applications"
name="SakiType-$version-arm64.dmg"
hdiutil create -volname "SakiType $version" -srcfolder "$stage/image" -format UDZO -fs HFS+ "$stage/$name"
hdiutil verify "$stage/$name"
mkdir -p "artifacts/$version"
mv "$stage/$name" "artifacts/$version/"
cd "artifacts/$version"
shasum -a 256 "$name" >SHA256SUMS.txt
shasum -a 256 -c SHA256SUMS.txt
