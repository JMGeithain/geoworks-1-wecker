; SPDX-License-Identifier: MIT
; Uhr - Wecker - Stoppuhr fuer GeoWorks Ensemble 1.2 (pcgeos-1-sdk-v2)
; LED-Anzeige: schwarzer Grund, gruene 7-Segment-Ziffern, Wochentag, Datum.
; Kein Wetter, kein Akku, keine Nachrichten.
;
; Zielprofil des SDK: Ensemble 1.2, Kernel 622.3, UI 693.0, CPU 8086.
; Nur die im SDK dokumentierten Kernel-Ordinale werden per KCALL benutzt:
;   149 GeodeGetProcessHandle, 169 ObjMessage, 184 TimerSleep,
;   211/212 GrCreateState/GrDestroyState, 336 GrFillRect,
;   355 GrSetAreaColor, 440 GrGetWinBounds, 446/447 GrBegin/EndUpdate,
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

; Farben (Palettenindizes, wie im SDK-Beispiel: 0=schwarz, 2=gruen,
; 10=hellgruen, 12=hellrot, 15=weiss)
%define COL_BLACK 0
%define COL_DIM   2
%define COL_LED   10
%define COL_ALARM 12

; Zustand im DGROUP. Das SDK erzeugt 256 Byte DGROUP, Prozessklasse bei
; 40h; das SDK-Beispiel benutzt 0E0h als Arbeitsbereich. Wir belegen
; 0C0h..0FDh und lassen den Rest frei.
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
%define ST_TY       0xf6        ; dw Textcursor y
%define ST_TCOL     0xf8        ; db Textfarbe
%define ST_TSCALE   0xf9        ; db Textskalierung
%define ST_DVAL     0xfa        ; db Ziffernwert fuer draw_digit
%define ST_DCOL     0xfb        ; db Ziffernfarbe
%define ST_SW_H     0xfc        ; db Stoppuhr-Anzeige Stunde
%define ST_SW_M     0xfd        ; db Stoppuhr-Anzeige Minute
; 0feh..0ffh frei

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
 mov word [ST_W],640
 mov word [ST_H],350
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
clock_tick:
 cmp byte [ST_POLL],0
 je .done
 cmp word [ST_WIN],0
 je .done
 call update_time
 call check_alarm
 call update_stopwatch
 ; Neu zeichnen bei Sekundenwechsel, laufender Stoppuhr oder Klingeln.
 cmp byte [ST_RING],0
 jne .redraw
 cmp byte [ST_SW_RUN],0
 jne .redraw
 mov al,[ST_SEC]
 cmp al,[ST_LAST_S]
 je .sleep
.redraw:
 mov al,[ST_SEC]
 cmp al,[ST_LAST_S]
 je .same_second
 mov [ST_LAST_S],al
 xor byte [ST_BLINK],1
 cmp byte [ST_RING],0
 je .same_second
%if USE_SPEAKER_BEEP
 call speaker_beep
%endif
.same_second:
 call redraw_window
.sleep:
 mov ax,6                        ; ca. 0,1 s bei 60 Ticks/s (Annahme)
 KCALL 184                       ; TimerSleep
 cmp byte [ST_POLL],0
 je .done
 cmp word [ST_WIN],0
 je .done
 call queue_tick
.done:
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

redraw_window:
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
kbd_char:
 test dl,0x80
 jnz .done                       ; Loslassen ignorieren
 mov al,cl
 cmp al,'a'
 jb .upper
 cmp al,'z'
 ja .upper
 sub al,32
.upper:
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
 call redraw_window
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
 call redraw_window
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
; Alle Zeichenroutinen: DI = GState, DS = DGROUP, BP/SI/DI bleiben erhalten,
; AX/BX/CX/DX duerfen zerstoert werden.
set_color:                        ; AL = Palettenindex
 push ax
 push bx
 push cx
 push dx
 push si
 push bp
 push di
 xor ah,ah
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

