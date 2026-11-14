#!/usr/bin/env python3
"""Build BetterUI's original Smooth/Soft/Dim textures; no source images or dependencies.

This generator and its output are covered by BetterUI's LICENSE (Beer-Ware).
Run from any directory; --variant all --check verifies all assets without writing.
"""

import argparse
import math
from pathlib import Path
import struct


WIDTH = 256
HEIGHT = 32
OUTPUT = Path(__file__).resolve().parent.parent / "Smooth.tga"
OUTPUTS = {"smooth": OUTPUT, "soft": OUTPUT.with_name("Soft.tga"), "dim": OUTPUT.with_name("Dim.tga")}


def build_texture(variant="smooth"):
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
        if variant == "smooth":
            luminance = 0.87 - 0.32 * falloff + 0.08 * highlight
        elif variant == "soft":
            luminance = 0.85 - 0.15 * falloff + 0.015 * highlight
        elif variant == "dim":
            luminance = 0.62 - 0.14 * falloff + 0.01 * highlight
        else:
            raise ValueError(f"Unknown variant: {variant}")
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
    parser.add_argument("--variant", choices=(*OUTPUTS, "all"), default="smooth")
    args = parser.parse_args()
    variants = OUTPUTS if args.variant == "all" else (args.variant,)
    for variant in variants:
        output, data = OUTPUTS[variant], build_texture(variant)
        validate(data)
        if args.check:
            if output.read_bytes() != data:
                raise SystemExit(f"{output.name} does not match the original generator")
            print(f"PASS original {output.name}: reproducible, 256x32 BGRA, opaque neutral gradient, uniform horizontal rows")
        else:
            output.write_bytes(data)
            print(f"Generated original {output.name}: {WIDTH}x{HEIGHT}, {len(data)} bytes")


if __name__ == "__main__":
    main()
