#!/bin/bash
# Only static archives go into the final link. Avoid a Homebrew runtime dependency.
set -euo pipefail
cd "$(dirname "$0")/.."
vendor=libs/hex_host/vendor
mkdir -p "$vendor/include"
for package in opus openssl@3; do
    case "$package" in
        opus) lib=opus; headers=opus; root=${OPUS_PREFIX:-/opt/homebrew/opt/opus} ;;
        *) lib=crypto; headers=openssl; root=${OPENSSL_PREFIX:-/opt/homebrew/opt/openssl@3} ;;
    esac
    if [[ ! -r "$root/lib/lib$lib.a" || ! -d "$root/include/$headers" ]]; then
        echo "缺少 $package 静态库或头文件，可用 brew install $package 安装" >&2
        exit 1
    fi
    if [[ ! -f "$vendor/lib$lib.a" || "$root/lib/lib$lib.a" -nt "$vendor/lib$lib.a" || ! -d "$vendor/include/$headers" ]]; then
        ditto "$root/include/$headers" "$vendor/include/$headers"
        cp "$root/lib/lib$lib.a" "$vendor/lib$lib.a"
    fi
done
cp "${OPUS_PREFIX:-/opt/homebrew/opt/opus}/COPYING" "$vendor/Opus-LICENSE"
cp "${OPENSSL_PREFIX:-/opt/homebrew/opt/openssl@3}/LICENSE.txt" "$vendor/OpenSSL-LICENSE"
