#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
: "${IOS_SDK:?Set IOS_SDK to a locally available armv7 iPhoneOS SDK}"
sdk_version=$(/usr/libexec/PlistBuddy -c 'Print :Version' "$IOS_SDK/SDKSettings.plist")
clang=$(xcrun --find clang)
classic=${IOS_LD:-"$(xcode-select -p)/usr/bin/ld-classic"}
cxx_headers="$(xcrun --sdk macosx --show-sdk-path)/usr/include/c++/v1"
test -x "$classic"
target=armv7-apple-ios6.0
app="build/LegacyAirPlay2.app"
mkdir -p "$app" build/ios-objects
scripts/cross-libraries.sh
link_paths=()
# Some text-stub SDKs omit the public memory routines from libSystem's
# armv7 export list. Keep the original install name and re-exports.
if [[ -f "$IOS_SDK/usr/lib/libSystem.B.tbd" ]]; then
    mkdir -p build/ios-stubs
    python3 - "$IOS_SDK/usr/lib/libSystem.B.tbd" build/ios-stubs/libSystem.tbd <<'PYTHON'
import pathlib
import sys
source = pathlib.Path(sys.argv[1]).read_text()
marker = "symbols:            [ "
symbols = "_memchr, _memcmp, _memcpy, _memmove, _memset, "
if marker not in source:
    raise SystemExit("Unsupported libSystem text-stub layout")
pathlib.Path(sys.argv[2]).write_text(source.replace(marker, marker + symbols, 1))
PYTHON
    link_paths=(-L "$PWD/build/ios-stubs")
fi

flags=(-target "$target" -isysroot "$IOS_SDK" -fobjc-arc -Oz -fvisibility=hidden -Wall -Wextra
    -Wno-unused-parameter -Werror=unguarded-availability -Ivendor/airplay2-sender-cpp/src)
objects=()
for source in diagnostic-app/*.m diagnostic-app/*.mm; do
    object="build/ios-objects/$(basename "$source").o"
    if [[ "$source" == *.mm ]]; then
        "$clang" "${flags[@]}" -nostdinc++ -isystem "$cxx_headers" -std=c++20 -c "$source" -o "$object"
    else
        "$clang" "${flags[@]}" -c "$source" -o "$object"
    fi
    objects+=("$object")
done
"$classic" -arch armv7 -ios_version_min 6.0 -sdk_version "$sdk_version" -syslibroot "$IOS_SDK" \
    -framework UIKit -framework Foundation -framework CoreFoundation -framework AudioToolbox -framework Security -framework CFNetwork \
    "${link_paths[@]}" -lobjc -lSystem -lc++ -lc++abi -dead_strip -o "$app/LegacyAirPlay2" "${objects[@]}" \
    build/armv7/libraop_sender.a build/armv7/libairplay_crypto.a build/armv7/libed25519.a \
    build/armv7/mbedtls/library/libmbedcrypto.a
cp diagnostic-app/Info.plist "$app/Info.plist"
ldid -Sdiagnostic-app/Entitlements.plist "$app/LegacyAirPlay2"
python3 scripts/draw-icon.py "$app"
