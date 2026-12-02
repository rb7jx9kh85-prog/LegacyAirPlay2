"""Draw a small speaker icon without external assets."""
import math
import pathlib
import struct
import sys
import zlib


def chunk(tag, data):
    return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data))


def write_icon(path, size):
    rows = bytearray()
    for j in range(size):
        rows.append(0)
        for i in range(size):
            x, y = (i + 0.5) / size, (j + 0.5) / size
            shade = max(0, 1 - y * 1.2)
            pixel = (int(25 + shade * 52), int(47 + shade * 73), int(84 + shade * 79), 255)
            body = 0.19 < x < 0.32 and 0.42 < y < 0.58
            cone = 0.32 <= x < 0.48 and abs(y - 0.5) < 0.08 + (x - 0.32) * 0.67
            r = math.hypot(x - 0.47, y - 0.5)
            angle = abs(math.atan2(y - 0.5, x - 0.47))
            wave = angle < 0.76 and (0.117 < r < 0.148 or 0.225 < r < 0.257)
            if body or cone or wave:
                pixel = (246, 249, 255, 255)
            rows.extend(pixel)
    header = struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0)
    path.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header)
                     + chunk(b"IDAT", zlib.compress(rows, 9)) + chunk(b"IEND", b""))


def main():
    output = pathlib.Path(sys.argv[1])
    output.mkdir(parents=True, exist_ok=True)
    write_icon(output / "Icon.png", 57)
    write_icon(output / "Icon@2x.png", 114)


if __name__ == "__main__":
    main()
