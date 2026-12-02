"""Prepare local linker stubs for an iOS 9.3 text SDK targeting iOS 6."""

from pathlib import Path
import re
import sys


sdk, output, abi_symbols = map(Path, sys.argv[1:])
output.mkdir(parents=True, exist_ok=True)
system_stub = sdk / "usr/lib/libSystem.B.tbd"
marker = "symbols:            [ "
system = system_stub.read_text()
if marker not in system:
    raise SystemExit("Unsupported libSystem text-stub layout")
c_routines = "_memchr, _memcmp, _memcpy, _memmove, _memset, _strchr, _strcmp, "
(output / "libSystem.tbd").write_text(system.replace(marker, marker + c_routines, 1))

# The legacy runtime exposes these C++ symbols in the global namespace.
# The newer SDK assigns them to libc++abi, where iOS 6 cannot bind them.
abi = (sdk / "usr/lib/libc++abi.tbd").read_text()
for symbol in abi_symbols.read_text().splitlines():
    abi, count = re.subn(r"\s+" + re.escape(symbol) + r"\s*,", "", abi)
    if count == 0:
        raise SystemExit(f"Missing expected symbol in the iOS 9.3 stub: {symbol}")
(output / "libc++abi.tbd").write_text(abi)
