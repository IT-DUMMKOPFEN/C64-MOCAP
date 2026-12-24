#!/usr/bin/env python3
"""Draw the C64-MOCAP icon (same style as the other IT-Dummkopfen C64 tools:
C64 colours, black screen with white block pixels) and save all icon files."""

from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
BLUE = (0x35, 0x28, 0x79)
LIGHT_BLUE = (0x6C, 0x5E, 0xB5)

# 16 x 12 block picture (4:3): a dancing bones figure
ART = [
    "................",
    ".......##.......",
    ".##....##.......",
    "..##............",
    "...#########....",
    "......####.##...",
    "......####..##..",
    ".....##..##.....",
    "....##....##....",
    "...##......##...",
    "..###......###..",
    "................",
]


def draw(size: int = 1024) -> Image.Image:
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    r = size // 6
    d.rounded_rectangle([0, 0, size - 1, size - 1], radius=r, fill=LIGHT_BLUE)
    m = size // 14
    d.rounded_rectangle([m, m, size - 1 - m, size - 1 - m], radius=r - m // 2, fill=BLUE)
    # black 4:3 screen
    sw = int(size * 0.70)
    sh = sw * 3 // 4
    sx = (size - sw) // 2
    sy = (size - sh) // 2 - size // 30
    d.rectangle([sx, sy, sx + sw, sy + sh], fill=(0, 0, 0))
    cw = sw / 16
    ch = sh / 12
    for y, row in enumerate(ART):
        for x, c in enumerate(row):
            if c == "#":
                d.rectangle([sx + x * cw, sy + y * ch, sx + (x + 1) * cw - 1, sy + (y + 1) * ch - 1],
                            fill=(255, 255, 255))
    # light-blue bar under the screen (like the C64 label strip)
    by = sy + sh + size // 22
    d.rectangle([sx, by, sx + sw, by + size // 28], fill=LIGHT_BLUE)
    return img


def main() -> None:
    img = draw()
    build = ROOT / "build"
    icons = build / "icons"
    icons.mkdir(parents=True, exist_ok=True)
    for n in (16, 32, 48, 64, 128, 256, 512):
        img.resize((n, n), Image.LANCZOS).save(icons / f"{n}x{n}.png")
    img.save(build / "icon.ico", sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])
    img.save(build / "icon.icns")
    img.resize((256, 256), Image.LANCZOS).save(ROOT / "src" / "logo.png")
    img.resize((256, 256), Image.LANCZOS).save(ROOT / "logo.png")
    print("icons written")


if __name__ == "__main__":
    main()
