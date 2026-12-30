import os;H=os.path.dirname(os.path.abspath(__file__));W=H+'/build/';O=H+'/../src/c64/'
import re
b=open(W+'bones.asm').read()
# gemeinsame Teile aus dem Bones-Player uebernehmen
init=b[b.index("* = $0801"):b.index("        ; Kopf-Sprite: Kreis")]
init=init.replace("        lda #$08\n        sta $d016","        lda #$18                ; Multicolor\n        sta $d016\n        lda cfg_col1\n        sta $d022\n        lda cfg_col2\n        sta $d023")
init=init.replace("        ldy #30                 ; Spalte 31 bleibt schwarz (Vektoren)\n","        ldy #31\n").replace("        cpy #32\n        bne -\n        lda p0","        cpy #31                 ; Spalte 31 bleibt leer (Vektoren)\n        bne -\n        lda p0")
irq=b[b.index("; ============================================================\n;  Interrupts"):b.index("; ============================================================\n;  Tabellen")]
i=irq.index("        lda hx\n");j=irq.index("+       rts",i); irq=irq[:i]+irq[j:]
irq=irq.replace("; Nach dem Umschalten: Kopf-Sprite mitziehen\n","")
# Puffer nur im Rand wechseln (Zeile 254 und 40), nie mitten im Bild
k=irq.index("!macro split");e=irq.index("irq1    +split")
mac=irq[k:e]; still=mac.replace("!macro split","!macro splitr").replace("        eor flipreq             ; 0 oder 1\n        sta shown\n","").replace("        jsr flipdone\n","")
assert "flip" not in still
irq=irq[:e]+still+irq[e:].replace("irq1    +split ","irq1    +splitr ").replace("irq2    +split ","irq2    +splitr ")
irq=irq.replace("; Ein fertiger Puffer wird schon am naechsten Split gezeigt.","; Ein fertiger Puffer wird nur im oberen oder unteren Rand gezeigt.")
s=r'''; ============================================================
;  C64-MOCAP PLAYER  -  Low-Poly-Figur auf dem C64
;  Assembler: ACME      acme -f cbm -o mocap.prg mocap.asm
;
;  Gefuellte, schattierte Flaechen im Multicolor-Zeichenmodus,
;  zwei Bildpuffer. Joystick Port 2: Feuer = Pause
;
;  Gerechnet wird mit 128x96 quadratischen Bildpunkten: jede
;  Zeile wird doppelt geschrieben, mit zwei versetzten Mustern.
;
;  Speicher:
;   $0200-$02ff  Eckpunkte und Variablen
;   $0400-$07ff  Quadrattabelle, $c800-$cbff gerundete Fassung
;   $0801-$c7ff  Player + Bewegungsdaten
;   $cc00-$cfff  Bildschirm (32x24 Zeichen Fenster)
;   $d000-$ffff  zwei Bildpuffer zu je 6 KB (RAM unter I/O+KERNAL)
; ============================================================
!cpu 6502
NC = 40                 ; Koordinaten je Pose (20 Punkte/Vektoren)
FB = 23                 ; Bytes je Schluesselbild: 20 + 3

; --- Zeropage ---
p0 = $02
vec = $04
q1l = $06               ; Zeiger fuer Multiplikation
q1h = $08
q2l = $0a
q2h = $0c
str = $0e
pa = $10                ; Fuellmuster gerade / ungerade Zeile
pb = $11
m = $12
ymin = $13
ymax = $14
yend = $15
slo = $16
shi = $17
fr = $18
ex0 = $19
ey0 = $1a
ex1 = $1b
ey1 = $1c
qx = $1d                ; 4 Ecken
qy = $21
tb = $25                ; Speicherseite des Bilddrittels
lc = $26                ; Spalte, auf die p0 zeigt
rr = $27
i = $28
j = $29
tmp = $2a
tmp2 = $2b
cx = $2c                ; Ringmitte
cy = $2d
ca = $2e                ; Winkel, Breite
cw = $2f
sa = $30                ; Winkel fuer die Schattierung
ticks = $31
phase = $32
ph16 = $33
keys = $34
back = $36
shown = $37
flipreq = $38
paused = $39
firel = $3a
ntsc = $3b
ntscc = $3c
ptr = $3d
rc = $3f
ledge = $40             ; linke Kante je Zeile  (96)
redge = $a0             ; rechte Kante je Zeile (96)

; --- RAM ---
vx = $0200              ; Eckpunkte: 60 Koerper/Kopf, 36 Arme, 18 Bein/Hals
vy = $0272
cur = $02e4             ; aktuelle Pose (40)
b0 = $03d0              ; Reihenfolge der Teile
b1 = $03d1              ; Drehung Brust/Becken
b2 = $03d2              ; Drehung Kopf, Kopf hinten
gx = $0310              ; Ringmitten (10)
gy = $031a
ux = $0324              ; U je Ring, V je Ring
uy = $032e
wx = $0338
wy = $0342
kx = $034c              ; Produkte je Beiwert (6)
ky = $0352
joy = $0368
base = $0370
lvl = $0398             ; 40 (+1)
an1 = $03c2             ; Armwinkel L/R
an2 = $03c4
sh2 = $03c6
armb = $03c7
sure = $03cb
shared = $03cc
fset = $03cd
prevf = $03ce
la1 = $03c8              ; Beinwinkel
la2 = $03c9
la3 = $03ca
F0L = $0400             ; x*x
F0H = $0600
F1L = $c800             ; x*x + 128 (rundet)
F1H = $ca00
SCREEN = $cc00

'''+init+r'''        jsr scan
        ; Quadrattabellen: Index i+256 mit i = -256..255
        lda #0
        sta p0                  ; i*i
        sta p0+1
        sta q1l+1
        lda #1
        sta q1l                 ; 2i+1
        tax
        dex
        ldy #0                  ; Y = -X
-       lda p0
        sta F0L+256,x
        clc
        adc #128
        sta F1L+256,x
        lda p0+1
        sta F0H+256,x
        adc #0
        sta F1H+256,x
        cpx #0
        beq +
        lda F0L+256,x
        sta F0L,y
        lda F0H+256,x
        sta F0H,y
        lda F1L+256,x
        sta F1L,y
        lda F1H+256,x
        sta F1H,y
+       lda p0
        clc
        adc q1l
        sta p0
        lda p0+1
        adc q1l+1
        sta p0+1
        lda q1l
        clc
        adc #2
        sta q1l
        bcc +
        inc q1l+1
+       dey
        inx
        bne -
        lda #>F1L
        sta q1l+1
        lda #>F1H
        sta q1h+1
        lda #>F0L
        sta q2l+1
        lda #>F0H
        sta q2h+1
        ldx #15
-       lda #255
        sta cmin,x
        lda #0
        sta cmax,x
        dex
        bpl -
        ldx #0
        stx shown
        stx flipreq
        stx ticks
        stx phase
        stx ph16
        stx paused
        stx firel
        stx ntscc
        inx
        stx back
        jsr rewind
        lda #<irq0
        sta $fffe
        lda #>irq0
        sta $ffff
        lda #<nmi
        sta $fffa
        lda #>nmi
        sta $fffb
        lda #$35
        sta $01
        lda #254
        sta $d012
        lda #$1b
        sta $d011
        lda #1
        sta $d01a
        lda #$34
        sta $01
        cli
        jmp main

!macro inter .n {
        lda lvl+.n
        ora ph16
        tax
        lda base+.n
        clc
        adc cfg_frac,x
        sta cur+.n
}
; Faktor A (signed) fuer mul setzen
!macro setfac {
        clc
        adc #128
        sta q1l
        sta q1h
        eor #$ff
        clc
        adc #1
        sta q2l
        sta q2h
}
; A = (Y^$80) * Faktor / 64, gerundet
!macro mul {
        lda (q1l),y
        sec
        sbc (q2l),y
        lda (q1h),y
        sbc (q2h),y
}

; ============================================================
;  Hauptschleife
; ============================================================
main    sei
        lda ticks
        ldx #0
        stx ticks
        cli
        clc
        adc phase
-       cmp cfg_k
        bcc +
        sbc cfg_k
        pha
        jsr nextkey
        pla
        jmp -
+       sta phase
        asl
        asl
        asl
        asl
        sta ph16
        !for .n, 0, NC-1 { +inter .n }
        jsr body
        jsr calcarms
-       lda flipreq             ; der fertige Puffer noch gezeigt werden muss
        bne -
        jsr clearbuf
        ; ---- Reihenfolge wie von der App vorgegeben ----
        lda #0
        jsr drawarms            ; Arme hinter dem Koerper
        lda b2
        lsr
        bcc +
        jsr drawhead
+       lda #0
        jsr drawlegs
        jsr drawtorso
        lda b2
        lsr
        bcs +
        jsr drawhead
+       lda #1
        jsr drawlegs
        lda #1
        jsr drawarms
prof3   lda back
        eor #1
        sta back
        lda #1
        sta flipreq
frames_done
        jmp main                ; naechste Pose schon rechnen, waehrend

; ============================================================
;  Bewegungsdaten
; ============================================================
rewind  ldx #NC-1
-       lda cfg_init,x
        sta base,x
        dex
        bpl -
        lda #<stream
        sta str
        lda #>stream
        sta str+1
        lda cfg_keys
        sta keys
        lda cfg_keys+1
        sta keys+1
fetch   ldy #22
        lda (str),y
        sta b2
        dey
        lda (str),y
        sta b1
        dey
        lda (str),y
        sta b0
        dey
        ldx #38
-       lda (str),y
        pha
        and #15
        sta lvl+1,x
        pla
        lsr
        lsr
        lsr
        lsr
        sta lvl,x
        dex
        dex
        dey
        bpl -
        lda str
        clc
        adc #FB
        sta str
        bcc +
        inc str+1
+       rts
nextkey lda keys
        bne +
        dec keys+1
+       dec keys
        lda keys
        ora keys+1
        bne +
        jmp rewind
+
        !for .n, 0, NC-1 {
        ldx lvl+.n
        lda base+.n
        clc
        adc cfg_step,x
        sta base+.n
        }
        jmp fetch

; ============================================================
;  Puffer loeschen: Das Bild ist in 8 Streifen zu 4 Spalten geteilt.
;  Je Streifen nur von der ersten bis zur letzten benutzten Zeile
; ============================================================
clearbuf
        lda #0
        sta j
cl1     lda back
        asl
        asl
        asl
        ora j
        tax
        lda cmin,x              ; erste Zeile, 255 = Streifen ist leer
        cmp #255
        beq cl3
        sta tmp
        lda cmax,x
        sta tmp2                ; letzte Zeile
        lda #255
        sta cmin,x
        lda #0
        sta cmax,x
cl2     lda tmp2                ; Drittel fuer Drittel, von unten nach oben
        and #$c0
        cmp tmp
        bcs +
        lda tmp
+       sta rc                  ; erste Zeile in diesem Drittel
        lda tmp2
        asl
        rol
        rol
        and #3
        ldy back
        beq +
        clc
        adc #3
+       tay
        lda tbase,y
        clc
        adc j
        sta m                   ; Speicherseite
        lda tmp2
        sec
        sbc rc
        lsr
        tax
        inx                     ; Anzahl der Zeilenpaare
        lda tmp2
        and #63
        tay
        jsr clpage
        lda rc
        cmp tmp
        beq cl3
        sbc #1                  ; Carry ist hier 1
        sta tmp2
        jmp cl2
cl3     inc j
        lda j
        cmp #8
        bne cl1
        jmp colrange
; Welche Zeilen belegt die neue Figur in jedem Streifen? Aus den Knochen plus Rand
colrange
        lda #NSEG-1
        sta i
crl     ldy i
        lda sega,y
        tax
        lda cur,x
        sta ex0
        lda cur+1,x
        sta ey0
        lda segb,y
        tax
        lda cur,x
        cmp ex0
        bcs +
        ldx ex0
        sta ex0
        txa
+       clc
        adc segm,y
        lsr
        lsr
        lsr
        lsr
        lsr
        sta ex1                 ; letzter Streifen
        lda ex0
        sec
        sbc segm,y
        bcs +
        lda #0
+       lsr
        lsr
        lsr
        lsr
        lsr
        sta ex0                 ; erster Streifen
        lda segb,y
        tax
        lda cur+1,x
        cmp ey0
        bcs +
        ldx ey0
        sta ey0
        txa
+       clc
        adc segm,y
        bcs .tief
        cmp #191
        bcc +
.tief   lda #191
+       ora #1
        sta ey1                 ; letzte Zeile, immer ungerade
        lda ey0
        sec
        sbc segm,y
        bcs +
        lda #0
+       cmp #190                ; ganz unter dem Bild
        bcc +
        lda #190
+       and #$fe
        sta ey0                 ; erste Zeile, immer gerade
        lda ex1
        sec
        sbc ex0
        tay
        lda back
        asl
        asl
        asl
        ora ex0
        tax
-       lda ey0
        cmp cmin,x
        bcs +
        sta cmin,x
+       lda ey1
        cmp cmax,x
        bcc +
        sta cmax,x
+       inx
        dey
        bpl -
        dec i
        bmi +
        jmp crl
+       rts

; Auf Speicherseite m ab Zeile Y aufwaerts X Zeilenpaare loeschen
clpage  lda m
        cmp #$ff                ; letzte Seite: hinten liegen die Vektoren
        beq cllast
        !for .n, 0, 3 { sta clst+2+3*.n }
cls1    !for .n, 0, 3 { sta clx+2+3*.n }
        lda #0
cly     nop                     ; mit freien Zeilen: dey
clst    !for .n, 0, 3 { sta $d000+64*.n,y }
        dey
clx     !for .n, 0, 3 { sta $d000+64*.n,y }
        dey
        dex
        bne clst
        rts
cllast  lda #0                  ; nur Spalten 28-30 loeschen, $ffc0-$ffff bleibt
clz     nop
cl4     !for .n, 0, 2 { sta $ff00+64*.n,y }
        dey
cl5     !for .n, 0, 2 { sta $ff00+64*.n,y }
        dey
        dex
        bne cl4
        rts

; ============================================================
;  Rumpf und Kopf: 10 Ringe zu 6 Punkten
; ============================================================
body    ; S = Schultermitte, H = Hueftmitte (halbe Summen)
        ldx #1
-       lda cur+4,x
        clc
        adc cur+6,x
        ror
        sta gx+1,x              ; vorlaeufig: S in gx+1/gx+2
        lda cur+16,x
        clc
        adc cur+18,x
        ror
        sec
        sbc gx+1,x
        sta ex0,x               ; D1 = H - S
        lda cur+0,x
        sec
        sbc cur+2,x
        sta ex1,x               ; Halsrichtung
        dex
        bpl -
        lda gx+1
        sta cx
        lda gx+2
        sta cy
        lda cur+2
        sta gx
        lda cur+3
        sta gy
        ldx #5
-       lda cent,x
        +setfac
        lda ex0
        eor #$80
        tay
        +mul
        clc
        adc cx
        sta gx,x
        lda ey0
        eor #$80
        tay
        +mul
        clc
        adc cy
        sta gy,x
        dex
        bne -
        ldx #9
-       lda cent,x
        +setfac
        lda ex1
        eor #$80
        tay
        +mul
        clc
        adc cur
        sta gx,x
        lda ey1
        eor #$80
        tay
        +mul
        clc
        adc cur+1
        sta gy,x
        dex
        cpx #6
        bcs -
        ; U- und V-Vektoren je Ring
        !macro half .a, .b, .z {        ; (a-b)/2
        lda .a
        sec
        sbc .b
        cmp #$80
        ror
        sta .z
        }
        +half cur+4, cur+6, ux
        sta ux+1
        sta ux+2
        +half cur+5, cur+7, uy
        sta uy+1
        sta uy+2
        +half cur+16, cur+18, ux+4
        +half cur+17, cur+19, uy+4
        !macro avg .a, .b, .z {
        lda .a
        clc
        adc .b
        cmp #$80
        ror
        sta .z
        }
        +avg ux, ux+4, ux+3
        +avg uy, uy+4, uy+3
        +avg cur+32, cur+34, wx+3
        +avg cur+33, cur+35, wy+3
        lda cur+32
        sta wx
        sta wx+1
        sta wx+2
        lda cur+33
        sta wy
        sta wy+1
        sta wy+2
        lda cur+34
        sta wx+4
        lda cur+35
        sta wy+4
        ldx #3
-       lda cur+36
        sta ux+6,x
        lda cur+37
        sta uy+6,x
        lda cur+38
        sta wx+6,x
        lda cur+39
        sta wy+6,x
        dex
        bpl -
        lda #9
        sta rr
rloop   ldx rr
        lda cfg_fast            ; Vierkant-Modell: Ringe 2, 5 und 8 fehlen
        cmp #2
        bcc +
        lda uring,x
        beq +
        jmp rnext
+
        cpx #5                  ; Ring 5 und 6 sind Spitzen
        beq rpoint
        cpx #6
        bne rfull
rpoint  ldy ring6,x
        lda gx,x
        lsr
        pha
        lda gy,x
        lsr
hy1     nop                     ; halbe Hoehe: noch ein lsr
        tax
        pla
        !for .n, 0, 5 { sta vx+.n,y }
        txa
        !for .n, 0, 5 { sta vy+.n,y }
        jmp rnext
rfull   lda ux,x
        eor #$80
        sta qx
        lda uy,x
        eor #$80
        sta qx+1
        lda wx,x
        eor #$80
        sta qx+2
        lda wy,x
        eor #$80
        sta qx+3
        lda ring6,x
        sta j
        !for .c, 0, 5 {
        !if .c%3 = 2 {          ; vorn und hinten Mitte: der Schatten braucht sie nicht
        lda cfg_fast
        cmp #5
        bne +
        jmp ++
+
        }
        ldx j
        lda cfg_rings+.c,x
        +setfac
        !if .c < 2 { ldy qx } else { ldy qx+2 }
        +mul
        sta kx+.c
        !if .c < 2 { ldy qx+1 } else { ldy qx+3 }
        +mul
        sta ky+.c
++
        }
        ldx rr
        lda gx,x
        sta cx
        lda gy,x
        sta cy
        ldx j
        !macro pt .c, .k, .v, .y {      ; Mittelachse
        lda .c
        clc
        adc .k
        lsr
        !if .y {
hy2     nop
        }
        sta .v,x
        }
        +pt cx, kx+2, vx, 0
        +pt cy, ky+2, vy, 1
        lda cx
        sec
        sbc kx+5
        lsr
        sta vx+3,x
        lda cy
        sec
        sbc ky+5
        lsr
hy3     nop
        sta vy+3,x
        !macro quad .c, .k, .v, .y {
        lda .c                          ; vorn: c + b1*V +- a1*U
        clc
        adc .k+3
        sta tmp
        clc
        adc .k
        lsr
        !if .y {
hy4     nop
        }
        sta .v+1,x
        lda tmp
        sec
        sbc .k
        lsr
        !if .y {
hy5     nop
        }
        sta .v+5,x
        lda .c                          ; hinten: c - b2*V +- a2*U
        sec
        sbc .k+4
        sta tmp
        clc
        adc .k+1
        lsr
        !if .y {
hy6     nop
        }
        sta .v+2,x
        lda tmp
        sec
        sbc .k+1
        lsr
        !if .y {
hy7     nop
        }
        sta .v+4,x
        }
        +quad cx, kx, vx, 0
        +quad cy, ky, vy, 1
rnext   dec rr
        bmi +
        jmp rloop
+       rts

; Streifen zwischen zwei Ringen zeichnen. j = Ringindex*6,
; ptr = Schattentabelle fuer diesen Streifen und diese Drehung
strip6  lda #5
        sta i
        lda #0
        sta prevf
s6l     ldy i
        lda cfg_fast            ; Vierkant: Seiten 0 und 3 gibt es nicht
        cmp #2
        bcc +
        lda nxtu,y
        bpl +
        jmp s6s
+
        lda (ptr),y             ; Bit 7: zeigt sicher nach hinten
        bit sure
        bpl +
        cmp #$80
        bcc +
        jmp s6n
+       tya
        clc
        adc j
        tax                     ; Punkt q, Ring oben
        ldy i
smnx    lda nxt6,y
        clc
        adc j
        tay                     ; Punkt q+1, Ring oben
        lda vx,x
        sta qx
        lda vy,x
        sta qy
smx1    lda vx+6,x
        sta qx+3
smy1    lda vy+6,x
        sta qy+3
        lda vx,y
        sta qx+1
        lda vy,y
        sta qy+1
smx2    lda vx+6,y
        sta qx+2
smy2    lda vy+6,y
        sta qy+2
        bit sure                ; steht der Koerper gerade, genuegt es zu
        bvc +                   ; vergleichen, ob die Flaeche von links nach
        lda qx+1                ; rechts laeuft: B + C > A + E
        clc
        adc qx+2
        sta tmp
        lda qx
        clc
        adc qx+3
        cmp tmp
        bcs s6n0
        jmp s6vis
s6n0    jmp s6n
+       ; sichtbar? (C-A) x (E-B) > 0
        lda qx+2
        sec
        sbc qx
        +setfac
        lda qy+3
        sec
        sbc qy+1
        eor #$80
        tay
        lda (q1l),y
        sec
        sbc (q2l),y
        sta tmp
        lda (q1h),y
        sbc (q2h),y
        sta tmp2
        lda qy+2
        sec
        sbc qy
        +setfac
        lda qx+3
        sec
        sbc qx+1
        eor #$80
        tay
        lda (q1l),y
        sec
        sbc (q2l),y
        sta m
        lda (q1h),y
        sbc (q2h),y
        sta slo
        lda m
        cmp tmp
        lda slo
        sbc tmp2
        bmi s6vis               ; sichtbar
        jmp s6n
s6vis   ldy i
        lda (ptr),y
        and #$7f
        tax
        lda prevf
        beq ++
        jsr fills
        jmp s6v
++      jsr fill
s6v     lda #1
        bne ++
+
s6n     lda #0
++      sta prevf
s6s     dec i
        bmi +
        jmp s6l
+       rts

; Streifen zeichnen: schattiert oder als Schatten
streif  lda cfg_fast
        cmp #5
        beq schatt
        jmp strip6
; Schatten: Vom oberen und vom unteren Ring nur die beiden aeussersten
; Ecken nehmen, das ergibt ein einziges Viereck. Steht der Streifen eher
; aufrecht, sind es links und rechts, liegt er quer, oben und unten
schatt  ldx rc
        lda uoff,x
        clc
        adc j
        sta shu                 ; der andere Ring
        tay
        ldx j
        lda vy+1,x             ; Mitte = halbe Summe zweier Gegenecken
        clc
        adc vy+4,x
        sta tmp
        sta shm
        lda vy+1,y
        clc
        adc vy+4,y
        sta shm+1
        ldx #0
        sec
        sbc tmp
        bcs +
        eor #$ff
        adc #1
        inx
+       stx shd
        sta shy
        lda cfg_scan            ; halbe Hoehe: y zaehlt doppelt
        and #2
        beq +
        asl shy
+       ldx j
        lda vx+1,x             ; Mitte = halbe Summe zweier Gegenecken
        clc
        adc vx+4,x
        sta tmp
        lda vx+1,y
        clc
        adc vx+4,y
        ldx #0
        sec
        sbc tmp
        bcs +
        eor #$ff
        adc #1
        inx
+       stx shr
        sta shx
        cmp shy
        bcc +
        jmp shq
+
        ldx j
        lda vx+1,x
        sta tmp
        sta tmp2
        ldy #1
        sty sha
        sty shb
        ldy #2
        lda vx+2,x
        cmp tmp
        bcs +
        sta tmp
        sty sha
+       cmp tmp2
        bcc +
        sta tmp2
        sty shb
+
        ldy #4
        lda vx+4,x
        cmp tmp
        bcs +
        sta tmp
        sty sha
+       cmp tmp2
        bcc +
        sta tmp2
        sty shb
+
        ldy #5
        lda vx+5,x
        cmp tmp
        bcs +
        sta tmp
        sty sha
+       cmp tmp2
        bcc +
        sta tmp2
        sty shb
+
        txa
        clc
        adc sha
        sta sha
        txa
        clc
        adc shb
        sta shb
        ldx shu
        lda vx+1,x
        sta tmp
        sta tmp2
        ldy #1
        sty shc+1
        sty shc
        ldy #2
        lda vx+2,x
        cmp tmp
        bcs +
        sta tmp
        sty shc+1
+       cmp tmp2
        bcc +
        sta tmp2
        sty shc
+
        ldy #4
        lda vx+4,x
        cmp tmp
        bcs +
        sta tmp
        sty shc+1
+       cmp tmp2
        bcc +
        sta tmp2
        sty shc
+
        ldy #5
        lda vx+5,x
        cmp tmp
        bcs +
        sta tmp
        sty shc+1
+       cmp tmp2
        bcc +
        sta tmp2
        sty shc
+
        txa
        clc
        adc shc+1
        sta shc+1
        txa
        clc
        adc shc
        sta shc
        ldx sha                 ; beide Paare auf die Hoehe ihrer Ringmitte
        ldy shb
        lda shm
        jsr shmit
        sta shv
        sta shv+1
        ldx shc
        ldy shc+1
        lda shm+1
        jsr shmit
        sta shv+2
        sta shv+3
        lda #3                  ; nach unten: links oben, rechts oben, ...
        ldx shd
        beq +
        lda #7
+       jmp shz
shq
        ldx j
        lda vy+1,x
        sta tmp
        sta tmp2
        ldy #1
        sty sha
        sty shb
        ldy #2
        lda vy+2,x
        cmp tmp
        bcs +
        sta tmp
        sty sha
+       cmp tmp2
        bcc +
        sta tmp2
        sty shb
+
        ldy #4
        lda vy+4,x
        cmp tmp
        bcs +
        sta tmp
        sty sha
+       cmp tmp2
        bcc +
        sta tmp2
        sty shb
+
        ldy #5
        lda vy+5,x
        cmp tmp
        bcs +
        sta tmp
        sty sha
+       cmp tmp2
        bcc +
        sta tmp2
        sty shb
+
        txa
        clc
        adc sha
        sta sha
        txa
        clc
        adc shb
        sta shb
        ldx shu
        lda vy+1,x
        sta tmp
        sta tmp2
        ldy #1
        sty shc+1
        sty shc
        ldy #2
        lda vy+2,x
        cmp tmp
        bcs +
        sta tmp
        sty shc+1
+       cmp tmp2
        bcc +
        sta tmp2
        sty shc
+
        ldy #4
        lda vy+4,x
        cmp tmp
        bcs +
        sta tmp
        sty shc+1
+       cmp tmp2
        bcc +
        sta tmp2
        sty shc
+
        ldy #5
        lda vy+5,x
        cmp tmp
        bcs +
        sta tmp
        sty shc+1
+       cmp tmp2
        bcc +
        sta tmp2
        sty shc
+
        txa
        clc
        adc shc+1
        sta shc+1
        txa
        clc
        adc shc
        sta shc
        lda #0
        sta shv
        sta shv+1
        sta shv+2
        sta shv+3
        lda #11
        ldx shr
        beq shz
        lda #15
shz     tax
        ldy #3
-       stx tmp
        lda shp,x
        tax
        lda shv,x
        sta tmp2
        lda sha,x
        tax
        lda vx,x
        sta qx,y
        lda vy,x
        clc
        adc tmp2
        sta qy,y
        ldx tmp
        dex
        dey
        bpl -
        ldx #0
        jmp fill
shmit   sec                     ; (Summe - y von X - y von Y) / 2
        sbc vy,x
        sec
        sbc vy,y
        cmp #$80
        ror
        rts
shm     !byte 0,0
shv     !byte 0,0,0,0
sha     !byte 0                 ; Ecken: Ring 1 klein, gross, Ring 2 gross, klein
shb     !byte 0
shc     !byte 0,0
shu     !byte 0
shx     !byte 0
shy     !byte 0
shd     !byte 0
shr     !byte 0
shp     !byte 0,1,2,3, 1,0,3,2, 0,3,2,1, 3,0,1,2 ; Reihenfolge im Uhrzeigersinn
; A = Drehung 0-15, Y = Streifen 0-7 -> ptr
shadeptr
        asl
        sta tmp
        asl
        clc
        adc tmp                 ; *6
        clc
        adc shlo,y
        sta ptr
        lda shhi,y
        adc #0
        sta ptr+1
        rts

; Vierkant-Modell: Streifen rc ueberspringen (Carry = 1) oder auf den
; naechsten vorhandenen Ring zielen lassen
ustrip  clc
        lda cfg_fast
        cmp #2
        bcs +
        clc
        rts
+       ldx rc
        lda uoff,x
        bne +
        sec
        rts
+       clc
        adc #<vx
        sta smx1+1
        sta smx2+1
        lda uoff,x
        clc
        adc #<vy
        sta smy1+1
        sta smy2+1
        lda #<nxtu
        sta smnx+1
        lda #>nxtu
        sta smnx+2
        clc
        rts

drawtorso
        lda b2                  ; Bit 3: Rumpf aufrecht, Rueckseiten sicher
        asl                     ; Bit 2: Rumpf steht gerade
        asl
        asl
        asl
        sta sure
        lda #0
        sta rc
-       ldy rc
        lda b1
        cpy #3
        bcs +
        lsr
        lsr
        lsr
        lsr
+       and #15
        jsr shadeptr
        ldy rc
        lda ring6,y
        sta j
        jsr ustrip
        bcs +
        jsr streif
+       inc rc
        lda rc
        cmp #5
        bne -
        rts

drawhead
        ; Hals
        lda cur+0
        sta ex1
        lda cur+1
        sta ey1
        lda cur+2
        sta ex0
        lda cur+3
        sta ey0
        jsr angle
        sta ca
        lda #224                ; Hals immer dunkel, damit sich der Kopf abhebt
        sta sa
        lda cfg_w+9
        sta cw
        ldx #96
        jsr ringat0
        lda cfg_w+10
        sta cw
        ldx #99
        jsr ringat1
        ldx #96
        jsr strip1
        lda b2                  ; Bit 1: Kopf steht gerade
        and #2
        beq +
        lda #$c0
+       sta sure
        lda #5
        sta rc
-       lda b2
        lsr
        lsr
        lsr
        lsr
        ldy rc
        jsr shadeptr
        ldy rc
        lda ring6+1,y
        sta j
        jsr ustrip
        bcs +
        jsr streif
+       inc rc
        lda rc
        cmp #8
        bne -
        rts

; ============================================================
;  Glieder: Ringe aus 3 Punkten (links, Grat, rechts)
; ============================================================
; Winkel von (ex0,ey0) nach (ex1,ey1): 0 = rechts, 64 = unten
angle   ldx #0                  ; Vorzeichen merken
        lda ex1
        sec
        sbc ex0
        bcs +
        eor #$ff
        adc #1
        ldx #1
+       sta tmp
        lda ey1
        sec
        sbc ey0
        bcs +
        eor #$ff
        adc #1
        inx
        inx
+       sta tmp2
        tay
        beq anhor
        lda tmp
        beq anver
        lda lg,y                ; log |dy| - log |dx|
        ldy tmp
        sec
        sbc lg,y
        bcs anst
        eor #$ff                ; flach
        adc #1
        tay
        lda atn,y
        jmp anq
anst    tay                     ; steil
        lda #64
        sec
        sbc atn,y
        jmp anq
anhor   lda #0
        beq anq
anver   lda #64
anq     cpx #0
        beq anr
        cpx #2
        bcs anup
        sta tmp                 ; dx < 0: 128 - a
        lda #128
        sec
        sbc tmp
anr     rts
anup    bne anul
        eor #$ff                ; dy < 0: -a
        clc
        adc #1
        rts
anul    clc                     ; beide < 0: 128 + a
        adc #128
        rts

; Ring um (ex0,ey0) bzw. (ex1,ey1), Winkel ca, Breite cw, Ecken ab X
ringat0 lda ex0
        sta cx
        lda ey0
        sta cy
        jmp mkring
ringat1 lda ex1
        sta cx
        lda ey1
        sta cy
mkring  lda cw
        +setfac
        ldy ca
        lda sin64+64,y          ; cos
        eor #$7f                ; -cos, um $80 versetzt
        clc
        adc #1
        pha
        lda sin64,y
        eor #$80
        tay
        +mul
        sta tmp                 ; x-Versatz
        pla
        tay
        +mul
        sta tmp2                ; y-Versatz
        lda cx
        tay
        lsr
        sta vx+1,x
        tya
        clc
        adc tmp
        lsr
        sta vx+2,x
        tya
        sec
        sbc tmp
        lsr
        sta vx,x
        lda cy
        tay
        lsr
hy8     nop
        sta vy+1,x
        tya
        clc
        adc tmp2
        lsr
hy9     nop
        sta vy+2,x
        tya
        sec
        sbc tmp2
        lsr
hy10    nop
        sta vy,x
        rts
; Spitze: alle drei Punkte gleich (cx,cy)
mkpoint lda cx
        lsr
        sta vx,x
        sta vx+1,x
        sta vx+2,x
        lda cy
        lsr
hy11    nop
        sta vy,x
        sta vy+1,x
        sta vy+2,x
        rts

; eine Flaeche ueber die ganze Breite
strip1  lda vx,x
        sta qx
        lda vy,x
        sta qy
        lda vx+2,x
        sta qx+1
        lda vy+2,x
        sta qy+1
        lda vx+5,x
        sta qx+2
        lda vy+5,x
        sta qy+2
        lda vx+3,x
        sta qx+3
        lda vy+3,x
        sta qy+3
        lda sa
        lsr
        and #$fe
        tay
sl1     ldx cfg_limb,y          ; Schatten: ldx #0
        jmp fill

; zwei Flaechen zwischen Ring X und Ring X+3, Licht nach Winkel sa
strip2  lda cfg_fast            ; Stufe 1, 3 und 5: Glieder einfarbig
        and #1
        beq +
        jmp strip1
+       stx sh2
        lda vx+1,x
        sta qx
        lda vy+1,x
        sta qy
        lda vx+2,x
        sta qx+1
        lda vy+2,x
        sta qy+1
        lda vx+5,x
        sta qx+2
        lda vy+5,x
        sta qy+2
        lda vx+4,x
        sta qx+3
        lda vy+4,x
        sta qy+3
        lda sa
        lsr
        ora #1
        tay
        ldx cfg_limb,y
        jsr fill
        ldx sh2
        lda vx,x
        sta qx
        lda vy,x
        sta qy
        lda vx+1,x
        sta qx+1
        lda vy+1,x
        sta qy+1
        lda vx+4,x
        sta qx+2
        lda vy+4,x
        sta qy+2
        lda vx+3,x
        sta qx+3
        lda vy+3,x
        sta qy+3
        lda sa
        lsr
        and #$fe
        tay
        ldx cfg_limb,y
        jmp fills

; Mittelwinkel zwischen A und tmp (kurzer Weg)
midang  sta tmp2
        lda tmp
        sec
        sbc tmp2
        cmp #$80
        ror
        clc
        adc tmp2
        rts

; Arme vorausberechnen: Ecken 60-77 (L) und 78-95 (R)
calcarms
        ldy #1
ca1     sty armb
        ldx armofs,y            ; Schulter in cur: 4 oder 6
        lda cur,x
        sta ex0
        lda cur+1,x
        sta ey0
        lda cur+4,x
        sta ex1
        lda cur+5,x
        sta ey1
        jsr angle
        ldy armb
        sta an1,y
        sta ca
        lda cfg_w
        sta cw
        ldx armv,y
        inx
        inx
        inx
        jsr ringat0             ; Schulter
        ; Kappe: 0.7*w entgegen der Armrichtung (Versatz gedreht)
        ldy tmp                 ; x-Versatz = sin*w, y-Versatz = -cos*w
        lda tmp2
        sta tmp
        sty tmp2
        lda #45
        +setfac
        lda tmp
        eor #$80
        tay
        +mul                    ; -cos*w*.7
        clc
        adc ex0
        sta cx
        lda tmp2
        eor #$80
        tay
        +mul                    ; sin*w*.7
        sta tmp
        lda ey0
        sec
        sbc tmp
        sta cy
        ldy armb
        ldx armv,y
        jsr mkpoint
        ; Unterarm
        lda ex1
        sta ex0
        lda ey1
        sta ey0
        ldy armb
        ldx armofs,y
        lda cur+8,x
        sta ex1
        lda cur+9,x
        sta ey1
        jsr angle
        ldy armb
        sta an2,y
        sta tmp
        lda an1,y
        jsr midang
        sta ca
        lda cfg_w+1
        sta cw
        ldy armb
        lda armv,y
        clc
        adc #6
        tax
        jsr ringat0             ; Ellbogen
        ldy armb
        lda an2,y
        sta ca
        lda cfg_w+2
        sta cw
        lda armv,y
        clc
        adc #9
        tax
        jsr ringat1             ; Handgelenk
        lda ex1                 ; Hand: halber Unterarm weiter
        sec
        sbc ex0
        cmp #$80
        ror
        clc
        adc ex1
        sta ex1
        lda ey1
        sec
        sbc ey0
        cmp #$80
        ror
        clc
        adc ey1
        sta ey1
        lda cfg_w+3
        sta cw
        ldy armb
        ldx cfg_fast            ; Vierkant: Unterarm reicht bis zur Handspitze
        lda handofs,x
        clc
        adc armv,y
        tax
        jsr ringat1
        ldy armb
        dey
        bmi +
        jmp ca1
+       rts

; A = 0: Teile hinter dem Koerper, 1: davor. Der nahe Arm zuletzt.
drawarms
        sta rr
        lda #0
        bit b0                  ; Bit 7: linker Arm ist naeher
        bpl +
        lda #1
+       sta armb
        jsr onearm
        lda armb
        eor #1
        sta armb
onearm  ldy armb                ; Oberarm
        lda b0
        and armu,y
        beq +
        lda #1
+       cmp rr
        bne +
        lda an1,y
        sta sa
        ldx armv,y
        lda cfg_fast
        cmp #2
        bcs ++
        jsr strip1              ; Schulterkappe
++
        ldy armb
        lda armv,y
        clc
        adc #3
        tax
        jsr strip2
+       ldy armb                ; Unterarm und Hand
        lda b0
        and armf,y
        beq +
        lda #1
+       cmp rr
        bne +
        lda an2,y
        sta sa
        lda armv,y
        clc
        adc #6
        tax
        jsr strip2
        lda cfg_fast
        cmp #2
        bcs +
        ldy armb
        lda armv,y
        clc
        adc #9
        tax
        jsr strip1              ; Hand
+       rts

; Beine: A = 0 hinter dem Rumpf, 1 davor
drawlegs
        sta rr
        lda #0
        bit b0
        bvc +                   ; Bit 6: linkes Bein ist naeher
        lda #1
+       sta armb
        jsr oneleg
        lda armb
        eor #1
        sta armb
oneleg  ldy armb
        lda b0
        and legf,y
        beq +
        lda #1
+       cmp rr
        beq +
        rts
+       ldx legofs,y            ; Huefte 16/18
        stx rc
        lda cur,x
        sta ex0
        lda cur+1,x
        sta ey0
        lda cur+4,x
        sta ex1
        lda cur+5,x
        sta ey1
        jsr angle
        sta ca
        sta la1
        lda cfg_w+4
        sta cw
        ldx #96
        jsr ringat0             ; Huefte
        lda ex1
        sta ex0
        lda ey1
        sta ey0
        ldx rc
        lda cur+8,x
        sta ex1
        lda cur+9,x
        sta ey1
        jsr angle
        sta la2
        sta tmp
        lda la1
        jsr midang
        sta ca
        lda cfg_w+5
        sta cw
        ldx #99
        jsr ringat0             ; Knie
        lda #19                 ; Wade bei 0.3
        +setfac
        lda ex1
        sec
        sbc ex0
        eor #$80
        tay
        +mul
        clc
        adc ex0
        sta cx
        lda ey1
        sec
        sbc ey0
        eor #$80
        tay
        +mul
        clc
        adc ey0
        sta cy
        lda la2
        sta ca
        lda cfg_w+6
        sta cw
        ldx #102
        jsr mkring
        ; Schienbein bis zur Sohle verlaengern
        lda #9
        +setfac
        lda ex1
        sec
        sbc ex0
        eor #$80
        tay
        +mul
        clc
        adc ex1
        sta cx
        lda ey1
        sec
        sbc ey0
        eor #$80
        tay
        +mul
        clc
        adc ey1
        sta cy
        lda cfg_w+7
        sta cw
        ldx cfg_fast            ; Vierkant: keine Wade
        lda ankofs,x
        tax
        jsr mkring
        ; Fersenmitte, um ein Viertel der Fusslaenge nach hinten versetzt
        lda #6
        +setfac
        lda ex1
        sec
        sbc ex0
        eor #$80
        tay
        +mul
        clc
        adc ex1
        sta cx
        lda ey1
        sec
        sbc ey0
        eor #$80
        tay
        +mul
        clc
        adc ey1
        sta cy
        ldx rc
        lda cur+12,x
        sta ex1
        lda cur+13,x
        sta ey1
        !macro back .t, .c, .z {
        lda .t
        sec
        sbc .c
        cmp #$80
        ror
        cmp #$80
        ror
        sta tmp
        lda .c
        sec
        sbc tmp
        sta .z
        }
        +back ex1, cx, ex0
        +back ey1, cy, ey0
        jsr angle
        sta la3                 ; Fusswinkel
        sta ca
        lda cfg_w+11
        sta cw
        ldx #108
        jsr ringat0             ; Ferse
        lda cfg_w+8
        sta cw
        ldx #111
        jsr ringat1             ; Zehen
        lda la1
        sta sa
        ldx #96
        jsr strip2
        lda la2
        sta sa
        ldx #99
        jsr strip2
        lda cfg_fast
        cmp #2
        bcs +
        ldx #102
        jsr strip2
+
        lda la3
        sta sa
        ldx #108
        jmp strip1

; ============================================================
;  Flaeche fuellen: Ecken qx/qy 0-3 im Uhrzeigersinn, X = Stufe
; ============================================================
; Kante oben->unten in die Tabelle .t eintragen
!macro edge .t, .o, .u {
        lda qy+.u               ; .o = oberer, .u = unterer Punkt
        cmp clipy
        bcs .clip               ; reicht unter die Schnittkante
        sta yend
.go     sec
        sbc qy+.o
        tay                     ; Y = Hoehe
        lda qx+.u
        sec
        sbc qx+.o
        beq .vert
        bcs .right
        jmp .neg
.clip   ldx qy+.o               ; nur bis zur Schnittkante eintragen
        cpx clipy
        bcc .cut
        jmp .done
.cut    ldx clipy
        stx yend
        bne .go                 ; immer
.right  tax                     ; ---- nach rechts ----
        lda lg,x
        sec
        sbc lg,y
        tax
        bcs .rflat
        lda ex,x
        sta slo
        ldx qy+.o
        ldy qx+.o
        lda #128
.r1     sty .t,x
        inx
        cpx yend
        bcs .out
        adc slo
        bcc .r1
        iny
        bne .r1
.vert   ldx qy+.o
        ldy qx+.o
.v1     sty .t,x
        inx
        cpx yend
        bcc .v1
.out    jmp .done
.rflat  lda exh,x
        sta shi
        lda exl,x
        sta slo
        ldx qy+.o
        ldy qx+.o
        lda #128
.r2     sty .t,x
        inx
        cpx yend
        bcs .out
        adc slo
        sta fr
        tya
        adc shi
        tay
        lda fr
        jmp .r2
.neg    eor #$ff                ; ---- nach links ----
        adc #1
        tax
        lda lg,x
        sec
        sbc lg,y
        tax
        bcs .lflat
        lda exm,x               ; Steigung - 1, Carry ist in der Schleife 0
        sta slo
        ldx qy+.o
        ldy qx+.o
        lda #128
.l1     sty .t,x
        inx
        cpx yend
        bcs .done
        sbc slo
        bcs .l1
        dey
        jmp .l1
.lflat  lda exh,x
        sta shi
        lda exl,x
        sta slo
        ldx qy+.o
        ldy qx+.o
        lda #128
.l2     sty .t,x
        inx
        cpx yend
        bcs .done
        sec
        sbc slo
        sta fr
        tya
        sbc shi
        tay
        lda fr
        jmp .l2
.done
}

; fill: einzelne Flaeche. fills: Nachbar der vorigen Flaeche, deren linke
; Kante ist die rechte dieser Flaeche - die Tabellen tauschen die Rollen.
!macro filler .rt, .lt, .k {
        lda cfg_pat,x
        sta pa
        !if .k = 1 { set1 = * } else { set2 = * }
        lda cfg_pat+8,x
        sta pb
        lda qy                  ; kleinste und groesste Zeile
        ldy qy+1
        cmp qy+1
        bcc +
        tya
        ldy qy
+       sta ymin
        sty ymax
        lda qy+2
        ldy qy+3
        cmp qy+3
        bcc +
        tya
        ldy qy+2
+       cmp ymin
        bcs +
        sta ymin
+       cpy ymax
        bcc +
        sty ymax
+       lda ymax
        cmp clipy               ; unter der Schnittkante wird nichts gezeichnet
        bcc +
        lda clipy
        sta ymax
+       cmp ymin
        beq .leer
        bcs +
.leer   rts
+       ; vier Kanten: abwaerts = rechts, aufwaerts = links
        !for .n, 0, 3 {
        !set .b = (.n+1)&3
        lda qy+.b
        cmp qy+.n
        bne +
        jmp ++++
+       bcs +
        jmp +++
+       !if .n = 1 {
        lda shared              ; rechte Kante steht noch von der Nachbarflaeche da
        beq +
        jmp ++++
+
        }
        +edge .rt, .n, .b
        jmp ++++
+++     +edge .lt, .b, .n
++++
        }
        ldx ymin
; ---- Zeilen fuellen ----
; je Bilddrittel ein Durchgang; p0 bleibt, solange die Spalte passt
.fseg    ldy third,x
        lda segend,y
        cmp ymax
        bcc +
        lda ymax
+       sta yend
        lda back
        beq +
        iny
        iny
        iny
+       lda tbase,y
        sta tb
        lda #255
        sta lc
.row     !if .k = 1 { row1 = * } else { row2 = * }
        ldy .lt,x
        tya
        cmp .rt,x
        bcs .rowend
        lda lm,y
        sta m
        lda col,y
        cmp lc
        beq +
        sta lc
        lda plo,y
        sta p0
        lda phi,y
        ora tb
        sta p0+1
        lda lc
+       ldy .rt,x
        cmp colr,y
        bne .multi
        lda m
        ora rm,y
        sta m
        ldy yofs,x
        +plot2 m
        !if .k = 1 { odd1 = *-10 } else { odd4 = *-10 }
.rowend  inx
        cpx yend
        bcc .row
.fnext   cpx ymax
        bcc .fseg
        rts
.multi   sbc colr,y              ; Carry ist 0: -(weitere Spalten) - 1
        sta tmp
        lda rm,y
        sta fr
        ldy yofs,x
        +plot2 m
        !if .k = 1 { odd2 = *-10 } else { odd5 = *-10 }
        tya
        !if .k = 1 { add3 = *+1 } else { add4 = *+1 }
        adc #63                 ; Carry hier immer 0
        tay
        inc tmp
        inc tmp
        bne .mmid
.mlast   +plot2 fr
        !if .k = 1 { odd3 = *-10 } else { odd6 = *-10 }
        inx
        cpx yend
        bcs .fnext
        jmp .row
.mmid    lda pa
        sta (p0),y
        iny
        !if .k = 1 { mid1 = * } else { mid2 = * }
        lda pb
        sta (p0),y
        tya
        clc
        !if .k = 1 { add1 = *+1 } else { add2 = *+1 }
        adc #63
        bcs .mwrap
.mw2     tay
        inc tmp
        bne .mmid
        beq .mlast
.mwrap   inc p0+1
        tay
        lda #255                ; p0 wurde veraendert
        sta lc
        inc tmp
        bne .mmid
        beq .mlast

}
fill    lda #0
        sta shared
        sta fset
filla   +filler redge, ledge, 1
fills   lda #1
        sta shared
        eor fset
        sta fset
        bne +
        jmp filla
+       +filler ledge, redge, 2

; ============================================================
;  Umbau beim Start, je nach Einstellung. So kostet keine der Fassungen
;  waehrend des Zeichnens eine Abfrage:
;  Halbe Hoehe (cfg_scan Bit 1): Die Figur hat nur 48 statt 96 Zeilen,
;  der Fueller schreibt jede davon in vier Bildzeilen
;  Jede zweite Zeile frei (cfg_scan Bit 0): Das Schreiben der ungeraden
;  Zeilen wird uebersprungen, das Loeschen nimmt nur die geraden, und
;  Punktmuster wechseln von Zeile zu Zeile
; ============================================================
scan    lda cfg_clip            ; Schnittkante in Zeilen des Fuellers
        lsr
        sta clipy
        lda cfg_scan
        and #2
        beq +
        lsr clipy
+       ldy #$bd                ; Schatten: Arme und Beine immer mit Muster 0
        ldx #<cfg_limb
        lda cfg_fast
        cmp #5
        bne +
        ldy #$a2                ; ldx #0
        ldx #0
+       lda #>cfg_limb
        cpy #$a2
        bne +
        lda #$ea
+       sta sl1+2
        stx sl1+1
        cpy #$bd
        bne +
        ldy #$be                ; ldx cfg_limb,y
+       sty sl1
        ldy #$ea                ; nop
        lda cfg_scan
        and #2
        beq +
        ldy #$4a                ; lsr: alle y-Werte noch einmal halbieren
+       sty tmp
        ldx #11-1
-       lda hylo,x
        sta p0
        lda hyhi,x
        sta p0+1
        ldy #0
        lda tmp
        sta (p0),y
        dex
        bpl -
        ldx #7                  ; Fueller: alles wie am Anfang
-       jsr scort
        ldy #2
--      cpx #6                  ; 6 und 7: volle Bytes in der Mitte
        bcs +
        lda sckan,y
        jmp ++
+       lda scmit,y
++      sta (p0),y
        dey
        bpl --
        ldy vib,x
        lda #$b1                ; lda (p0),y und eor
        cpx #6
        bcc +
        lda #$91                ; sta (p0),y und jmp
+       sta (ptr),y
        iny
        lda #p0
        sta (ptr),y
        iny
        lda #$45
        cpx #6
        bcc +
        lda #$4c
+       sta (ptr),y
        dex
        bpl -
        ldx #4
-       lda scset,x
        sta set1,x
        sta set2,x
        lda sccl1,x
        sta clx,x
        lda sccl2,x
        sta cl5,x
        dex
        bpl -
        ldx #2
-       lda scro1,x
        sta row1,x
        lda scro2,x
        sta row2,x
        dex
        bpl -
        lda #<(vx+6)            ; Streifen: wieder der naechste Ring
        sta smx1+1
        sta smx2+1
        lda #<(vy+6)
        sta smy1+1
        sta smy2+1
        lda #<nxt6
        sta smnx+1
        lda #>nxt6
        sta smnx+2
        lda #$8d
        sta cls1                ; wieder alle Zeilen
        lda #$ea
        sta cly                 ; wieder alle Zeilen
        sta clz
        lda cfg_scan
        and #2
        bne sclow
        ldx #95                 ; Tabellen fuer 96 Zeilen
-       txa
        asl
        and #63
        sta yofs,x
        txa
        lsr
        lsr
        lsr
        lsr
        lsr
        sta third,x
        dex
        bpl -
        ldx #63
        lda #32
        bne sc0
sclow   ldx #47                 ; Tabellen fuer 48 Zeilen
-       txa
        asl
        asl
        and #63
        sta yofs,x
        txa
        lsr
        lsr
        lsr
        lsr
        sta third,x
        dex
        bpl -
        ldx #7                  ; statt der zweiten Zeile zu den Stuecken,
-       jsr scort               ; die Zeile 2 bis 4 schreiben
        ldy #0
        lda #$4c                ; jmp
        sta (p0),y
        iny
        lda ptr
        sta (p0),y
        iny
        lda ptr+1
        sta (p0),y
        dex
        bpl -
        ldx #61
        lda #16
sc0     stx add1
        stx add2
        stx add3
        stx add4
        sta segend
        asl
        sta segend+1
        clc
        adc segend
        sta segend+2
        lda cfg_scan
        lsr
        bcs +
        rts
+       lda #$88                ; Loeschen: nur gerade Zeilen (dey)
        sta cly
        sta clz
        lda #$2c                ; bit: hier steht gleich etwas anderes
        sta cls1
        ldx #4                  ; und nach der ersten Zeile eines Paares gleich
-       lda clx1,x              ; zum naechsten: dey, dex, bne, rts
        sta clx,x
        lda clx2,x
        sta cl5,x
        dex
        bpl -
        lda cfg_scan
        and #2
        beq sczwei
        ldx #7                  ; halbe Hoehe: nur die dritte Zeile schreiben
-       jsr scort
        ldy #1
        lda ptr
        clc
        adc vie,x
        sta (p0),y
        iny
        lda ptr+1
        adc #0
        sta (p0),y
        ldy vib,x               ; und danach gleich zurueck
        lda #$4c
        sta (ptr),y
        iny
        lda scnl,x
        clc
        adc vir,x
        sta (ptr),y
        iny
        lda scnh,x
        adc #0
        sta (ptr),y
        dex
        bpl -
        rts
sczwei  ldx #7
-       jsr scort
        ldy #0
        lda #$d0                ; bne, Y ist hier nie 0
        sta (p0),y
        iny
        lda scnd,x              ; so viele Bytes ueberspringen
        sta (p0),y
        dex
        bpl -
        lda #$20                ; jsr statt des zweiten Musters
        sta set1
        sta set2
        lda #<scs1
        sta set1+1
        lda #>scs1
        sta set1+2
        lda #<scs2
        sta set2+1
        lda #>scs2
        sta set2+2
        lda #$ea                ; nop
        sta set1+3
        sta set1+4
        sta set2+3
        sta set2+4
        rts
; Schreibstelle X: Adresse nach p0, die des Stuecks dazu nach ptr
scort   lda scnl,x
        sta p0
        lda scnh,x
        sta p0+1
        lda vil,x
        sta ptr
        lda vih,x
        sta ptr+1
        rts
sckan   !byte $b1,p0,$45        ; so sehen die Stellen am Anfang aus
scmit   !byte $a5,pb,$91
scset   !byte $bd,<(cfg_pat+8),>(cfg_pat+8),$85,pb
sccl1   !byte $99,$00,$d0,$99,$40
sccl2   !byte $99,$00,$ff,$99,$40
scro1   !byte $b4,ledge,$98
scro2   !byte $b4,redge,$98
hylo    !byte <hy1,<hy2,<hy3,<hy4,<hy5,<hy6,<hy7,<hy8,<hy9,<hy10,<hy11
hyhi    !byte >hy1,>hy2,>hy3,>hy4,>hy5,>hy6,>hy7,>hy8,>hy9,>hy10,>hy11
clx1    !byte $88,$ca,$d0,(clst-clx-4)&255,$60
clx2    !byte $88,$ca,$d0,(cl4-cl5-4)&255,$60
scnl    !byte <odd1,<odd2,<odd3,<odd4,<odd5,<odd6,<mid1,<mid2
scnh    !byte >odd1,>odd2,>odd3,>odd4,>odd5,>odd6,>mid1,>mid2
scnd    !byte 8,8,8,8,8,8,2,2
vil     !byte <vi1,<vi2,<vi3,<vi4,<vi5,<vi6,<vm1,<vm2
vih     !byte >vi1,>vi2,>vi3,>vi4,>vi5,>vi6,>vm1,>vm2
vie     !byte 10,10,10,10,10,10,4,4 ; Einstieg bei der dritten Zeile
vib     !byte 22,22,22,22,22,22,10,10 ; Anfang der vierten Zeile
vir     !byte 10,10,10,10,10,10,4,4 ; Laenge der ersetzten Stelle
; Halbe Hoehe: Zeile 2 bis 4 eines Bytes, Muster 1, 2, 2
!macro vier .m, .back {
        lda (p0),y
        eor pa
        and .m
        eor pa
        sta (p0),y
        iny
        lda (p0),y
        eor pb
        and .m
        eor pb
        sta (p0),y
        iny
        lda (p0),y
        eor pb
        and .m
        eor pb
        sta (p0),y
        jmp .back
}
!macro vierm .back {
        lda pa
        sta (p0),y
        iny
        lda pb
        sta (p0),y
        iny
        sta (p0),y
        jmp .back
}
vi1     +vier m, odd1+10
vi2     +vier m, odd2+10
vi3     +vier fr, odd3+10
vi4     +vier m, odd4+10
vi5     +vier m, odd5+10
vi6     +vier fr, odd6+10
vm1     +vierm mid1+4
vm2     +vierm mid2+4
; Je Flaeche: Volltonfarben laufen ungebremst, bei Punktmustern springt der
; Anfang jeder Zeile (row1, row2) erst zu scw1 oder scw2
!macro scset .row, .lt, .sw {
        lda cfg_pat,x
        sta scq
        eor cfg_pat+8,x
        sta pb                  ; Unterschied der beiden Muster
        beq +
        lda #$4c                ; jmp .sw
        sta .row
        lda #<.sw
        sta .row+1
        lda #>.sw
        sta .row+2
        rts
+       lda #$b4                ; wieder ldy .lt,x und tya
        sta .row
        lda #.lt
        sta .row+1
        lda #$98
        sta .row+2
        rts
}
!macro scrow .row, .lt {
        txa
        lsr
        lda scq
        bcc +
        eor pb
+       sta pa
        ldy .lt,x
        tya
        jmp .row+3
}
scs1    +scset row1, ledge, scw1
scs2    +scset row2, redge, scw2
scw1    +scrow row1, ledge
scw2    +scrow row2, redge
scq     !byte 0

'''+irq+r'''; ============================================================
;  Tabellen
; ============================================================
d018a   !byte $34,$3a
d018b   !byte $36,$3c
d018c   !byte $38,$3e
tbase   !byte $d0,$d8,$e0,$e8,$f0,$f8
cmin    !fill 16, 255           ; benutzte Zeilen je Streifen
cmax    !fill 16, 0
segend  !byte 32,64,96
clipy   !byte 96                ; ab dieser Zeile wird nicht mehr gezeichnet
nxt6    !byte 1,2,3,4,5,0
nxtu    !byte 255,2,4,255,5,1 ; Vierkant: Ecken 1,2,4,5
uring   !byte 0,0,1,0,0,1,0,0,1,0
uoff    !byte 6,12,0,6,0,6,12,0 ; Abstand zum unteren Ring je Streifen, 0 = entfaellt
handofs !byte 12,12,9,9,9,9
ankofs  !byte 105,105,102,102,102,102
ring6   !for .n, 0, 9 { !byte .n*6 }
cent    !byte 0,1,19,40,70,80,63,42,1,<-45 ; Ringlage *64
armofs  !byte 4,6
; Strecken fuer die Spaltenbereiche: von, bis (Lage in cur), Rand
NSEG = 13
sega    !byte 0,4,6,4,6,8,10,16,18,20,22,24,26
segb    !byte 2,16,18,8,10,12,14,20,22,24,26,28,30
armv    !byte 60,78
armu    !byte 1,4
armf    !byte 2,8
legofs  !byte 16,18
legf    !byte 16,32
shlo    !for .n, 0, 7 { !byte <(cfg_shade+96*.n) }
shhi    !for .n, 0, 7 { !byte >(cfg_shade+96*.n) }
!align 255,0
lg      !byte 0
        !for .n, 1, 255 { !byte int(32.0*ln_(float(.n))+0.5) }
'''
# Mathe-Tabellen fertig ausgerechnet einsetzen (ACME kennt kein log)
import math
def tab(name,v,w=16):
    v=[int(x)&255 for x in v]; out=name.ljust(8)
    return out+('\n'+' '*8).join('!byte '+','.join('$%02x'%x for x in v[k:k+w]) for k in range(0,len(v),w))+'\n'