; Ein Zeichen an ST_TX/ST_TY, Farbe ST_TCOL, Skalierung ST_TSCALE.
; Danach rueckt ST_TX um 6*Skalierung vor.
text_char:                        ; AL = Zeichen (Grossbuchstaben/Ziffern)
 push bp
 mov bp,sp
 push ax                         ; [bp-2] Zeichen / Glyphenindex
 xor ax,ax
 push ax                     ; [bp-4] Zeile
 xor ax,ax
 push ax                     ; [bp-6] Spalte
 push si
 ; Glyphenindex bestimmen (Reihenfolge wie glyphs.inc)
 mov al,[bp-2]
 cmp al,'A'
 jb .not_alpha
 cmp al,'Z'
 ja .not_alpha
 sub al,'A'
 jmp .index
.not_alpha:
 cmp al,'0'
 jb .punct
 cmp al,'9'
 ja .punct
 sub al,'0'
 add al,26
 jmp .index
.punct:
 cmp al,':'
 je .i37
 cmp al,'.'
 je .i38
 cmp al,'-'
 je .i39
 cmp al,'/'
 je .i40
 cmp al,'+'
 je .i41
 cmp al,'!'
 je .i42
 cmp al,'('
 je .i43
 cmp al,')'
 je .i44
 cmp al,'<'
 je .i45
 cmp al,'>'
 je .i46
 cmp al,'='
 je .i47
 mov al,36                       ; Leerzeichen / unbekannt
 jmp .index
.i37: mov al,37
 jmp .index
.i38: mov al,38
 jmp .index
.i39: mov al,39
 jmp .index
.i40: mov al,40
 jmp .index
.i41: mov al,41
 jmp .index
.i42: mov al,42
 jmp .index
.i43: mov al,43
 jmp .index
.i44: mov al,44
 jmp .index
.i45: mov al,45
 jmp .index
.i46: mov al,46
 jmp .index
.i47: mov al,47
.index:
 mov [bp-2],al
 mov al,[ST_TCOL]
 call set_color
.row:
 mov word [bp-6],0
.column:
 ; Glyphenbyte holen: glyphs + Index*7 + Zeile
 xor ah,ah
 mov al,[bp-2]
 mov si,ax
 shl si,1
 shl si,1
 shl si,1
 sub si,ax                       ; Index*7
 add si,[bp-4]
 mov al,[cs:glyphs+si]
 ; Bitmaske 16 >> Spalte
 mov cx,[bp-6]
 mov ah,16
 shr ah,cl
 test al,ah
 jz .skip
 xor ah,ah
 mov al,[ST_TSCALE]
 mul word [bp-6]                ; AX = Spalte*Skalierung
 add ax,[ST_TX]
 push ax                         ; x
 xor ah,ah
 mov al,[ST_TSCALE]
 mul word [bp-4]                ; AX = Zeile*Skalierung
 mov bx,ax
 add bx,[ST_TY]                  ; BX = y
 pop ax                          ; AX = x
 xor ch,ch
 mov cl,[ST_TSCALE]              ; CX = Pixelbreite
 xor dh,dh
 mov dl,[ST_TSCALE]              ; DX = Pixelhoehe
 call fill_rect
.skip:
 inc word [bp-6]
 cmp word [bp-6],5
 jb .column
 inc word [bp-4]
 cmp word [bp-4],7
 jb .row
 xor ah,ah
 mov al,[ST_TSCALE]
 mov cx,6
 mul cx
 add [ST_TX],ax
 pop si
 add sp,6
 pop bp
 ret

text_str:                         ; SI = ASCIIZ-Text im Codesegment
 push si
.loop:
 mov al,[cs:si]
 test al,al
 jz .done
 inc si
 push si
 call text_char
 pop si
 jmp .loop
.done:
 pop si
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
; AX=x BX=y CX=Breite DX=Hoehe, ST_DVAL=Ziffer, ST_DCOL=Leuchtfarbe.
; Nicht leuchtende Segmente erscheinen schwach (Geister-8 wie auf dem Foto).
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
 push ax                     ; [bp-16] halbe Dicke
 mov ax,[bp-6]
 mov cx,6
 xor dx,dx
 div cx
 cmp ax,2
 jae .thick
 mov ax,2
