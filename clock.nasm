; SPDX-License-Identifier: MIT
; Uhr - Wecker - Stoppuhr fuer GeoWorks Ensemble 1.2 (pcgeos-1-sdk-v2)
; LED-Anzeige: schwarzer Grund, gruene 7-Segment-Ziffern, Wochentag, Datum.
; Kein Wetter, kein Akku, keine Nachrichten.
;
; Texte (Status, Wochentage, Datum, STOPP/RUNDE, Schaltflaechen,
; Einstell-/Alarmtexte, Hundertstel und Rundenzeit) zeichnet die
; GeoWorks-Systemschrift Berkeley (Font-ID 0202h) ueber GrSetFont/
; GrSetTextColor/GrDrawText. Nur die grosse Uhrzeit und die kleinen
; Stoppuhr-Ziffern bleiben 7-Segment-Grafik (LED-Charakter, keine
; Zitterbreiten durch Proportionalschrift). Die Punktgroesse haengt an
; der Fenstergröße (siehe draw_all); Textbreiten werden mit einer
; Zeichentabelle geschaetzt, weil das SDK keine Textbreiten-API belegt.
; Umlaute/eszett kommen in den Texten nicht vor (Umschreibung, z. B.
; MRZ fuer Maerz), daher kein Zeichensatz-Risiko.
;
; Flackern: Der Tick zeichnet nur geaenderte Bereiche neu
; (Sekundenziffern/blinkender Doppelpunkt, bei Minutenwechsel die
; Uhrziffern, Stoppuhr nur bei laufender Stoppuhr, Status/Datum/
; Wochentag/Schaltflaechen nur bei Aenderung). Vollbild nur bei
; Expose, Fenstergroessenwechsel und Bedienaktionen.
;
; Zielprofil des SDK: Ensemble 1.2, Kernel 622.3, UI 693.0, CPU 8086.
; Nur die im SDK dokumentierten Kernel-Ordinale werden per KCALL benutzt:
;   149 GeodeGetProcessHandle, 169 ObjMessage, 184 TimerSleep,
;   211/212 GrCreateState/GrDestroyState, 330 GrDrawText,
;   336 GrFillRect, 355 GrSetAreaColor, 359 GrSetTextColor,
;   366 GrSetFont, 440 GrGetWinBounds, 446/447 GrBegin/EndUpdate,
;   489 ObjCallSuperNoLock.
; Nicht im SDK belegt und daher als Annahme markiert (siehe README):
;   - Datum/Uhrzeit ueber DOS INT 21h AH=2Ah/2Ch (USE_DOS_TIME)
;   - periodische Selbstnachricht MSG_CLOCK_TICK per ObjMessage an den
;     eigenen Prozess (Handle:0) mit MF_FORCE_QUEUE=4000h (USE_POLL_LOOP)
;   - Tastatur-/Mausnachrichten 007Bh/00C3h mit den Parametern spaeterer
;     PC/GEOS-Versionen (CX=Zeichen bzw. CX/DX=Position)
;   - PC-Lautsprecher-Piepton ueber PIT/Port 61h (USE_SPEAKER_BEEP)
; Alle Annahmen sind einzeln abschaltbar.
%include "ensemble12.inc"

%define PROCESS_CLASS   0x40
%define USE_DOS_TIME    1
%define USE_POLL_LOOP   1
%define USE_SPEAKER_BEEP 1
%define MSG_CLOCK_TICK  0x0b00
%define MF_FORCE_QUEUE  0x4000
%define FONT_BERKELEY   0x0202

; Farben (Palettenindizes, wie im SDK-Beispiel: 0=schwarz, 2=gruen,
; 7=hellgrau, 8=dunkelgrau, 10=hellgruen, 12=hellrot, 15=weiss)
%define COL_BLACK 0
%define COL_GHOST 2             ; Rahmen / Doppelpunkt dunkel (gruen)
%define COL_GHOSTSEG 8          ; Geister-8 (dunkelgrau, dezent)
%define COL_DIMTXT 2
%define COL_BTN   8             ; Schaltflaechen-Fuellung
%define COL_HILITE 7            ; Schaltflaechen-Lichtkante
%define COL_LED   10
%define COL_ALARM 12
%define COL_WHITE 15            ; Segment-Glanzkante

; Teil-Neuzeichnung (Flags fuer redraw_partial)
%define RD_CLOCK_SEC 1
%define RD_CLOCK_ALL 2
%define RD_STATUS    4
%define RD_BUTTONS   8
%define RD_WEEKDATE  16
%define RD_SW_DIGITS 32

; Zustand im DGROUP. Das SDK erzeugt 256 Byte DGROUP, Prozessklasse bei
; 40h; das SDK-Beispiel benutzt 0E0h als Arbeitsbereich. Wir belegen
; 0C0h..0FFh plus 0A8h..0ADh fuer die Tasten-Entprellung (wie GeoWecker)
; und lassen den Rest frei.
%define ST_LASTKEY  0xa8        ; db letzte angenommene Taste (Entprellung)
%define ST_LASTKEY_CS 0xaa      ; dd Zeitpunkt der letzten Taste (Hundertstel)
%define ST_WIN      0xc0        ; dw Fensterhandle, 0 = keins
%define ST_MODE     0xc2        ; db 0=normal, 1=Wecker stellen
%define ST_AL_ON    0xc3        ; db Wecker ein
%define ST_AL_H     0xc4        ; db Weckstunde
%define ST_AL_M     0xc5        ; db Weckminute
%define ST_RING     0xc6        ; db Wecker klingelt
%define ST_FIELD    0xc7        ; db 0=Stunde, 1=Minute
%define ST_SW_RUN   0xc8        ; db Stoppuhr laeuft
%define ST_LAP_OK   0xc9        ; db Rundenzeit vorhanden
%define ST_FIRED_H  0xca        ; db zuletzt ausgeloeste Stunde (0FFh=keine)
%define ST_FIRED_M  0xcb        ; db zuletzt ausgeloeste Minute
%define ST_POLL     0xcc        ; db Poll-Schleife aktiv
%define ST_MAGIC    0xcd        ; db 0A5h = Zustand initialisiert
%define ST_LAST_S   0xce        ; db zuletzt gezeichnete Sekunde
%define ST_BLINK    0xcf        ; db Blinkphase
%define ST_HOUR     0xd0        ; db aktuelle Stunde
%define ST_MIN      0xd1        ; db aktuelle Minute
%define ST_SEC      0xd2        ; db aktuelle Sekunde
%define ST_CENTI    0xd3        ; db Hundertstel (DOS)
%define ST_DOW      0xd4        ; db Wochentag 0=So .. 6=Sa
%define ST_DAY      0xd5        ; db Tag
%define ST_MONTH    0xd6        ; db Monat 1..12
%define ST_YEAR     0xd8        ; dw Jahr
%define ST_W        0xda        ; dw Fensterbreite
%define ST_H        0xdc        ; dw Fensterhoehe
%define ST_GSTATE   0xde        ; dw aktueller GState
%define ST_SW_START 0xe0        ; dd Startzeit Stoppuhr (Hundertstel seit Mitternacht)
%define ST_SW_ACCUM 0xe4        ; dd angesammelte Stoppuhrzeit
%define ST_LAP      0xe8        ; dd Rundenzeit
%define ST_ELAPSED  0xec        ; dd aktuelle Stoppuhrzeit
%define ST_TMP32    0xf0        ; dd Arbeitsbereich
%define ST_TX       0xf4        ; dw Textcursor x
%define ST_TY       0xf6        ; dw Textcursor y (Oberkante der Zeile)
%define ST_TCOL     0xf8        ; db Textfarbe
%define ST_DHL      0xf8        ; db Alias: Segment-Glanz an/aus (nur in draw_digit)
%define ST_FSIZE    0xf9        ; db Berkeley-Punktgroesse
%define ST_DVAL     0xfa        ; db Ziffernwert fuer draw_digit
%define ST_DCOL     0xfb        ; db Ziffernfarbe (in draw_digit: aktuelle Segmentfarbe)
%define ST_SW_H     0xfc        ; db Stoppuhr-Anzeige Stunde
%define ST_SW_M     0xfd        ; db Stoppuhr-Anzeige Minute
%define ST_PREVPACK 0xfe        ; db zuletzt gezeichnet: Bit7=Klingeln, Bit0-5=Minute
%define ST_PREVDAY  0xff        ; db zuletzt gezeichneter Tag

G1_METHOD 0x0a01, app_open
G1_METHOD 0x0a03, app_close
G1_METHOD 0x0004, meta_attach
G1_METHOD 0x0049, view_exposed
G1_METHOD 0x0057, view_closed
G1_METHOD 0x007b, kbd_char
G1_METHOD 0x00c3, start_select
G1_METHOD MSG_CLOCK_TICK, clock_tick

; ---------------------------------------------------------------- Lebenszyklus
app_open:
 push es
 pop ds
 ; Eintrittsregister sichern: ObjCallSuperNoLock braucht AX=0A01h
 ; (Nachricht) unveraendert, wie in Johannes' laufender Schnecke-App.
 ; update_time (DOS-Zeit) zerstoert AX - das war der stille Abbruch.
 push ax
 push cx
 push dx
 push bp
 push si
 push di
 cmp byte [ST_MAGIC],0xa5
 je .ready
 mov byte [ST_MAGIC],0xa5
 mov word [ST_WIN],0
 mov byte [ST_MODE],0
 mov byte [ST_AL_ON],0           ; Vorgabe: KEIN WECKER
 mov byte [ST_AL_H],7
 mov byte [ST_AL_M],0
 mov byte [ST_RING],0
 mov byte [ST_FIELD],0
 mov byte [ST_SW_RUN],0
 mov byte [ST_LAP_OK],0
 mov byte [ST_FIRED_H],0xff
 mov byte [ST_FIRED_M],0xff
 mov byte [ST_POLL],0
 mov byte [ST_LAST_S],0xff
 mov byte [ST_BLINK],0
 mov byte [ST_PREVPACK],0xff
 mov byte [ST_PREVDAY],0xff
 mov byte [ST_FSIZE],12
 mov word [ST_W],640
 mov word [ST_H],350
 mov byte [ST_LASTKEY],0
 xor ax,ax
 mov [ST_LASTKEY_CS],ax
 mov [ST_LASTKEY_CS+2],ax
 xor ax,ax
 mov [ST_SW_START],ax
 mov [ST_SW_START+2],ax
 mov [ST_SW_ACCUM],ax
 mov [ST_SW_ACCUM+2],ax
 mov [ST_LAP],ax
 mov [ST_LAP+2],ax
 mov [ST_ELAPSED],ax
 mov [ST_ELAPSED+2],ax
.ready:
 call update_time
 pop di
 pop si
 pop bp
 pop dx
 pop cx
 pop ax
 mov di,PROCESS_CLASS
 KCALL 489                       ; ObjCallSuperNoLock
 retf

app_close:
 mov byte [ST_POLL],0
 mov byte [ST_RING],0
 mov word [ST_WIN],0
 xor cx,cx                       ; kein eigener Zustandsblock zu sichern
 retf

meta_attach:
 mov di,PROCESS_CLASS
 KCALL 489
 retf

view_closed:
 mov byte [ST_POLL],0
 mov word [ST_WIN],0
 mov di,PROCESS_CLASS
 KCALL 489
 retf

