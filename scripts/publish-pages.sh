#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
root="$PWD"
: "${PAGES_REPOSITORY:?Set PAGES_REPOSITORY to the authorized Git remote}"
python3 scripts/verify-repo.py build/repo
gpgv --keyring "$root/build/repo/archive-keyring.gpg" build/repo/Release.gpg build/repo/Release
site=$(mktemp -d)
trap 'rm -rf "$site"' EXIT
git clone --quiet --single-branch --branch gh-pages "$PAGES_REPOSITORY" "$site"
rsync -a --delete --exclude=.git/ build/repo/ "$site/"
git -C "$site"     -c "user.name=$(git config user.name)"     -c "user.email=$(git config user.email)"     add -A
if git -C "$site" diff --cached --quiet; then
    exit 0
fi
git -C "$site"     -c "user.name=$(git config user.name)"     -c "user.email=$(git config user.email)"     commit -m "Publish the verified LegacyAirPlay 2 archive"
git -C "$site" push origin gh-pages