.thick:
 mov [bp-10],ax
 shr ax,1
 mov [bp-16],ax
 mov ax,[bp-8]
 shr ax,1
 mov [bp-14],ax
 mov al,COL_DIM
 call set_color
 mov word [bp-12],0x7f
 call draw_segments
 mov al,[ST_DCOL]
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
 add sp,16
 pop bp
 ret

; Segmente nach Maske [bp-12] im Rahmen von draw_digit zeichnen.
; Segmentbits: a=1 b=2 c=4 d=8 e=16 f=32 g=64
draw_segments:
 test word [bp-12],1             ; a oben
 jz .no_a
 mov ax,[bp-2]
 add ax,[bp-16]
 mov bx,[bp-4]
 mov cx,[bp-6]
 sub cx,[bp-10]
 mov dx,[bp-10]
 call fill_rect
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
 sub dx,[bp-10]
 call fill_rect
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
 sub dx,[bp-10]
 call fill_rect
.no_c:
 test word [bp-12],8             ; d unten
 jz .no_d
 mov ax,[bp-2]
 add ax,[bp-16]
 mov bx,[bp-4]
 add bx,[bp-8]
 sub bx,[bp-10]
 mov cx,[bp-6]
 sub cx,[bp-10]
 mov dx,[bp-10]
 call fill_rect
.no_d:
 test word [bp-12],16            ; e unten links
 jz .no_e
 mov ax,[bp-2]
 mov bx,[bp-4]
 add bx,[bp-14]
 add bx,[bp-16]
 mov cx,[bp-10]
 mov dx,[bp-14]
 sub dx,[bp-10]
 call fill_rect
.no_e:
 test word [bp-12],32            ; f oben links
 jz .no_f
 mov ax,[bp-2]
 mov bx,[bp-4]
 add bx,[bp-16]
 mov cx,[bp-10]
 mov dx,[bp-14]
 sub dx,[bp-10]
 call fill_rect
.no_f:
 test word [bp-12],64            ; g Mitte
 jz .no_g
 mov ax,[bp-2]
 add ax,[bp-16]
 mov bx,[bp-4]
 add bx,[bp-14]
 sub bx,[bp-16]
 mov cx,[bp-6]
 sub cx,[bp-10]
 mov dx,[bp-10]
 call fill_rect
.no_g:
 ret

; Doppelpunkt: AX=x BX=y CX=Breite DX=Hoehe, Farbe ST_DCOL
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
 mov ax,[bp-2]
 mov cx,[bp-6]
 shr cx,1
 shr cx,1
 add ax,cx
 mov bx,[bp-8]
 shr bx,1
 shr bx,1
 add bx,[bp-4]
 mov cx,[bp-10]
 mov dx,[bp-10]
 call fill_rect
 mov ax,[bp-2]
 mov cx,[bp-6]
 shr cx,1
 shr cx,1
 add ax,cx
 mov bx,[bp-8]
 shr bx,1
 mov cx,[bp-8]
 shr cx,1
 shr cx,1
 add bx,cx
 add bx,[bp-4]
 sub bx,[bp-10]
 mov cx,[bp-10]
 mov dx,[bp-10]
 call fill_rect
 add sp,10
 pop bp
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

; ------------------------------------------------------------------ Gesamtbild
; Layout skaliert mit der Fenstergröße: alle Maße sind Anteile von
; Breite/Hoehe. Kleines Fenster = kompakt, maximiert = große LED-Ziffern.
; Ein echtes Vollbild ohne Fensterrahmen gibt der SDK-Adapter nicht her;
; maximiertes Fenster ist der Vollbild-Modus (siehe README).
draw_all:
 push bp
 mov bp,sp
 xor ax,ax
 push ax                     ; [bp-2]  W
 xor ax,ax
 push ax                     ; [bp-4]  H
 xor ax,ax
 push ax                     ; [bp-6]  Rand
 xor ax,ax
 push ax                     ; [bp-8]  Ziffernbreite
 xor ax,ax
 push ax                     ; [bp-10] Ziffernhoehe
 xor ax,ax
 push ax                     ; [bp-12] Ziffern-y
 xor ax,ax
 push ax                     ; [bp-14] laufendes x
 xor ax,ax
 push ax                     ; [bp-16] Zaehler / Zwischenwert
 xor ax,ax
 push ax                     ; [bp-18] Zwischenwert
 xor ax,ax
 push ax                     ; [bp-20] Stoppuhr Sekunde/Hundertstel
 xor ax,ax
 push ax                     ; [bp-22] Schaltflaechen-y
 xor ax,ax
 push ax                     ; [bp-24] Schaltflaechenhoehe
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
 ; Textskalierung 1..4 aus der Breite
 mov ax,[bp-2]
 mov cx,240
 xor dx,dx
 div cx
 cmp ax,1
 jae .scale_lo
 mov ax,1
