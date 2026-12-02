#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
app=build/LegacyAirPlay2.app
scripts/validate-binary.sh "$app/LegacyAirPlay2"
stage=$(mktemp -d "$PWD/build/package.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT
mkdir -p "$stage/DEBIAN" "$stage/Applications" "$stage/usr/share/doc/com.alpinia.legacyairplay2" build/debs
cp -R "$app" "$stage/Applications/"
cp control "$stage/DEBIAN/control"
docs="$stage/usr/share/doc/com.alpinia.legacyairplay2"
cp LICENSE THIRD_PARTY_NOTICES.md "$docs/"
cp vendor/airplay2-sender-cpp/NOTICE "$docs/sender-NOTICE"
cp vendor/airplay2-sender-cpp/third_party/ed25519/LICENSE.txt "$docs/ed25519-LICENSE"
cp .toolchain/mbedtls/LICENSE "$docs/mbedtls-LICENSE"
chmod 755 "$stage" "$stage/DEBIAN"
find "$stage" -type d -exec chmod 755 {} +
find "$stage" -type f -exec chmod 644 {} +
chmod 755 "$stage/Applications/LegacyAirPlay2.app/LegacyAirPlay2"
install -m 755 packaging/postinst packaging/postrm "$stage/DEBIAN/"
(
    cd "$stage"
    find Applications usr -type f | LC_ALL=C sort | while IFS= read -r path; do
        printf '%s  %s\n' "$(md5 -q "$path")" "$path"
    done > DEBIAN/md5sums
)
version=$(sed -n 's/^Version: //p' control)
output="build/debs/com.alpinia.legacyairplay2_${version}_iphoneos-arm.deb"
dpkg-deb --root-owner-group --no-uniform-compression -Zgzip --build "$stage" "$output"
ar -t "$output" | diff - <(printf '%s\n' debian-binary control.tar.gz data.tar.gz)
dpkg-deb --info "$output"
dpkg-deb --contents "$output"
