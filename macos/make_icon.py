#!/usr/bin/env python3
"""Generate a clean macOS app icon (1024x1024 master PNG)."""
import math
import sys
from PIL import Image, ImageDraw


def rounded_rect_mask(size: int, inset: int, radius: int) -> Image.Image:
    mask = Image.new("L", (size, size), 0)
    d = ImageDraw.Draw(mask)
    d.rounded_rectangle(
        [inset, inset, size - 1 - inset, size - 1 - inset],
        radius=radius,
        fill=255,
    )
    return mask


def main(out_path: str) -> None:
    S = 1024
    scale = 4
    W = S * scale

    # Squircle-style rounded background with vertical gradient (deep blue -> teal).
    bg = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    grad = Image.new("RGBA", (W, W))
    gp = grad.load()
    top = (30, 64, 175)
    bot = (13, 148, 136)
    for y in range(W):
        t = y / (W - 1)
        r = int(top[0] * (1 - t) + bot[0] * t)
        g = int(top[1] * (1 - t) + bot[1] * t)
        b = int(top[2] * (1 - t) + bot[2] * t)
        for x in range(0, W, 16):
            for dx in range(min(16, W - x)):
                gp[x + dx, y] = (r, g, b, 255)
    mask = rounded_rect_mask(W, int(0.06 * W), int(0.22 * W))
    bg.paste(grad, (0, 0), mask)

    layer = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)

    def s(v: float) -> int:
        return int(v * scale)

    # Soft shadow under cards
    d.rounded_rectangle(
        [s(178), s(226), s(572), s(856)],
        radius=s(44),
        fill=(0, 0, 0, 60),
    )
    # Left PDF card (white sheet with folded corner)
    d.polygon(
        [(s(172), s(184)), (s(460), s(184)), (s(562), s(286)), (s(562), s(814)),
         (s(172), s(814))],
        fill=(255, 255, 255, 255),
    )
    d.polygon(
        [(s(460), s(184)), (s(460), s(286)), (s(562), s(286))],
        fill=(219, 234, 254, 255),
    )
    # Red PDF band
    d.rounded_rectangle([s(206), s(608), s(528), s(742)], radius=s(20), fill=(220, 38, 38, 255))
    # Red stylized PDF mark (three lines evoking PDF)
    for yy in (640, 674, 708):
        d.rounded_rectangle([s(236), s(yy), s(498), s(yy + 16)], radius=s(8), fill=(255, 255, 255, 255))
    # Text lines on PDF card
    for i, w in enumerate((260, 230, 250)):
        yy = 330 + i * 72
        d.rounded_rectangle([s(214), s(yy), s(214 + w), s(yy + 22)], radius=s(11), fill=(148, 163, 184, 255))

    # Arrow badge bridging PDF -> Excel
    cx, cy, r = s(540), s(500), s(74)
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(255, 255, 255, 255))
    d.line([s(504), s(500), s(576), s(500)], fill=(13, 148, 136, 255), width=s(18))
    d.polygon([(s(556), s(474)), (s(588), s(500)), (s(556), s(526))], fill=(13, 148, 136, 255))

    # Right Excel sheet (green)
    d.polygon(
        [(s(506), s(280)), (s(768), s(280)), (s(864), s(376)), (s(864), s(900)),
         (s(506), s(900))],
        fill=(21, 128, 61, 255),
    )
    d.polygon(
        [(s(768), s(280)), (s(768), s(376)), (s(864), s(376))],
        fill=(134, 239, 172, 255),
    )
    # Grid inside Excel sheet
    gx0, gy0, gx1, gy1 = s(548), s(430), s(822), s(836)
    cols, rows = 3, 5
    cw = (gx1 - gx0) / cols
    rh = (gy1 - gy0) / rows
    d.rectangle([gx0, gy0, gx1, gy1], fill=(240, 253, 244, 255))
    # Highlight header row green tint
    d.rectangle([gx0, gy0, gx1, gy0 + rh], fill=(187, 247, 208, 255))
    for c in range(1, cols):
        x = int(gx0 + c * cw)
        d.line([(x, gy0), (x, gy1)], fill=(74, 222, 128, 255), width=s(4))
    for r_i in range(1, rows):
        y = int(gy0 + r_i * rh)
        d.line([(gx0, y), (gx1, y)], fill=(74, 222, 128, 255), width=s(4))
    d.rectangle([gx0, gy0, gx1, gy1], outline=(21, 128, 61, 255), width=s(6))

    combined = Image.alpha_composite(bg, layer)
    combined = combined.resize((S, S), Image.Resampling.LANCZOS)
    combined.save(out_path, "PNG")


if __name__ == "__main__":
    main(sys.argv[1])