.scale_lo:
 cmp ax,4
 jbe .scale_hi
 mov ax,4
.scale_hi:
 mov [ST_TSCALE],al
 ; Rand = W/20, mindestens 6
 mov ax,[bp-2]
 mov cx,20
 xor dx,dx
 div cx
 cmp ax,6
 jae .margin_ok
 mov ax,6
.margin_ok:
 mov [bp-6],ax
 ; Ziffernbreite = W/9, Hoehe = min(H*36/100, Breite*2)
 mov ax,[bp-2]
 mov cx,9
 xor dx,dx
 div cx
 mov [bp-8],ax
 mov ax,[bp-4]
 mov cx,36
 mul cx
 mov cx,100
 div cx                          ; AX = H*36/100
 mov [bp-10],ax
 mov ax,[bp-8]
 shl ax,1
 cmp ax,[bp-10]
 jae .dh_ok
 mov [bp-10],ax
.dh_ok:
 mov ax,[bp-4]
 mov cx,7
 xor dx,dx
 div cx
 mov [bp-12],ax                  ; Ziffern-y = H/7
 ; Hintergrund schwarz
 mov al,COL_BLACK
 call set_color
 xor ax,ax
 xor bx,bx
 mov cx,[bp-2]
 mov dx,[bp-4]
 call fill_rect
 ; Schwacher Rahmen
 mov al,COL_DIM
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
 call draw_frame
 ; Statuszeile oben links
 call draw_status
 ; ---- Große Uhr HH:MM:SS, Sekunden kleiner (wie auf dem Foto)
 ; Gesamtbreite: 4*dw + 2*dw_s + 2*colon + 7*gap, dw_s=dw*3/5,
 ; colon=dw/3, gap=dw/6
 mov ax,[bp-8]
 mov cx,4
 mul cx
 mov [bp-16],ax
 mov ax,[bp-8]
 mov cx,3
 mul cx
 mov cx,5
 div cx                          ; AX = dw_s
 mov [bp-18],ax
 shl ax,1
 add [bp-16],ax
 mov ax,[bp-8]
 mov cx,3
 xor dx,dx
 div cx                          ; AX = colon
 push ax                         ; [bp-26] Doppelpunktbreite
 shl ax,1
 add [bp-16],ax
 mov ax,[bp-8]
 mov cx,6
 xor dx,dx
 div cx                          ; AX = gap
 push ax                         ; [bp-28] Abstand
 mov cx,7
 mul cx
 add [bp-16],ax
 mov ax,[bp-2]
 sub ax,[bp-16]
 shr ax,1
 mov [bp-14],ax                  ; Start-x zentriert
 ; Ziffernfarbe: beim Klingeln blinkend rot/gruen
 mov byte [ST_DCOL],COL_LED
 cmp byte [ST_RING],0
 je .digit_color
 cmp byte [ST_BLINK],0
 jne .digit_color
 mov byte [ST_DCOL],COL_ALARM
.digit_color:
 mov al,[ST_HOUR]
 mov [ST_DVAL],al
 mov ax,[bp-14]
 mov bx,[bp-12]
 mov cx,[bp-8]
 mov dx,[bp-10]
 call draw_2led
 add ax,[bp-28]
 mov [bp-14],ax
 ; Doppelpunkt blinkt im Sekundentakt
 mov byte [ST_DCOL],COL_LED
 test byte [ST_SEC],1
 jz .colon1
 mov byte [ST_DCOL],COL_DIM
