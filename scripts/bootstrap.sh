#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
tc=.toolchain/live-e81cbcb1b
bash scripts/install-toolchain.sh
ln -sfn live-e81cbcb1b/bin/blood .toolchain/blood-0.0.29
# The installer already selected and verified the complete package snapshot.
# Stage it as a unit so old files cannot leak into a new compiler version.
stage=$(mktemp -d .toolchain/bootstrap.XXXXXX)
ditto "$tc/pkg" "$stage/pkg"
if [[ -e pkg || -L pkg ]]; then mv pkg "$stage/previous"; fi
if ! mv "$stage/pkg" pkg; then
    if [[ -d "$stage/previous" ]]; then mv "$stage/previous" pkg; fi
    exit 1
fi
rm -rf "$stage"
BLOOD_TOOLCHAIN=local .toolchain/blood-0.0.29 --version
