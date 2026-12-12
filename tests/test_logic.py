#!/usr/bin/env python3
"""Host-Tests der Logik, die clock.nasm in 8086-Assembler umsetzt.

Dies ist ein Modell der Zustandslogik (Wecker, Stoppuhr, 7-Segment,
Layout-Skalierung), kein Lauf des GEOS-Programms. Es prueft die
Rechenvorschriften, die in der Assemblerquelle von Hand umgesetzt sind.
"""
import unittest

SEG = [0x3F, 0x06, 0x5B, 0x4F, 0x66, 0x6D, 0x7D, 0x07, 0x7F, 0x6F]
DAY_CS = 8640000  # Hundertstel pro Tag, 0x83D600


def now_cs(h, m, s, centi):
    return ((h * 60 + m) * 60 + s) * 100 + centi


def split_cs(total):
    centi, total = total % 100, total // 100
    sec, total = total % 60, total // 60
    minute, hour = total % 60, total // 60
    return hour, minute, sec, centi


def elapsed(accum, start, now, running):
    if not running:
        return accum
    diff = now - start
    if diff < 0:
        diff += DAY_CS
    return accum + diff


def adjust(hour, minute, field, delta):
    if field == 0:
        hour = (hour + delta) % 24
    else:
        minute = (minute + delta) % 60
    return hour, minute


def snooze(hour, minute):
    minute += 5
    if minute >= 60:
        minute -= 60
        hour = (hour + 1) % 24
    return hour, minute


def layout(width, height):
    """Spiegelt die Maßformeln aus draw_all."""
    tscale = max(1, min(4, width // 240))
    margin = max(6, width // 20)
    dw = width // 9
    dh = min(height * 36 // 100, dw * 2)
    dw_s = dw * 3 // 5
    colon = dw // 3
    gap = dw // 6
    total = 4 * dw + 2 * dw_s + 2 * colon + 7 * gap
    return tscale, margin, dw, dh, total


class LogicTest(unittest.TestCase):
    def test_day_constant(self):
        self.assertEqual(DAY_CS, 0x83D600)
        self.assertEqual(now_cs(23, 59, 59, 99), DAY_CS - 1)

    def test_split(self):
        self.assertEqual(split_cs(now_cs(9, 58, 49, 37)), (9, 58, 49, 37))
        self.assertEqual(split_cs(0), (0, 0, 0, 0))

    def test_stopwatch_across_midnight(self):
        start = now_cs(23, 59, 50, 0)
        now = now_cs(0, 0, 10, 50)
        self.assertEqual(split_cs(elapsed(0, start, now, True)), (0, 0, 20, 50))

    def test_stopwatch_pause_accumulates(self):
        accum = now_cs(0, 1, 0, 0)
        start = now_cs(12, 0, 0, 0)
        now = now_cs(12, 0, 30, 0)
        self.assertEqual(split_cs(elapsed(accum, start, now, True)), (0, 1, 30, 0))
        self.assertEqual(elapsed(accum, start, now, False), accum)

    def test_alarm_adjust_wraps(self):
        self.assertEqual(adjust(23, 59, 0, 1), (0, 59))
        self.assertEqual(adjust(0, 0, 0, -1), (23, 0))
        self.assertEqual(adjust(7, 59, 1, 1), (7, 0))
        self.assertEqual(adjust(7, 0, 1, -1), (7, 59))

    def test_snooze_wraps(self):
        self.assertEqual(snooze(6, 55), (7, 0))
        self.assertEqual(snooze(23, 58), (0, 3))

    def test_alarm_fires_once_per_minute(self):
        fired = (None, None)
        rings = 0
        for sec in range(60):
            if (7, 0) != fired:
                fired = (7, 0)
                rings += 1
        self.assertEqual(rings, 1)

    def test_segments(self):
        # a=1 b=2 c=4 d=8 e=16 f=32 g=64
        self.assertEqual(SEG[8], 0x7F)
        self.assertEqual(SEG[0], 0x3F)  # ohne Mittelbalken
        self.assertEqual(SEG[1], 0x06)  # nur rechte Balken

    def test_layout_scales_and_fits(self):
        for width, height in [(320, 180), (480, 260), (640, 350),
                              (800, 600), (1024, 768)]:
            tscale, margin, dw, dh, total = layout(width, height)
            self.assertLessEqual(total, width - 2 * margin,
                                 f"Uhr zu breit bei {width}x{height}")
            self.assertGreaterEqual(dw, 30)
            self.assertGreater(dh, dw)  # LED-Ziffern sind hoeher als breit
        small = layout(320, 180)
        large = layout(1024, 768)
        self.assertLess(small[2], large[2])   # Ziffern wachsen mit dem Fenster
        self.assertLess(small[0], large[0])   # Textskalierung ebenfalls


if __name__ == "__main__":
    unittest.main(verbosity=2)