view_exposed:
 mov [ST_WIN],cx                 ; CX = Fensterhandle
 call update_time
 call check_alarm
 call update_stopwatch
 mov di,cx
 KCALL 211                       ; GrCreateState -> DI
 mov [ST_GSTATE],di
 KCALL 446                       ; GrBeginUpdate
 call draw_all
 KCALL 447                       ; GrEndUpdate
 mov di,[ST_GSTATE]
 KCALL 212                       ; GrDestroyState
%if USE_POLL_LOOP
 cmp byte [ST_POLL],0
 jne .done
 mov byte [ST_POLL],1
 call queue_tick
%endif
.done:
 retf

; ------------------------------------------------------------ Periodischer Tick
; Das SDK belegt keinen Timer-Start. Ersatz: Selbstnachricht an den eigenen
; Prozess, dazwischen TimerSleep. Siehe README, Abschnitt Annahmen.
; Neu gezeichnet werden nur geaenderte Bereiche (Flags in BL).
clock_tick:
 cmp byte [ST_POLL],1            ; 0=aus, 2=Tick laeuft schon (synchron
 jne .done                       ; zugestellt, wie Schnecke-App abfangen)
 cmp word [ST_WIN],0
 je .stop
 mov byte [ST_POLL],2
 call update_time
 call check_alarm
 call update_stopwatch
 xor bl,bl                       ; BL = Neuzeichnungs-Flags
 mov al,[ST_SEC]
 cmp al,[ST_LAST_S]
 je .same_second
 mov [ST_LAST_S],al
 xor byte [ST_BLINK],1
 or bl,RD_CLOCK_SEC              ; Sekunden + blinkende Doppelpunkte
 cmp byte [ST_RING],0
 je .same_second
 or bl,RD_CLOCK_ALL|RD_STATUS    ; Klingel-Blinken: Ziffern + Status
%if USE_SPEAKER_BEEP
 push bx
 call speaker_beep
 pop bx
%endif
.same_second:
 ; Klingeln begonnen/beendet? Dann Status, Schaltflaechen, Ziffernfarbe.
 mov al,[ST_PREVPACK]
 and al,0x80
 xor ah,ah
 cmp byte [ST_RING],0
 je .ring_cmp
 mov ah,0x80
.ring_cmp:
 cmp al,ah
 je .ring_same
 or bl,RD_CLOCK_ALL|RD_STATUS|RD_BUTTONS
.ring_same:
 ; Minute gewechselt? Dann HH:MM (und um Mitternacht Datum/Wochentag).
 mov al,[ST_PREVPACK]
 and al,0x3f
 cmp al,[ST_MIN]
 je .min_same
 or bl,RD_CLOCK_ALL
 cmp byte [ST_HOUR],0
 jne .min_same
 cmp byte [ST_MIN],0
 jne .min_same
 or bl,RD_WEEKDATE
.min_same:
 mov al,[ST_DAY]
 cmp al,[ST_PREVDAY]
 je .day_same
 or bl,RD_WEEKDATE
.day_same:
 cmp byte [ST_SW_RUN],0          ; Stoppuhr nur, wenn sie laeuft
 je .sw_same
 or bl,RD_SW_DIGITS
.sw_same:
 ; Zuletzt-Gezeichnet-Stand fortschreiben
 mov al,[ST_MIN]
 cmp byte [ST_RING],0
 je .pack
 or al,0x80
.pack:
 mov [ST_PREVPACK],al
 mov al,[ST_DAY]
 mov [ST_PREVDAY],al
 test bl,bl
 jz .sleep
 mov al,bl
 call redraw_partial
.sleep:
 mov ax,6                        ; ca. 0,1 s bei 60 Ticks/s (Annahme)
 KCALL 184                       ; TimerSleep
 cmp byte [ST_POLL],2            ; waehrend Sleep geschlossen?
 jne .done
 mov byte [ST_POLL],1
 cmp word [ST_WIN],0
 je .stop
 call queue_tick
.done:
 retf
.stop:
 mov byte [ST_POLL],0
 retf

queue_tick:
 KCALL 149                       ; GeodeGetProcessHandle -> BX
 xor si,si                       ; Prozess-Optr = Handle:0
 mov ax,MSG_CLOCK_TICK
 xor cx,cx
 xor dx,dx
 xor bp,bp
 mov di,MF_FORCE_QUEUE
 KCALL 169                       ; ObjMessage
 ret

; Vollbild neu zeichnen (Expose-Ersatz bei Bedienung/Groessenwechsel).
redraw_full:
 cmp word [ST_WIN],0
 je .done
 mov di,[ST_WIN]
 KCALL 211                       ; GrCreateState -> DI
 mov [ST_GSTATE],di
 call draw_all
 mov di,[ST_GSTATE]
 KCALL 212                       ; GrDestroyState
.done:
 ret

; Nur Bereiche nach Flags in AL neu zeichnen. Hat sich die
; Fenstergroesse geaendert, wird daraus ein Vollbild.
redraw_partial:
 cmp word [ST_WIN],0
 je .done
 push bp
 mov bp,sp
 push ax                         ; [bp-2] Flags
 mov di,[ST_WIN]
 KCALL 211                       ; GrCreateState -> DI
 mov [ST_GSTATE],di
 KCALL 440                       ; GrGetWinBounds -> AX,BX,CX,DX
 sub cx,ax
 sub dx,bx
 cmp cx,[ST_W]
 jne .full
 cmp dx,[ST_H]
 jne .full
 test byte [bp-2],RD_STATUS
 jz .no_status
 call draw_status
.no_status:
 test byte [bp-2],RD_CLOCK_ALL
 jz .no_clock_all
 mov al,1
 call draw_clock
 jmp .clock_done
.no_clock_all:
 test byte [bp-2],RD_CLOCK_SEC
 jz .clock_done
 xor al,al
 call draw_clock
.clock_done:
 test byte [bp-2],RD_WEEKDATE
 jz .no_weekdate
 call draw_weekday_date
.no_weekdate:
 test byte [bp-2],RD_SW_DIGITS
 jz .no_sw
 xor al,al
 call draw_stopwatch
.no_sw:
 test byte [bp-2],RD_BUTTONS
 jz .sections_done
 call draw_buttons
.sections_done:
 mov di,[ST_GSTATE]
 KCALL 212                       ; GrDestroyState
 add sp,2
 pop bp
.done:
 ret
.full:
 call draw_all
 mov di,[ST_GSTATE]
 KCALL 212                       ; GrDestroyState
 add sp,2
 pop bp
 ret
; ------------------------------------------------------------------- Zeitbasis
; Annahme: DOS-Uhr. INT 21h AH=2Ch liefert CH=Std CL=Min DH=Sek DL=1/100,
; AH=2Ah liefert AL=Wochentag (0=So) CX=Jahr DH=Monat DL=Tag.
update_time:
%if USE_DOS_TIME
 push bx
 push cx
 push dx
 mov ah,0x2c
 int 0x21
 mov [ST_HOUR],ch
 mov [ST_MIN],cl
 mov [ST_SEC],dh
 mov [ST_CENTI],dl
 mov ah,0x2a
 int 0x21
 mov [ST_DOW],al
 mov [ST_YEAR],cx
 mov [ST_MONTH],dh
 mov [ST_DAY],dl
 pop dx
 pop cx
 pop bx
%endif
 ret

; ST_TMP32 = Hundertstel seit Mitternacht aus ST_HOUR..ST_CENTI
compute_now_cs:
 push bx
 push cx
 push dx
 xor ah,ah
 mov al,[ST_HOUR]
 mov bx,60
 mul bx                          ; AX = Stunde*60
 xor ch,ch
 mov cl,[ST_MIN]
 add ax,cx
 mov bx,60
 mul bx                          ; DX:AX = Minuten*60 = Sekunden
 mov bx,100
 push dx
 mul bx                          ; AX = low*100, DX = Uebertrag
 mov [ST_TMP32],ax
 mov cx,dx
 pop ax                          ; AX = high
 mul bx                          ; AX = high*100
 add ax,cx
 mov [ST_TMP32+2],ax
 xor ah,ah
 mov al,[ST_SEC]                 ; Sekunden fehlten hier (Stoppuhr sprang
 mov bx,100                      ; sonst um Mitternacht zurueck)
 mul bx
 add [ST_TMP32],ax
 adc word [ST_TMP32+2],0
 xor ah,ah
 mov al,[ST_CENTI]
 add [ST_TMP32],ax
 adc word [ST_TMP32+2],0
 pop dx
 pop cx
 pop bx
 ret

check_alarm:
 cmp byte [ST_RING],0
 je .not_ringing
 mov al,[ST_MIN]                 ; Klingeln endet mit der Weckminute
 cmp al,[ST_AL_M]
 je .done
 mov byte [ST_RING],0
.not_ringing:
 cmp byte [ST_AL_ON],0
 je .done
 mov al,[ST_HOUR]
 cmp al,[ST_AL_H]
 jne .done
 mov al,[ST_MIN]
 cmp al,[ST_AL_M]
 jne .done
 mov al,[ST_FIRED_H]             ; nur einmal pro Weckminute ausloesen
 cmp al,[ST_HOUR]
 jne .fire
 mov al,[ST_FIRED_M]
 cmp al,[ST_MIN]
 je .done
.fire:
 mov al,[ST_HOUR]
 mov [ST_FIRED_H],al
 mov al,[ST_MIN]
 mov [ST_FIRED_M],al
 mov byte [ST_RING],1
.done:
 ret

; ST_ELAPSED aus ST_SW_ACCUM plus laufendem Anteil; Anzeige ST_SW_H/M und
; Rueckgabe AL=Sekunde, AH=Hundertstel der Stoppuhr.
update_stopwatch:
 push bx
 push cx
 push dx
 mov ax,[ST_SW_ACCUM]
 mov [ST_ELAPSED],ax
 mov ax,[ST_SW_ACCUM+2]
 mov [ST_ELAPSED+2],ax
 cmp byte [ST_SW_RUN],0
 je .convert
 call compute_now_cs             ; ST_TMP32 = jetzt
 mov ax,[ST_TMP32]
 sub ax,[ST_SW_START]
 mov dx,[ST_TMP32+2]
 sbb dx,[ST_SW_START+2]
 jnc .add
 add ax,0xd600                   ; +8640000 = ein Tag in Hundertsteln
 adc dx,0x0083                   ; 8640000 = 0083D600h
.add:
 add [ST_ELAPSED],ax
 adc [ST_ELAPSED+2],dx
.convert:
 ; ST_ELAPSED kopieren, weil split_cs den Arbeitsbereich zerstoert
 mov ax,[ST_ELAPSED]
 mov [ST_TMP32],ax
 mov ax,[ST_ELAPSED+2]
 mov [ST_TMP32+2],ax
 call split_cs                   ; AL=Std AH=Min BL=Sek BH=Hundertstel
 mov [ST_SW_H],al
 mov [ST_SW_M],ah
 mov ax,bx                       ; AL=Sekunde AH=Hundertstel
 pop dx
 pop cx
 pop bx
 ret

