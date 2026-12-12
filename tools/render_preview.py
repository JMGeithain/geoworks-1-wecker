#!/usr/bin/env python3
"""Layout-Simulation der LED-Anzeige (kein GEOS-Screenshot).

Zeichnet mit denselben Maßformeln wie draw_all in clock.nasm eine
Vorschau für eine kleine und eine große Fenstergröße, damit sich
Proportionen und Lesbarkeit ohne GeoWorks-Lauf prüfen lassen.
Erfordert Pillow; Ausgabe: preview-320.png und preview-640.png.
"""
from PIL import Image, ImageDraw

SEG = [0x3F, 0x06, 0x5B, 0x4F, 0x66, 0x6D, 0x7D, 0x07, 0x7F, 0x6F]
BLACK = (0, 0, 0)
DIM = (0, 110, 0)
LED = (0, 255, 60)


def digit(d, x, y, w, h, value, color=LED):
    t = max(2, w // 6)
    rects = {
        1: (x + t // 2, y, x + w - t, y + t),
        2: (x + w - t, y + t // 2, x + w, y + h // 2 - t // 2),
        4: (x + w - t, y + h // 2 + t // 2, x + w, y + h - t // 2),
        8: (x + t // 2, y + h - t, x + w - t, y + h),
        16: (x, y + h // 2 + t // 2, x + t, y + h - t // 2),
        32: (x, y + t // 2, x + t, y + h // 2 - t // 2),
        64: (x + t // 2, y + h // 2 - t // 2, x + w - t, y + h // 2 + t // 2),
    }
    for bit, rect in rects.items():
        d.rectangle(rect, fill=color if SEG[value] & bit else (0, 40, 0))


def two(d, x, y, w, h, value):
    digit(d, x, y, w, h, value // 10)
    digit(d, x + w + w // 6, y, w, h, value % 10)
    return x + 2 * w + w // 6


def colon(d, x, y, w, h, color=LED):
    s = max(2, w // 2)
    d.rectangle((x + w // 4, y + h // 4, x + w // 4 + s, y + h // 4 + s), fill=color)
    d.rectangle((x + w // 4, y + 3 * h // 4 - s, x + w // 4 + s, y + 3 * h // 4), fill=color)


def render(width, height, path):
    img = Image.new("RGB", (width, height), BLACK)
    d = ImageDraw.Draw(img)
    margin = max(6, width // 20)
    dw = width // 9
    dh = min(height * 36 // 100, dw * 2)
    digit_y = height // 7
    dw_s, colon_w, gap = dw * 3 // 5, dw // 3, dw // 6
    total = 4 * dw + 2 * dw_s + 2 * colon_w + 7 * gap
    x = (width - total) // 2
    scale = max(1, min(4, width // 240))
    d.text((margin, height // 24), "KEIN WECKER", fill=DIM)
    x = two(d, x, digit_y, dw, dh, 9) + gap
    colon(d, x, digit_y, colon_w, dh)
    x += colon_w + gap
    x = two(d, x, digit_y, dw, dh, 58) + gap
    dh_s = dh * 3 // 5
    y_s = digit_y + dh - dh_s
    colon(d, x, y_s, colon_w, dh_s)
    x += colon_w + gap
    two(d, x, y_s, dw_s, dh_s, 49)
    wy = digit_y + dh + height // 28
    slot = (width - 2 * margin) // 7
    for i, name in enumerate(["SO.", "MO.", "DI.", "MI.", "DO.", "FR.", "SA."]):
        d.text((margin + i * slot + slot // 3, wy), name,
               fill=LED if i == 6 else DIM)
    dy = wy + 7 * scale + height // 36
    d.text((margin, dy), "SA., DEZ. 12 2026", fill=LED)
    sy = dy + 7 * scale + height // 22
    d.text((margin, sy + dh // 6), "STOPP", fill=DIM)
    sx = width // 5
    sx = two(d, sx, sy, dw // 3, dh // 3, 0)
    colon(d, sx, sy, dw // 9, dh // 3)
    sx += dw // 9
    sx = two(d, sx, sy, dw // 3, dh // 3, 1)
    colon(d, sx, sy, dw // 9, dh // 3)
    sx += dw // 9
    sx = two(d, sx, sy, dw // 3, dh // 3, 23)
    d.text((sx, sy + dh // 3 - 10), ".45", fill=LED)
    d.text((width * 9 // 16, sy + dh // 6), "RUNDE --:--:--", fill=DIM)
    by = height - height // 8
    bh = max(12, height // 13)
    bw = (width - 2 * margin) // 4
    for i, label in enumerate(["WECKER", "EIN/AUS", "START", "RUNDE"]):
        bx = margin + i * bw + 2
        d.rectangle((bx, by, bx + bw - 4, by + bh), outline=DIM)
        d.text((bx + bw // 2 - 3 * len(label), by + bh // 2 - 5), label, fill=LED)
    img.save(path)
    print(path, img.size)


if __name__ == "__main__":
    render(320, 180, "preview-320.png")
    render(640, 350, "preview-640.png")
