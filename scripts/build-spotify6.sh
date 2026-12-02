#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
root="$PWD"
: "${IOS_SDK:?Set IOS_SDK to the locally available iPhoneOS 9.3 SDK}"
sdk=$(cd "$IOS_SDK" && pwd)
sdk_version=$(/usr/libexec/PlistBuddy -c 'Print :Version' "$sdk/SDKSettings.plist")
[[ "$sdk_version" == 9.3 ]] || { echo 'Spotify6 currently requires the iPhoneOS 9.3 SDK.' >&2; exit 1; }
commit=e9d7da7860d2211741434b4e917f8a62eefe5c68
upstream="$root/.toolchain/spotify6"
if [[ ! -d "$upstream/.git" ]]; then
    mkdir -p "$root/.toolchain"
    git clone --no-checkout --filter=blob:none https://github.com/iKiWY/Spotify6.git "$upstream"
fi
if ! git -C "$upstream" cat-file -e "$commit^{commit}"; then git -C "$upstream" fetch --depth 1 origin "$commit"; fi

mkdir -p build
stage=$(mktemp -d "$root/build/spotify6.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT
source="$stage/source"
mkdir -p "$source"
git -C "$upstream" archive "$commit" | tar -xf - -C "$source"
# Use the staged tree as the patch root. Git would otherwise inherit the
# enclosing repository and silently skip patch paths outside the current prefix.
git -C "$source" init --quiet
git -C "$source" apply --unidiff-zero "$root/integrations/spotify6/upstream.patch"
rg -q 'LAOfferOutputPCM\(out,' "$source/music/Spot/MMAudio.m"
rg -q 'LAPresentSpotifyRoutes\(self\)' "$source/music/UI/MMPlayerController.m"
mkdir -p "$stage/theos/sdks"
ln -s "$sdk" "$stage/theos/sdks/iPhoneOS9.3.sdk"
cp -R "$upstream/vendor/mbedtls/download" "$source/vendor/mbedtls/" 2>/dev/null || true
if ! "$source/vendor/mbedtls/fetch.sh" --verify-only; then "$source/vendor/mbedtls/fetch.sh"; fi
THEOS="$stage/theos" "$source/vendor/mbedtls/build.sh"
mbed="$source/vendor/mbedtls/out/ios"
vendor="$root/vendor/airplay2-sender-cpp"
objects="$stage/objects"
app="$stage/Payload/Spotify6.app"
mkdir -p "$objects" "$app"
cp -R "$source/Resources/." "$app/"
cd "$source"

clang=$(xcrun --find clang)
classic=${IOS_LD:-"$(xcode-select -p)/usr/bin/ld-classic"}
cxx_headers="$(xcrun --sdk macosx --show-sdk-path)/usr/include/c++/v1"
flags=(-target armv7-apple-ios6.0 -isysroot "$sdk" -Oz -fvisibility=hidden -ffunction-sections -fdata-sections
    -Werror=unguarded-availability -Wno-deprecated-module-dot-map
    -I"$root/diagnostic-app" -I"$root/integrations/spotify6" -I"$vendor/src" -I"$vendor/third_party/ed25519/src"
    -I"$mbed/include" -include "$mbed/include/mbedtls_ios6_predef.h")
upstream_flags=(-Imusic/App -Imusic/UI -Imusic/Spot -Ivendor/stb -include music/App/MMCompat.h)
cpp_flags=(-nostdinc++ -isystem "$cxx_headers" -std=c++20)
inputs=()
for src in music/App/*.m music/UI/*.m music/Spot/*.m music/Spot/*.c; do
    case "$src" in
        */MMDebug.m) continue ;;
        *.m) language_flags=(-fobjc-arc) ;;
        *) language_flags=(-std=gnu11) ;;
    esac
    obj="$objects/$(basename "$src").o"
    "$clang" "${flags[@]}" "${upstream_flags[@]}" "${language_flags[@]}" -c "$src" -o "$obj"
    inputs+=("$obj")