.colon1:
 cmp byte [ST_RING],0
 je .colon1_draw
 cmp byte [ST_BLINK],0
 jne .colon1_draw
 mov byte [ST_DCOL],COL_ALARM
.colon1_draw:
 mov ax,[bp-14]
 mov bx,[bp-12]
 mov cx,[bp-26]
 mov dx,[bp-10]
 call draw_colon
 mov ax,[bp-14]
 add ax,[bp-26]
 add ax,[bp-28]
 mov [bp-14],ax
 mov byte [ST_DCOL],COL_LED
 cmp byte [ST_RING],0
 je .min_color
 cmp byte [ST_BLINK],0
 jne .min_color
 mov byte [ST_DCOL],COL_ALARM
.min_color:
 mov al,[ST_MIN]
 mov [ST_DVAL],al
 mov ax,[bp-14]
 mov bx,[bp-12]
 mov cx,[bp-8]
 mov dx,[bp-10]
 call draw_2led
 add ax,[bp-28]
 mov [bp-14],ax
 ; Sekunden kleiner, untenbuendig
 mov ax,[bp-10]
 mov cx,3
 mul cx
 mov cx,5
 div cx                          ; AX = Sekundenhoehe
 push ax                         ; [bp-30]
 mov bx,[bp-12]
 add bx,[bp-10]
 sub bx,ax
 push bx                         ; [bp-32] Sekunden-y
 mov byte [ST_DCOL],COL_LED
 test byte [ST_SEC],1
 jz .colon2
 mov byte [ST_DCOL],COL_DIM
.colon2:
 mov ax,[bp-14]
 mov bx,[bp-32]
 mov cx,[bp-26]
 mov dx,[bp-30]
 call draw_colon
 mov ax,[bp-14]
 add ax,[bp-26]
 add ax,[bp-28]
 mov [bp-14],ax
 mov byte [ST_DCOL],COL_LED
 mov al,[ST_SEC]
 mov [ST_DVAL],al
 mov ax,[bp-14]
 mov bx,[bp-32]
 mov cx,[bp-18]
 mov dx,[bp-30]
 call draw_2led
 add sp,8                        ; [bp-26]..[bp-32] freigeben
 ; ---- Wochentagsreihe SO. MO. DI. MI. DO. FR. SA.
 mov ax,[bp-4]
 mov cx,28
 xor dx,dx
 div cx
 add ax,[bp-12]
 add ax,[bp-10]
 mov [bp-14],ax                  ; y der Wochentagsreihe
 mov [ST_TY],ax
 mov ax,[bp-2]
 sub ax,[bp-6]
 sub ax,[bp-6]
 mov cx,7
 xor dx,dx
 div cx
 mov [bp-16],ax                  ; Feldweite
 mov word [bp-18],0              ; Zaehler 0..6
.weekday_loop:
 mov ax,[bp-16]
 mul word [bp-18]
 add ax,[bp-6]
 mov cx,ax
 xor ah,ah
 mov al,[ST_TSCALE]
 mov bx,18
 mul bx                          ; AX = Textbreite 3 Zeichen
 mov bx,[bp-16]
 sub bx,ax
 shr bx,1
 add cx,bx
 mov [ST_TX],cx
 mov byte [ST_TCOL],COL_DIM
 mov al,[bp-18]
 cmp al,[ST_DOW]
 jne .weekday_color
 mov byte [ST_TCOL],COL_LED
.weekday_color:
 mov si,[bp-18]
 shl si,1
 shl si,1
 add si,weekday_names
 call text_str
 inc word [bp-18]
 cmp word [bp-18],7
 jb .weekday_loop
 ; ---- Datum links: SA., DEZ. 12 2026
 xor ah,ah
 mov al,[ST_TSCALE]
 mov cx,7
 mul cx
 add ax,[bp-14]
 mov [bp-14],ax
 mov ax,[bp-4]
 mov cx,36
 xor dx,dx
 div cx
 add [bp-14],ax
 mov ax,[bp-14]
 mov [ST_TY],ax
 mov ax,[bp-6]
 mov [ST_TX],ax
 mov byte [ST_TCOL],COL_LED
 xor bh,bh
 mov bl,[ST_DOW]
 cmp bl,6
 jbe .dow_ok
 mov bl,0
