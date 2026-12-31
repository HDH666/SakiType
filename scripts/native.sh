#!/bin/bash
# Only libcrypto is external. AudioToolbox supplies Opus on macOS.
set -euo pipefail
cd "$(dirname "$0")/.."
vendor=libs/hex_host/vendor
root=${OPENSSL_PREFIX:-/opt/homebrew/opt/openssl@3}
if [[ ! -r "$root/lib/libcrypto.a" || ! -r "$root/include/openssl/ec.h" || ! -r "$root/LICENSE.txt" ]]; then
    echo '缺少 OpenSSL 3 静态库、头文件或许可，可用 brew install openssl@3 安装' >&2
    exit 1
fi
mkdir -p "$vendor/include"
if [[ ! -f "$vendor/libcrypto.a" || "$root/lib/libcrypto.a" -nt "$vendor/libcrypto.a" ||
      ! -f "$vendor/include/openssl/ec.h" || ! -f "$vendor/.prefix" || "$(cat "$vendor/.prefix")" != "$root" ]]; then
    ditto "$root/include/openssl" "$vendor/include/openssl"
    cp "$root/lib/libcrypto.a" "$vendor/libcrypto.a"
    printf '%s\n' "$root" > "$vendor/.prefix"
fi
cp "$root/LICENSE.txt" "$vendor/OpenSSL-LICENSE"
