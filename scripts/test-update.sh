#!/bin/bash
# Run after package-release.sh, with a release-signed DMG.
set -euo pipefail
cd "$(dirname "$0")/.."
version=$(plutil -extract CFBundleShortVersionString raw resources/Info.plist)
dir="artifacts/$version"
name="SakiType-$version-arm64.dmg"
digest=$(awk -v name="$name" '$2==name {print $1}' "$dir/SHA256SUMS.txt")
[[ "$digest" =~ ^[a-f0-9]{64}$ ]]
mkdir -p .build
clang -Wall -Wextra -Werror -fobjc-arc -Ilibs/host/mac tests/update_install.m libs/host/mac/update_install.m \
    -framework Foundation -o .build/update-install-tests
.build/update-install-tests "$dir/$name" "sha256:$digest" "$version" "$(cat resources/ci-signing.sha1)"
