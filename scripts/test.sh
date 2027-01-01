#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
bash scripts/native.sh
export BLOOD_TOOLCHAIN=local MACOSX_DEPLOYMENT_TARGET=15.0
if [[ ! -x .toolchain/blood-0.0.29 || ! -f pkg/.sha256 || ! -d pkg/ui || ! -f pkg/snappy/package.blood || ! -f pkg/proto/package.blood ]]; then bash scripts/bootstrap.sh; fi
mkdir -p .build
clang -Wall -Wextra -Werror tests/access.c -o .build/access-tests
.build/access-tests
clang -Wall -Wextra -Werror -fobjc-arc tests/voice_config.m -framework Foundation -o .build/voice-config-tests
.build/voice-config-tests
clang -Wall -Wextra -Werror -fobjc-arc tests/desktop.m libs/hex_host/mac/{audio_mac,hotkey_mac,paste_mac}.m \
    -framework AppKit -framework AVFoundation -framework CoreAudio -framework AudioToolbox \
    -framework IOKit -framework UniformTypeIdentifiers -framework Carbon -framework ApplicationServices -o .build/desktop-tests
.build/desktop-tests
clang -Wall -Wextra -Werror -fobjc-arc -Ilibs/hex_host/vendor/include -fsyntax-only libs/hex_host/mac/*.m
.toolchain/blood-0.0.29 check
SAKITYPE_TEST_BUILD=1 scripts/build.sh
.toolchain/blood-0.0.29 test libs/voice/*_tests.blood cmd/hex/*_tests.blood libs/hex_dsp/*_tests.blood src/hud/*_tests.blood src/dictation_tests.blood
app='.build/test/SakiType.app/Contents'
bin="$app/MacOS/SakiType"
test "$(plutil -extract CFBundleIdentifier raw "$app/Info.plist")" = app.sakitype.dictation
for key in CFBundleName CFBundleDisplayName CFBundleExecutable; do
    test "$(plutil -extract "$key" raw "$app/Info.plist")" = SakiType
done
test "$(plutil -extract CFBundleIconFile raw "$app/Info.plist")" = SakiType.icns
cmp resources/SakiType.icns "$app/Resources/SakiType.icns"
symbols=$(nm "$bin")
deps=$(otool -L "$bin")
# Keep the system prompt confined to the user-initiated recovery action.
requests=$(grep -h 'CGRequestListenEventAccess(' libs/hex_host/mac/*.{m,h})
manual=$(sed -n '/^- (void)openInputMonitoring:/,/^}/p' libs/hex_host/mac/desktop.m | grep 'CGRequestListenEventAccess(')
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
