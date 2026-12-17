# Testbericht – Uhr Wecker Stoppuhr (GeoWorks 1.x)

Status: **noch nicht nativ getestet** – Vorlage für den ersten
Laufzeittest. Erst nach ausgefülltem Bericht darf
`native_runtime_tested` in `project.json` geändert werden.

## Getestete Datei

- Datei: `g1clock.geo`
- Größe: 6160 Byte
- SHA256: `2c8fc9dd539d8e5b4b252b530d421a9344aa305dce07ce257b45084d50a2ccf2`
- Gebaut: 12.12.2026 mit pcgeos-1-sdk-v2 (Commit `8ff60e9`),
  NASM 2.16.01, ohne `--target-root`
- Token: `G1CK`, Kernel 622.3, UI 693.0

## Zielkonfiguration (ausfüllen)

- GeoWorks-/Ensemble-Version:
- DOS-Version / Emulator (falls zutreffend):
- Grafiktreiber / Auflösung:
- Installation: Testkopie, `g1clock.geo` in `WORLD` abgelegt: ja / nein
- Datum des Tests:
- Tester:

## Ablauf

1. GEOS sauber beenden, `g1clock.geo` in `WORLD` einer **Testkopie**
   der Installation legen, GEOS neu starten.
2. „Uhr Wecker Stoppuhr“ im GeoManager öffnen.
3. Punkte unten der Reihe nach prüfen und abhaken; Auffälligkeiten
   direkt unter dem jeweiligen Punkt notieren (Foto/Screenshot hilft).

## Prüfpunkte

### Start und Uhr

- [ ] App startet ohne Fehlermeldung / Absturz
- [ ] Angezeigte Uhrzeit stimmt mit der Systemzeit überein
- [ ] Sekunden laufen sichtbar weiter (Doppelpunkt blinkt)
- [ ] Wochentag korrekt hervorgehoben, Datum korrekt
- [ ] Anzeige bleibt aktuell, ohne dass Tasten gedrückt werden
      (prüft die Tick-Selbstnachricht `MSG_CLOCK_TICK`)

### Fenster

- [ ] Kleines Fenster: Anzeige kompakt und lesbar
- [ ] Maximiert: große LED-Ziffern, Layout skaliert mit
- [ ] Verkleinern/Vergrößern zeichnet sauber neu
- [ ] Überdecken und Freilegen stellt die Anzeige wieder her
- [ ] Minimieren und Wiederherstellen funktioniert
- [ ] Anzeige sitzt richtig im Fenster (kein Versatz)

### Tastatur

- [ ] `W` öffnet/schließt den Wecker-Stellmodus
- [ ] `H` / `M` / Tab wählen Stunde bzw. Minute
- [ ] `+` / `-` ändern das gewählte Feld (mit Überlauf 23→0, 59→0)
- [ ] Eingabe / Esc beenden das Stellen
- [ ] `E` schaltet den Wecker ein/aus
- [ ] Leertaste startet/stoppt die Stoppuhr
- [ ] `R` nimmt eine Rundenzeit
- [ ] `Z` setzt die Stoppuhr zurück
- [ ] Keine Taste wirkt doppelt (Loslassen wird ignoriert)

### Maus

- [ ] Schaltflächen unten reagieren auf Klicks
      (`WECKER | EIN/AUS | START/STOPP | RUNDE`)
- [ ] Im Stellmodus: `- | + | STD/MIN | FERTIG` funktionieren

### Wecker

- [ ] Weckzeit stellen schaltet den Wecker automatisch ein
- [ ] Statuszeile zeigt `WECKER HH:MM EIN` bzw. `KEIN WECKER`
- [ ] Wecker löst zur eingestellten Minute aus (Blinkanzeige)
- [ ] Piepton hörbar, ohne Störung anderer Klänge
- [ ] `S` gibt +5 Minuten Schlummerzeit, Wecker löst erneut aus
- [ ] Beliebige andere Taste/Schaltfläche stoppt das Klingeln
- [ ] Klingeln endet spätestens mit der Weckminute, nur einmal
      pro Minute

### Stoppuhr

- [ ] Start/Stopp läuft in Hundertsteln mit
- [ ] Pause und Weiterlauf summieren korrekt
- [ ] Rundenzeit wird angezeigt
- [ ] Zurücksetzen im Stand funktioniert

### Beenden

