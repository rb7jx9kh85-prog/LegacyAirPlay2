"""Check package metadata, path, compressed indices and Release hashes."""
import bz2
import gzip
import hashlib
from pathlib import Path
import re
import subprocess
import sys


def verify(root):
    index = (root / "Packages").read_bytes()
    assert gzip.decompress((root / "Packages.gz").read_bytes()) == index
    assert bz2.decompress((root / "Packages.bz2").read_bytes()) == index
    fields = dict(line.split(": ", 1) for line in index.decode().splitlines() if line)
    path = fields["Filename"]
    assert re.fullmatch(r"debs/[a-zA-Z0-9._~+-]+\.deb", path)
    package = root / path
    payload = package.read_bytes()
    assert int(fields["Size"]) == len(payload)
    manifest = (root / "SHA256SUMS").read_text().split()
    assert manifest == [fields["SHA256"], path]
    for name, algorithm in (("MD5sum", "md5"), ("SHA1", "sha1"), ("SHA256", "sha256")):
        assert hashlib.new(algorithm, payload).hexdigest() == fields[name]
    for name in ("Package", "Version", "Architecture"):
        actual = subprocess.check_output(["dpkg-deb", "-f", package, name], text=True).strip()
        assert fields[name] == actual
    seen = {}
    for line in (root / "Release").read_text().splitlines():
        if line in ("MD5Sum:", "SHA1:", "SHA256:"):
            algo = line[:-1].lower().removesuffix("sum")
            seen[algo] = set()
        elif line.startswith(" "):
            checksum, size, filename = line.split()
            assert filename in {"Packages", "Packages.gz", "Packages.bz2"}
            data = (root / filename).read_bytes()
            assert len(data) == int(size)
            assert hashlib.new(algo, data).hexdigest() == checksum
            seen[algo].add(filename)
    assert set(seen) == {"md5", "sha1", "sha256"}
    assert all(len(files) == 3 for files in seen.values())
    assert (root / "CydiaIcon.png").is_file()


if __name__ == "__main__":
    verify(Path(sys.argv[1]))
    print("APT indices and package hashes verified")
