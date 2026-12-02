#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
base=${1:-https://rb7jx9kh85-prog.github.io/LegacyAirPlay2/}
[[ "$base" == https://* ]]
base=${base%/}
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
mkdir -p "$scratch/debs" "$scratch/depictions"
fetch=(curl --fail --silent --show-error --location --proto '=https' --tlsv1.2 --tls-max 1.2 --http1.1 --path-as-is --max-time 18)
for name in index.html CydiaIcon.png Packages Packages.gz Packages.bz2 Release Release.gpg SHA256SUMS archive-keyring.gpg depictions/diagnostic.html; do
    "${fetch[@]}" "$base/$name" -o "$scratch/$name"
    "${fetch[@]}" "$base/./$name" -o "$scratch/alternate"
    cmp "$scratch/$name" "$scratch/alternate"
done
filename=$(sed -n 's/^Filename: //p' "$scratch/Packages")
[[ "$filename" =~ ^debs/com\.alpinia\.legacyairplay2_[0-9a-z.+~-]+_iphoneos-arm\.deb$ ]]
"${fetch[@]}" "$base/$filename" -o "$scratch/$filename"
"${fetch[@]}" "$base/./$filename" -o "$scratch/alternate"
cmp "$scratch/$filename" "$scratch/alternate"
cmp build/repo/archive-keyring.gpg "$scratch/archive-keyring.gpg"
gpgv --keyring "$PWD/build/repo/archive-keyring.gpg" "$scratch/Release.gpg" "$scratch/Release"
python3 scripts/verify-repo.py "$scratch"
cmp "build/repo/$filename" "$scratch/$filename"
