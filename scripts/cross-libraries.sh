#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
: "${IOS_SDK:?Set IOS_SDK to a locally available armv7 iPhoneOS SDK}"
test -f "$IOS_SDK/SDKSettings.plist"
host_sdk=$(xcrun --sdk macosx --show-sdk-path)
cpp_headers="$host_sdk/usr/include/c++/v1"
cc=$(xcrun --find clang)
cxx=$(xcrun --find clang++)
cmake -S vendor/airplay2-sender-cpp -B build/armv7 \
    -DCMAKE_BUILD_TYPE=MinSizeRel \
    -DCMAKE_SYSTEM_NAME=Generic \
    -DCMAKE_C_COMPILER="$cc" -DCMAKE_CXX_COMPILER="$cxx" \
    -DCMAKE_TRY_COMPILE_TARGET_TYPE=STATIC_LIBRARY \
    -DCMAKE_C_COMPILER_TARGET=armv7-apple-ios6.0 \
    -DCMAKE_CXX_COMPILER_TARGET=armv7-apple-ios6.0 \
    -DCMAKE_SYSROOT="$IOS_SDK" \
    '-DCMAKE_C_FLAGS=-fvisibility=hidden -ffunction-sections -fdata-sections -Werror=unguarded-availability' \
    "-DCMAKE_CXX_FLAGS=-nostdinc++ -isystem \"$cpp_headers\" -fvisibility=hidden -ffunction-sections -fdata-sections -Werror=unguarded-availability" \
    -DAIRPLAY_BUILD_TESTS=OFF -DAIRPLAY_BUILD_EXAMPLE=OFF
cmake --build build/armv7 --parallel 6 --target raop_sender