; ST_TMP32 (Hundertstel) zerlegen: AL=Std AH=Min BL=Sek BH=Hundertstel.
; Zerstoert ST_TMP32.
split_cs:
 push cx
 push dx
 mov bx,100
 call div32_16                   ; AX = Hundertstel-Rest
 push ax
 mov bx,60
 call div32_16                   ; AX = Sekunden
 push ax
 mov bx,60
 call div32_16                   ; AX = Minuten, ST_TMP32 = Stunden
 mov cx,ax
 pop bx                          ; BL = Sekunden
 pop dx                          ; DL = Hundertstel
 mov bh,dl
 mov ah,cl                       ; AH = Minuten
 mov al,[ST_TMP32]               ; AL = Stunden (unter 24 bzw. gekappt)
 pop dx
 pop cx
 ret

; ST_TMP32 = ST_TMP32 / BX, AX = Rest. BX darf nicht 0 sein.
div32_16:
 push cx
 push dx
 mov ax,[ST_TMP32+2]
 xor dx,dx
 div bx                          ; AX = Quotient high, DX = Rest
 mov cx,ax
 mov ax,[ST_TMP32]
 div bx                          ; DX:AX / BX, AX = Quotient low, DX = Rest
 mov [ST_TMP32],ax
 mov [ST_TMP32+2],cx
 mov ax,dx
 pop dx
 pop cx
 ret

; -------------------------------------------------------------------- Aktionen
act_alarm_onoff:
 xor byte [ST_AL_ON],1
 mov byte [ST_FIRED_H],0xff
 mov byte [ST_FIRED_M],0xff
 mov byte [ST_RING],0
 ret

act_alarm_adjust:                 ; AL = +1 oder 0FFh (-1)
 cmp byte [ST_FIELD],0
 jne .minute
 add [ST_AL_H],al
 cmp byte [ST_AL_H],24
 jb .check_neg_h
 mov byte [ST_AL_H],0
 jmp .done
.check_neg_h:
 cmp byte [ST_AL_H],0xff
 jne .done
 mov byte [ST_AL_H],23
 jmp .done
.minute:
 add [ST_AL_M],al
 cmp byte [ST_AL_M],60
 jb .check_neg_m
 mov byte [ST_AL_M],0
 jmp .done
.check_neg_m:
 cmp byte [ST_AL_M],0xff
 jne .done
 mov byte [ST_AL_M],59
.done:
 mov byte [ST_AL_ON],1           ; Stellen schaltet den Wecker ein
 mov byte [ST_FIRED_H],0xff
 mov byte [ST_FIRED_M],0xff
 ret

act_snooze:                       ; +5 Minuten, Wecker bleibt ein
 mov byte [ST_RING],0
 mov byte [ST_AL_ON],1
 add byte [ST_AL_M],5
 cmp byte [ST_AL_M],60
 jb .done
 sub byte [ST_AL_M],60
 inc byte [ST_AL_H]
 cmp byte [ST_AL_H],24
 jb .done
 mov byte [ST_AL_H],0
.done:
 mov byte [ST_FIRED_H],0xff
 mov byte [ST_FIRED_M],0xff
 ret

act_sw_toggle:
 call update_time
 cmp byte [ST_SW_RUN],0
 jne .stop
 call compute_now_cs
 mov ax,[ST_TMP32]
 mov [ST_SW_START],ax
 mov ax,[ST_TMP32+2]
 mov [ST_SW_START+2],ax
 mov byte [ST_SW_RUN],1
 ret
.stop:
 call update_stopwatch
 mov ax,[ST_ELAPSED]
 mov [ST_SW_ACCUM],ax
 mov ax,[ST_ELAPSED+2]
 mov [ST_SW_ACCUM+2],ax
 mov byte [ST_SW_RUN],0
 ret

act_sw_lap:
 call update_time
 call update_stopwatch
 mov ax,[ST_ELAPSED]
 mov [ST_LAP],ax
 mov ax,[ST_ELAPSED+2]
 mov [ST_LAP+2],ax
 mov byte [ST_LAP_OK],1
 ret

act_sw_reset:
 mov byte [ST_SW_RUN],0
 mov byte [ST_LAP_OK],0
 xor ax,ax
 mov [ST_SW_ACCUM],ax
 mov [ST_SW_ACCUM+2],ax
 mov [ST_ELAPSED],ax
 mov [ST_ELAPSED+2],ax
 ret

; Schaltflaeche AL = 0..3, Bedeutung je nach Zustand (siehe draw_buttons)
act_button:
 cmp byte [ST_RING],0
 je .not_ringing
 cmp al,0
 je .snooze
 mov byte [ST_RING],0
 ret
.snooze:
 call act_snooze
 ret
.not_ringing:
 cmp byte [ST_MODE],1
 je .edit
 cmp al,0
 je .to_edit
 cmp al,1
 je .onoff
 cmp al,2
 je .sw
 cmp byte [ST_SW_RUN],0          ; Flaeche 3: Runde, im Stand Reset
 jne .lap
 call act_sw_reset
 ret
.lap:
 call act_sw_lap
 ret
.to_edit:
 mov byte [ST_MODE],1
 mov byte [ST_FIELD],0
 ret
.onoff:
 call act_alarm_onoff
 ret
.sw:
 call act_sw_toggle
 ret
.edit:
 cmp al,0
 je .minus
 cmp al,1
 je .plus
 cmp al,2
 je .field
 mov byte [ST_MODE],0
 ret
.minus:
 mov al,0xff
 call act_alarm_adjust
 ret
.plus:
 mov al,1
 call act_alarm_adjust
 ret
.field:
 xor byte [ST_FIELD],1
 ret

