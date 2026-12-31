#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
tc=.toolchain/live-c3b7430d1
if [[ ! -x "$tc/bin/blood" || ! -f "$tc/pkg/.sha256" || ! -f "$tc/pkg/proto/package.blood" || ! -f "$tc/pkg/snappy/package.blood" || ! -f "$tc/pkg/image/.sha256" ]]; then
    bash scripts/install-toolchain.sh
fi
ln -sfn live-c3b7430d1/bin/blood .toolchain/blood-0.0.28
mkdir -p pkg
for module in abi bsqlite color gpu image motion objc ui verify proto snappy; do
    ditto "$tc/pkg/$module" "pkg/$module"
done
BLOOD_TOOLCHAIN=local .toolchain/blood-0.0.28 --version
