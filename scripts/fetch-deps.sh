#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
commit=82e69999f91126589a28b70dd75b69fbcabe2711
source_dir="$PWD/.toolchain/mbedtls"
mkdir -p "$PWD/.toolchain"
if [[ ! -e "$source_dir/.git" ]]; then
    git clone --filter=blob:none --no-checkout https://github.com/Mbed-TLS/mbedtls.git "$source_dir"
fi
if [[ "$(git -C "$source_dir" rev-parse HEAD)" != "$commit" ]]; then
    git -C "$source_dir" fetch --depth 1 origin "$commit"
    git -C "$source_dir" checkout --detach "$commit"
fi
git -C "$source_dir" submodule update --init --depth 1
