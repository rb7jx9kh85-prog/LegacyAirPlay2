#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
version=$(sed -n 's/^Version: //p' control)
filename="com.alpinia.legacyairplay2_${version}_iphoneos-arm.deb"
package="$PWD/build/debs/$filename"
[[ -f "$package" ]]
[[ "$(dpkg-deb -f "$package" Version)" == "$version" ]]
[[ "$(dpkg-deb -f "$package" Architecture)" == iphoneos-arm ]]
mkdir -p build
site=$(mktemp -d "$PWD/build/site.XXXXXXXX")
trap 'rm -rf "$site"' EXIT
mkdir -p "$site/debs"
cp -R distribution/. "$site/"
display_version=$(printf '%s' "$version" | tr '~' '-')
sed -i '' -e "s|@DISPLAY_VERSION@|$display_version|g" -e "s|@DEB_FILENAME@|$filename|g" "$site/index.html"
: > "$site/.nojekyll"
cp build/LegacyAirPlay2.app/Icon.png "$site/CydiaIcon.png"
cp "$package" "$site/debs/$filename"
(
    cd "$site"
    shasum -a 256 "debs/$filename" > SHA256SUMS
    {
        dpkg-deb -f "debs/$filename"
        printf 'Filename: debs/%s\n' "$filename"
        printf 'Size: %s\n' "$(wc -c < "debs/$filename" | tr -d ' ')"
        printf 'MD5sum: %s\n' "$(md5 -q "debs/$filename")"
        printf 'SHA1: %s\n' "$(shasum "debs/$filename" | cut -d ' ' -f 1)"
        printf 'SHA256: %s\n\n' "$(cut -d ' ' -f 1 SHA256SUMS)"
    } > Packages
    gzip -n -c Packages > Packages.gz
    bzip2 -c Packages > Packages.bz2
    {
        printf 'Origin: LegacyAirPlay 2\nLabel: LegacyAirPlay 2\nSuite: experimental\nCodename: ios6\n'
        printf 'Architectures: iphoneos-arm\nComponents: main\nDescription: Experimental diagnostic sender\n'
        printf 'Date: %s\n' "$(LC_ALL=C date -u '+%a, %d %b %Y %H:%M:%S UTC')"
        for algo in MD5Sum SHA1 SHA256; do
            printf '%s:\n' "$algo"
            for file in Packages Packages.gz Packages.bz2; do
                case "$algo" in
                    MD5Sum) digest=$(md5 -q "$file") ;;
                    SHA1) digest=$(shasum "$file" | cut -d ' ' -f 1) ;;
                    SHA256) digest=$(shasum -a 256 "$file" | cut -d ' ' -f 1) ;;
                esac
                printf ' %s %s %s\n' "$digest" "$(wc -c < "$file" | tr -d ' ')" "$file"
            done
        done
    } > Release
    if [[ -n "${APT_SIGNING_KEY:-}" ]]; then
        gpg --batch --yes --local-user "$APT_SIGNING_KEY" --digest-algo SHA256 --detach-sign -o Release.gpg Release
        gpg --batch --export "$APT_SIGNING_KEY" > archive-keyring.gpg
    fi
)
python3 scripts/verify-repo.py "$site"
mkdir -p build/repo
python3 - "$site" build/repo <<'PYTHON'
from pathlib import Path
from shutil import copytree, rmtree
from sys import argv
source, destination = map(Path, argv[1:])
rmtree(destination)
copytree(source, destination)
PYTHON
