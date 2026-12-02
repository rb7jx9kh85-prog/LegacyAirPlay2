#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
binary=${1:-build/LegacyAirPlay2.app/LegacyAirPlay2}
file "$binary"
[[ "$(lipo -archs "$binary")" == "armv7" ]]
lipo -info "$binary"
otool -hv "$binary"
load=$(otool -l "$binary")
printf '%s\n' "$load" | awk '/cmd LC_VERSION_MIN_IPHONEOS/ {p=3} p-->0 { print }'
printf '%s\n' "$load" | awk '/cmd LC_VERSION_MIN_IPHONEOS/ { found=1; next } found && $1=="version" { if ($2 != "6.0") exit 1; ok=1; found=0 } END { if (!ok) exit 1 }'
otool -L "$binary"
otool -L "$binary" | awk 'NR>1 {print $1}' | while IFS= read -r library; do
    case "$library" in
        /System/Library/Frameworks/UIKit.framework/UIKit|/System/Library/Frameworks/Foundation.framework/Foundation|/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation|/System/Library/Frameworks/AudioToolbox.framework/AudioToolbox|/System/Library/Frameworks/Security.framework/Security|/System/Library/Frameworks/CFNetwork.framework/CFNetwork|/usr/lib/libobjc.A.dylib|/usr/lib/libSystem.B.dylib|/usr/lib/libc++.1.dylib|/usr/lib/libc++abi.dylib) ;;
        *) printf 'Unexpected library %s\n' "$library" >&2; exit 1 ;;
    esac
done
if nm -u "$binary" | rg '(_clock_gettime|_getentropy|_arc4random_buf|bad_function_callD|__libcpp_verbose_abort)'; then
    echo 'Known-unavailable or unaudited import' >&2
    exit 1
fi
