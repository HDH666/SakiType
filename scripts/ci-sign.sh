#!/bin/bash
set -euo pipefail
[[ "$GITHUB_ACTIONS" == true && "$RUNNER_ENVIRONMENT" == github-hosted && "$RUNNER_OS" == macOS ]]
[[ "$GITHUB_EVENT_NAME" == push && "$GITHUB_REF" == refs/tags/v* ||
       "$GITHUB_EVENT_NAME" == workflow_dispatch && "$GITHUB_REF" == refs/heads/main ]]
: "${HEX_CLOUD_CI_P12:?缺少 CI 证书}" "${HEX_CLOUD_CI_PASSWORD:?缺少证书密码}"
umask 077
dir=$(mktemp -d "$RUNNER_TEMP/hex-sign.XXXXXX")
trap 'rm -rf "$dir"' EXIT
printf '%s' "$HEX_CLOUD_CI_P12" | /usr/bin/base64 -D > "$dir/ci.p12"
printf '%s\n' "$HEX_CLOUD_CI_PASSWORD" > "$dir/password"
unset HEX_CLOUD_CI_P12 HEX_CLOUD_CI_PASSWORD

# Verify the signing tool before it can access the signing identity.
archive="$dir/rcodesign.tar.gz"
curl --fail --silent --show-error --location --retry 3 --output "$archive" \
    https://github.com/indygreg/apple-platform-rs/releases/download/apple-codesign/0.29.0/apple-codesign-0.29.0-aarch64-apple-darwin.tar.gz
echo "d1a532150adaf90048260d76359261aa716abafc45c53c5dc18845029184334a  $archive" | shasum -a 256 -c -
tar -xzf "$archive" -C "$dir" --strip-components 1
"$dir/rcodesign" sign --timestamp-url none --p12-file "$dir/ci.p12" \
    --p12-password-file "$dir/password" ".build/test/Hex Cloud.app"