i=s.index("lg      !byte 0"); s=s[:i]
s+="; 32*log2(n)\n"+tab('lg',[0]+[min(255,round(32*math.log2(n))) for n in range(1,256)])
s+="; 256*2^((n-256)/32): Steigung unter 1\n"+tab('ex',[max(1,min(255,round(256*2**((n-256)/32)))) for n in range(256)])
s+=tab('exm',[max(1,min(255,round(256*2**((n-256)/32))))-1 for n in range(256)])
s+="; 2^(n/32): Steigung ab 1, ganzer Teil und Bruch\n"+tab('exh',[min(255,int(2**(n/32))) for n in range(256)])+tab('exl',[int((2**(n/32)%1)*256) for n in range(256)])
s+="; Arcustangens ueber den Logarithmus\n"+tab('atn',[round(128/math.pi*math.atan(2**(-n/32))) for n in range(256)])
s+="; 64*sin, 320 Werte\n"+tab('sin64',[round(64*math.sin(n*math.pi/128)) for n in range(320)])
s+="; Adresse, Masken und Spalte je Bildpunkt x = 0-127\n"
s+=tab('plo',[(x>>2&3)*64 for x in range(128)])+tab('phi',[x>>4 for x in range(128)])+tab('lm',[0xff^(0xff>>(x&3)*2) for x in range(128)])+tab('col',[x>>2 for x in range(128)])
s+=tab('colr',[max(0,x-1)>>2 for x in range(129)])+tab('rm',[0 if x&3==0 else 0xff^((0xff00>>(x&3)*2)&255) for x in range(129)])
s+=tab('yofs',[y*2&63 for y in range(96)])+tab('third',[y>>5 for y in range(96)])
s+=r'''
; ============================================================
;  Ab hier: Einstellungen, Modell und Bewegungsdaten (von der App)
; ============================================================
cfg
cfg_color = cfg         ; Farb-RAM (Farbe 0-7, +8 = Multicolor)
cfg_k     = cfg+1       ; Bildschirmbilder je Schluesselbild (2-8)
cfg_col1  = cfg+2       ; $d022
cfg_col2  = cfg+3       ; $d023
cfg_fast  = cfg+4       ; 1 Glieder einfarbig, 2 = 39 Flaechen, 3 = 31, 5 Schatten
cfg_keys  = cfg+5       ; Anzahl Schritte (16 Bit)
segm      = cfg+240     ; Rand um jeden der 13 Knochen in colrange
cfg_clip  = cfg+255     ; Schnittkante: Bildzeile, ab der die Figur endet
cfg_scan  = cfg+7       ; Bit 0: jede zweite Zeile frei, Bit 1: halbe Hoehe
cfg_step  = cfg+8       ; 16 Bewegungsstufen
cfg_frac  = cfg+24      ; Zwischenstufen: 8 Phasen x 16
cfg_rings = cfg+152     ; 10 Ringe x 6 Beiwerte
cfg_w     = cfg+212     ; halbe Breiten der Glieder
cfg_shade = cfg+256     ; 8 Streifen x 16 Drehungen x 6 Seiten
cfg_limb  = cfg+1024    ; 64 Winkel x 2 Seiten
cfg_pat   = cfg+1152    ; Muster gerade Zeile (8), ungerade (8)
cfg_init  = cfg+1200    ; Startpose
stream    = cfg_init+NC
;@DATA@
'''
# Doppelzeile schreiben
s=s.replace("; Kante oben->unten in die Tabelle","""; ein Byte in beiden Zeilen setzen; Maske .m = Bits, die bleiben
!macro plot2 .m {
        lda (p0),y
        eor pa
        and .m
        eor pa
        sta (p0),y
        iny
        lda (p0),y
        eor pb
        and .m
        eor pb
        sta (p0),y
}
; Kante oben->unten in die Tabelle""")
open(W+'poly.asm','w').write(s)
