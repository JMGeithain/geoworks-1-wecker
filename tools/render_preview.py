#!/usr/bin/env python3
"""Layout-Simulation der LED-Anzeige (kein GEOS-Screenshot).

Zeichnet mit denselben Maßformeln wie clock.nasm eine Vorschau für
eine kleine und eine große Fenstergröße. Texte erscheinen in einer
Serifenschrift als Ersatz für die GeoWorks-Systemschrift Berkeley
(Font-ID 0202h), die die App zur Laufzeit benutzt; die Segmente sind
abgeschrägt mit Geister-8 und Glanzkante wie in draw_digit.
Erfordert Pillow; Ausgabe: preview-320.png und preview-640.png.
"""
from PIL import Image, ImageDraw, ImageFont

SEG = [0x3F, 0x06, 0x5B, 0x4F, 0x66, 0x6D, 0x7D, 0x07, 0x7F, 0x6F]
BLACK = (0, 0, 0)
GHOST = (85, 85, 85)       # Geister-8, dunkelgrau
DIM = (0, 170, 0)          # inaktiver Text / Rahmen, gruen
LED = (85, 255, 85)        # hellgruen
WHITE = (255, 255, 255)    # Glanzkante
BTN = (85, 85, 85)         # Schaltflaechen-Fuellung
HILITE = (170, 170, 170)   # Lichtkante

SERIF = "/usr/share/fonts/truetype/dejavu/DejaVuSerif.ttf"


def font(fsize):
    try:
        return ImageFont.truetype(SERIF, fsize)
    except OSError:
        return ImageFont.load_default()


