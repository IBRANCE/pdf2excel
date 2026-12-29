#!/usr/bin/env python3
"""Generate a multi-format converter macOS icon (1024x1024 PNG)."""
import sys
from PIL import Image, ImageDraw


def rounded_rect_mask(size: int, inset: int, radius: int) -> Image.Image:
    mask = Image.new("L", (size, size), 0)
    d = ImageDraw.Draw(mask)
    d.rounded_rectangle([inset, inset, size - inset, size - inset], radius=radius, fill=255)
    return mask


def main(out_path: str) -> None:
    S = 1024
    scale = 3
    W = S * scale
    bg = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    grad = Image.new("RGBA", (W, W))
    gp = grad.load()
    top = (37, 99, 235)
    bot = (79, 70, 229)
    for y in range(W):
        t = y / (W - 1)
        r = int(top[0] * (1 - t) + bot[0] * t)
        g = int(top[1] * (1 - t) + bot[1] * t)
        b = int(top[2] * (1 - t) + bot[2] * t)
        for x in range(W):
            gp[x, y] = (r, g, b, 255)
    mask = rounded_rect_mask(W, int(0.06 * W), int(0.22 * W))
    bg.paste(grad, (0, 0), mask)

    layer = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    def s(v): return int(v * scale)

    # Back card (blue doc)
    d.rounded_rectangle([s(180), s(190), s(560), s(770)], radius=s(36), fill=(191, 219, 254, 255))
    # Left red sheet
    d.rounded_rectangle([s(230), s(250), s(570), s(830)], radius=s(36), fill=(248, 113, 113, 255))
    for i in range(4):
        yy = 330 + i * 90
        d.rounded_rectangle([s(280), s(yy), s(500), s(yy + 26)], radius=s(12), fill=(255, 255, 255, 220))
    # Right green sheet (spreadsheet)
    gx0, gy0, gx1, gy1 = s(440), s(250), s(820), s(830)
    d.rounded_rectangle([gx0, gy0, gx1, gy1], radius=s(36), fill=(34, 197, 94, 255))
    inner_x0, inner_y0, inner_x1, inner_y1 = s(480), s(310), s(780), s(760)
    d.rectangle([inner_x0, inner_y0, inner_x1, inner_y1], fill=(240, 253, 244, 255))
    cols, rows = 3, 4
    cw = (inner_x1 - inner_x0) / cols
    rh = (inner_y1 - inner_y0) / rows
    d.rectangle([inner_x0, inner_y0, inner_x1, inner_y0 + rh], fill=(187, 247, 208, 255))
    for c in range(1, cols):
        x = int(inner_x0 + c * cw)
        d.line([(x, inner_y0), (x, inner_y1)], fill=(74, 222, 128, 255), width=s(5))
    for r in range(1, rows):
        y = int(inner_y0 + r * rh)
        d.line([(inner_x0, y), (inner_x1, y)], fill=(74, 222, 128, 255), width=s(5))
    d.rectangle([inner_x0, inner_y0, inner_x1, inner_y1], outline=(21, 128, 61, 255), width=s(6))

    # Center conversion badge (circle with bidirectional arrows)
    cx, cy, r = s(390), s(540), s(108)
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(255, 255, 255, 255))
    # Arrow right
    d.line([(cx - s(52), cy - s(24)), (cx + s(52), cy - s(24))], fill=(37, 99, 235, 255), width=s(16))
    d.polygon([(cx + s(28), cy - s(50)), (cx + s(62), cy - s(24)), (cx + s(28), cy + s(2))], fill=(37, 99, 235, 255))
    # Arrow left
    d.line([(cx + s(52), cy + s(24)), (cx - s(52), cy + s(24))], fill=(234, 88, 12, 255), width=s(16))
    d.polygon([(cx - s(28), cy - s(2)), (cx - s(62), cy + s(24)), (cx - s(28), cy + s(50))], fill=(234, 88, 12, 255))

    out = Image.alpha_composite(bg, layer).resize((S, S), Image.Resampling.LANCZOS)
    out.save(out_path, "PNG")


if __name__ == "__main__":
    main(sys.argv[1])