- [ ] Fenster schließen / App beenden ohne Absturz
- [ ] Erneutes Öffnen funktioniert (Vorgabe `KEIN WECKER`, 07:00)

## Annahmen aus der README – Ergebnis

| Annahme | trägt / trägt nicht | Beobachtung |
|---|---|---|
| Datum/Uhrzeit über DOS `INT 21h` AH=2Ah/2Ch | | |
| Tick-Selbstnachricht `MSG_CLOCK_TICK` (0B00h), `MF_FORCE_QUEUE`=4000h | | |
| Tastatur: Nachricht 007Bh, `CL`=Zeichen, `DL` Bit 7 = Loslassen | | |
| Maus: Nachricht 00C3h, `CX`/`DX` = Position | | |
| PC-Lautsprecher über PIT Kanal 2 / Port 61h | | |
| `TimerSleep`-Einheit = 1/60 s | | |
| Zustandsspeicher DGROUP 0C0h–0FDh | | |
| Fensterkoordinaten ab 0,0 (`GrGetWinBounds`) | | |

## Ergebnis

- Gesamtergebnis: bestanden / bestanden mit Einschränkungen /
  nicht bestanden
- Einschränkungen / Fehler:
- Nächste Schritte (z. B. Flag abschalten, Parameter korrigieren):
- `native_runtime_tested` darf auf `true` gesetzt werden: ja / nein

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

## Update 12.12.2026 – Systemschrift/Flacker-Fix/Grafik

Johannes' Retest der vorherigen Version (10180 Byte, SHA256
`5dcad297…`) auf seinem GeoWorks 1.2.8: Icons da, alle drei Apps
(Uhr, Squad Brücke, Kronenreich) starten und funktionieren
prinzipiell. Daraufhin nur die Uhr verbessert:

- Alle Texte in GeoWorks-Systemschrift Berkeley (Font-ID 0202h,
  GrSetFont 366 / GrSetTextColor 359 / GrDrawText 330), Punktgröße
  fensterabhängig 9–22 pt; eigene Pixel-Schrift entfernt. Große
  Uhrzeit und kleine Stoppuhr-Ziffern bleiben 7-Segment.
- Tick zeichnet nur geänderte Bereiche (Sekunden/Doppelpunkt,
  HH:MM bei Minutenwechsel, Stoppuhr nur laufend, Status/Datum/
  Buttons nur bei Änderung) statt Vollbild pro Tick.
- Abgeschrägte Segmente, Geister-8 dunkelgrau, Glanzkante,
  Plusform-Doppelpunkte, Buttons mit Lichtkante/Schatten.
- Stoppuhr-Bug behoben: `compute_now_cs` vergaß die Sekunden
  (Sprung auf 23:59:59.xx), zählt jetzt korrekt.

Getestete Datei: `g1clock.geo`, 11364 Byte, SHA256
`459bdc2b956db79747807da13f1f2b9d2ca4f799d96c5d25a7db10ee828f75f5`,
SDK-Build (NASM 2.16.01, Icon-Patch), `sdk.pl inspect` ohne
Warnungen (11 Ressourcen, Icon erhalten).

Host-Tests: `test_logic.py` 11 Tests OK (inkl. Schriftgrößen,
Textbreiten, Tick-Flags), `check_source.py` OK (212 Labels,
Ordinale inkl. 330/359/366, DGROUP 0C0h–0FFh).

DOSBox-Laufzeittest (Kopie des deutschen GeoWorks 1.2.8, SVGA
800×600, nur lokale Referenz): Icon im GeoManager sichtbar, App
startet, Berkeley-Schrift in allen Texten sichtbar (Screenshots
geprüft), Wecker per Maus gestellt (WECKER STELLEN 07:00 →
08:01 EIN, Unterstrich und +/-/STD/MIN/FERTIG-Buttons),
Stoppuhr Start (00:00:04.73) / Runde (00:00:05.55) / Stopp
(00:00:09.07) korrekt, Klingeln (Testvariante Wecker +3 min):
rote Ziffern, „WECKER! S +5 MIN“, Buttons +5 MIN/AUS, AUS stoppt
und stellt Normalanzeige wieder her. Maximiert (800×600, 20 pt)
und klein (320×180, 9 pt, Testvariante) lesbar, Layout skaliert.
Tastaturbedienung in DOSBox nicht nachweisbar (Fokus; Maus
vollständig geprüft, Eingabe-Code unverändert) – Retest-Punkt.