.dow_ok:
 mov si,bx
 shl si,1
 shl si,1
 add si,weekday_names
 call text_str
 mov si,str_comma_space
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
 mov al,[ST_DAY]
 call text_2digit
 mov al,' '
 call text_char
 mov ax,[ST_YEAR]
 call text_year
 ; ---- Stoppuhr-Zeile
 xor ah,ah
 mov al,[ST_TSCALE]
 mov cx,7
 mul cx
 add ax,[bp-14]
 mov [bp-14],ax
 mov ax,[bp-4]
 mov cx,22
 xor dx,dx
 div cx
 add [bp-14],ax                  ; y der Stoppuhr-Ziffern
 call update_stopwatch           ; AL=Sekunde AH=Hundertstel
 mov [bp-20],ax
 mov ax,[bp-8]
 mov cx,3
 xor dx,dx
 div cx
 mov [bp-16],ax                  ; kleine Ziffernbreite = dw/3
 mov ax,[bp-10]
 mov cx,3
 xor dx,dx
 div cx
 mov [bp-18],ax                  ; kleine Ziffernhoehe = dh/3
 ; Beschriftung STOPP links, vertikal zentriert
 mov ax,[bp-18]
 xor bh,bh
 mov bl,[ST_TSCALE]
 mov cx,7
 push ax
 mov ax,bx
 mul cx
 mov bx,ax
 pop ax
 sub ax,bx
 shr ax,1
 add ax,[bp-14]
 mov [ST_TY],ax
 mov ax,[bp-6]
 mov [ST_TX],ax
 mov byte [ST_TCOL],COL_DIM
 cmp byte [ST_SW_RUN],0
 je .sw_label_color
 mov byte [ST_TCOL],COL_LED
.sw_label_color:
 mov si,str_stopp
 call text_str
 ; Kleine LED-Ziffern HH:MM:SS ab W/5
 mov byte [ST_DCOL],COL_LED
 mov ax,[bp-2]
 mov cx,5
 xor dx,dx
 div cx
 mov [bp-22],ax                  ; laufendes x (Schaltflaechen spaeter neu)
 mov al,[ST_SW_H]
 mov [ST_DVAL],al
 mov ax,[bp-22]
 mov bx,[bp-14]
 mov cx,[bp-16]
 mov dx,[bp-18]
 call draw_2led
 mov [bp-22],ax
 mov ax,[bp-16]
 mov cx,3
 xor dx,dx
 div cx
 push ax                         ; kleine Doppelpunktbreite
 mov ax,[bp-22]
 mov bx,[bp-14]
 pop cx
 push cx
 mov dx,[bp-18]
 call draw_colon
 pop ax
 add [bp-22],ax
 mov al,[ST_SW_M]
 mov [ST_DVAL],al
 mov ax,[bp-22]
 mov bx,[bp-14]
 mov cx,[bp-16]
 mov dx,[bp-18]
 call draw_2led
 mov [bp-22],ax
 mov ax,[bp-16]
 mov cx,3
 xor dx,dx
 div cx
 push ax
 mov ax,[bp-22]
 mov bx,[bp-14]
 pop cx
 push cx
 mov dx,[bp-18]
 call draw_colon
 pop ax
 add [bp-22],ax
 mov al,[bp-20]                  ; Stoppuhr-Sekunde
 mov [ST_DVAL],al
 mov ax,[bp-22]
 mov bx,[bp-14]
 mov cx,[bp-16]
 mov dx,[bp-18]
 call draw_2led
 mov [bp-22],ax
 ; Hundertstel als Text .cc untenbuendig
 mov ax,[bp-14]
 add ax,[bp-18]
 xor bh,bh
 mov bl,[ST_TSCALE]
 mov cx,7
 push ax
 mov ax,bx
 mul cx
 mov bx,ax
 pop ax
 sub ax,bx
 mov [ST_TY],ax
 mov ax,[bp-22]
 mov [ST_TX],ax
 mov byte [ST_TCOL],COL_LED
 mov al,'.'
 call text_char
 mov al,[bp-19]                  ; Hundertstel (High-Byte von [bp-20])
 call text_2digit
 ; Rundenzeit rechts als Text
 mov ax,[bp-2]
 mov cx,9
 mul cx
 mov cx,16
 div cx                          ; AX = W*9/16
 mov [ST_TX],ax
 mov ax,[bp-14]
 mov cx,[bp-18]
 xor bh,bh
 mov bl,[ST_TSCALE]
 push ax
 push cx
 mov ax,bx
 mov cx,7
 mul cx
 mov bx,ax
 pop cx
 pop ax
 mov dx,cx
 sub dx,bx
 shr dx,1
 add ax,dx
 mov [ST_TY],ax
 mov byte [ST_TCOL],COL_DIM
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
 jmp .buttons
