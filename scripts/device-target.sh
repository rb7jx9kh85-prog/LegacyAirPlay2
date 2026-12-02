#!/bin/bash
set -euo pipefail
targets=()
while IFS= read -r id; do
    [[ -n "$id" ]] || continue
    product=$(ideviceinfo -u "$id" -k ProductType 2>/dev/null) || continue
    version=$(ideviceinfo -u "$id" -k ProductVersion 2>/dev/null) || continue
    if [[ "$product" == iPhone4,1 && "$version" == 6.1.3 ]]; then targets+=("$id"); fi
done < <(idevice_id -l)
if [[ "${#targets[@]}" != 1 ]]; then
    echo "Exactly one USB-connected iPhone4,1 running 6.1.3 is required." >&2
    exit 1
fi
printf '%s\n' "${targets[0]}"
