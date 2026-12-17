#!/usr/bin/env python3
"""Host-Tests der Logik, die clock.nasm in 8086-Assembler umsetzt.

Dies ist ein Modell der Zustandslogik (Wecker, Stoppuhr, 7-Segment,
Layout-Skalierung), kein Lauf des GEOS-Programms. Es prueft die
Rechenvorschriften, die in der Assemblerquelle von Hand umgesetzt sind.
"""
import pathlib
import re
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


# Geschaetzte Berkeley-Zeichenbreiten in Prozent der Punktgroesse,
# wie width_caps/char_width_pct in clock.nasm.
WIDTH_CAPS = [67, 67, 72, 72, 61, 56, 72, 72, 33, 39, 67, 61, 89,
              72, 72, 56, 72, 67, 67, 61, 72, 67, 94, 67, 67, 61]
WIDTH_PUNCT = {" ": 25, ".": 25, ",": 25, ":": 28, "/": 28, "-": 33,
               "!": 33, "(": 33, ")": 33, "+": 56, "<": 56, ">": 56,
               "=": 56}


def text_width(text, fsize):
    total = 0
    for ch in text:
        if "A" <= ch <= "Z":
            total += WIDTH_CAPS[ord(ch) - 65]
        elif ch.isdigit():
            total += 50
        else:
            total += WIDTH_PUNCT.get(ch, 50)
    return total * fsize // 100


def layout(width, height):
    """Spiegelt die Maßformeln aus draw_all/geom_digits."""
    tscale = max(9, min(22, min(width // 40, height // 16)))  # Punktgroesse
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
        self.assertLess(small[0], large[0])   # Punktgroesse ebenfalls
        self.assertEqual(layout(320, 180)[0], 9)
        self.assertEqual(layout(640, 350)[0], 16)
        self.assertEqual(layout(800, 600)[0], 20)
        self.assertEqual(layout(1024, 768)[0], 22)

    def test_berkeley_text_fits(self):
        # Status, Schaltflaechen und Wochentage passen in ihre Felder.
        for width, height in [(320, 180), (640, 350), (800, 600),
                              (1024, 768)]:
            fsize, margin, dw, dh, total = layout(width, height)
            self.assertLess(text_width("WECKER STELLEN 07:00", fsize),
                            width - 2 * margin)
            self.assertLess(text_width("KEIN WECKER", fsize),
                            width - 2 * margin)
            button_w = (width - 2 * margin) // 4 - 4
            for label in ["WECKER", "EIN/AUS", "START", "STOPP", "RUNDE",
                          "STD/MIN", "FERTIG", "+5 MIN"]:
                self.assertLess(text_width(label, fsize), button_w,
                                f"{label} zu breit bei {width}x{height}")
            slot = (width - 2 * margin) // 7
            self.assertLess(text_width("SO.", fsize), slot)
            # Stoppuhr-Ziffern + Hundertstel bleiben vor der Rundenzeit
            sw_end = width // 5 + 6 * (dw // 3) + 2 * (dw // 9) \
                + text_width(".45", fsize)
            self.assertLess(sw_end, width * 9 // 16)

    def test_tick_partial_redraw_flags(self):
        # Modell der Flag-Logik in clock_tick.
        RD_SEC, RD_ALL, RD_STATUS, RD_BUTTONS, RD_WEEK, RD_SW = \
            1, 2, 4, 8, 16, 32

        def flags(sec_changed, ring, ring_changed, min_changed,
                  hour, minute, day_changed, sw_run):
            f = 0
            if sec_changed:
                f |= RD_SEC
                if ring:
                    f |= RD_ALL | RD_STATUS
            if ring_changed:
                f |= RD_ALL | RD_STATUS | RD_BUTTONS
            if min_changed:
                f |= RD_ALL
                if hour == 0 and minute == 0:
                    f |= RD_WEEK
            if day_changed:
                f |= RD_WEEK
            if sw_run:
                f |= RD_SW
            return f

        # Ruhiger Tick ohne Aenderung: gar nichts neu zeichnen
        self.assertEqual(flags(False, False, False, False, 12, 30,
                               False, False), 0)
        # Normaler Sekundenwechsel: nur Sekunden/Doppelpunkte
        self.assertEqual(flags(True, False, False, False, 12, 30,
                               False, False), RD_SEC)
        # Minutenwechsel: Uhrziffern, aber kein Status/Datum
        self.assertEqual(flags(True, False, False, True, 12, 31,
                               False, False), RD_SEC | RD_ALL)
        # Mitternacht: zusaetzlich Wochentag/Datum
        self.assertEqual(flags(True, False, False, True, 0, 0,
                               True, False),
                         RD_SEC | RD_ALL | RD_WEEK)
        # Klingelbeginn: Status + Schaltflaechen + Ziffern
        self.assertEqual(flags(True, True, True, True, 7, 0,
                               False, False),
                         RD_SEC | RD_ALL | RD_STATUS | RD_BUTTONS)
        # Laufende Stoppuhr: nur ihre Ziffern (plus ggf. Sekunde)
        self.assertEqual(flags(False, False, False, False, 12, 30,
                               False, True), RD_SW)


    def test_weekday_order_and_german_date(self):
        # Woche beginnt Montag; ST_DOW (DOS) ist 0=So..6=Sa, die
        # Anzeigeposition daher (dow+6)%7: Mo=0, Sa=5, So=6.
        names = ["MO.", "DI.", "MI.", "DO.", "FR.", "SA.", "SO."]
        self.assertEqual(names[(1 + 6) % 7], "MO.")
        self.assertEqual(names[(6 + 6) % 7], "SA.")
        self.assertEqual(names[(0 + 6) % 7], "SO.")
        src = (pathlib.Path(__file__).resolve().parent.parent
               / "clock.nasm").read_text()
        table = src.split("weekday_names:")[1].split("month_names:")[0]
        self.assertEqual(re.findall(r'db "([A-Z]{2}\.)"', table), names)
        # Datum deutsch: Wochentag, Tag mit Punkt, Monat, Jahr --
        # die Tageszahl wird vor dem Monatsnamen gezeichnet.
        date = src.split("deutsche Reihenfolge")[1].split("draw_stopwatch")[0]
        self.assertLess(date.index("mov al,[ST_DAY]"),
                        date.index("add si,month_names"))
        self.assertIn("SA., 12. DEZ. 2026", src)


    def test_key_debounce(self):
        # Modell der Entprellung in kbd_char (wie GeoWecker): GeoWorks
        # liefert Druck und Loslassen beide als Zeichen; dieselbe
        # Taste innerhalb von 35 Hundertsteln nur einmal annehmen.
        last = [0, 0]  # Taste, Zeitpunkt (Hundertstel)

        def accept(key, now_cs):
            if key == last[0]:
                diff = now_cs - last[1]
                if 0 <= diff < 35:
                    return False
            last[0], last[1] = key, now_cs
            return True

        for key in "WE RZ S".replace(" ", ""):
            self.assertTrue(accept(key, 1000))    # Druck
            self.assertFalse(accept(key, 1010))   # Loslass-Echo
            self.assertTrue(accept(key, 1035))    # Grenze: wieder frei
            self.assertTrue(accept("X", 1040))    # andere Taste sofort
        # Stellmodus-Tasten ebenso
        for key in ["+", "-", "H", "M", "\t", "\r", "\x1b"]:
            self.assertTrue(accept(key, 2000))
            self.assertFalse(accept(key, 2005))


if __name__ == "__main__":
    unittest.main(verbosity=2)
