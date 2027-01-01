#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
# Keep network assembly in the executable and direct host calls behind src/host.
if grep -nE '\.Net|provide .*host\.CloudIO' src/package.blood libs/cloud_asr/*.blood; then exit 1; fi
find src -name '*.blood' ! -path 'src/host/*' -exec awk '/host\.[[:alnum:]_]+\./ { print FILENAME ":" FNR; exit 1 }' {} +
find cmd libs src tests -name vendor -prune -o \
    \( -name '*.blood' -o -name '*.m' -o -name '*.c' \) -exec awk 'FNR==801 { print FILENAME " exceeds 800 lines"; exit 1 }' {} +
bash scripts/native.sh
export BLOOD_TOOLCHAIN=local MACOSX_DEPLOYMENT_TARGET=15.0
if [[ ! -x .toolchain/blood-0.0.29 || ! -f pkg/.sha256 || ! -d pkg/ui || ! -f pkg/snappy/package.blood || ! -f pkg/proto/package.blood ]]; then bash scripts/bootstrap.sh; fi
mkdir -p .build
clang -Wall -Wextra -Werror tests/access.c -o .build/access-tests
.build/access-tests
clang -Wall -Wextra -Werror -fobjc-arc tests/voice_config.m -framework Foundation -o .build/voice-config-tests
.build/voice-config-tests
clang -Wall -Wextra -Werror -fobjc-arc -Ilibs/host/mac tests/desktop.m tests/update.m libs/host/mac/{audio,hotkey,paste,menu,permissions,update_install}.m libs/host/mac/settings/*.m \
    -framework AppKit -framework AVFoundation -framework CoreAudio -framework AudioToolbox \
    -framework IOKit -framework UniformTypeIdentifiers -framework Carbon -framework ApplicationServices -o .build/desktop-tests
.build/desktop-tests
clang -Wall -Wextra -Werror -fobjc-arc -Ilibs/host/vendor/include -Ilibs/host/mac -fsyntax-only libs/host/mac/*.m libs/host/mac/settings/*.m
.toolchain/blood-0.0.29 check
SAKITYPE_TEST_BUILD=1 scripts/build.sh
.toolchain/blood-0.0.29 test libs/cloud_asr/*_tests.blood cmd/sakitype/*_tests.blood libs/dsp/*_tests.blood src/hud/*_tests.blood src/dictation/*_tests.blood
app='.build/test/SakiType.app/Contents'
bin="$app/MacOS/SakiType"
test "$(plutil -extract CFBundleIdentifier raw "$app/Info.plist")" = app.sakitype.dictation
for key in CFBundleName CFBundleDisplayName CFBundleExecutable; do
    test "$(plutil -extract "$key" raw "$app/Info.plist")" = SakiType
done
test "$(plutil -extract CFBundleIconFile raw "$app/Info.plist")" = SakiType.icns
cmp resources/SakiType.icns "$app/Resources/SakiType.icns"
for resource in resources/ci-signing.sha1 shaders/hud.metal pkg/ui/mac/{ui_types,shaders}.metal.inc LICENSE THIRD_PARTY_NOTICES.md \
    libs/host/vendor/OpenSSL-LICENSE libs/cloud_asr/VoiceBuddy-LICENSE; do
    cmp "$resource" "$app/Resources/${resource##*/}"
done
symbols=$(nm "$bin")
deps=$(otool -L "$bin")
# Keep the system prompt confined to the user-initiated recovery action.
requests=$(grep -h 'CGRequestListenEventAccess(' libs/host/mac/{,settings/}*.m libs/host/mac/*.h)
manual=$(sed -n '/^- (void)openInputMonitoring:/,/^}/p' libs/host/mac/app.m | grep 'CGRequestListenEventAccess(')
test "$requests" = "$manual"
test ! -e "$app/XPCServices"
if grep -Eq '_SecItem(Add|Update|Delete|CopyMatching)|_OBJC_CLASS_\$_NSXPCConnection' <<<"$symbols"; then exit 1; fi
for sym in cloud_ws_open cloud_ec_shared cloud_encoder; do
    grep -q " T _${sym}$" <<<"$symbols"
done
if grep -E '(_wt_(valid|check|register|open|feed|finish|poll|close)$|__rust_|/opt/homebrew/|/usr/local/)' <<<"$symbols $deps"; then exit 1; fi
grep -q "_AudioConverterFillComplexBuffer" <<<"$symbols"
if grep -Ei 'opus_encode|libopus|ggml|transcribe_shim|hex_asr_shim|CoreML.framework' <<<"$deps $symbols"; then exit 1; fi
if find "$app" -iname '*.gguf' -o -iname '*.mlmodel*' -o -iname '*.onnx' | grep .; then exit 1; fi
echo 'SakiType 离线检查通过'