; --------------------------------------------------------------------- Eingabe
; Annahme spaeterer PC/GEOS-Versionen: CX=Zeichen (CL), DX=Flags
; (DL Bit 7 = Taste losgelassen), BP=Scan/Toggle.
; ACHTUNG (Johannes' Test + GeoWecker/Squad-Bruecke-Erfahrung):
; GeoWorks 1.2.8 liefert Druck UND Loslassen beide als Zeichen,
; DL-Bit7 traegt nicht. Ohne Entprellung schalten Umschalt-Tasten
; doppelt: W oeffnet den Wecker-Stellmodus und schliesst ihn beim
; Loslassen gleich wieder, E und Leertaste ebenso; auch +/-, Tab,
; Eingabe/Esc und S wuerden doppelt wirken. R/Z fielen nicht auf,
; weil sie (fast) idempotent sind. Daher wie GeoWecker: dieselbe
; Taste innerhalb von 35 Hundertsteln (0,35 s) nur einmal annehmen.
kbd_char:
 test dl,0x80
 jnz .done                       ; Loslassen ignorieren, falls markiert
 mov al,cl
 cmp al,'a'
 jb .upper
 cmp al,'z'
 ja .upper
 sub al,32
.upper:
 mov bl,al                       ; Zeichen sichern
 push bx
 call update_time
 call compute_now_cs             ; ST_TMP32 = jetzt (Hundertstel)
 pop bx
 cmp bl,[ST_LASTKEY]
 jne .key_accept
 mov ax,[ST_TMP32]
 sub ax,[ST_LASTKEY_CS]
 mov dx,[ST_TMP32+2]
 sbb dx,[ST_LASTKEY_CS+2]
 jnz .key_accept                 ; >655 Hundertstel oder Mitternacht
 cmp ax,35
 jb .done                        ; Loslass-Echo derselben Taste
.key_accept:
 mov [ST_LASTKEY],bl
 mov ax,[ST_TMP32]
 mov [ST_LASTKEY_CS],ax
 mov ax,[ST_TMP32+2]
 mov [ST_LASTKEY_CS+2],ax
 mov al,bl
 cmp byte [ST_RING],0
 je .not_ringing
 cmp al,'S'
 je .snooze
 mov byte [ST_RING],0            ; jede andere Taste stoppt das Klingeln
 jmp .redraw
.snooze:
 call act_snooze
 jmp .redraw
.not_ringing:
 cmp al,'W'                      ; Wecker stellen an/aus
 je .toggle_edit
 cmp al,'E'                      ; Wecker ein/aus
 je .onoff
 cmp al,' '                      ; Stoppuhr Start/Stopp
 je .sw
 cmp al,'R'                      ; Runde
 je .lap
 cmp al,'Z'                      ; Stoppuhr zuruecksetzen
 je .reset
 cmp byte [ST_MODE],1
 jne .done
 cmp al,'+'
 je .plus
 cmp al,'-'
 je .minus
 cmp al,'H'
 je .field_h
 cmp al,'M'
 je .field_m
 cmp al,9                        ; Tab wechselt das Feld
 je .field_next
 cmp al,13                       ; Eingabe beendet das Stellen
 je .finish
 cmp al,27                       ; Esc beendet das Stellen
 je .finish
 jmp .done
.toggle_edit:
 xor byte [ST_MODE],1
 mov byte [ST_FIELD],0
 jmp .redraw
.onoff:
 call act_alarm_onoff
 jmp .redraw
.sw:
 call act_sw_toggle
 jmp .redraw
.lap:
 call act_sw_lap
 jmp .redraw
.reset:
 call act_sw_reset
 jmp .redraw
.plus:
 mov al,1
 call act_alarm_adjust
 jmp .redraw
.minus:
 mov al,0xff
 call act_alarm_adjust
 jmp .redraw
.field_h:
 mov byte [ST_FIELD],0
 jmp .redraw
.field_m:
 mov byte [ST_FIELD],1
 jmp .redraw
.field_next:
 xor byte [ST_FIELD],1
 jmp .redraw
.finish:
 mov byte [ST_MODE],0
.redraw:
 call update_time
 call update_stopwatch
 call redraw_full
.done:
 retf

; Annahme: CX=x, DX=y der Auswahl. Schaltflaechen liegen im unteren
; Achtel des Fensters, vier gleich breite Felder.
start_select:
 push bx
 mov ax,[ST_H]
 mov bx,8
 push dx
 xor dx,dx
 div bx                          ; AX = H/8
 pop dx
 mov bx,[ST_H]
 sub bx,ax                       ; BX = Oberkante der Schaltflaechen
 cmp dx,bx
 jb .done
 mov ax,cx
 mov bx,4
 mul bx                          ; DX:AX = x*4
 mov bx,[ST_W]
 cmp bx,0
 je .done
 div bx                          ; AX = Feld 0..3 (ggf. groesser)
 cmp ax,3
 ja .done
 call act_button
 call update_time
 call update_stopwatch
 call redraw_full
.done:
 pop bx
 retf

; ------------------------------------------------------------- PC-Lautsprecher
; Annahme: PIT Kanal 2 + Port 61h wie unter DOS. Abschaltbar, siehe Kopf.
speaker_beep:
 push ax
 push cx
 mov al,0xb6
 out 0x43,al
 mov ax,1356                     ; 1193182/880 Hz
 out 0x42,al
 mov al,ah
 out 0x42,al
 in al,0x61
 or al,0x03
 out 0x61,al
 mov ax,9                        ; ca. 0,15 s bei 60 Ticks/s
 KCALL 184                       ; TimerSleep
 in al,0x61
 and al,0xfc
 out 0x61,al
 pop cx
 pop ax
 ret

; ----------------------------------------------------------------- Zeichenbasis
; Alle Zeichenroutinen: DS = DGROUP, BP/SI/DI bleiben erhalten,
; AX/BX/CX/DX duerfen zerstoert werden. Der GState wird bei jedem
; Kernel-Aufruf frisch aus ST_GSTATE geladen.
set_color:                        ; AL = Palettenindex (Flaechenfarbe)
 push ax
 push bx
 push cx
 push dx
 push si
 push bp
 push di
 xor ah,ah
 mov di,[ST_GSTATE]        ; GState-Handle frisch laden
 KCALL 355                       ; GrSetAreaColor
 pop di
 pop bp
 pop si
 pop dx
 pop cx
 pop bx
 pop ax
 ret

fill_rect:                        ; AX=x BX=y CX=Breite DX=Hoehe, Farbe gesetzt
 push bp
 push si
 push di
 add cx,ax                       ; CX = rechts
 add dx,bx                       ; DX = unten
 mov di,[ST_GSTATE]        ; GState-Handle frisch laden
 KCALL 336                       ; GrFillRect
 pop di
 pop si
 pop bp
 ret

draw_frame:                       ; AX=x BX=y CX=Breite DX=Hoehe, Farbe gesetzt
 push bp
 mov bp,sp
 push ax                         ; [bp-2] x
 push bx                         ; [bp-4] y
 push cx                         ; [bp-6] Breite
 push dx                         ; [bp-8] Hoehe
 mov cx,[bp-6]
 mov dx,1
 call fill_rect                  ; oben
 mov ax,[bp-2]
 mov bx,[bp-4]
 add bx,[bp-8]
 dec bx
 mov cx,[bp-6]
 mov dx,1
 call fill_rect                  ; unten
 mov ax,[bp-2]
 mov bx,[bp-4]
 mov cx,1
 mov dx,[bp-8]
 call fill_rect                  ; links
 mov ax,[bp-2]
 add ax,[bp-6]
 dec ax
 mov bx,[bp-4]
 mov cx,1
 mov dx,[bp-8]
 call fill_rect                  ; rechts
 add sp,8
 pop bp
 ret

; Rand = max(6, W/20). Rueckgabe AX, zerstoert CX/DX.
geom_margin:
 mov ax,[ST_W]
 mov cx,20
 xor dx,dx
 div cx
 cmp ax,6
 jae .ok
 mov ax,6
.ok:
 ret

; ------------------------------------------------------- Systemschrift Berkeley
; ST_TX/ST_TY = linke obere Ecke der Textzeile, ST_TCOL = Farbe,
; ST_FSIZE = Punktgroesse. GrDrawText bekommt TY unveraendert
; (y = Oberkante der Glyphen, im DOSBox-Test geprueft).
; Textbreiten schaetzt char_width_pct
; (Prozent der Punktgroesse, an einer Serifenschrift orientiert),
; weil die SDK-API keine Textbreiten-Abfrage belegt.
set_text_font:                    ; Berkeley + Textfarbe setzen, Register bleiben
 push ax
 push cx
 push dx
 push di
 mov di,[ST_GSTATE]
 mov cx,FONT_BERKELEY
 xor dh,dh
 mov dl,[ST_FSIZE]
 xor ah,ah                       ; kein Bruchteil
 KCALL 366                       ; GrSetFont
 xor ah,ah
 mov al,[ST_TCOL]
 mov di,[ST_GSTATE]
 KCALL 359                       ; GrSetTextColor
 pop di
 pop dx
 pop cx
 pop ax
 ret

char_width_pct:                   ; AL = Zeichen -> AX = Breite in % der Punktgroesse
 push bx
 cmp al,'A'
 jb .not_alpha
 cmp al,'Z'
 ja .not_alpha
 sub al,'A'
 xor bh,bh
 mov bl,al
 mov al,[cs:width_caps+bx]
 xor ah,ah
 pop bx
 ret
.not_alpha:
 cmp al,'0'
 jb .punct
 cmp al,'9'
 ja .punct
 mov ax,50                       ; Ziffern tabellarisch
 pop bx
 ret
.punct:
 cmp al,' '
 je .w25
 cmp al,'.'
 je .w25
 cmp al,','
 je .w25
 cmp al,':'
 je .w28
 cmp al,'/'
 je .w28
 cmp al,'-'
 je .w33
 cmp al,'!'
 je .w33
 cmp al,'('
 je .w33
 cmp al,')'
 je .w33
 cmp al,'+'
 je .w56
 cmp al,'<'
 je .w56
 cmp al,'>'
 je .w56
 cmp al,'='
 je .w56
 mov ax,50
 pop bx
 ret
.w25:
 mov ax,25
 pop bx
 ret
.w28:
 mov ax,28
 pop bx
 ret
.w33:
 mov ax,33
 pop bx
 ret
.w56:
 mov ax,56
 pop bx
 ret

; Geschaetzte Pixelbreite eines ASCIIZ-Textes im Codesegment.
; SI = Text, Rueckgabe AX, SI/BX/CX/DX bleiben erhalten.
text_width:
 push bx
 push cx
 push dx
 push si
 xor cx,cx                       ; Summe der Prozentbreiten
.loop:
 mov al,[cs:si]
 test al,al
 jz .done
 inc si
 push cx
 call char_width_pct
 pop cx
 add cx,ax
 jmp .loop
.done:
 mov ax,cx
 xor bh,bh
 mov bl,[ST_FSIZE]
 mul bx                          ; AX = Prozent * Punktgroesse
 mov bx,100
 xor dx,dx
 div bx                          ; AX = Pixel (Schaetzung)
 mov cx,ax
 mov bx,20
 xor dx,dx
 div bx
 add ax,cx                       ; +5 % Korrektur
 pop si
 pop dx
 pop cx
 pop bx
 ret

text_str:                         ; SI = ASCIIZ-Text im Codesegment
 push si
 push di
 call text_width
 push ax                         ; [sp] geschaetzte Breite
 call set_text_font
 mov bx,[ST_TY]                  ; BX = Oberkante
 mov ax,[ST_TX]
 xor cx,cx                       ; CX=0: NUL-terminiert
 mov di,[ST_GSTATE]
 push ds
 push cs
 pop ds                          ; DS:SI = Text im Codesegment
 KCALL 330                       ; GrDrawText
 pop ds
 pop ax
 add [ST_TX],ax                  ; Cursor um Schaetzbreite vorruecken
 pop di
 pop si
 ret

text_char:                        ; AL = einzelnes Zeichen
 push bp
 mov bp,sp
 xor ah,ah
 push ax                         ; [bp-2] Zeichen + NUL auf dem Stack
 push si
 push di
 call char_width_pct
 xor bh,bh
 mov bl,[ST_FSIZE]
 mul bx
 mov bx,100
 xor dx,dx
 div bx
 push cx
 mov cx,ax
 push bx
 mov bx,20
 xor dx,dx
 div bx
 add ax,cx                       ; +5 % Korrektur wie text_width
 pop bx
 pop cx
 push ax                         ; geschaetzte Breite
 call set_text_font
 mov bx,[ST_TY]
 mov ax,[ST_TX]
 xor cx,cx
 lea si,[bp-2]
 mov di,[ST_GSTATE]
 push ds
 push ss
 pop ds                          ; DS:SI = Zeichen auf dem Stack
 KCALL 330                       ; GrDrawText
 pop ds
 pop ax
 add [ST_TX],ax
 pop di
 pop si
 add sp,2
 pop bp
 ret

text_2digit:                      ; AL = 0..99
 push bx
 xor ah,ah
 mov bl,10
 div bl                          ; AL = Zehner, AH = Einer
 push ax
 add al,'0'
 call text_char
 pop ax
 mov al,ah
 add al,'0'
 call text_char
 pop bx
 ret

text_year:                        ; AX = Jahr
 push bx
 push dx
 mov bx,100
 xor dx,dx
 div bx                          ; AX = Jahrhundert, DX = Rest
 push dx
 call text_2digit
 pop ax
 call text_2digit
 pop dx
 pop bx
 ret

; --------------------------------------------------------------- 7-Segment-LED
; Abgeschraegte Segmente (Hauptrechteck plus duennere Endkappen),
; schmale Fugen, Geister-8 dunkelgruen, bei grossen Ziffern eine
; 1-px-Glanzkante. AX=x BX=y CX=Breite DX=Hoehe, ST_DVAL=Ziffer,
; ST_DCOL=Leuchtfarbe.
draw_digit:
 push bp
 mov bp,sp
 push ax                         ; [bp-2] x
 push bx                         ; [bp-4] y
 push cx                         ; [bp-6] Breite
 push dx                         ; [bp-8] Hoehe
 xor ax,ax
 push ax                     ; [bp-10] Segmentdicke
 xor ax,ax
 push ax                     ; [bp-12] Segmentmaske
 xor ax,ax
 push ax                     ; [bp-14] halbe Hoehe
 xor ax,ax
 push ax                     ; [bp-16] Fuge
 xor ax,ax
 push ax                     ; [bp-18] Leuchtfarbe (gerettet)
 mov ax,[bp-6]
 mov cx,7
 xor dx,dx
 div cx
 cmp ax,2
 jae .thick
 mov ax,2
.thick:
 mov [bp-10],ax
 mov ax,[bp-8]
 shr ax,1
 mov [bp-14],ax
 mov ax,[bp-10]
 mov cx,4
 xor dx,dx
 div cx
 mov [bp-16],ax                  ; Fuge = Dicke/4
 mov al,[ST_DCOL]
 mov [bp-18],al
 ; Geister-8 dunkel
 mov byte [ST_DCOL],COL_GHOSTSEG
 mov byte [ST_DHL],0
 mov al,COL_GHOSTSEG
 call set_color
 mov word [bp-12],0x7f
 call draw_segments
 ; Leuchtende Segmente mit Glanzkante
 mov al,[bp-18]
 mov [ST_DCOL],al
 mov byte [ST_DHL],1
 call set_color
 xor bh,bh
 mov bl,[ST_DVAL]
 cmp bl,9
 jbe .value_ok
 mov bl,0
.value_ok:
 mov al,[cs:seg_table+bx]
 xor ah,ah
 mov [bp-12],ax
 call draw_segments
 mov al,[bp-18]
 mov [ST_DCOL],al
 add sp,18
 pop bp
 ret

; Segmente nach Maske [bp-12] im Rahmen von draw_digit zeichnen.
; Segmentbits: a=1 b=2 c=4 d=8 e=16 f=32 g=64. SI = Dicke fuer hseg/vseg.
draw_segments:
 push si
 mov si,[bp-10]
 test word [bp-12],1             ; a oben
 jz .no_a
 mov ax,[bp-2]
 add ax,[bp-16]
 mov bx,[bp-4]
 mov cx,[bp-6]
 sub cx,[bp-16]
 sub cx,[bp-16]
 mov dx,[bp-10]
 call hseg
.no_a:
 test word [bp-12],2             ; b oben rechts
 jz .no_b
 mov ax,[bp-2]
 add ax,[bp-6]
 sub ax,[bp-10]
 mov bx,[bp-4]
 add bx,[bp-16]
 mov cx,[bp-10]
 mov dx,[bp-14]
 sub dx,[bp-16]
 sub dx,[bp-16]
 call vseg
.no_b:
 test word [bp-12],4             ; c unten rechts
 jz .no_c
 mov ax,[bp-2]
 add ax,[bp-6]
 sub ax,[bp-10]
 mov bx,[bp-4]
 add bx,[bp-14]
 add bx,[bp-16]
 mov cx,[bp-10]
 mov dx,[bp-14]
 sub dx,[bp-16]
 sub dx,[bp-16]
 call vseg
.no_c:
 test word [bp-12],8             ; d unten
 jz .no_d
 mov ax,[bp-2]
 add ax,[bp-16]
 mov bx,[bp-4]
 add bx,[bp-8]
 sub bx,[bp-10]
 mov cx,[bp-6]
 sub cx,[bp-16]
 sub cx,[bp-16]
 mov dx,[bp-10]
 call hseg
.no_d:
 test word [bp-12],16            ; e unten links
 jz .no_e
 mov ax,[bp-2]
 mov bx,[bp-4]
 add bx,[bp-14]
 add bx,[bp-16]
 mov cx,[bp-10]
 mov dx,[bp-14]
 sub dx,[bp-16]
 sub dx,[bp-16]
 call vseg
.no_e:
 test word [bp-12],32            ; f oben links
 jz .no_f
 mov ax,[bp-2]
 mov bx,[bp-4]
 add bx,[bp-16]
 mov cx,[bp-10]
 mov dx,[bp-14]
 sub dx,[bp-16]
 sub dx,[bp-16]
 call vseg
.no_f:
 test word [bp-12],64            ; g Mitte
 jz .no_g
 mov ax,[bp-2]
 add ax,[bp-16]
 mov bx,[bp-4]
 add bx,[bp-14]
 mov cx,[bp-10]
 shr cx,1
 sub bx,cx
 mov cx,[bp-6]
 sub cx,[bp-16]
 sub cx,[bp-16]
 mov dx,[bp-10]
 call hseg
.no_g:
 pop si
 ret

; Waagerechtes Segment mit abgeschraegten Enden.
; AX=x BX=y CX=Breite DX=Dicke SI=Dicke, Farbe gesetzt (ST_DCOL).
hseg:
 push bp
 mov bp,sp
 push ax                         ; [bp-2] x
 push bx                         ; [bp-4] y
 push cx                         ; [bp-6] Breite
 push dx                         ; [bp-8] Dicke
 cmp dx,4
 jb .plain
 mov ax,[bp-6]
 cmp ax,[bp-8]
 jbe .plain
 ; Hauptrechteck
 mov ax,[bp-8]
 shr ax,1
 add ax,[bp-2]
 mov bx,[bp-4]
 mov cx,[bp-6]
 sub cx,[bp-8]
 mov dx,[bp-8]
 call fill_rect
 ; Endkappen (duenner, mittig)
 mov ax,[bp-2]
 mov bx,[bp-8]
 mov cx,4
 xor dx,dx
 push ax
 mov ax,bx
 div cx
 mov bx,ax                       ; Dicke/4
 pop ax
 add bx,[bp-4]
 mov cx,[bp-8]
 shr cx,1
 mov dx,[bp-8]
 mov ax,[bp-8]
 shr ax,1
 sub dx,ax                       ; Kappenhoehe = Dicke - Dicke/2
 mov ax,[bp-2]
 call fill_rect                  ; linke Kappe
 mov ax,[bp-2]
 add ax,[bp-6]
 mov cx,[bp-8]
 shr cx,1
 sub ax,cx
 push ax
 mov ax,[bp-8]
 mov cx,4
 xor dx,dx
 div cx
 mov bx,ax
 add bx,[bp-4]
 mov cx,[bp-8]
 shr cx,1
 mov dx,[bp-8]
 mov ax,[bp-8]
 shr ax,1
 sub dx,ax
 pop ax
 call fill_rect                  ; rechte Kappe
 ; Glanzkante oben (nur grosse, leuchtende Segmente)
 cmp byte [ST_DHL],0
 je .done
 cmp word [bp-8],6
 jb .done
 mov al,COL_WHITE
 call set_color
 mov ax,[bp-8]
 shr ax,1
 add ax,[bp-2]
 mov bx,[bp-4]
 mov cx,[bp-6]
 sub cx,[bp-8]
 mov dx,1
 call fill_rect
 mov al,[ST_DCOL]
 call set_color
.done:
 add sp,8
 pop bp
 ret
.plain:
 mov ax,[bp-2]
 mov bx,[bp-4]
 mov cx,[bp-6]
 mov dx,[bp-8]
 call fill_rect
 add sp,8
 pop bp
 ret

; Senkrechtes Segment mit abgeschraegten Enden.
; AX=x BX=y CX=Dicke DX=Laenge SI=Dicke, Farbe gesetzt (ST_DCOL).
vseg:
 push bp
 mov bp,sp
 push ax                         ; [bp-2] x
 push bx                         ; [bp-4] y
 push cx                         ; [bp-6] Dicke
 push dx                         ; [bp-8] Laenge
 cmp cx,4
 jb .plain
 mov ax,[bp-8]
 cmp ax,[bp-6]
 jbe .plain
 ; Hauptrechteck
 mov ax,[bp-2]
 mov bx,[bp-6]
 shr bx,1
 add bx,[bp-4]
 mov cx,[bp-6]
 mov dx,[bp-8]
 sub dx,[bp-6]
 call fill_rect
 ; Endkappen (schmaler, mittig)
 mov ax,[bp-6]
 mov cx,4
 xor dx,dx
 div cx
 add ax,[bp-2]                   ; x + Dicke/4
 push ax
 mov bx,[bp-4]
 mov cx,[bp-6]
 mov ax,[bp-6]
 shr ax,1
 sub cx,ax                       ; Kappenbreite = Dicke - Dicke/2
 mov dx,[bp-6]
 shr dx,1
 pop ax
 push ax
 push bx
 push cx
 push dx
 call fill_rect                  ; obere Kappe
 pop dx
 pop cx
 pop bx
 pop ax
 add bx,[bp-8]
 sub bx,dx
 call fill_rect                  ; untere Kappe
 ; Glanzkante links
 cmp byte [ST_DHL],0
 je .done
 cmp word [bp-6],6
 jb .done
 mov al,COL_WHITE
 call set_color
 mov ax,[bp-2]
 mov bx,[bp-6]
 shr bx,1
 add bx,[bp-4]
 mov cx,1
 mov dx,[bp-8]
 sub dx,[bp-6]
 call fill_rect
 mov al,[ST_DCOL]
 call set_color
.done:
 add sp,8
 pop bp
 ret
.plain:
 mov ax,[bp-2]
 mov bx,[bp-4]
 mov cx,[bp-6]
 mov dx,[bp-8]
 call fill_rect
 add sp,8
 pop bp
 ret

; Doppelpunkt: AX=x BX=y CX=Breite DX=Hoehe, Farbe ST_DCOL.
; Punkte als Plusform (abgerundet wirkend) statt Quadrat.
draw_colon:
 push bp
 mov bp,sp
 push ax                         ; [bp-2] x
 push bx                         ; [bp-4] y
 push cx                         ; [bp-6] Breite
 push dx                         ; [bp-8] Hoehe
 mov al,[ST_DCOL]
 call set_color
 mov ax,[bp-6]
 shr ax,1
 cmp ax,2
 jae .size
 mov ax,2
.size:
 push ax                         ; [bp-10] Punktgroesse
 ; oberer Punkt
 mov ax,[bp-8]
 mov cx,4
 xor dx,dx
 div cx
 add ax,[bp-4]
 push ax                         ; [bp-12] Punkt-y
 call colon_dot
 ; unterer Punkt
 mov ax,[bp-8]
 mov cx,4
 xor dx,dx
 div cx
 mov bx,[bp-8]
 shr bx,1
 add ax,bx
 add ax,[bp-4]
 sub ax,[bp-10]
 mov [bp-12],ax
 call colon_dot
 add sp,12
 pop bp
 ret

; Ein Doppelpunkt-Punkt im Rahmen von draw_colon ([bp-2/6/10/12]).
colon_dot:
 mov ax,[bp-6]
 shr ax,1
 shr ax,1
 add ax,[bp-2]                   ; Punkt-x
 push ax
 cmp word [bp-10],5
 jb .plain
 ; Plusform: senkrechter und waagerechter Balken
 inc ax
 mov bx,[bp-12]
 mov cx,[bp-10]
 sub cx,2
 mov dx,[bp-10]
 call fill_rect
 pop ax
 push ax
 mov bx,[bp-12]
 inc bx
 mov cx,[bp-10]
 mov dx,[bp-10]
 sub dx,2
 call fill_rect
 pop ax
 ret
.plain:
 mov bx,[bp-12]
 mov cx,[bp-10]
 mov dx,[bp-10]
 call fill_rect
 pop ax
 ret

; Zweistellige LED-Zahl: AX=x BX=y CX=Ziffernbreite DX=Ziffernhoehe,
; Wert 0..99 steht vorher in ST_DVAL.
; Rueckgabe AX = x hinter der zweiten Ziffer.
draw_2led:
 push bp
 mov bp,sp
 push ax                         ; [bp-2] x
 push bx                         ; [bp-4] y
 push cx                         ; [bp-6] Breite
 push dx                         ; [bp-8] Hoehe
 xor ax,ax
 push ax                     ; [bp-10] Wert
 mov al,[ST_DVAL]
 mov [bp-10],al
 xor ah,ah
 mov al,[bp-10]
 mov bl,10
 div bl                          ; AL=Zehner AH=Einer
 push ax                         ; [bp-12] Zehner/Einer
 mov [ST_DVAL],al
 mov ax,[bp-2]
 mov bx,[bp-4]
 mov cx,[bp-6]
 mov dx,[bp-8]
 call draw_digit
 mov ax,[bp-6]
 mov cx,6
 xor dx,dx
 div cx                          ; AX = Abstand
 add ax,[bp-2]
 add ax,[bp-6]                   ; x der zweiten Ziffer
 push ax                         ; [bp-14]
 mov al,[bp-11]                  ; Einer (AH von [bp-12])
 mov [ST_DVAL],al
 mov ax,[bp-14]
 mov bx,[bp-4]
 mov cx,[bp-6]
 mov dx,[bp-8]
 call draw_digit
 mov ax,[bp-14]
 add ax,[bp-6]
 add sp,14
 pop bp
 ret

; ------------------------------------------------------------------ Abschnitte
; Layout skaliert mit der Fenstergröße: alle Maße sind Anteile von
; Breite/Hoehe. Kleines Fenster = kompakt, maximiert = große LED-Ziffern
; und groessere Berkeley-Schrift. Ein echtes Vollbild ohne Fensterrahmen
; gibt der SDK-Adapter nicht her; maximiertes Fenster ist der
; Vollbild-Modus (siehe README). Jeder Abschnitt loescht nur seine
; eigene Flaeche, damit der Tick Teilbereiche neu zeichnen kann.

; Ziffern-Geometrie: AX=Ziffernbreite BX=Ziffernhoehe CX=Ziffern-y
geom_digits:
 push bp
 mov bp,sp
 xor ax,ax
 push ax                     ; [bp-2] dw
 xor ax,ax
 push ax                     ; [bp-4] dh
 mov ax,[ST_W]
 mov cx,9
 xor dx,dx
 div cx
 mov [bp-2],ax                   ; dw = W/9
 mov ax,[ST_H]
 mov cx,36
 mul cx
 mov cx,100
 xor dx,dx
 div cx                          ; AX = H*36/100
 mov [bp-4],ax
 mov ax,[bp-2]
 shl ax,1
 cmp ax,[bp-4]
 jae .dh_ok
 mov [bp-4],ax                   ; dh = min(H*36/100, 2*dw)
.dh_ok:
 mov ax,[ST_H]
 mov cx,7
 xor dx,dx
 div cx
 mov cx,ax                       ; digit_y = H/7
 mov ax,[bp-2]
 mov bx,[bp-4]
 add sp,4
 pop bp
 ret

; Leuchtfarbe der Uhrziffern (Klingeln: blinkend rot/gruen)
set_digit_color:
 mov byte [ST_DCOL],COL_LED
 cmp byte [ST_RING],0
 je .done
 cmp byte [ST_BLINK],0
 jne .done
 mov byte [ST_DCOL],COL_ALARM
.done:
 ret

; Doppelpunktfarbe (blinkt im Sekundentakt, Klingeln wie Ziffern)
set_colon_color:
 mov byte [ST_DCOL],COL_LED
 test byte [ST_SEC],1
 jz .blink_ok
 mov byte [ST_DCOL],COL_GHOST
.blink_ok:
 cmp byte [ST_RING],0
 je .done
 cmp byte [ST_BLINK],0
 jne .done
 mov byte [ST_DCOL],COL_ALARM
.done:
 ret

; Grosse Uhr HH:MM:SS, Sekunden kleiner (wie auf dem Foto).
; AL=1: alle Ziffern, AL=0: nur Doppelpunkte + Sekunden.
draw_clock:
 push bp
 mov bp,sp
 push ax                     ; [bp-2] Modus (AL, vor xor sichern)
 xor ax,ax
 push ax                     ; [bp-4] dw
 xor ax,ax
 push ax                     ; [bp-6] dh
 xor ax,ax
 push ax                     ; [bp-8] digit_y
 xor ax,ax
 push ax                     ; [bp-10] dw_s
 xor ax,ax
 push ax                     ; [bp-12] dh_s
 xor ax,ax
 push ax                     ; [bp-14] Doppelpunktbreite
 xor ax,ax
 push ax                     ; [bp-16] Abstand
 xor ax,ax
 push ax                     ; [bp-18] Start-x
 xor ax,ax
 push ax                     ; [bp-20] x Doppelpunkt 1
 xor ax,ax
 push ax                     ; [bp-22] x Minuten
 xor ax,ax
 push ax                     ; [bp-24] x Doppelpunkt 2
 xor ax,ax
 push ax                     ; [bp-26] x Sekunden
 xor ax,ax
 push ax                     ; [bp-28] End-x
 xor ax,ax
 push ax                     ; [bp-30] Sekunden-y
 call geom_digits
 mov [bp-4],ax
 mov [bp-6],bx
 mov [bp-8],cx
 mov ax,[bp-4]
 mov cx,3
 mul cx
 mov cx,5
 xor dx,dx
 div cx
 mov [bp-10],ax                  ; dw_s = dw*3/5
 mov ax,[bp-6]
 mov cx,3
 mul cx
 mov cx,5
 xor dx,dx
 div cx
 mov [bp-12],ax                  ; dh_s = dh*3/5
 mov ax,[bp-4]
 mov cx,3
 xor dx,dx
 div cx
 mov [bp-14],ax                  ; Doppelpunkt = dw/3
 mov ax,[bp-4]
 mov cx,6
 xor dx,dx
 div cx
 mov [bp-16],ax                  ; Abstand = dw/6
 ; x-Positionen relativ zum Start (Ziffernpaar = 2*dw + Abstand)
 mov ax,[bp-4]
 shl ax,1
 add ax,[bp-16]
 add ax,[bp-16]
 mov [bp-20],ax                  ; Doppelpunkt 1
 add ax,[bp-14]
 add ax,[bp-16]
 mov [bp-22],ax                  ; Minuten
 mov cx,[bp-4]
 shl cx,1
 add cx,[bp-16]
 add cx,[bp-16]
 add ax,cx
 mov [bp-24],ax                  ; Doppelpunkt 2
 add ax,[bp-14]
 add ax,[bp-16]
 mov [bp-26],ax                  ; Sekunden
 mov cx,[bp-10]
 shl cx,1
 push ax
 mov ax,[bp-10]
 mov cx,6
 xor dx,dx
 div cx                          ; AX = dw_s/6
 mov cx,ax
 pop ax
 add ax,[bp-10]
 add ax,[bp-10]
 add ax,cx
 mov [bp-28],ax                  ; Gesamtbreite (relativ)
 mov ax,[ST_W]
 sub ax,[bp-28]
 shr ax,1
 mov [bp-18],ax                  ; Start-x zentriert
 add [bp-20],ax
 add [bp-22],ax
 add [bp-24],ax
 add [bp-26],ax
 add [bp-28],ax                  ; End-x absolut
 mov ax,[bp-8]
 add ax,[bp-6]
 sub ax,[bp-12]
 mov [bp-30],ax                  ; Sekunden untenbuendig
 ; Flaeche loeschen: alles oder nur Doppelpunkt-/Sekundenbereiche
 mov al,COL_BLACK
 call set_color
 cmp byte [bp-2],0
 je .clear_sec
 mov ax,[bp-18]
 sub ax,2
 mov bx,[bp-8]
 dec bx
 mov cx,[bp-28]
 sub cx,[bp-18]
 add cx,4
 mov dx,[bp-6]
 add dx,2
 call fill_rect
 jmp .draw
.clear_sec:
 mov ax,[bp-20]
 dec ax
 mov bx,[bp-8]
 dec bx
 mov cx,[bp-14]
 add cx,2
 mov dx,[bp-6]
 add dx,2
 call fill_rect                  ; Doppelpunkt 1
 mov ax,[bp-24]
 dec ax
 mov bx,[bp-8]
 dec bx
 mov cx,[bp-28]
 sub cx,[bp-24]
 add cx,2
 mov dx,[bp-6]
 add dx,2
 call fill_rect                  ; Doppelpunkt 2 + Sekunden
.draw:
 cmp byte [bp-2],0
 je .colon1
 call set_digit_color
 mov al,[ST_HOUR]
 mov [ST_DVAL],al
 mov ax,[bp-18]
 mov bx,[bp-8]
 mov cx,[bp-4]
 mov dx,[bp-6]
 call draw_2led
.colon1:
 call set_colon_color
 mov ax,[bp-20]
 mov bx,[bp-8]
 mov cx,[bp-14]
 mov dx,[bp-6]
 call draw_colon
 cmp byte [bp-2],0
 je .colon2
 call set_digit_color
 mov al,[ST_MIN]
 mov [ST_DVAL],al
 mov ax,[bp-22]
 mov bx,[bp-8]
 mov cx,[bp-4]
 mov dx,[bp-6]
 call draw_2led
.colon2:
 call set_colon_color
 mov ax,[bp-24]
 mov bx,[bp-30]
 mov cx,[bp-14]
 mov dx,[bp-12]
 call draw_colon
 call set_digit_color
 mov al,[ST_SEC]
 mov [ST_DVAL],al
 mov ax,[bp-26]
 mov bx,[bp-30]
 mov cx,[bp-10]
 mov dx,[bp-12]
 call draw_2led
 add sp,30
 pop bp
 ret

; Wochentagsreihe MO. DI. MI. DO. FR. SA. SO. (Woche beginnt Montag)
; und Datum darunter, in Berkeley-Schrift. Aktueller Tag hell,
; uebrige dunkelgruen. ST_DOW: 0=So .. 6=Sa, Anzeigeposition daher
; (ST_DOW+6) mod 7 (Sa = vorletzte, So = letzte Position).
draw_weekday_date:
 push bp
 mov bp,sp
 xor ax,ax
 push ax                     ; [bp-2] Rand
 xor ax,ax
 push ax                     ; [bp-4] Wochentag-y
 xor ax,ax
 push ax                     ; [bp-6] Datum-y
 xor ax,ax
 push ax                     ; [bp-8] Feldweite
 xor ax,ax
 push ax                     ; [bp-10] Zaehler
 call geom_margin
 mov [bp-2],ax
 call geom_digits                ; BX=dh, CX=digit_y
 mov ax,cx
 add ax,bx
 mov [bp-4],ax
 mov ax,[ST_H]
 mov cx,28
 xor dx,dx
 div cx
 add [bp-4],ax                   ; Wochentag-y = digit_y+dh+H/28
 mov ax,[bp-4]
 xor bh,bh
 mov bl,[ST_FSIZE]
 add ax,bx
 mov [bp-6],ax
 mov ax,[ST_H]
 mov cx,36
 xor dx,dx
 div cx
 add [bp-6],ax                   ; Datum-y = Wochentag-y+Schrift+H/36
 ; Band loeschen
 mov al,COL_BLACK
 call set_color
 mov ax,[bp-2]
 sub ax,2
 mov bx,[bp-4]
 sub bx,2
 mov cx,[ST_W]
 sub cx,[bp-2]
 sub cx,[bp-2]
 add cx,4
 mov dx,[bp-6]
 xor bh,bh
 mov bl,[ST_FSIZE]
 add dx,bx
 add dx,2
 sub dx,[bp-4]
 add dx,2
 mov bx,[bp-4]
 sub bx,2
 call fill_rect
 ; Wochentage zentriert in sieben Feldern
 mov ax,[ST_W]
 sub ax,[bp-2]
 sub ax,[bp-2]
 mov cx,7
 xor dx,dx
 div cx
 mov [bp-8],ax
 mov word [bp-10],0
.weekday_loop:
 mov si,[bp-10]
 shl si,1
 shl si,1
 add si,weekday_names
 call text_width                 ; AX = geschaetzte Breite
 mov bx,[bp-8]
 sub bx,ax
 jnc .center_ok
 xor bx,bx
.center_ok:
 shr bx,1
 mov ax,[bp-8]
 mul word [bp-10]
 add ax,[bp-2]
 add ax,bx
 mov [ST_TX],ax
 mov ax,[bp-4]
 mov [ST_TY],ax
 mov byte [ST_TCOL],COL_DIMTXT
 xor ah,ah
 mov al,[ST_DOW]                 ; 0=So..6=Sa -> Position MO.=0..SO.=6
 add al,6
 cmp al,7
 jb .dow_pos_ok
 sub al,7
.dow_pos_ok:
 cmp ax,[bp-10]
 jne .weekday_color
 mov byte [ST_TCOL],COL_LED
.weekday_color:
 mov si,[bp-10]
 shl si,1
 shl si,1
 add si,weekday_names
 call text_str
 inc word [bp-10]
 cmp word [bp-10],7
 jb .weekday_loop
 ; Datum links, deutsche Reihenfolge: SA., 12. DEZ. 2026
 mov ax,[bp-6]
 mov [ST_TY],ax
 mov ax,[bp-2]
 mov [ST_TX],ax
 mov byte [ST_TCOL],COL_LED
 xor bh,bh
 mov bl,[ST_DOW]
 cmp bl,6
 jbe .dow_ok
 mov bl,0
.dow_ok:
 add bl,6                        ; 0=So..6=Sa -> Tabellenindex MO.=0..SO.=6
 cmp bl,7
 jb .dow_idx_ok
 sub bl,7
.dow_idx_ok:
 mov si,bx
 shl si,1
 shl si,1
 add si,weekday_names
 call text_str
 mov si,str_comma_space
 call text_str
 mov al,[ST_DAY]
 call text_2digit
 xor ah,ah                       ; Punkt nicht unter dem Fuss der
 mov al,[ST_FSIZE]               ; zweiten Ziffer verstecken
 shr ax,1
 shr ax,1
 add [ST_TX],ax
 mov si,str_dot_space
 call text_str
 xor bh,bh
 mov bl,[ST_MONTH]
 cmp bl,1
 jb .month_fix
 cmp bl,12
 jbe .month_ok
.month_fix:
 mov bl,1
.month_ok:
 dec bx
 mov si,bx
 shl si,1
 shl si,1
 add si,month_names
 call text_str
 mov si,str_dot_space
 call text_str
 mov ax,[ST_YEAR]
 call text_year
 add sp,10
 pop bp
 ret

; Stoppuhr-Zeile: Beschriftung STOPP, kleine LED-Ziffern HH:MM:SS
; plus Hundertstel in Berkeley, Rundenzeit rechts als Berkeley-Text.
; AL=1: ganze Zeile, AL=0: nur Ziffern + Hundertstel (Tick).
draw_stopwatch:
 push bp
 mov bp,sp
 push ax                     ; [bp-2] Modus (AL, vor xor sichern)
 xor ax,ax
 push ax                     ; [bp-4] Rand
 xor ax,ax
 push ax                     ; [bp-6] Stoppuhr-y
 xor ax,ax
 push ax                     ; [bp-8] kleine Ziffernbreite
 xor ax,ax
 push ax                     ; [bp-10] kleine Ziffernhoehe
 xor ax,ax
 push ax                     ; [bp-12] laufendes x
 xor ax,ax
 push ax                     ; [bp-14] Rundenzeit-x
 xor ax,ax
 push ax                     ; [bp-16] Sekunde/Hundertstel
 call geom_margin
 mov [bp-4],ax
 call geom_digits                ; AX=dw BX=dh CX=digit_y
 push ax
 mov ax,cx
 add ax,bx
 mov [bp-6],ax
 mov ax,[ST_H]
 mov cx,28
 xor dx,dx
 div cx
 add [bp-6],ax
 xor bh,bh
 mov bl,[ST_FSIZE]
 add [bp-6],bx
 mov ax,[ST_H]
 mov cx,36
 xor dx,dx
 div cx
 add [bp-6],ax
 xor bh,bh
 mov bl,[ST_FSIZE]
 add [bp-6],bx
 mov ax,[ST_H]
 mov cx,22
 xor dx,dx
 div cx
 add [bp-6],ax                   ; Stoppuhr-y (unter dem Datum)
 pop ax
 mov cx,3
 xor dx,dx
 div cx
 mov [bp-8],ax                   ; kleine Breite = dw/3
 mov ax,[bp-6]
 push ax
 call geom_digits                ; BX=dh erneut
 mov ax,bx
 mov cx,3
 xor dx,dx
 div cx
 mov [bp-10],ax                  ; kleine Hoehe = dh/3
 pop ax
 mov ax,[ST_W]
 mov cx,9
 mul cx
 mov cx,16
 xor dx,dx
 div cx
 mov [bp-14],ax                  ; Rundenzeit-x = W*9/16
 call update_stopwatch           ; AL=Sekunde AH=Hundertstel
 mov [bp-16],ax
 ; Flaeche loeschen
 mov al,COL_BLACK
 call set_color
 cmp byte [bp-2],0
 je .clear_digits
 mov ax,[bp-4]
 sub ax,2
 mov bx,[bp-6]
 sub bx,2
 mov cx,[ST_W]
 sub cx,[bp-4]
 sub cx,[bp-4]
 add cx,4
 mov dx,[bp-10]
 add dx,4
 call fill_rect
 jmp .label
.clear_digits:
 mov ax,[ST_W]
 mov cx,5
 xor dx,dx
 div cx
 sub ax,2
 push ax
 mov bx,[bp-6]
 dec bx
 mov cx,[bp-14]
 pop ax
 push ax
 sub cx,ax
 sub cx,4
 mov dx,[bp-10]
 add dx,2
 pop ax
 call fill_rect
 jmp .digits
.label:
 ; Beschriftung STOPP links, vertikal zentriert
 mov ax,[bp-10]
 xor bh,bh
 mov bl,[ST_FSIZE]
 sub ax,bx
 jnc .label_y
 xor ax,ax
.label_y:
 shr ax,1
 add ax,[bp-6]
 mov [ST_TY],ax
 mov ax,[bp-4]
 mov [ST_TX],ax
 mov byte [ST_TCOL],COL_DIMTXT
 cmp byte [ST_SW_RUN],0
 je .label_color
 mov byte [ST_TCOL],COL_LED
.label_color:
 mov si,str_stopp
 call text_str
.digits:
 mov byte [ST_DCOL],COL_LED
 mov ax,[ST_W]
 mov cx,5
 xor dx,dx
 div cx
 mov [bp-12],ax                  ; Ziffern ab W/5
 mov al,[ST_SW_H]
 mov [ST_DVAL],al
 mov ax,[bp-12]
 mov bx,[bp-6]
 mov cx,[bp-8]
 mov dx,[bp-10]
 call draw_2led
 mov [bp-12],ax
 mov ax,[bp-8]
 mov cx,3
 xor dx,dx
 div cx
 push ax                         ; kleine Doppelpunktbreite
 mov ax,[bp-12]
 mov bx,[bp-6]
 pop cx
 push cx
 mov dx,[bp-10]
 call draw_colon
 pop ax
 add [bp-12],ax
 mov al,[ST_SW_M]
 mov [ST_DVAL],al
 mov ax,[bp-12]
 mov bx,[bp-6]
 mov cx,[bp-8]
 mov dx,[bp-10]
 call draw_2led
 mov [bp-12],ax
 mov ax,[bp-8]
 mov cx,3
 xor dx,dx
 div cx
 push ax
 mov ax,[bp-12]
 mov bx,[bp-6]
 pop cx
 push cx
 mov dx,[bp-10]
 call draw_colon
 pop ax
 add [bp-12],ax
 mov al,[bp-16]                  ; Stoppuhr-Sekunde
 mov [ST_DVAL],al
 mov ax,[bp-12]
 mov bx,[bp-6]
 mov cx,[bp-8]
 mov dx,[bp-10]
 call draw_2led
 mov [bp-12],ax
 ; Hundertstel als Berkeley-Text .cc, untenbuendig
 mov ax,[bp-6]
 add ax,[bp-10]
 xor bh,bh
 mov bl,[ST_FSIZE]
 sub ax,bx
 mov [ST_TY],ax
 mov ax,[bp-12]
 mov [ST_TX],ax
 mov byte [ST_TCOL],COL_LED
 mov al,'.'
 call text_char
 mov al,[bp-15]                  ; Hundertstel (High-Byte von [bp-16])
 call text_2digit
 cmp byte [bp-2],0
 je .done
 ; Rundenzeit rechts
 mov ax,[bp-14]
 mov [ST_TX],ax
 mov ax,[bp-10]
 xor bh,bh
 mov bl,[ST_FSIZE]
 sub ax,bx
 jnc .lap_y
 xor ax,ax
.lap_y:
 shr ax,1
 add ax,[bp-6]
 mov [ST_TY],ax
 mov byte [ST_TCOL],COL_DIMTXT
 mov si,str_runde
 call text_str
 cmp byte [ST_LAP_OK],0
 je .lap_none
 mov ax,[ST_LAP]
 mov [ST_TMP32],ax
 mov ax,[ST_LAP+2]
 mov [ST_TMP32+2],ax
 call split_cs                   ; AL=Std AH=Min BL=Sek BH=Hundertstel
 push bx
 push ax
 mov byte [ST_TCOL],COL_LED
 pop ax
 push ax
 call text_2digit                ; Stunden (AL)
 mov al,':'
 call text_char
 pop ax
 mov al,ah
 call text_2digit                ; Minuten
 mov al,':'
 call text_char
 pop bx
 push bx
 mov al,bl
 call text_2digit                ; Sekunden
 mov al,'.'
 call text_char
 pop bx
 mov al,bh
 call text_2digit                ; Hundertstel
 jmp .done
.lap_none:
 mov si,str_lap_none
 call text_str
.done:
 add sp,16
 pop bp
 ret

; Statuszeile oben links: KEIN WECKER / WECKER HH:MM EIN /
; WECKER STELLEN HH:MM (Feld unterstrichen) / WECKER! beim Klingeln.
draw_status:
 push bp
 mov bp,sp
 xor ax,ax
 push ax                     ; [bp-2] x vor Stunde
 xor ax,ax
 push ax                     ; [bp-4] x vor Minute
 xor ax,ax
 push ax                     ; [bp-6] Rand
 call geom_margin
 mov [bp-6],ax
 ; Statusband loeschen (nur diese Zeile)
 mov al,COL_BLACK
 call set_color
 mov ax,[ST_H]
 mov cx,24
 xor dx,dx
 div cx
 cmp ax,2
 jae .band_y
 mov ax,2
.band_y:
 sub ax,2
 mov bx,ax
 mov ax,[bp-6]
 sub ax,2
 mov cx,[ST_W]
 sub cx,[bp-6]
 sub cx,[bp-6]
 add cx,4
 xor dh,dh
 mov dl,[ST_FSIZE]
 add dx,7
 call fill_rect
 mov ax,[ST_H]
 mov cx,24
 xor dx,dx
 div cx
 mov [ST_TY],ax
 mov ax,[bp-6]
 mov [ST_TX],ax
 cmp byte [ST_RING],0
 je .not_ringing
 mov byte [ST_TCOL],COL_LED
 cmp byte [ST_BLINK],0
 jne .ring_color
 mov byte [ST_TCOL],COL_ALARM
.ring_color:
 mov si,str_ringing
 call text_str
 jmp .done
.not_ringing:
 cmp byte [ST_MODE],1
 je .edit
 cmp byte [ST_AL_ON],0
 je .off
 mov byte [ST_TCOL],COL_LED
 mov si,str_wecker_space
 call text_str
 mov al,[ST_AL_H]
 call text_2digit
 mov al,':'
 call text_char
 mov al,[ST_AL_M]
 call text_2digit
 mov si,str_space_ein
 call text_str
 jmp .done
.off:
 mov byte [ST_TCOL],COL_DIMTXT
 mov si,str_kein_wecker
 call text_str
 jmp .done
.edit:
 mov byte [ST_TCOL],COL_LED
 mov si,str_wecker_stellen
 call text_str
 mov ax,[ST_TX]
 mov [bp-2],ax
 mov byte [ST_TCOL],COL_DIMTXT
 cmp byte [ST_FIELD],0
 jne .hour_color
 mov byte [ST_TCOL],COL_LED
.hour_color:
 mov al,[ST_AL_H]
 call text_2digit
 mov byte [ST_TCOL],COL_LED
 mov al,':'
 call text_char
 mov ax,[ST_TX]
 mov [bp-4],ax
 mov byte [ST_TCOL],COL_DIMTXT
 cmp byte [ST_FIELD],1
 jne .min_color
 mov byte [ST_TCOL],COL_LED
.min_color:
 mov al,[ST_AL_M]
 call text_2digit
 ; Unterstrich unter dem gewaehlten Feld (2 Ziffern = Punktgroesse)
 mov al,COL_LED
 call set_color
 mov ax,[bp-2]
 cmp byte [ST_FIELD],0
 je .underline_x
 mov ax,[bp-4]
.underline_x:
 mov bx,[ST_TY]
 xor ch,ch
 mov cl,[ST_FSIZE]
 add bx,cx
 inc bx
 xor ch,ch
 mov cl,[ST_FSIZE]
 mov dx,2
 call fill_rect
 ; Hinweis oben rechts, rechtsbuendig
 mov si,str_edit_hint
 call text_width
 mov bx,[ST_W]
 sub bx,[bp-6]
 sub bx,ax
 mov [ST_TX],bx
 mov byte [ST_TCOL],COL_DIMTXT
 mov si,str_edit_hint
 call text_str
.done:
 add sp,6
 pop bp
 ret

; Vier Schaltflaechen im unteren Achtel, mit Fuellung, Lichtkante oben/
; links und Schatten unten/rechts (GeoWorks-1.x-Anmutung).
; Beschriftung je nach Zustand:
; normal:  WECKER | EIN/AUS | START/STOPP | RUNDE
; stellen: -      | +       | STD/MIN     | FERTIG
; klingelt:+5 MIN | AUS     | AUS         | AUS
draw_buttons:
 push bp
 mov bp,sp
 xor ax,ax
 push ax                     ; [bp-2] Rand
 xor ax,ax
 push ax                     ; [bp-4] Feldweite
 xor ax,ax
 push ax                     ; [bp-6] y
 xor ax,ax
 push ax                     ; [bp-8] Hoehe
 xor ax,ax
 push ax                     ; [bp-10] Zaehler
 xor ax,ax
 push ax                     ; [bp-12] Feld-x
 call geom_margin
 mov [bp-2],ax
 mov ax,[ST_W]
 sub ax,[bp-2]
 sub ax,[bp-2]
 mov cx,4
 xor dx,dx
 div cx
 mov [bp-4],ax
 mov ax,[ST_H]
 mov cx,8
 xor dx,dx
 div cx
 mov bx,[ST_H]
 sub bx,ax
 mov [bp-6],bx                   ; y = H - H/8
 mov ax,[ST_H]
 mov cx,13
 xor dx,dx
 div cx
 cmp ax,12
 jae .height_ok
 mov ax,12
.height_ok:
 mov [bp-8],ax
 ; Schaltflaechenband loeschen
 mov al,COL_BLACK
 call set_color
 mov ax,[bp-2]
 sub ax,2
 mov bx,[bp-6]
 sub bx,2
 mov cx,[ST_W]
 sub cx,[bp-2]
 sub cx,[bp-2]
 add cx,4
 mov dx,[bp-8]
 add dx,4
 call fill_rect
 mov word [bp-10],0
.loop:
 mov ax,[bp-4]
 mul word [bp-10]
 add ax,[bp-2]
 add ax,2
 mov [bp-12],ax
 ; Aussenrahmen dunkelgruen
 mov al,COL_GHOST
 call set_color
 mov ax,[bp-12]
 mov bx,[bp-6]
 mov cx,[bp-4]
 sub cx,4
 mov dx,[bp-8]
 call draw_frame
 ; Fuellung dunkelgrau
 mov al,COL_BTN
 call set_color
 mov ax,[bp-12]
 inc ax
 mov bx,[bp-6]
 inc bx
 mov cx,[bp-4]
 sub cx,6
 mov dx,[bp-8]
 sub dx,2
 call fill_rect
 ; Lichtkante oben und links
 mov al,COL_HILITE
 call set_color
 mov ax,[bp-12]
 inc ax
 mov bx,[bp-6]
 inc bx
 mov cx,[bp-4]
 sub cx,6
 mov dx,1
 call fill_rect
 mov ax,[bp-12]
 inc ax
 mov bx,[bp-6]
 inc bx
 mov cx,1
 mov dx,[bp-8]
 sub dx,2
 call fill_rect
 ; Schatten unten und rechts
 mov al,COL_BLACK
 call set_color
 mov ax,[bp-12]
 inc ax
 mov bx,[bp-6]
 add bx,[bp-8]
 sub bx,2
 mov cx,[bp-4]
 sub cx,6
 mov dx,1
 call fill_rect
 mov ax,[bp-12]
 add ax,[bp-4]
 sub ax,6
 mov bx,[bp-6]
 inc bx
 mov cx,1
 mov dx,[bp-8]
 sub dx,2
 call fill_rect
 ; Beschriftung in Berkeley, zentriert
 mov al,[bp-10]
 call button_label               ; SI = Text
 push si
 call text_width                 ; AX = geschaetzte Breite
 mov bx,[bp-4]
 sub bx,4
 sub bx,ax
 jnc .center_ok
 xor bx,bx
.center_ok:
 shr bx,1
 add bx,[bp-12]
 mov [ST_TX],bx
 mov ax,[bp-8]
 xor bh,bh
 mov bl,[ST_FSIZE]
 sub ax,bx
 jnc .ty_ok
 xor ax,ax
.ty_ok:
 shr ax,1
 add ax,[bp-6]
 mov [ST_TY],ax
 mov byte [ST_TCOL],COL_LED
 pop si
 call text_str
 inc word [bp-10]
 cmp word [bp-10],4
 jb .loop
 add sp,12
 pop bp
 ret

; AL = Feld 0..3, Rueckgabe SI = Beschriftung im Codesegment
button_label:
 push bx
 xor bh,bh
 mov bl,al
 shl bx,1
 cmp byte [ST_RING],0
 jne .ringing
 cmp byte [ST_MODE],1
 jne .normal
 add bx,labels_edit
 jmp .load
.ringing:
 add bx,labels_ring
 jmp .load
.normal:
 cmp bl,4                        ; Feld 2 = START/STOPP je nach Lauf
 jne .normal_table
 cmp byte [ST_SW_RUN],0
 je .normal_table
 mov si,str_stopp_btn
 pop bx
 ret
.normal_table:
 add bx,labels_normal
.load:
 mov si,[cs:bx]
 pop bx
 ret

; ------------------------------------------------------------------ Gesamtbild
draw_all:
 push bp
 mov bp,sp
 xor ax,ax
 push ax                     ; [bp-2] W
 xor ax,ax
 push ax                     ; [bp-4] H
 xor ax,ax
 push ax                     ; [bp-6] Rand
 ; Fenstergröße holen (dokumentiertes Ordinal 440)
 mov di,[ST_GSTATE]
 KCALL 440                       ; GrGetWinBounds -> AX,BX,CX,DX
 sub cx,ax
 sub dx,bx
 cmp cx,160
 jb .fallback_w
 cmp cx,2048
 ja .fallback_w
 mov [bp-2],cx
 jmp .width_ok
.fallback_w:
 mov word [bp-2],640
.width_ok:
 cmp dx,100
 jb .fallback_h
 cmp dx,2048
 ja .fallback_h
 mov [bp-4],dx
 jmp .height_ok
.fallback_h:
 mov word [bp-4],350
.height_ok:
 mov ax,[bp-2]
 mov [ST_W],ax
 mov ax,[bp-4]
 mov [ST_H],ax
 ; Berkeley-Punktgroesse an Fenster koppeln: min(W/40, H/16), 9..22.
 ; Klein (320x180) 9 pt, Standard (640x350) 16 pt, maximiert groesser.
 mov ax,[bp-2]
 mov cx,40
 xor dx,dx
 div cx
 push ax
 mov ax,[bp-4]
 mov cx,16
 xor dx,dx
 div cx
 pop cx
 cmp ax,cx
 jbe .fsize_min
 mov ax,cx
.fsize_min:
 cmp ax,9
 jae .fsize_lo
 mov ax,9
.fsize_lo:
 cmp ax,22
 jbe .fsize_hi
 mov ax,22
.fsize_hi:
 mov [ST_FSIZE],al
 call geom_margin
 mov [bp-6],ax
 ; Hintergrund schwarz
 mov al,COL_BLACK
 call set_color
 xor ax,ax
 xor bx,bx
 mov cx,[bp-2]
 mov dx,[bp-4]
 call fill_rect
 ; Doppelrahmen: aussen dunkelgruen, innen dunkelgrau
 mov al,COL_GHOST
 call set_color
 mov ax,[bp-6]
 shr ax,1
 mov bx,ax
 mov cx,[bp-2]
 sub cx,ax
 sub cx,ax
 mov dx,[bp-4]
 sub dx,bx
 sub dx,bx
 push ax
 push bx
 push cx
 push dx
 call draw_frame
 pop dx
 pop cx
 pop bx
 pop ax
 mov al,COL_BTN
 call set_color
 add ax,2
 add bx,2
 sub cx,4
 sub dx,4
 call draw_frame
 ; Abschnitte
 call draw_status
 mov al,1
 call draw_clock
 call draw_weekday_date
 mov al,1
 call draw_stopwatch
 call draw_buttons
 ; Zuletzt-Gezeichnet-Stand fuer den Tick fortschreiben
 mov al,[ST_SEC]
 mov [ST_LAST_S],al
 mov al,[ST_MIN]
 cmp byte [ST_RING],0
 je .pack
 or al,0x80
.pack:
 mov [ST_PREVPACK],al
 mov al,[ST_DAY]
 mov [ST_PREVDAY],al
 add sp,6
 pop bp
 ret

; ----------------------------------------------------------------------- Daten
seg_table: db 0x3f,0x06,0x5b,0x4f,0x66,0x6d,0x7d,0x07,0x7f,0x6f
; Geschaetzte Berkeley-Zeichenbreiten A-Z in Prozent der Punktgroesse
; (Serifenschrift, fuer Zentrierung und Cursor-Vorschub; das SDK
; belegt keine Textbreiten-Abfrage).
width_caps:
 db 67,67,72,72,61,56,72,72,33,39,67,61,89
 db 72,72,56,72,67,67,61,72,67,94,67,67,61
weekday_names:                     ; Anzeigereihenfolge MO. bis SO.
 db "MO.",0
 db "DI.",0
 db "MI.",0
 db "DO.",0
 db "FR.",0
 db "SA.",0
 db "SO.",0
month_names:
 db "JAN",0
 db "FEB",0
 db "MRZ",0
 db "APR",0
 db "MAI",0
 db "JUN",0
 db "JUL",0
 db "AUG",0
 db "SEP",0
 db "OKT",0
 db "NOV",0
 db "DEZ",0
str_kein_wecker:    db "KEIN WECKER",0
str_wecker_space:   db "WECKER ",0
str_space_ein:      db " EIN",0
str_wecker_stellen: db "WECKER STELLEN ",0
str_ringing:        db "WECKER!  S +5 MIN",0
str_edit_hint:      db "+/- H M",0
str_comma_space:    db ", ",0
str_dot_space:      db ". ",0
str_stopp:          db "STOPP",0
str_runde:          db "RUNDE ",0
str_lap_none:       db "--:--:--",0
str_stopp_btn:      db "STOPP",0
labels_normal:
 dw str_btn_wecker, str_btn_einaus, str_btn_start, str_btn_runde
labels_edit:
 dw str_btn_minus, str_btn_plus, str_btn_stdmin, str_btn_fertig
labels_ring:
 dw str_btn_snooze, str_btn_aus, str_btn_aus, str_btn_aus
str_btn_wecker: db "WECKER",0
str_btn_einaus: db "EIN/AUS",0
str_btn_start:  db "START",0
str_btn_runde:  db "RUNDE",0
str_btn_minus:  db "-",0
str_btn_plus:   db "+",0
str_btn_stdmin: db "STD/MIN",0
str_btn_fertig: db "FERTIG",0
str_btn_snooze: db "+5 MIN",0
str_btn_aus:    db "AUS",0
G1_FINISH
