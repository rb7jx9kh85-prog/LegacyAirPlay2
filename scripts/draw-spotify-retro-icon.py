"""Render the Spotify6 AirPlay icon inspired by Spotify’s 2009 iPhone icon."""

from base64 import b64encode
from pathlib import Path
import subprocess
import sys
import tempfile

DRAWN_ICON = '''<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <defs>
    <linearGradient id="frame" x2="0" y2="1" gradientUnits="objectBoundingBox">
      <stop stop-color="#5c782c"/><stop offset="1" stop-color="#263511"/>
    </linearGradient>
    <linearGradient id="lime" x2="0" y2="1" gradientUnits="objectBoundingBox">
      <stop stop-color="#a0c434"/><stop offset="1" stop-color="#608c1b"/>
    </linearGradient>
    <linearGradient id="glass" x2="0" y2="1" gradientUnits="objectBoundingBox">
      <stop stop-color="#ffffff" stop-opacity=".44"/><stop offset="1" stop-color="#ffffff" stop-opacity=".04"/>
    </linearGradient>
    <linearGradient id="plate" x2="0" y2="1" gradientUnits="objectBoundingBox">
      <stop stop-color="#435038"/><stop offset=".48" stop-color="#303d26"/><stop offset="1" stop-color="#171f13"/>
    </linearGradient>
  </defs>
  <rect width="512" height="512" fill="url(#frame)"/>
  <rect x="21" y="21" width="470" height="470" rx="53" fill="url(#lime)"/>
  <path d="M21 73Q21 21 73 21H439Q491 21 491 73V204Q256 270 21 198Z" fill="url(#glass)"/>
  <g fill="none" stroke-linecap="round">
    <path d="M102 152C213 107 320 119 402 170" stroke="#2b4e10" stroke-width="43"/>
    <path d="M125 225C217 187 306 197 369 234" stroke="#355a12" stroke-width="34"/>
    <path d="M149 287C223 258 286 263 337 294" stroke="#41671b" stroke-width="27"/>
  </g>
  <rect x="21" y="21" width="470" height="470" rx="53" fill="none" stroke="#d9edb3" stroke-opacity=".55" stroke-width="3"/>
  <g id="airplay-badge" transform="translate(357 360)">
    <rect x="0" y="0" width="130" height="126" rx="30" fill="#24341c" stroke="#b8d08a" stroke-width="6"/>
    <path d="M38 77H33Q27 77 27 71V38Q27 32 33 32H97Q103 32 103 38V71Q103 77 97 77H92"
          fill="none" stroke="#edf6dc" stroke-width="7" stroke-linecap="round"/>
    <path d="m65 65 22 30H43z" fill="#edf6dc"/>
  </g>
</svg>'''

ICON_SIZES = {
    "RetroIcon.png": 57,
    "RetroIcon@2x.png": 114,
    "RetroIcon-Small.png": 29,
    "RetroIcon-Small@2x.png": 58,
    "RetroIcon-72.png": 72,
    "RetroIcon-72@2x.png": 144,
    "RetroIcon-Small-50.png": 50,
    "RetroIcon-Small-50@2x.png": 100,
}


def icon_vector(archive_icon, temp):
    if archive_icon is None:
        return DRAWN_ICON

    # Early iOS assets use the CgBI form of PNG. Normalize it before embedding.
    normalized = temp / "spotify-2009.png"
    subprocess.run(
        ["/usr/bin/sips", "-s", "format", "png", str(archive_icon), "--out", str(normalized)],
        check=True, stdout=subprocess.DEVNULL,
    )
    png = b64encode(normalized.read_bytes()).decode("ascii")
    badge = DRAWN_ICON[DRAWN_ICON.index('  <g id="airplay-badge"'):]
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" '
        'width="512" height="512" viewBox="0 0 512 512">\n'
        f'<image width="512" height="512" xlink:href="data:image/png;base64,{png}"/>\n'
        + badge
    )


def main(output, archive_icon=None):
    output.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as temp:
        directory = Path(temp)
        vector = directory / "retro.svg"
        vector.write_text(icon_vector(archive_icon, directory), encoding="utf-8")
        for filename, points in ICON_SIZES.items():
            subprocess.run(
                ["/usr/bin/sips", "-s", "format", "png", "-z", str(points), str(points), str(vector),
                 "--out", str(output / filename)],
                check=True, stdout=subprocess.DEVNULL,
            )


if __name__ == "__main__":
    main(Path(sys.argv[1]), Path(sys.argv[2]) if len(sys.argv) > 2 else None)
