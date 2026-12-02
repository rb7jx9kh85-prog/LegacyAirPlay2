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
link_options=()
if [[ "$sdk_version" == 9.3 && -f "$IOS_SDK/usr/lib/libSystem.B.tbd" ]]; then
    abi_symbols=core/ios6-abi-lookup.txt
    python3 scripts/prepare-ios-stubs.py "$IOS_SDK" build/ios-stubs "$abi_symbols"
    link_options=(-L "$PWD/build/ios-stubs")
    while IFS= read -r symbol; do
        link_options+=(-U "$symbol")
    done < "$abi_symbols"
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
    -framework UIKit -framework Foundation -framework CoreFoundation -framework AudioToolbox -framework Security \
    "${link_options[@]}" -lobjc -lSystem -lc++ -lc++abi -dead_strip -o "$app/LegacyAirPlay2" "${objects[@]}" \
    build/armv7/libraop_sender.a build/armv7/libairplay_crypto.a build/armv7/libed25519.a \
    build/armv7/mbedtls/library/libmbedcrypto.a
cp diagnostic-app/Info.plist "$app/Info.plist"
ldid -Sdiagnostic-app/Entitlements.plist "$app/LegacyAirPlay2"
python3 scripts/draw-icon.py "$app"
