#!/usr/bin/env python3
"""Build BetterUI's original Smooth.tga; no source images or dependencies.

This generator and its output are covered by BetterUI's LICENSE (Beer-Ware).
Run from any directory; --check verifies the checked-in asset without writing.
"""

import argparse
import math
from pathlib import Path
import struct


WIDTH = 256
HEIGHT = 32
OUTPUT = Path(__file__).resolve().parent.parent / "Smooth.tga"


def build_texture():
    # Uncompressed true-color TGA, 32-bit BGRA, 8-bit alpha, top-left origin.
    header = struct.pack(
        "<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, WIDTH, HEIGHT, 32, 0x28
    )
    pixels = bytearray()
    for row in range(HEIGHT):
        y = row / (HEIGHT - 1)
        # A smooth falloff with a broad upper highlight. No horizontal bevel
        # or end padding: short/low-percent status fills retain uniform width.
        falloff = y * y * (3.0 - 2.0 * y)
        highlight = math.exp(-((y - 0.18) / 0.20) ** 2)
        luminance = 0.87 - 0.32 * falloff + 0.08 * highlight
        gray = max(0, min(255, int(luminance * 255 + 0.5)))
        pixels.extend(bytes((gray, gray, gray, 255)) * WIDTH)
    return header + pixels


def validate(data):
    assert len(data) == 18 + WIDTH * HEIGHT * 4
    assert data[2] == 2 and data[16:18] == bytes((32, 0x28))
    for row in range(HEIGHT):
        start = 18 + row * WIDTH * 4
        pixel = data[start:start + 4]
        assert pixel[0] == pixel[1] == pixel[2] and pixel[3] == 255
        assert data[start:start + WIDTH * 4] == pixel * WIDTH


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    data = build_texture()
    validate(data)
    if args.check:
        if OUTPUT.read_bytes() != data:
            raise SystemExit("Smooth.tga does not match the original generator")
        print("PASS original Smooth.tga: reproducible, 256x32 BGRA, opaque neutral gradient, uniform horizontal rows")
    else:
        OUTPUT.write_bytes(data)
        print(f"Generated original {OUTPUT.name}: {WIDTH}x{HEIGHT}, {len(data)} bytes")


if __name__ == "__main__":
    main()
