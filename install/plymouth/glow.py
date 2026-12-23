#!/usr/bin/env python3
"""The faint glow about the line on the start and restart screen (install/plymouth/render.qml draws the rest).

    python3 install/plymouth/glow.py <folder>      writes glow-1.png, glow-15.png and glow-2.png there

A tenth at its brightest, an eight-bit screen has only some twenty steps for it, and shows them as rings. So each
colour of each point is rounded up or down by chance (always the same chance), which the eye reads as smooth. For
that the picture is opaque, the glow already on the night: a see-through one loses its green where it is faintest,
and turns violet. It is drawn at each of the three sizes and never scaled: scaling would bring the rings back.
"""
import random, struct, sys, zlib

NIGHT = (0x0B, 0x0F, 0x14)      # Style.bootNight
ACCENT = (0x5A, 0xD7, 0xFF)     # Style.bootAccent
WIDTH, HEIGHT, MOST = 480, 120, 0.10


def png(width, height, rows):
    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(b"".join(b"\0" + r for r in rows), 9)) + chunk(b"IEND", b""))


def glow(scale):
    chance, w, h, rows = random.Random(7), round(WIDTH * scale), round(HEIGHT * scale), []
    for y in range(h):
        row = bytearray()
        for x in range(w):
            r = min(1.0, (((x + 0.5) * 2 / w - 1) ** 2 + ((y + 0.5) * 2 / h - 1) ** 2) ** 0.5)
            fall = 1 - r * r * (3 - 2 * r)
            much = MOST * fall * fall
            row += bytes(int(n + (a - n) * much + chance.random()) if much > 0 else n for n, a in zip(NIGHT, ACCENT))
        rows.append(bytes(row))
    return png(w, h, rows)


for name, scale in (("1", 1), ("15", 1.5), ("2", 2)):
    with open(f"{sys.argv[1]}/glow-{name}.png", "wb") as f:
        f.write(glow(scale))
