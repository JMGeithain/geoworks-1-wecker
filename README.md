# Uhr – Wecker – Stoppuhr für GeoWorks 1.x

LED-Digitaluhr im Stil der Designvorlage: schwarzer Grund, große grüne
7-Segment-Ziffern `HH:MM:SS` (Sekunden kleiner), Weckerstatus oben links,
Wochentagsreihe `MO. DI. MI. DO. FR. SA. SO.` (Woche beginnt Montag) mit hervorgehobenem
aktuellen Tag, darunter das Datum, dazu Wecker und Stoppuhr mit
Rundenzeit. Wetter, Akku und Nachrichten sind bewusst **nicht** enthalten –
auch nicht als Platzhalter.

Gebaut wird mit dem
[pcgeos-1-sdk-v2](https://github.com/JMGeithain/pcgeos-1-sdk-v2)
(Ensemble-1.2-Profil, Kernel 622.3, UI 693.0, 8086-NASM). Projektaufbau
und Manifest folgen dem GUI-Beispiel des SDK (`project.json` plus eine
NASM-Hauptquelle); wie in den übrigen GeoWorks-1-Projekten gilt: keine
Originaldateien im Projekt, ehrlicher Teststatus statt Behauptungen.

**Status: läuft in Johannes' GeoWorks 1.2.8.** Sein Retest am
12.12.2026: Alle drei Apps (Uhr, Squad Brücke, Kronenreich) zeigen
ihre Icons, starten und funktionieren prinzipiell. Darauf aufbauend
wurde die Uhr am selben Tag verbessert (Systemschrift Berkeley,
Teil-Neuzeichnung gegen Flackern, feinere Grafik, siehe Update am
Ende). Aktuelle Datei: `g1clock.geo`, 11476 Byte, SHA256
`1705d9f32bc085e5f6b6f6787a0aa013b1ac04b9244247ccdbb6bc1fcb575b54`,
gebaut mit dem SDK (`perl sdk.pl build --project ../geoworks-clock`,
plus `sdk-patch/icon-support.patch`) und NASM 3.02, `sdk.pl inspect`
ohne Warnungen (Icon erhalten). Diese Fassung enthält die
Tasten-Entprellung wie GeoWecker (siehe Update 17.12.2026 am Ende);
verifiziert per Basebox-Laufzeittest mit einer Kopie des deutschen
GeoWorks 1.2.8 (SVGA 800×600) und den Host-Tests unter `tests/`.
`native_runtime_tested` bleibt im Manifest `false`, bis Johannes
auch diese Version auf seinem System bestätigt (Retest ausstehend).
Kein GitHub-Upload erfolgt.

## Vorschau

Simulierte Anzeige (kein GEOS-Screenshot; Serifenschrift als Ersatz
für die zur Laufzeit benutzte Berkeley-Systemschrift), groß und klein:

![Uhr Wecker Stoppuhr, große Anzeige](preview-640.png)

![Uhr Wecker Stoppuhr, kleine Anzeige](preview-320.png)

## Funktionen

- **Uhr:** Stunden:Minuten groß, Sekunden kleiner und untenbündig,
  Doppelpunkt blinkt im Sekundentakt, nicht leuchtende Segmente schwach
  sichtbar (Geister-8 wie auf der Vorlage).
- **Wochentag und Datum:** aktueller Tag hellgrün, übrige schwach;
  Datum deutsch als `SA., 12. DEZ. 2026`.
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

Tasten-Entprellung: GeoWorks 1.2.8 liefert Drücken und Loslassen
beide als Zeichen. Dieselbe Taste wird daher innerhalb von 0,35 s
nur einmal angenommen (wie GeoWecker), damit Umschalt-Tasten
(`W`/`E`/Leertaste, auch `+`/`-`/Tab/Eingabe/Esc/`S`) nicht doppelt
wirken. Bewusstes zweites Drücken danach wirkt, eine andere Taste
sofort.

## Projektstruktur

| Datei | Inhalt |
|---|---|
| `project.json` | SDK-Manifest: Name `g1clock`, Token `G1CK`, Startgröße 640×350 |
| `clock.nasm` | Gesamte Anwendung (8086-NASM, eine Datei wie das SDK-Beispiel) |
| `g1clock.geo` | Gebaute Anwendung (11476 Byte, Hash siehe oben); Kopie samt `build-report.json` unter `build/` |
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
ausschließlich dokumentierte Ordinale (149, 169, 184, 211, 212, 330,
336, 355, 359, 366, 440, 446, 447, 489). Für eine Uhr fehlen im belegten Ausschnitt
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

## Update 12.12.2026 – Fehlerbehebung und Icon

Erster Test in Johannes' echter GeoWorks-1-Installation: Alle drei Apps
(Uhr, Squad Brücke, Kronenreich) stürzten ab und zeigten kein eigenes
Icon. Symptom hier: Beim Starten passierte scheinbar gar nichts (kein Fenster, kein Fehlerdialog).

Ursache: `app_open` rief `update_time` (DOS-Zeit, INT 21h) vor `ObjCallSuperNoLock` auf und zerstörte damit AX (die Nachricht 0A01h) – die Superklasse bekam eine falsche Nachricht und öffnete kein Fenster. Gemeinsam behoben in allen drei Apps:

- Eintrittsregister in `app_open` sichern/wiederherstellen, damit
  `ObjCallSuperNoLock` (489) AX=0A01h und die übrigen Parameter
  unverändert bekommt (wie in Johannes' laufender Schnecke-App,
  geoworks-1-snake).
- Stack-Bilanzen der Zeichenroutinen korrigiert.
- Pfeiltasten als VC-Codes 90h–93h (statt 1Ch–1Fh), wie Schnecke.
- GState-Handle (DI) in den Grafik-Wrappern frisch aus dem Zustand
  laden; Tick-Wiedereintrittsschutz (synchron zugestellte Ticks werden
  verworfen, wie Schnecke).
- Eigenes Icon: `icon.txt` (32×20, eigene Grafik) plus
  Moniker-Liste mit sechs Varianten (64×40/48×30 Farbe+Mono,
  64×18/48×14 Mono) als zusätzliche Ressourcen – Format wie in
  Johannes' geoworks-1-snake (`sdk-patch/icon-support.patch` dort).
  Die nötige SDK-Erweiterung (Icons.pm, Moniker-Liste in Objects.pm,
  `icon`/`window_hint`/`view.max_width|max_height` in project.json)
  liegt als `sdk-patch/icon-support.patch` bei; Vorschau:
  `icon-preview.png`.
- `window_hint` [7,2] und maximale Fenstergröße 2048×1536 wie Schnecke.

Verifikation hier: Laufzeittest unter DOSBox mit einer Kopie von
Johannes' deutschem GeoWorks 1.2.8 (SVGA 800×600): Icon erscheint im
GeoManager, App startet und ist bedienbar. Das ersetzt nicht den
Retest auf Johannes' System; `native_runtime_tested` bleibt `false`.

Aktuelle Datei: `g1clock.geo`, 10180 Byte, SHA256 `5dcad297b93d9439120199c3936fa79b779e3a987765ba786ad00bd91ff902b6`,
gebaut mit NASM 3.02, `sdk.pl inspect` ohne Warnungen (11 Ressourcen).


## Update 12.12.2026 – Systemschrift, Flacker-Fix, feinere Grafik

Johannes' Retest der Icon-Version (10180 Byte) auf seinem GeoWorks
1.2.8: Icons da, alle drei Apps starten und funktionieren
prinzipiell. Kritik: Grafik zu grob, Texte sollen die
Systemschrift nutzen. Nur die Uhr wurde daraufhin verbessert:

- **Systemschrift Berkeley (Font-ID 0202h)** für alle Texte:
  Weckerstatus, Wochentage MO.–SO., Datum, STOPP/RUNDE, Buttons
  (WECKER/EIN/AUS/START/RUNDE usw.), Einstell- und Alarmtexte,
  Hundertstel und Rundenzeit. Über die dokumentierten Ordinale
  `GrSetFont` (366), `GrSetTextColor` (359) und `GrDrawText` (330);
  die eigene 5×7-Pixel-Schrift und `tools/gen_font.py` sind entfernt.
  Die Punktgröße hängt an der Fenstergröße
  (`min(W/40, H/16)`, begrenzt auf 9–22 pt: 320×180 → 9 pt,
  640×350 → 16 pt, 800×600 → 20 pt). Eine Textbreiten-API belegt
  das SDK nicht, daher schätzt eine Zeichentabelle die Breiten
  (Serifenschrift-Werte + 5 % Korrektur, im DOSBox-Test gemessen)
  für Zentrierung und Cursor-Vorschub. `GrDrawText`-y ist die
  Oberkante der Glyphen (im Test geprüft, kein Grundlinien-Versatz).
  Große Uhrzeit und kleine Stoppuhr-Ziffern bleiben bewusst
  7-Segment-Grafik (LED-Charakter, keine Breiten-Sprünge durch
  Proportionalschrift). Umlaute/ß kommen in den Texten nicht vor
  (Umschreibung, z. B. MRZ), daher kein Zeichensatz-Risiko.
- **Flackern:** Der Tick zeichnet nur geänderte Bereiche neu –
  Sekunden und blinkende Doppelpunkte pro Sekunde, HH:MM nur bei
  Minutenwechsel, Stoppuhr-Ziffern nur bei laufender Stoppuhr,
  Status/Datum/Wochentag/Buttons nur bei Änderung (Klingelbeginn/
  -ende, Mitternacht). Keine Vollflächen-Löschung pro Tick;
  Vollbild nur bei Expose, Größenwechsel und Bedienaktionen.
- **Grafik feiner:** abgeschrägte 7-Segment-Enden mit schmalen
  Fugen, Geister-8 dunkelgrau statt mittelgrün, 1-px-Glanzkante bei
  großen Ziffern, Doppelpunkte als Plusform, Buttons mit Füllung,
  Lichtkante und Schatten, Doppelrahmen. Icon unverändert.
- **Nebenbei behoben:** `compute_now_cs` vergaß die Sekunden – die
  Stoppuhr sprang dadurch innerhalb jeder Minute auf
  23:59:59.xx zurück. Jetzt zählt sie korrekt.

Verifikation: SDK-Build und `sdk.pl inspect` ohne Warnungen
(11 Ressourcen), Host-Tests (`test_logic.py` 11 Tests inkl.
Schriftgrößen/Textbreiten/Tick-Flags, `check_source.py` inkl.
Berkeley-Ordinalen) fehlerfrei. DOSBox-Laufzeittest mit Kopie des
deutschen GeoWorks 1.2.8 (SVGA 800×600, nur lokale Referenz, nichts
davon im Projekt): Icon im GeoManager, App startet, Berkeley-Schrift
sichtbar, Wecker per Maus gestellt (08:01 EIN), Stoppuhr
Start/Runde/Stopp korrekt, Klingeln mit roten Ziffern und
+5-MIN/AUS-Buttons (Testvariante mit Wecker auf +3 Minuten), AUS
stoppt, maximiertes Fenster (800×600, 20 pt) und kleines Fenster
(320×180, 9 pt, Testvariante mit kleinerer Startgröße) lesbar.
Nicht nachweisbar war in DOSBox die Tastaturbedienung (Fokus;
Mausbedienung vollständig geprüft, Eingabe-Code unverändert
gegenüber der von Johannes bestätigten Version) – bitte beim
Retest kurz prüfen (W/E/Leertaste/R/Z/S).

Aktuelle Datei: `g1clock.geo`, 11364 Byte, SHA256
`459bdc2b956db79747807da13f1f2b9d2ca4f799d96c5d25a7db10ee828f75f5`.
Kein GitHub-Upload erfolgt.


## Update 12.12.2026 – Datum und Wochenbeginn

Johannes' Retest der verbesserten Version: Alles viel besser und gut
zu lesen (Berkeley-Schrift). Zwei Korrekturen an der Uhr:

- Datum in deutscher Reihenfolge: `SA., 12. DEZ. 2026` statt
  `SA., DEZ. 12 2026` (Tag mit Punkt vor dem Monat).
- Wochentagsreihe beginnt mit Montag: `MO. DI. MI. DO. FR. SA. SO.`;
  die Hervorhebung folgt der Anzeigeposition (Samstag vorletzte,
  Sonntag letzte Position).

Verifikation: SDK-Build und `sdk.pl inspect` ohne Warnungen,
12 Host-Tests (inkl. Wochenreihenfolge/Datumsformat) und statischer
Quellcheck OK. DOSBox-Laufzeittest mit Kopie des deutschen
GeoWorks 1.2.8 (nur lokale Referenz): Wochentagsreihe MO.–SO. mit
hell hervorgehobenem SA. an vorletzter Position, Datum
`SA., 12. DEZ. 2026` per Screenshot geprüft. `native_runtime_tested`
bleibt bis zu Johannes' Retest `false`.

Aktuelle Datei: `g1clock.geo`, 11396 Byte, SHA256
`940199446c012d02514d247ab0a5158a0e6659bd0c80136757d532df6220881d`.
Kein GitHub-Upload erfolgt.

## Update 17.12.2026 – Tasten-Entprellung

Wie GeoWecker: GeoWorks 1.2.8 liefert Drücken und Loslassen beide
als Zeichen (DL-Bit 7 trägt nicht), Umschalt-Tasten schalteten
dadurch doppelt und hoben sich auf. Jetzt wird dieselbe Taste
innerhalb von 35 Hundertsteln (0,35 s) nur einmal angenommen
(`ST_LASTKEY`/`ST_LASTKEY_CS` bei 0A8h/0AAh im DGROUP, Prüfung am
Kopf von `kbd_char` vor jeder Auswertung). Das deckt alle Tasten
ab: `W`/`E`/Leertaste/`R`/`Z`/`S` sowie im Stellmodus
`+`/`-`/`H`/`M`/Tab/Eingabe/Esc. Anzeige, Berkeley-Schrift,
deutsches Datum und Woche ab MO. unverändert; Icon und Vorschau
unverändert (Hash-geprüft).

Verifikation: SDK-Build (`perl sdk.pl build --project
../geoworks-clock`, NASM 3.02), `sdk.pl inspect` ohne Warnungen,
13 Host-Tests (neu: Entprell-Modell) und statischer Quellcheck
(215 Labels, DGROUP 0A8h..0FFh) OK. Basebox-Laufzeittest in
eigener Testkopie des deutschen GeoWorks 1.2.8 (SVGA 800×600,
Screenshots unter `~/workspace/clock-test/shots/`): Start über
GeoManager-Icon, jede Taste genau einmal per Automation
(`E` EIN/AUS, Leertaste Start/Stopp, `R` Runde, `Z` Reset,
`W` Stellmodus, `+`/`-` je ein Schritt, Tab/`H`/`M` Feldwechsel,
Eingabe/Esc beendet Stellen) – Kontrolle mit der alten Datei
zeigte das Doppelt-Schalten (`E` zurück auf `KEIN WECKER`,
Leertaste Stoppuhr steht). Maus-Schaltflächen EIN/AUS, START,
RUNDE geprüft; kleines und maximiertes Fenster ohne Überlagerung,
kein sichtbares Flackern (Teil-Neuzeichnung unverändert),
Minimieren/Wiederherstellen, Schließen (Alt+F4) und Neustart mit
Vorgabe `KEIN WECKER` 07:00 geprüft; Mitternachtswechsel
23:59 → 00:00 mit Datum/Wochentag korrekt. Nicht ausgelöst wurde
das Klingeln in Basebox (Wecker 00:08/00:09/00:11 blieb stumm) –
mit der alten Datei ebenfalls nicht, also kein Rückschritt dieser
Änderung; `S` (Schlummern) ist daher nur über Quellcode und
Host-Test abgedeckt. `native_runtime_tested` bleibt bis zu
Johannes' Retest `false`.

Aktuelle Datei: `g1clock.geo`, 11476 Byte, SHA256
`1705d9f32bc085e5f6b6f6787a0aa013b1ac04b9244247ccdbb6bc1fcb575b54`
(nach `WORLD` kopieren, alte ersetzen). Kein GitHub-Upload erfolgt.