def hseg(d, x, y, w, t, color, highlight):
    if t < 4 or w <= t:
        d.rectangle((x, y, x + w - 1, y + t - 1), fill=color)
        return
    d.rectangle((x + t // 2, y, x + w - t // 2 - 1, y + t - 1), fill=color)
    cap_h = t - t // 2
    d.rectangle((x, y + t // 4, x + t // 2 - 1, y + t // 4 + cap_h - 1),
                fill=color)
    d.rectangle((x + w - t // 2, y + t // 4, x + w - 1,
                 y + t // 4 + cap_h - 1), fill=color)
    if highlight and t >= 6:
        d.rectangle((x + t // 2, y, x + w - t // 2 - 1, y), fill=WHITE)


def vseg(d, x, y, t, length, color, highlight):
    if t < 4 or length <= t:
        d.rectangle((x, y, x + t - 1, y + length - 1), fill=color)
        return
    d.rectangle((x, y + t // 2, x + t - 1, y + length - t // 2 - 1),
                fill=color)
    cap_w = t - t // 2
    d.rectangle((x + t // 4, y, x + t // 4 + cap_w - 1, y + t // 2 - 1),
                fill=color)
    d.rectangle((x + t // 4, y + length - t // 2,
                 x + t // 4 + cap_w - 1, y + length - 1), fill=color)
    if highlight and t >= 6:
        d.rectangle((x, y + t // 2, x, y + length - t // 2 - 1),
                    fill=WHITE)


def digit(d, x, y, w, h, value, color=LED):
    t = max(2, w // 7)
    gap = t // 4
    hh = h // 2
    segs = {
        1: ("h", x + gap, y, w - 2 * gap),
        64: ("h", x + gap, y + hh - t // 2, w - 2 * gap),
        8: ("h", x + gap, y + h - t, w - 2 * gap),
        32: ("v", x, y + gap, hh - 2 * gap),
        2: ("v", x + w - t, y + gap, hh - 2 * gap),
        16: ("v", x, y + hh + gap, hh - 2 * gap),
        4: ("v", x + w - t, y + hh + gap, hh - 2 * gap),
    }
    for bit, (kind, sx, sy, length) in segs.items():
        lit = bool(SEG[value] & bit)
        col = color if lit else GHOST
        if kind == "h":
            hseg(d, sx, sy, length, t, col, lit)
        else:
            vseg(d, sx, sy, t, length, col, lit)


def two(d, x, y, w, h, value):
    digit(d, x, y, w, h, value // 10)
    digit(d, x + w + w // 6, y, w, h, value % 10)
    return x + 2 * w + w // 6


def colon(d, x, y, w, h, color=LED):
    s = max(2, w // 2)
    for dy in (h // 4, h // 2 + h // 4 - s):
        cx, cy = x + w // 4, y + dy
        if s >= 5:  # Plusform wie colon_dot
            d.rectangle((cx + 1, cy, cx + s - 2, cy + s - 1), fill=color)
            d.rectangle((cx, cy + 1, cx + s - 1, cy + s - 2), fill=color)
        else:
            d.rectangle((cx, cy, cx + s - 1, cy + s - 1), fill=color)


def text(d, x, y, s, fnt, color):
    d.text((x, y), s, font=fnt, fill=color)
    return x + d.textlength(s, font=fnt)


def render(width, height, path):
    img = Image.new("RGB", (width, height), BLACK)
    d = ImageDraw.Draw(img)
    margin = max(6, width // 20)
    fsize = max(9, min(22, min(width // 40, height // 16)))
    fnt = font(fsize)
    dw = width // 9
    dh = min(height * 36 // 100, dw * 2)
    digit_y = height // 7
    # Doppelrahmen
    d.rectangle((margin // 2, margin // 2, width - margin // 2 - 1,
                 height - margin // 2 - 1), outline=DIM)
    d.rectangle((margin // 2 + 2, margin // 2 + 2,
                 width - margin // 2 - 3, height - margin // 2 - 3),
                outline=BTN)
    text(d, margin, height // 24, "KEIN WECKER", fnt, DIM)
    dw_s, dh_s = dw * 3 // 5, dh * 3 // 5
    colon_w, gap = dw // 3, dw // 6
    total = 4 * dw + 2 * dw_s + 2 * colon_w + 7 * gap
    x = (width - total) // 2
    x = two(d, x, digit_y, dw, dh, 21) + gap
    colon(d, x, digit_y, colon_w, dh)
    x += colon_w + gap
    x = two(d, x, digit_y, dw, dh, 16) + gap
    y_s = digit_y + dh - dh_s
    colon(d, x, y_s, colon_w, dh_s)
    x += colon_w + gap
    two(d, x, y_s, dw_s, dh_s, 3)
    wy = digit_y + dh + height // 28
    slot = (width - 2 * margin) // 7
    for i, name in enumerate(["MO.", "DI.", "MI.", "DO.", "FR.", "SA.",
                              "SO."]):
        tw = d.textlength(name, font=fnt)
        # SA. ist die vorletzte Position (Woche beginnt Montag)
        text(d, margin + i * slot + (slot - tw) / 2, wy, name, fnt,
             LED if i == 5 else DIM)
    dy = wy + fsize + height // 36
    text(d, margin, dy, "SA., 12. DEZ. 2026", fnt, LED)
    sy = dy + fsize + height // 22
    sdw, sdh = dw // 3, dh // 3
    text(d, margin, sy + max(0, (sdh - fsize) // 2), "STOPP", fnt, DIM)
    sx = width // 5
    sx = two(d, sx, sy, sdw, sdh, 0)
    colon(d, sx, sy, sdw // 3, sdh)
    sx += sdw // 3
    sx = two(d, sx, sy, sdw, sdh, 1)
    colon(d, sx, sy, sdw // 3, sdh)
    sx += sdw // 3
    sx = two(d, sx, sy, sdw, sdh, 23)
    text(d, sx, sy + sdh - fsize, ".45", fnt, LED)
    text(d, width * 9 // 16, sy + max(0, (sdh - fsize) // 2),
         "RUNDE --:--:--", fnt, DIM)
    by = height - height // 8
    bh = max(12, height // 13)
    bw = (width - 2 * margin) // 4
    for i, label in enumerate(["WECKER", "EIN/AUS", "START", "RUNDE"]):
        bx = margin + i * bw + 2
        d.rectangle((bx, by, bx + bw - 5, by + bh - 1), outline=DIM,
                    fill=BTN)
        d.line((bx + 1, by + 1, bx + bw - 6, by + 1), fill=HILITE)
        d.line((bx + 1, by + 1, bx + 1, by + bh - 2), fill=HILITE)
        d.line((bx + 1, by + bh - 2, bx + bw - 6, by + bh - 2),
               fill=BLACK)
        d.line((bx + bw - 6, by + 1, bx + bw - 6, by + bh - 2),
               fill=BLACK)
        tw = d.textlength(label, font=fnt)
        text(d, bx + (bw - 4 - tw) / 2, by + max(0, (bh - fsize) // 2),
             label, fnt, LED)
    img.save(path)
    print(path, img.size)


if __name__ == "__main__":
    render(320, 180, "preview-320.png")
    render(640, 350, "preview-640.png")