.lap_none:
 mov si,str_lap_none
 call text_str
.buttons:
 call draw_buttons
 add sp,24
 pop bp
 ret

; Statuszeile oben links: KEIN WECKER / WECKER HH:MM EIN /
; WECKER STELLEN HH:MM (Feld unterstrichen) / WECKER! beim Klingeln.
; Benutzt ST_W/ST_H/ST_TSCALE aus draw_all.
draw_status:
 push bp
 mov bp,sp
 xor ax,ax
 push ax                     ; [bp-2] x vor Stunde
 xor ax,ax
 push ax                     ; [bp-4] x vor Minute
 mov ax,[ST_H]
 mov cx,24
 xor dx,dx
 div cx
 mov [ST_TY],ax
 mov ax,[ST_W]
 mov cx,20
 xor dx,dx
 div cx
 cmp ax,6
 jae .margin_ok
 mov ax,6
.margin_ok:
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
 mov byte [ST_TCOL],COL_DIM
 mov si,str_kein_wecker
 call text_str
 jmp .done
.edit:
 mov byte [ST_TCOL],COL_LED
 mov si,str_wecker_stellen
 call text_str
 mov ax,[ST_TX]
 mov [bp-2],ax
 mov byte [ST_TCOL],COL_DIM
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
 mov byte [ST_TCOL],COL_DIM
 cmp byte [ST_FIELD],1
 jne .min_color
 mov byte [ST_TCOL],COL_LED
.min_color:
 mov al,[ST_AL_M]
 call text_2digit
 ; Unterstrich unter dem gewaehlten Feld
 mov al,COL_LED
 call set_color
 mov ax,[bp-2]
 cmp byte [ST_FIELD],0
 je .underline_x
 mov ax,[bp-4]
.underline_x:
 mov bx,[ST_TY]
 xor ch,ch
 mov cl,[ST_TSCALE]
 mov dx,cx
 shl cx,1
 shl cx,1
 shl cx,1
 sub cx,dx                       ; 7*Skalierung
 add bx,cx
 inc bx
 xor ch,ch
 mov cl,[ST_TSCALE]
 shl cx,1
 shl cx,1
 shl cx,1
 shl cx,1
 sub cx,dx
 sub cx,dx
 sub cx,dx
 sub cx,dx                       ; 12*Skalierung = 2 Zeichen
 mov dx,2
 call fill_rect
 ; Hinweis oben rechts
 xor ah,ah
 mov al,[ST_TSCALE]
 mov cx,42
 mul cx                          ; 7 Zeichen * 6 * Skalierung
 mov bx,[ST_W]
 sub bx,ax
 mov ax,[ST_W]
 mov cx,20
 xor dx,dx
 div cx
 sub bx,ax
 mov [ST_TX],bx
 mov byte [ST_TCOL],COL_DIM
 mov si,str_edit_hint
 call text_str
.done:
 add sp,4
 pop bp
 ret

; Vier Schaltflaechen im unteren Achtel. Beschriftung je nach Zustand:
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
 mov ax,[ST_W]
 mov cx,20
 xor dx,dx
 div cx
 cmp ax,6
 jae .margin_ok
 mov ax,6
.margin_ok:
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
 mov word [bp-10],0
