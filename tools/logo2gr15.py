#!/usr/bin/env python3
"""Convert a wide logo to a strip of Atari four-colour graphics.

    logo2gr15.py logo.png out.gr15 [preview.png]

The logo's own shape is taken from the PNG's transparency: where it is
opaque there is logo, where it is transparent there is none.

The output is LINES rows of 40 bytes for ANTIC mode E (160 pixels a row,
two bits a pixel): 0 where there is no logo, 3 where a pixel is fully
covered by it, 1 and 2 where it is partly covered. Shown as three
brightnesses of one colour, the in-between values smooth the edges.
"""
import sys
from PIL import Image

WIDTH = 160           # pixels a row
LINES = 48            # rows in the strip
MARGIN = 4            # empty pixels left and right
PIXEL_ASPECT = 1.714  # a mode E pixel is this much wider than it is tall


def main():
    args = sys.argv[1:]
    if len(args) not in (2, 3):
        sys.exit(__doc__)
    cover = Image.open(args[0]).convert("RGBA").getchannel("A")
    cover = cover.crop(cover.getbbox())

    w = WIDTH - 2 * MARGIN
    h = round(w * PIXEL_ASPECT * cover.height / cover.width)
    if h > LINES:
        sys.exit(f"logo needs {h} rows, the strip has {LINES}")
    cover = cover.resize((w, h), Image.LANCZOS)
    strip = Image.new("L", (WIDTH, LINES), 0)
    strip.paste(cover, (MARGIN, (LINES - h) // 2))

    px = strip.load()
    out = bytearray()
    for y in range(LINES):
        for x0 in range(0, WIDTH, 4):
            b = 0
            for x in range(x0, x0 + 4):
                b = b << 2 | min(3, (px[x, y] + 42) // 85)
            out.append(b)
    with open(args[1], "wb") as f:
        f.write(out)

    if len(args) == 3:
        grey = strip.point(lambda v: min(3, (v + 42) // 85) * 85)
        grey.resize((WIDTH * 4, round(LINES * 4 / PIXEL_ASPECT * 2))).save(args[2])
    print(f"wrote {args[1]}: {WIDTH}x{LINES}, logo {w}x{h}")


if __name__ == "__main__":
    main()
