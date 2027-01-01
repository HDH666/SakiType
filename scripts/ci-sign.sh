#!/bin/bash
set -euo pipefail
[[ "$GITHUB_ACTIONS" == true && "$RUNNER_ENVIRONMENT" == github-hosted && "$RUNNER_OS" == macOS ]]
[[ "$GITHUB_EVENT_NAME" != pull_request && ( "$GITHUB_REF" == refs/heads/main || "$GITHUB_REF" == refs/tags/v* ) ]]
: "${HEX_CLOUD_CI_P12:?缺少 CI 证书}" "${HEX_CLOUD_CI_PASSWORD:?缺少证书密码}"
umask 077
dir=$(mktemp -d "$RUNNER_TEMP/hex-sign.XXXXXX")
kc="$dir/sign.keychain-db"
cleanup() {
    security delete-keychain "$kc" >/dev/null 2>&1 || true
    rm -rf "$dir"
}
trap cleanup EXIT
printf '%s' "$HEX_CLOUD_CI_P12" | /usr/bin/base64 -D > "$dir/ci.p12"
unset HEX_CLOUD_CI_P12
pw=$(openssl rand -hex 32)
echo "::add-mask::$pw"
security create-keychain -p "$pw" "$kc"
security unlock-keychain -p "$pw" "$kc"
security import "$dir/ci.p12" -k "$kc" -P "$HEX_CLOUD_CI_PASSWORD" -T /usr/bin/codesign
unset HEX_CLOUD_CI_PASSWORD
security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$pw" "$kc" >/dev/null
fingerprint=$(cat resources/ci-signing.sha1)
[[ "$fingerprint" =~ ^[A-F0-9]{40}$ ]]
codesign --force --keychain "$kc" --sign "$fingerprint" --timestamp=none ".build/test/Hex Cloud.app"