Offen: Johannes' Retest dieser Version auf seinem System
(inkl. Tastatur W/E/Leertaste/R/Z/S und Flacker-Eindruck);
`native_runtime_tested` bleibt bis dahin `false`. Kein
GitHub-Upload.


## Update 12.12.2026 – Datum/Wochenbeginn (Johannes' Korrekturen)

Johannes' Retest der verbesserten Version (11364 Byte): alles viel
besser und gut zu lesen. Korrekturen umgesetzt: Datum deutsch
`SA., 12. DEZ. 2026`, Wochentagsreihe `MO. DI. MI. DO. FR. SA. SO.`
mit Hervorhebung an der Anzeigeposition (SA. vorletzte).

- [x] DOSBox-Test (Kopie GeoWorks 1.2.8): Reihe MO.–SO., SA. hell
      hervorgehoben, Datum `SA., 12. DEZ. 2026` (Screenshot)
- [x] Host-Tests 12 OK, statischer Check OK, Inspect ohne Warnungen
- [ ] Johannes' Retest dieser Version auf seinem System

Getestete Datei: `g1clock.geo`, 11396 Byte, SHA256
`940199446c012d02514d247ab0a5158a0e6659bd0c80136757d532df6220881d`.
Kein GitHub-Upload.

## Update 17.12.2026 – Tasten-Entprellung (Basebox)

Entprellung wie GeoWecker eingebaut: dieselbe Taste innerhalb von
35 Hundertsteln nur einmal annehmen (`ST_LASTKEY` 0A8h,
`ST_LASTKEY_CS` 0AAh, Prüfung am Kopf von `kbd_char`). Alle Tasten:
`W`/`E`/Leertaste/`R`/`Z`/`S` plus Stellmodus
`+`/`-`/`H`/`M`/Tab/Eingabe/Esc. Anzeige/Berkeley/deutsches
Datum/Woche ab MO. unverändert, Icon/Vorschau Hash-gleich.

Getestete Datei: `g1clock.geo`, 11476 Byte, SHA256
`1705d9f32bc085e5f6b6f6787a0aa013b1ac04b9244247ccdbb6bc1fcb575b54`,
SDK-Build `perl sdk.pl build --project ../geoworks-clock`
(NASM 3.02), Inspect ohne Warnungen. Host-Tests: 13 OK (inkl.
Entprell-Modell), Quellcheck OK (215 Labels, DGROUP 0A8h..0FFh).

Basebox, eigene Testkopie GeoWorks 1.2.8 deutsch, SVGA 800×600,
Screenshots `~/workspace/clock-test/shots/`:

- [x] Start über GeoManager-Icon („Uhr Wecker Stop…“, 11.476 Byte
      in der Statuszeile), Berkeley, MO.–SO., deutsches Datum
- [x] `E` genau einmal: EIN, zweites `E` AUS (Kontrolle alte Datei:
      `E` schaltete doppelt zurück auf `KEIN WECKER`)
- [x] Leertaste genau einmal: Stoppuhr läuft, zweites Mal Stopp
      (alte Datei: Start+Stopp in einem Druck)
- [x] `R` Runde (00:00:04.23), `Z` Reset (deutsches Layout:
      Automation sendet Y für Z)
- [x] `W` Stellmodus genau einmal, `+` 07→08 und Minute 00→01 je
      ein Schritt, `-` zurück, Tab/`H`/`M` Feldwechsel,
      Eingabe und Esc beenden das Stellen je einmal
- [x] Maus: EIN/AUS, START, RUNDE; Fokus-Klick in die Fensterfläche
- [x] Klein und maximiert ohne Überlagerung, kein sichtbares
      Flackern, Minimieren/Wiederherstellen
- [x] Schließen (Alt+F4), Neustart über Icon, Vorgabe
      `KEIN WECKER` 07:00, `E` wieder genau einmal
- [x] Mitternacht 23:59 → 00:00, Datum/Wochentag wechseln korrekt
- [ ] Klingeln/`S`: Wecker 00:08/00:09/00:11 löste in Basebox
      nicht aus; mit der alten Datei (00:14) ebenfalls nicht –
      vorbestehend, kein Rückschritt. `S` nur Quelle/Host-Test.
- [ ] Johannes' Retest auf seinem System (inkl. Klingeln/`S`)

Kein GitHub-Upload. `native_runtime_tested` bleibt `false`.