done
for src in "$root"/diagnostic-app/{Discovery,Player}.mm "$root/integrations/spotify6/LASpotifyRoutes.m" \
    "$vendor"/src/{airplay_crypto,raop_loop,raop_mdns,raop_sender}.cpp "$vendor"/third_party/ed25519/src/*.c; do
    case "$src" in
        */seed.c) continue ;;
        *.mm) language_flags=(-fobjc-arc "${cpp_flags[@]}") ;;
        *.cpp) language_flags=("${cpp_flags[@]}") ;;
        *.m) language_flags=(-fobjc-arc) ;;
        *) language_flags=(-DED25519_NO_SEED) ;;
    esac
    obj="$objects/$(basename "$src").o"
    "$clang" "${flags[@]}" "${language_flags[@]}" -c "$src" -o "$obj"
    inputs+=("$obj")
done

# Keep upstream Spotify6's flat namespace for its legacy Objective-C symbols.
# libc++ ABI symbols missing from the newer text stub fall under the same runtime lookup.
mkdir -p "$stage/stubs"
symbols="$root/core/ios6-abi-lookup.txt"
python3 "$root/scripts/prepare-ios-stubs.py" "$sdk" "$stage/stubs" "$symbols"
lookup=()
while IFS= read -r symbol; do lookup+=(-U "$symbol"); done < "$symbols"
"$classic" -arch armv7 -ios_version_min 6.0 -sdk_version "$sdk_version" -syslibroot "$sdk" \
    -flat_namespace "${lookup[@]}" -L"$stage/stubs" -framework UIKit -framework CoreGraphics -framework Foundation \
    -framework CoreFoundation -framework QuartzCore -framework AVFoundation -framework AudioToolbox \
    -framework Security -framework MediaPlayer -framework SystemConfiguration -framework CFNetwork \
    -lobjc -lSystem -lc++ -lc++abi -ObjC -dead_strip -o "$app/Spotify6" "${inputs[@]}" \
    "$mbed/lib/libmbedtls.a" "$mbed/lib/libmbedx509.a" "$mbed/lib/libmbedcrypto.a"
bundle=com.alpinia.spotify6.airplay
plist=/usr/libexec/PlistBuddy
"$plist" -c "Set :CFBundleIdentifier $bundle" -c 'Set :CFBundleDisplayName Spotify' \
    -c 'Set :CFBundleVersion 1.2.8' -c 'Set :CFBundleShortVersionString 1.2.8' -c 'Add :MinimumOSVersion string 6.0' "$app/Info.plist"
printf '"CFBundleDisplayName" = "Spotify";\n' > "$app/en.lproj/InfoPlist.strings"
cp ent.plist "$stage/entitlements.plist"
"$plist" -c "Set :application-identifier $bundle" -c 'Add :keychain-access-groups array' \
    -c "Add :keychain-access-groups:0 string $bundle" "$stage/entitlements.plist"
ldid -S"$stage/entitlements.plist" "$app/Spotify6"
icon_command=(python3 "$root/scripts/draw-spotify-retro-icon.py" "$app")
if [[ -n "${SPOTIFY_RETRO_ICON:-}" ]]; then icon_command+=("$SPOTIFY_RETRO_ICON"); fi
"${icon_command[@]}"
python3 - "$app" <<'PY'
from pathlib import Path
import plistlib
import sys

app = Path(sys.argv[1])
path = app / "Info.plist"
info = plistlib.loads(path.read_bytes())
original_icons = info["CFBundleIconFiles"]
info["CFBundleIconFiles"] = [f"Retro{filename}" for filename in original_icons]
info["CFBundleIcons"] = {"CFBundlePrimaryIcon": {
    "CFBundleIconFiles": ["RetroIcon"],
    "UIPrerenderedIcon": True,
}}
for filename in original_icons:
    (app / filename).unlink()
path.write_bytes(plistlib.dumps(info))
PY
[[ "$(lipo -archs "$app/Spotify6")" == armv7 ]]
file "$app/Spotify6"
nm "$app/Spotify6" > "$stage/symbols.txt"
rg -q ' _LAOfferOutputPCM$' "$stage/symbols.txt"
rg -Fq '[MMPlayerController openAirPlayRoutes]' "$stage/symbols.txt"
otool -L "$app/Spotify6"
otool -l "$app/Spotify6" | awk '/cmd LC_VERSION_MIN_IPHONEOS/ {p=4} p-->0 {print}'
(cd "$stage" && zip -q -r Spotify6-AirPlay.ipa Payload)
mv "$stage/Spotify6-AirPlay.ipa" "$root/build/Spotify6-AirPlay.ipa"
printf '%s\n' "$root/build/Spotify6-AirPlay.ipa"
