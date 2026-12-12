# Uhr – Wecker – Stoppuhr für GeoWorks 1.x

LED-Digitaluhr im Stil der Designvorlage: schwarzer Grund, große grüne
7-Segment-Ziffern `HH:MM:SS` (Sekunden kleiner), Weckerstatus oben links,
Wochentagsreihe `SO. MO. DI. MI. DO. FR. SA.` mit hervorgehobenem
aktuellen Tag, darunter das Datum, dazu Wecker und Stoppuhr mit
Rundenzeit. Wetter, Akku und Nachrichten sind bewusst **nicht** enthalten –
auch nicht als Platzhalter.

Gebaut wird mit dem
[pcgeos-1-sdk-v2](https://github.com/JMGeithain/pcgeos-1-sdk-v2)
(Ensemble-1.2-Profil, Kernel 622.3, UI 693.0, 8086-NASM). Projektaufbau
und Manifest folgen dem GUI-Beispiel des SDK (`project.json` plus eine
NASM-Hauptquelle); wie in den übrigen GeoWorks-1-Projekten gilt: keine
Originaldateien im Projekt, ehrlicher Teststatus statt Behauptungen.

**Status: mit dem SDK gebaut, aber noch nicht nativ getestet.**
`native_runtime_tested` steht im Manifest weiterhin auf `false` – ein
erfolgreicher Build ist kein Laufzeitnachweis. Am 12.12.2026 wurde
`g1clock.geo` mit dem SDK (Commit `8ff60e9`) und NASM 2.16.01 erzeugt:
6160 Byte, SHA256
`2c8fc9dd539d8e5b4b252b530d421a9344aa305dce07ce257b45084d50a2ccf2`,
strukturell gültiges PC/GEOS-1.x-Format (Kernel 622.3, UI 693.0),
reproduzierbar mit identischem Hash. Gebaut wurde ohne
`--target-root`, also ohne Zielprüfung gegen eine eigene
Ensemble-1.2-Installation. Verifiziert sind außerdem die Host-Tests
unter `tests/` (siehe „Build“ und „Tests“). Offen bleibt der
Laufzeittest unter GeoWorks 1.2 (siehe „Annahmen“).

## Vorschau

Simulierte Anzeige (kein GEOS-Screenshot), maximiert und klein:

![Uhr Wecker Stoppuhr, große Anzeige](preview-640.png)

![Uhr Wecker Stoppuhr, kleine Anzeige](preview-320.png)

## Funktionen

- **Uhr:** Stunden:Minuten groß, Sekunden kleiner und untenbündig,
  Doppelpunkt blinkt im Sekundentakt, nicht leuchtende Segmente schwach
  sichtbar (Geister-8 wie auf der Vorlage).
- **Wochentag und Datum:** aktueller Tag hellgrün, übrige schwach;
  Datum als `SA., DEZ. 12 2026`.
- **Wecker:** einstellbare Weckzeit, Ein/Aus, Statuszeile
  `KEIN WECKER` bzw. `WECKER 07:00 EIN`. Beim Auslösen blinkt die Anzeige
  rot/grün, es piept (abschaltbar), `S` gibt +5 Minuten Schlummerzeit,
  jede andere Taste oder Schaltfläche stoppt das Klingeln. Das Klingeln
  endet spätestens mit der Weckminute und löst nur einmal pro Minute aus.
- **Stoppuhr:** Start/Stopp, Rundenzeit, Zurücksetzen, Anzeige
  `HH:MM:SS.cc` als kleine LED-Ziffern plus Rundenzeit als Text.
  Läuft über Mitternacht weiter; Pausen werden aufsummiert.
- **Skalierendes Layout:** Alle Maße sind Anteile der Fenstergröße
  (gelesen über das dokumentierte `GrGetWinBounds`). Im kleinen Fenster
  kompakt und lesbar, maximiert mit großen LED-Ziffern. Ein echtes
  Vollbild ohne Fensterrahmen gibt der SDK-Adapter nicht her –
  **maximiertes Fenster ist der Vollbild-Modus**.

## Bedienung

Tastatur:

| Taste | Wirkung |
|---|---|
| `W` | Wecker stellen ein/aus |
| `+` / `-` | gewähltes Feld ändern (nur im Stellmodus) |
| `H` / `M` / Tab | Stunde bzw. Minute wählen (nur im Stellmodus) |
| Eingabe / Esc | Stellen beenden |
| `E` | Wecker ein/aus |
| Leertaste | Stoppuhr Start/Stopp |
| `R` | Rundenzeit nehmen |
| `Z` | Stoppuhr zurücksetzen |
| `S` | Schlummern +5 Minuten (nur beim Klingeln) |

Maus: vier Schaltflächen im unteren Fensterbereich. Normal:
`WECKER | EIN/AUS | START/STOPP | RUNDE` (im Stand setzt die letzte
Fläche zurück). Im Stellmodus: `- | + | STD/MIN | FERTIG`.
Beim Klingeln: `+5 MIN | AUS | AUS | AUS`.

Das Stellen der Weckzeit schaltet den Wecker automatisch ein.
Vorgabe nach dem Start ist `KEIN WECKER` mit Weckzeit 07:00.
Einstellungen werden nicht gespeichert.

## Projektstruktur

| Datei | Inhalt |
|---|---|
| `project.json` | SDK-Manifest: Name `g1clock`, Token `G1CK`, Startgröße 640×350 |
| `clock.nasm` | Gesamte Anwendung (8086-NASM, eine Datei wie das SDK-Beispiel) |
| `g1clock.geo` | Gebaute Anwendung (6160 Byte, Hash siehe oben); Kopie samt `build-report.json` unter `build/` |
| `tools/gen_font.py` | Erzeugt die eingebettete eigene 5×7-Zeichentabelle |
| `tools/render_preview.py` | Layout-Simulation (kein GEOS-Screenshot) |
| `preview-320.png`, `preview-640.png` | Simulierte Anzeige klein/groß |
| `tests/test_logic.py` | Host-Tests der Logik (Wecker, Stoppuhr, Layout) |
| `tests/check_source.py` | Statischer Check: Labels, 8086-Befehle, Ordinale, DGROUP |

## Build

Für den reinen Build genügen Perl ab 5.26 und NASM unter Linux x86-64:
Der Anwendungs-Build des SDK braucht nur NASM, `--target-root` ist
optional. Esp/Glue/Open Watcom (per `toolchain install`) werden nur für
die Bibliotheksbeispiele gebraucht. Eine eigene, passende
Ensemble-1.2-Installation ist für Zielprüfung und Laufzeittest nötig;
das SDK prüft deren Identität und kopiert keine Runtime-Dateien in die
Ausgabe.

1. SDK bereitstellen; `perl sdk.pl doctor` und
   `perl sdk.pl check --project /pfad/zu/geoworks-clock` ausführen.
2. Bauen:
   `perl sdk.pl build --project /pfad/zu/geoworks-clock`
   (optional mit `--target-root /pfad/zum/eigenen/GWSVGA` zur
   Zielprüfung gegen die eigene Installation).
3. Ergebnis ist `build/g1clock/g1clock.geo` im SDK-Arbeitsverzeichnis.
4. GEOS sauber beenden, die Datei in `WORLD` einer **Testkopie** der
   Installation legen, GEOS neu starten und „Uhr Wecker Stoppuhr“ im
   GeoManager öffnen. Originalinstallation unverändert lassen.
5. Prüfen: Uhr läuft sekundengenau, Fenster verkleinern/maximieren
   (Layout skaliert), Überdecken/Freilegen, Minimieren/Wiederherstellen,
   Tasten und Schaltflächen, Wecker auslösen, Stoppuhr mit Runde.

So wurde am 12.12.2026 gebaut (Linux x86-64, Perl 5.38.2,
NASM 2.16.01, SDK-Commit `8ff60e9`): Projektprüfung OK, Build ohne
Fehler und ohne Codeänderungen, `g1clock.geo` mit 6160 Byte und dem
oben genannten SHA256-Hash, zweiter Build mit identischem Hash.
`perl sdk.pl inspect` bestätigt das strukturell gültige
PC/GEOS-1.x-Format (Name `g1clock`, Langname „Uhr Wecker Stoppuhr“,
Token `G1CK`, Kernel 622.3, UI-Import 693.0, keine Warnungen).
Nicht erfolgt sind Zielprüfung (`--target-root`, hier keine
Ensemble-1.2-Installation vorhanden) und Laufzeittest. Der
vollständige `toolchain install` scheiterte hier am Download des
festgelegten Open-Watcom-Archivs (HTTP 404); für diese Anwendung wird
er nicht benötigt. Nach dem ersten Laufzeittest gehört das Ergebnis
mit Binärhash und Zielkonfiguration in einen Testbericht, bevor
`native_runtime_tested` geändert wird.

## Annahmen – bitte beim ersten Laufzeittest prüfen

Das SDK belegt nur 32 Kernel-Aufrufe; diese Anwendung benutzt
ausschließlich dokumentierte Ordinale (149, 169, 184, 211, 212, 336,
355, 440, 446, 447, 489). Für eine Uhr fehlen im belegten Ausschnitt
aber Timer-Start, Datum/Uhrzeit, Ton und die genauen Eingabeparameter.
Diese Punkte sind in `clock.nasm` als Annahmen markiert und einzeln
abschaltbar (`USE_DOS_TIME`, `USE_POLL_LOOP`, `USE_SPEAKER_BEEP`):

| Annahme | Umsetzung | Wenn sie nicht trägt |
|---|---|---|
| Datum/Uhrzeit | DOS `INT 21h` AH=2Ah/2Ch | Anzeige bleibt auf Startwerten; dann echten Kernel-Aufruf nachweisen und `update_time` ersetzen |
| Periodisches Neuzeichnen | Selbstnachricht `MSG_CLOCK_TICK` (0B00h) per `ObjMessage` an den eigenen Prozess (Handle:0, `MF_FORCE_QUEUE`=4000h), dazwischen `TimerSleep` | Uhr aktualisiert nur bei Expose/Taste/Klick; Flagwert bzw. Ziel-Optr korrigieren oder Timer-API des Ziels belegen |
| Tastatur | Nachricht 007Bh, `CL`=Zeichen, `DL` Bit 7 = Loslassen | Tasten ohne Wirkung oder doppelt; Parameter am Ziel prüfen |
| Maus | Nachricht 00C3h, `CX`/`DX` = Position | Schaltflächen ohne Wirkung; Parameter am Ziel prüfen |
| Ton | PC-Lautsprecher über PIT Kanal 2 und Port 61h, ca. 880 Hz | Kein Ton oder Störung des Soundtreibers; `USE_SPEAKER_BEEP` auf 0 setzen, Blinkanzeige bleibt |
| Tickrate | `TimerSleep`-Einheit als 1/60 s angenommen | Aktualisierung schneller/langsamer als 0,1 s; Anzeige bleibt korrekt, weil sie die DOS-Uhr liest |
| Zustandsspeicher | DGROUP 0C0h–0FDh (SDK-Beispiel nutzt 0E0h als Arbeitsbereich) | Absturz/Fehlverhalten; Belegung mit dem Generator des SDK abgleichen |
| Fensterkoordinaten | Zeichnen ab 0,0 mit Breite/Höhe aus `GrGetWinBounds` | Versetzte Anzeige; Ursprung aus den Bounds übernehmen |

Alle Annahmen stehen auch im Kopf von `clock.nasm`.

## Tests

Host-Tests (kein GEOS-Lauf, keine SDK-Ausführung):

```sh
python3 tests/test_logic.py
python3 tests/check_source.py
```

`test_logic.py` prüft das Rechenmodell hinter der Assemblerquelle:
Hundertstel-Arithmetik, Stoppuhr über Mitternacht und mit Pause,
Wecker-Verstellung und Schlummerzeit mit Überlauf, einmaliges Auslösen
pro Minute, 7-Segment-Masken und dass das Layout von 320×180 bis
1024×768 in die Fensterbreite passt und mitwächst.
`check_source.py` prüft definierte Sprungziele, doppelte Labels,
8086-taugliche Befehle (z. B. kein `push imm`), nur dokumentierte
Kernel-Ordinale und die DGROUP-Belegung.

Zusätzlich wurde `clock.nasm` mit NASM 2.16.01 und `CPU 8086`
übersetzt – mit einem eigenen Minimal-Stub für die drei
SDK-Makros (`KCALL`, `G1_METHOD`, `G1_FINISH`). Die Quelle assembliert
fehlerfrei; Code plus Daten sind dabei 4970 Byte groß (Stub-Größe).
Am 12.12.2026 kamen der echte SDK-Build (siehe „Build“), die
SDK-eigene Testsuite (`perl sdk.pl test`, 719 Tests, alle OK) und ein
erneuter Lauf der beiden Host-Tests oben hinzu, ebenfalls fehlerfrei.

Nicht verifiziert: Verhalten unter GeoWorks 1.2, Zielprüfung gegen
eine eigene Ensemble-1.2-Installation, Eingabe- und Timer-Annahmen
oben.