.loop:
 mov ax,[bp-4]
 mul word [bp-10]
 add ax,[bp-2]
 add ax,2
 mov [bp-12],ax
 mov al,COL_DIM
 call set_color
 mov ax,[bp-12]
 mov bx,[bp-6]
 mov cx,[bp-4]
 sub cx,4
 mov dx,[bp-8]
 call draw_frame
 ; Beschriftung holen und zentrieren
 mov al,[bp-10]
 call button_label               ; SI = Text
 push si
 xor cx,cx
.strlen:
 mov al,[cs:si]
 test al,al
 jz .strlen_done
 inc si
 inc cx
 jmp .strlen
.strlen_done:
 mov ax,cx
 xor bh,bh
 mov bl,[ST_TSCALE]
 mul bx
 mov cx,6
 mul cx                          ; AX = Textbreite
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
 mov bl,[ST_TSCALE]
 push ax
 mov ax,bx
 mov cx,7
 mul cx
 mov bx,ax
 pop ax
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

; ----------------------------------------------------------------------- Daten
seg_table: db 0x3f,0x06,0x5b,0x4f,0x66,0x6d,0x7d,0x07,0x7f,0x6f
weekday_names:
 db "SO.",0
 db "MO.",0
 db "DI.",0
 db "MI.",0
 db "DO.",0
 db "FR.",0
 db "SA.",0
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

; Eigene 5x7-Zeichen (erzeugt mit tools/gen_font.py, hier eingebettet,
; damit der Build keine zusaetzlichen Include-Pfade braucht)
; Erzeugt von tools/gen_font.py - eigene 5x7-Zeichen, nicht von Hand aendern.
; Reihenfolge: A-Z 0-9 Leerzeichen : . - / + ! ( ) < > =
glyphs:
 db 14,17,17,31,17,17,17 ; A
 db 30,17,17,30,17,17,30 ; B
 db 14,17,16,16,16,17,14 ; C
 db 28,18,17,17,17,18,28 ; D
 db 31,16,16,30,16,16,31 ; E
 db 31,16,16,30,16,16,16 ; F
 db 14,17,16,23,17,17,15 ; G
 db 17,17,17,31,17,17,17 ; H
 db 14,4,4,4,4,4,14 ; I
 db 7,2,2,2,2,18,12 ; J
 db 17,18,20,24,20,18,17 ; K
 db 16,16,16,16,16,16,31 ; L
 db 17,27,21,21,17,17,17 ; M
 db 17,25,21,19,17,17,17 ; N
 db 14,17,17,17,17,17,14 ; O
 db 30,17,17,30,16,16,16 ; P
 db 14,17,17,17,21,18,13 ; Q
 db 30,17,17,30,20,18,17 ; R
 db 15,16,16,14,1,1,30 ; S
 db 31,4,4,4,4,4,4 ; T
 db 17,17,17,17,17,17,14 ; U
 db 17,17,17,17,17,10,4 ; V
 db 17,17,17,21,21,21,10 ; W
 db 17,10,4,4,4,10,17 ; X
 db 17,10,4,4,4,4,4 ; Y
 db 31,1,2,4,8,16,31 ; Z
 db 14,17,19,21,25,17,14 ; 0
 db 4,12,4,4,4,4,14 ; 1
 db 14,17,1,6,8,16,31 ; 2
 db 31,2,4,2,1,17,14 ; 3
 db 2,6,10,18,31,2,2 ; 4
 db 31,16,30,1,1,17,14 ; 5
 db 6,8,16,30,17,17,14 ; 6
 db 31,1,2,4,8,8,8 ; 7
 db 14,17,17,14,17,17,14 ; 8
 db 14,17,17,15,1,2,12 ; 9
 db 0,0,0,0,0,0,0 ; space
 db 0,4,4,0,4,4,0 ; :
 db 0,0,0,0,0,6,6 ; .
 db 0,0,0,14,0,0,0 ; -
 db 1,2,2,4,8,8,16 ; /
 db 0,4,4,14,4,4,0 ; +
 db 4,4,4,4,4,0,4 ; !
 db 2,4,8,8,8,4,2 ; (
 db 8,4,2,2,2,4,8 ; )
 db 2,4,8,16,8,4,2 ; <
 db 8,4,2,1,2,4,8 ; >
 db 0,0,31,0,31,0,0 ; =
G1_FINISH
