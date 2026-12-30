; ============================================================
;  C64-MOCAP PLAYER  -  Low-Poly-Figur auf dem C64
;  Bewegung gepackt (Huffman), SID-Musik im Hintergrund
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
;   $0801-$c7ff  Player, Musik und Bewegungsdaten
;   $cc00-$cfff  Bildschirm (32x24 Zeichen Fenster)
;   $d000-$ffff  zwei Bildpuffer zu je 6 KB (RAM unter I/O+KERNAL)
; ============================================================
; ============================================================
;  DOKUMENTATION
; ============================================================
;  Diese Datei ist vollstaendig: Player, Einstellungen, Musik und
;  Bewegung. ACME macht daraus genau das PRG, das die App speichert.
;
;  INHALT
;   1. Wie das Bild entsteht
;   2. Ein Bild, Schritt fuer Schritt
;   3. Die Interrupts eines Bildes
;   4. Speicher
;   5. Die gepackte Bewegung
;   6. Routinen von oben nach unten
;   9. Was man leicht aendern kann
;  10. Regeln beim Aendern des Codes
;
; ------------------------------------------------------------
;  1. WIE DAS BILD ENTSTEHT
; ------------------------------------------------------------
;  Eine Bitmap waere dafuer zu langsam, darum nimmt der Player Zeichen.
;  Der Bildschirm zeigt ein Fenster von 32 x 24 Zeichen, und jede Zelle
;  eines Fensterdrittels (8 Zeilen) benutzt ein anderes Zeichen:
;        Zeichen = Spalte * 8 + Zeile
;  So liegen die 64 Pixelzeilen einer Spalte im Speicher direkt
;  hintereinander. Eine Linie laesst sich allein mit INY nach unten
;  zeichnen:
;        Adresse = Puffer + Drittel * $0800 + Spalte * 64 + (y & 63)
;  Ein Zeichensatz hat nur 256 Zeichen = ein Drittel. Darum schalten
;  Raster-Interrupts den Zeichensatz ($D018) zweimal je Bild um, in
;  Zeile 122 und in Zeile 186.
;  Es gibt zwei solche Puffer zu 6 KB: $D000-$E7FF und $E800-$FFFF.
;  Einer ist zu sehen, der andere wird geloescht und bemalt. "back" ist
;  die Nummer des unsichtbaren. Den Tausch (flipreq) erledigt ein
;  Interrupt, darum sieht man nie eine halb fertige Figur.
;  Die Puffer liegen im RAM unter I/O und KERNAL. Deshalb laeuft das
;  Hauptprogramm mit $01 = $34 (ueberall RAM), und jeder Interrupt
;  schaltet auf $35 (I/O sichtbar) und am Ende wieder zurueck.
;
;  Die Figur ist ein Koerpermodell aus Ringen und Streifen. Fuer jeden
;  Ring bekommt der Player Mitte und Richtung und rechnet daraus die
;  Eckpunkte, mit einer Tabelle von Quadraten (a*b = f(a+b) - f(a-b)).
;  Die Streifen zwischen zwei Ringen fuellt er als Vierecke (FILL).
;  Jedes Viereck bekommt eine Helligkeit aus seinem Winkel zum Licht.
;  Acht Muster aus drei Farben ergeben die Schattierung.
;  Gerechnet wird ein Bild von 128 x 96 Punkten, jeder davon steht als
;  2 x 2 Pixel im Mehrfarbenmodus.
;  Mit halber Hoehe sind es 128 x 48 Punkte zu 2 x 4 Pixeln.
;  Der Puffer ist in 8 Streifen zu 4 Spalten geteilt. Je Streifen
;  merken sich cmin/cmax die erste und letzte benutzte Zeile, nur
;  dieser Teil wird geloescht.
;  Die App vermerkt in jeder Pose, ob Rumpf und Kopf gerade stehen.
;  Dann genuegt ein einfacher Vergleich, um Rueckseiten zu erkennen.
;
; ------------------------------------------------------------
;  2. EIN BILD, SCHRITT FUER SCHRITT (Label MAIN)
; ------------------------------------------------------------
;   a) "ticks" sagt, wie viele Bildschirmbilder seit dem letzten Bild
;      vergangen sind. Genau so weit rueckt die Bewegung vor. Darum
;      stimmt das Tempo immer, egal wie lange das Zeichnen dauert.
;   b) Ist eine Schluesselpose vorbei, addiert NEXTKEY die letzten
;      Stufen zur Pose, und FETCH packt die naechsten aus.
;   c) Die Pose zwischen zwei Schluesselposen kommt aus cfg_frac
;      (Makro INTER).
;   d) CLEARBUF loescht die alte Figur im unsichtbaren Puffer.
;   e) Die Koerperteile werden von hinten nach vorn gezeichnet. Die App
;      hat die Reihenfolge berechnet und in die Steuerbytes gepackt
;      (b0, b1, b2).
;   f) SPIEGEL macht eine gespiegelte Kopie, wenn die Figur so
;      verdoppelt wird.
;   g) flipreq bittet um den Tausch der Puffer, dann weiter bei a).
;
; ------------------------------------------------------------
;  3. DIE INTERRUPTS EINES BILDES
; ------------------------------------------------------------
;  Jeder Interrupt traegt Zeile und Adresse des naechsten ein.
;   Zeile 254  irq0  Puffer tauschen, Zeit zaehlen, Joystick, Musik
;   Zeile  40  irq3  zweite Gelegenheit fuer den Tausch
;   Zeile 122  irq1  Zeichensatz fuer das mittlere Drittel
;   Zeile 186  irq2  Zeichensatz fuer das untere Drittel
;
; ------------------------------------------------------------
;  4. SPEICHER
; ------------------------------------------------------------
;   $0002-$00ff  Zeropage, ab $40 die Kanten des Vierecks
;   $0200-$03ff  Eckpunkte, Posen und Variablen
;   $0400-$07ff  Tabelle der Quadrate
;   $c800-$cbff  Tabelle der Quadrate, gerundet
;   $0801-....   BASIC-Zeile, Player, Einstellungen, Tabellen
;   dahinter     Musik und gepackte Bewegung, wo gerade Platz ist
;   $cc00-$cfe7  Bildschirm, $cff8-$cfff Sprite-Zeiger
;   $d000-$ffff  zwei Bildpuffer. In den letzten 6 Bytes stehen die
;                Interrupt-Vektoren, darum wird Spalte 31 nie bemalt.
;
;  Spielt die Musik, tauscht SIDSWAP ihre Zeropage gegen die des
;  Players. So koennen beide dieselben Adressen benutzen.
;
; ------------------------------------------------------------
;  5. DIE GEPACKTE BEWEGUNG (Label "stream", ausgepackt von FETCH)
; ------------------------------------------------------------
;  Eine Pose ist eine Liste von Koordinaten. Gespeichert ist nur die
;  Startpose, danach nur noch die Aenderung von Schluesselpose zu
;  Schluesselpose. Jede Aenderung ist eine von 16 Stufen (Tabelle
;  cfg_step), zum Beispiel 0, 1, 2, 4 ... -1, -2 ... Die Stufen sind
;  nach Huffman gepackt: haeufige bekommen kurze Codes. Die vorige
;  Stufe derselben Koordinate waehlt einen von 16 Baeumen, denn
;  Bewegungen aendern sich selten schlagartig.
;   hch0, hch1   die Baeume zu je 15 Knoten. Sie nennen fuer das
;                naechste Bit (0 oder 1) den naechsten Knoten oder ab
;                240 die fertige Stufe (Wert - 240).
;   GETBIT       naechstes Bit, das hoechste zuerst
;   x_nc         Koordinaten je Schritt
;   x_nb         Steuerbytes je Schritt. Vor jedem steht ein Bit:
;                0 = wie vorher, 1 = es folgen acht neue Bits.
;   cfg_k        Bildschirmbilder je Schluesselpose
;   cfg_keys     Anzahl der Schritte
;
; ------------------------------------------------------------
;  6. ROUTINEN VON OBEN NACH UNTEN
; ------------------------------------------------------------
;  Start und Zeit
;   start      Bild aus, PAL oder NTSC?, loeschen, Interrupts starten
;   main       Hauptschleife, siehe 2.
;   nextkey    Pose := naechste Schluesselpose, dann FETCH
;   rewind     die Bewegung ist zu Ende: wieder von vorn
;   fetch      Stufen des naechsten Schritts auspacken
;  Zeichnen
;   clearbuf   alte Figur im unsichtbaren Puffer loeschen
;   colrange   Streifen und Zeilen der neuen Figur fuers Loeschen merken
;   scan       halbe Hoehe, freie Zeilen: stellt den Code beim Start um
;   body       Mitten und Richtungen der zehn Koerperringe
;   mkpoint    ein Eckpunkt eines Rings
;   fill       ein Viereck fuellen, X = Helligkeit, Ecken in qx/qy
;   fills      ebenso, linke Kante ist die des vorigen Vierecks
;   schatt     Schatten: ein Viereck aus den aeussersten Ecken zweier Ringe
;   matrix     Zeichen anordnen: eine Figur, Mitte, doppelt, gespiegelt
;   spiegel    Figur gespiegelt in die rechte Haelfte kopieren
;  Interrupts und Musik
;   irq0       Zeile 254, siehe 3.
;   flipdone   was direkt nach dem Tausch zu tun ist
;   sidstart   Musik vorbereiten
;   sidslot    Musik aufrufen, wenn sie dran ist
;   sidswap    Zeropage tauschen
;
; ------------------------------------------------------------
;  9. WAS MAN LEICHT AENDERN KANN
; ------------------------------------------------------------
;  Im Teil hinter "cfg":
;   Byte 0       hellste Farbe + 8 (8-15), Bytes 2 und 3 die anderen
;   Byte 1       Bildschirmbilder je Schluesselpose: mehr = langsamer
;  Rahmen und Hintergrund: $D020 und $D021 in "start".
;
; ------------------------------------------------------------
;  10. REGELN BEIM AENDERN DES CODES
; ------------------------------------------------------------
;   - Im Hauptprogramm vor jedem Zugriff auf I/O $01 auf $35 setzen und
;     danach wieder auf $34.
;   - Hauptprogramm und Interrupts teilen sich die Zeropage. Nimm eine
;     freie Adresse oder sichere den alten Wert.
;   - Code, der sich selbst aendert, hat ein Label vor dem Befehl, zum
;     Beispiel "sta label+1".
;   - Teile mit !align muessen in einer Speicherseite bleiben, ihr
;     Timing haengt davon ab. ACME meldet einen Fehler, wenn etwas nicht
;     passt.
;   - Die gepackte Bewegung passt genau zu cfg_step, cfg_k, hch0 und
;     hch1. Aendere sie in der App, nicht hier.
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

* = $0801
        !word nextl, 2026
        !byte $9e
        !text "2064"
        !byte 0
nextl   !word 0
!fill $0810-*, 0

; ============================================================
start   sei
        cld
        ldx #$ff
        txs
        lda #$7f
        sta $dc0d
        sta $dd0d
        lda $dc0d
        lda $dd0d
        lda #0
        sta $d020
        jsr zeile
        sta $d021
        jsr zeile
        sta $d011               ; Bild aus waehrend des Aufbaus
        sta $d015
        sta $d01a
        lda #$ff
        sta $d019
        lda #$18                ; Multicolor
        sta $d016
        lda cfg_col1
        sta $d022
        jsr zeile
        lda cfg_col2
        sta $d023
        lda $dd02
        ora #3
        sta $dd02
        lda $dd00
        and #$fc                ; VIC-Bank 3
        sta $dd00
        ; PAL oder NTSC?
rast1   lda $d012
rast2   cmp $d012
        beq rast2
        bmi rast1
        and #$20                ; letzte Zeile: PAL $37, NTSC $05/$06
        eor #$20
        sta ntsc
        ; Farben: aussen schwarz, Fenster in Figurfarbe
        lda #0
        tax
-       sta $d800,x
        sta $d900,x
        sta $da00,x
        sta $db00,x
        inx
        bne -
        ldy #24
        lda #<($d800+44)
        sta p0
        lda #>($d800+44)
        sta p0+1
--      tya
        pha
        ldy #31
        lda cfg_color
-       sta (p0),y
        dey
        bpl -
        pla
        tay
        lda p0
        clc
        adc #40
        sta p0
        bcc +
        inc p0+1
+       dey
        bne --
        lda #$34                ; nur noch RAM sichtbar
        sta $01
        ; Puffer loeschen
        lda #0
        tay
        sta p0
        ldx #$cc
        stx p0+1
        ldx #$34
-       sta (p0),y
        iny
        bne -
        inc p0+1
        dex
        bne -
        ; Zeichenmatrix: Spalte*8 + Zeile
        lda #<(SCREEN+44)
        sta p0
        lda #>(SCREEN+44)
        sta p0+1
        ldx #0                  ; Zeile
--      txa
        and #7
        ldy #0
-       sta (p0),y
        clc
        adc #8
        iny
        cpy #31                 ; Spalte 31 bleibt leer (Vektoren)
        bne -
        lda p0
        clc
        adc #40
        sta p0
        bcc +
        inc p0+1
+       inx
        cpx #24
        bne --
        jsr scan
        jsr matrix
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
        jsr sidstart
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
        lda #$ff                ; Vergleichsuhr fuer die Turbo-Erkennung
        sta $dd06
        sta $dd07
        lda #$11
        sta $dd0f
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
prof3   jsr spiegel
        lda back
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
        lda x_str
        sta str
        lda x_str+1
        sta str+1
        lda #$80
        sta bitb
        ldx #0
        txa
-       sta lvl,x               ; Vorgeschichte loeschen
        inx
        cpx #NC
        bne -
        lda cfg_keys
        sta keys
        lda cfg_keys+1
        sta keys+1
; Naechsten Schritt auspacken. Die letzte Stufe jeder Koordinate
; waehlt den Huffman-Baum fuer die neue.
fetch   ldx #0
fnext   ldy lvl,x
        lda hroot,y
fbit    tay
        asl bitb
        beq frefil
fhave   bcs fone
        lda hch0,y
        cmp #240
        bcc fbit
        bcs fleaf
fone    lda hch1,y
        cmp #240
        bcc fbit
fleaf   and #15                 ; 240-255 = Blatt
        sta lvl,x
        inx
        cpx #NC
        bne fnext
        ; Steuerbytes: 1 Bit "neu", dann 8 Bit
        ldx #0
--      jsr getbit
        bcc +
        lda #1
        sta cbyt
-       jsr getbit
        rol cbyt
        bcc -
        lda cbyt
        sta b0,x
+       inx
        cpx #3
        bne --
        rts
frefil  jsr getbyte
        jmp fhave
getbit  asl bitb
        bne +
getbyte sty hsy                 ; Carry = naechstes Bit
        ldy #0
        lda (str),y
        inc str
        bne ++
        inc str+1
++      ldy hsy
        sec                     ; Endmarke nachschieben
        rol
        sta bitb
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
; ein Byte in beiden Zeilen setzen; Maske .m = Bits, die bleiben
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
        sta sgn
        lda #$09
        sta sgm
        lda #1
        sta sgm+1
        lda #$ea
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
+       lda #$29                ; and
        sta sgm
        lda #$fe
        sta sgm+1
        lda #$88                ; Loeschen: nur gerade Zeilen (dey)
        sta sgn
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

; ============================================================
;  Interrupts
; ============================================================
flipdone
        lda flipreq
        beq +
        lda #0
        sta flipreq
+       rts
irq0    pha
        txa
        pha
        tya
        pha
        lda $01
        pha
        lda #$35
        sta $01
        lda $d019
        lsr
        bcs +
        lda $dc0d
        jmp irq0x
+
        lda shown
        eor flipreq
        sta shown
        tax
        lda d018a,x
        sta $d018
        jsr flipdone
        lda #40
        sta $d012
        lda #<irq3
        sta $fffe
        lda #>irq3
        sta $ffff
        lsr $d019
        ; Laeuft die CPU schneller als 1 MHz (Turbo)? CIA-Timer zaehlt mit 1 MHz
        lda $dd06
        ldx #4
-       dex
        bne -
        sec
        sbc $dd06
        cmp #20                 ; 1 MHz: 30, 2 MHz: 15
        lda #0
        bcs +
        lda #1
+       sta schnell

        ; Zeit
        lda ntsc
        beq +
        inc ntscc
        lda ntscc
        cmp #6
        bcc +
        lda #0
        sta ntscc
        beq ++
+       lda paused
        bne ++
        inc ticks
++
        ; Joystick Port 2
        lda $dc00
        sta joy
        and #$10
        bne nofire
        lda firel
        bne fdone
        inc firel

        lda paused
        eor #1
        sta paused

        jmp fdone
nofire  lda #0
        sta firel
fdone   jsr sidslot

irq0x   pla
        sta $01
        pla
        tay
        pla
        tax
        pla
nmi     rti

; Splits: $D018 im rechten Rand der letzten Zeile wechseln.
; Ein fertiger Puffer wird nur im oberen oder unteren Rand gezeigt.
!macro split .tab, .next, .line, .wait {
        pha
        txa
        pha
        lda $01
        pha
        lda #$35
        sta $01
        lda $d019
        lsr
        bcs +
        lda $dc0d
        jmp .weg
+
        lda shown
        eor flipreq             ; 0 oder 1
        sta shown
        tax
        lda .tab,x
!if .wait > 0 {
        ldx schnell             ; normale CPU: hier ist die Zeile gerade fertig
        beq +
        ldx #.wait              ; schnelle CPU: warten, bis sie fertig ist
-       cpx $d012
        bcs -
+
}
        sta $d018
        jsr flipdone
        lda #.line
        sta $d012
        lda #<.next
        sta $fffe
        lda #>.next
        sta $ffff
        lsr $d019
        jsr sidslot
.weg    pla
        sta $01
        pla
        tax
        pla
        rti
}
!macro splitr .tab, .next, .line, .wait {
        pha
        txa
        pha
        lda $01
        pha
        lda #$35
        sta $01
        lda $d019
        lsr
        bcs +
        lda $dc0d
        jmp .weg
+
        lda shown
        tax
        lda .tab,x
!if .wait > 0 {
        ldx schnell             ; normale CPU: hier ist die Zeile gerade fertig
        beq +
        ldx #.wait              ; schnelle CPU: warten, bis sie fertig ist
-       cpx $d012
        bcs -
+
}
        sta $d018
        lda #.line
        sta $d012
        lda #<.next
        sta $fffe
        lda #>.next
        sta $ffff
        lsr $d019
        jsr sidslot
.weg    pla
        sta $01
        pla
        tax
        pla
        rti
}
irq1    +splitr d018b, irq2, 186, 122
irq2    +splitr d018c, irq0, 254, 186
irq3    +split d018a, irq1, 122, 0          ; oberer Rand: weitere Gelegenheit

; ============================================================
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
; 32*log2(n)
lg      !byte $00,$00,$20,$33,$40,$4a,$53,$5a,$60,$65,$6a,$6f,$73,$76,$7a,$7d
        !byte $80,$83,$85,$88,$8a,$8d,$8f,$91,$93,$95,$96,$98,$9a,$9b,$9d,$9f
        !byte $a0,$a1,$a3,$a4,$a5,$a7,$a8,$a9,$aa,$ab,$ad,$ae,$af,$b0,$b1,$b2
        !byte $b3,$b4,$b5,$b6,$b6,$b7,$b8,$b9,$ba,$bb,$bb,$bc,$bd,$be,$bf,$bf
        !byte $c0,$c1,$c1,$c2,$c3,$c3,$c4,$c5,$c5,$c6,$c7,$c7,$c8,$c9,$c9,$ca
        !byte $ca,$cb,$cb,$cc,$cd,$cd,$ce,$ce,$cf,$cf,$d0,$d0,$d1,$d1,$d2,$d2
        !byte $d3,$d3,$d4,$d4,$d5,$d5,$d6,$d6,$d6,$d7,$d7,$d8,$d8,$d9,$d9,$d9
        !byte $da,$da,$db,$db,$db,$dc,$dc,$dd,$dd,$dd,$de,$de,$df,$df,$df,$e0
        !byte $e0,$e0,$e1,$e1,$e1,$e2,$e2,$e2,$e3,$e3,$e3,$e4,$e4,$e4,$e5,$e5
        !byte $e5,$e6,$e6,$e6,$e7,$e7,$e7,$e8,$e8,$e8,$e9,$e9,$e9,$e9,$ea,$ea
        !byte $ea,$eb,$eb,$eb,$eb,$ec,$ec,$ec,$ed,$ed,$ed,$ed,$ee,$ee,$ee,$ee
        !byte $ef,$ef,$ef,$ef,$f0,$f0,$f0,$f1,$f1,$f1,$f1,$f2,$f2,$f2,$f2,$f2
        !byte $f3,$f3,$f3,$f3,$f4,$f4,$f4,$f4,$f5,$f5,$f5,$f5,$f6,$f6,$f6,$f6
        !byte $f6,$f7,$f7,$f7,$f7,$f8,$f8,$f8,$f8,$f8,$f9,$f9,$f9,$f9,$f9,$fa
        !byte $fa,$fa,$fa,$fa,$fb,$fb,$fb,$fb,$fb,$fc,$fc,$fc,$fc,$fc,$fd,$fd
        !byte $fd,$fd,$fd,$fe,$fe,$fe,$fe,$fe,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff
; 256*2^((n-256)/32): Steigung unter 1
ex      !byte $01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01
        !byte $01,$01,$01,$02,$02,$02,$02,$02,$02,$02,$02,$02,$02,$02,$02,$02
        !byte $02,$02,$02,$02,$02,$02,$02,$02,$02,$02,$02,$03,$03,$03,$03,$03
        !byte $03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$04,$04,$04,$04,$04,$04
        !byte $04,$04,$04,$04,$04,$04,$05,$05,$05,$05,$05,$05,$05,$05,$05,$06
        !byte $06,$06,$06,$06,$06,$06,$06,$07,$07,$07,$07,$07,$07,$07,$08,$08
        !byte $08,$08,$08,$09,$09,$09,$09,$09,$0a,$0a,$0a,$0a,$0a,$0b,$0b,$0b
        !byte $0b,$0c,$0c,$0c,$0c,$0d,$0d,$0d,$0d,$0e,$0e,$0e,$0f,$0f,$0f,$10
        !byte $10,$10,$11,$11,$11,$12,$12,$13,$13,$13,$14,$14,$15,$15,$16,$16
        !byte $17,$17,$18,$18,$19,$19,$1a,$1a,$1b,$1b,$1c,$1d,$1d,$1e,$1f,$1f
        !byte $20,$21,$21,$22,$23,$24,$24,$25,$26,$27,$28,$29,$29,$2a,$2b,$2c
        !byte $2d,$2e,$2f,$30,$31,$32,$34,$35,$36,$37,$38,$39,$3b,$3c,$3d,$3f
        !byte $40,$41,$43,$44,$46,$47,$49,$4a,$4c,$4e,$4f,$51,$53,$55,$57,$59
        !byte $5b,$5c,$5f,$61,$63,$65,$67,$69,$6c,$6e,$70,$73,$75,$78,$7b,$7d
        !byte $80,$83,$86,$89,$8c,$8f,$92,$95,$98,$9c,$9f,$a2,$a6,$aa,$ad,$b1
        !byte $b5,$b9,$bd,$c1,$c5,$ca,$ce,$d3,$d7,$dc,$e1,$e6,$eb,$f0,$f5,$fb
exm     !byte $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
        !byte $00,$00,$00,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01
        !byte $01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$02,$02,$02,$02,$02
        !byte $02,$02,$02,$02,$02,$02,$02,$02,$02,$02,$03,$03,$03,$03,$03,$03
        !byte $03,$03,$03,$03,$03,$03,$04,$04,$04,$04,$04,$04,$04,$04,$04,$05
        !byte $05,$05,$05,$05,$05,$05,$05,$06,$06,$06,$06,$06,$06,$06,$07,$07
        !byte $07,$07,$07,$08,$08,$08,$08,$08,$09,$09,$09,$09,$09,$0a,$0a,$0a
        !byte $0a,$0b,$0b,$0b,$0b,$0c,$0c,$0c,$0c,$0d,$0d,$0d,$0e,$0e,$0e,$0f
        !byte $0f,$0f,$10,$10,$10,$11,$11,$12,$12,$12,$13,$13,$14,$14,$15,$15
        !byte $16,$16,$17,$17,$18,$18,$19,$19,$1a,$1a,$1b,$1c,$1c,$1d,$1e,$1e
        !byte $1f,$20,$20,$21,$22,$23,$23,$24,$25,$26,$27,$28,$28,$29,$2a,$2b
        !byte $2c,$2d,$2e,$2f,$30,$31,$33,$34,$35,$36,$37,$38,$3a,$3b,$3c,$3e
        !byte $3f,$40,$42,$43,$45,$46,$48,$49,$4b,$4d,$4e,$50,$52,$54,$56,$58
        !byte $5a,$5b,$5e,$60,$62,$64,$66,$68,$6b,$6d,$6f,$72,$74,$77,$7a,$7c
        !byte $7f,$82,$85,$88,$8b,$8e,$91,$94,$97,$9b,$9e,$a1,$a5,$a9,$ac,$b0
        !byte $b4,$b8,$bc,$c0,$c4,$c9,$cd,$d2,$d6,$db,$e0,$e5,$ea,$ef,$f4,$fa
; 2^(n/32): Steigung ab 1, ganzer Teil und Bruch
exh     !byte $01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01
        !byte $01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01
        !byte $02,$02,$02,$02,$02,$02,$02,$02,$02,$02,$02,$02,$02,$02,$02,$02
        !byte $02,$02,$02,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03
        !byte $04,$04,$04,$04,$04,$04,$04,$04,$04,$04,$04,$05,$05,$05,$05,$05
        !byte $05,$05,$05,$06,$06,$06,$06,$06,$06,$06,$07,$07,$07,$07,$07,$07
        !byte $08,$08,$08,$08,$08,$08,$09,$09,$09,$09,$09,$0a,$0a,$0a,$0a,$0b
        !byte $0b,$0b,$0b,$0c,$0c,$0c,$0c,$0d,$0d,$0d,$0e,$0e,$0e,$0e,$0f,$0f
        !byte $10,$10,$10,$11,$11,$11,$12,$12,$13,$13,$13,$14,$14,$15,$15,$16
        !byte $16,$17,$17,$18,$18,$19,$19,$1a,$1a,$1b,$1c,$1c,$1d,$1d,$1e,$1f
        !byte $20,$20,$21,$22,$22,$23,$24,$25,$26,$26,$27,$28,$29,$2a,$2b,$2c
        !byte $2d,$2e,$2f,$30,$31,$32,$33,$34,$35,$36,$38,$39,$3a,$3b,$3d,$3e
        !byte $40,$41,$42,$44,$45,$47,$48,$4a,$4c,$4d,$4f,$51,$52,$54,$56,$58
        !byte $5a,$5c,$5e,$60,$62,$64,$67,$69,$6b,$6d,$70,$72,$75,$77,$7a,$7d
        !byte $80,$82,$85,$88,$8b,$8e,$91,$94,$98,$9b,$9e,$a2,$a5,$a9,$ad,$b1
        !byte $b5,$b8,$bd,$c1,$c5,$c9,$ce,$d2,$d7,$db,$e0,$e5,$ea,$ef,$f5,$fa
exl     !byte $00,$05,$0b,$11,$17,$1d,$23,$29,$30,$37,$3d,$44,$4b,$53,$5a,$62
        !byte $6a,$71,$7a,$82,$8a,$93,$9c,$a5,$ae,$b7,$c1,$cb,$d5,$df,$ea,$f5
        !byte $00,$0b,$16,$22,$2e,$3a,$47,$53,$60,$6e,$7b,$89,$97,$a6,$b5,$c4
        !byte $d4,$e3,$f4,$04,$15,$26,$38,$4a,$5d,$6f,$83,$96,$ab,$bf,$d4,$ea
        !byte $00,$16,$2d,$44,$5c,$75,$8e,$a7,$c1,$dc,$f7,$13,$2f,$4d,$6a,$89
        !byte $a8,$c7,$e8,$09,$2b,$4d,$71,$95,$ba,$df,$06,$2d,$56,$7f,$a9,$d4
        !byte $00,$2c,$5a,$89,$b9,$ea,$1c,$4f,$83,$b8,$ef,$27,$5f,$9a,$d5,$12
        !byte $50,$8f,$d0,$12,$56,$9b,$e2,$2a,$74,$bf,$0c,$5b,$ac,$fe,$52,$a8
        !byte $00,$59,$b5,$13,$72,$d4,$38,$9e,$06,$71,$de,$4e,$bf,$34,$ab,$24
        !byte $a0,$1f,$a1,$25,$ac,$37,$c4,$55,$e8,$7f,$19,$b7,$58,$fc,$a4,$50
        !byte $00,$b3,$6a,$26,$e5,$a9,$70,$3d,$0d,$e3,$bd,$9c,$7f,$68,$56,$48
        !byte $41,$3e,$42,$4b,$59,$6e,$89,$aa,$d1,$fe,$33,$6e,$b0,$f9,$49,$a0
        !byte $00,$66,$d5,$4c,$ca,$52,$e1,$7a,$1b,$c6,$7a,$38,$ff,$d0,$ac,$91
        !byte $82,$7d,$84,$96,$b3,$dc,$12,$54,$a2,$fd,$66,$dc,$60,$f2,$92,$41
        !byte $00,$cd,$aa,$98,$95,$a4,$c3,$f4,$37,$8d,$f5,$70,$fe,$a1,$58,$23
        !byte $04,$fb,$08,$2c,$67,$b9,$24,$a8,$44,$fb,$cc,$b9,$c0,$e4,$25,$83
; Arcustangens ueber den Logarithmus
atn     !byte $20,$20,$1f,$1f,$1e,$1e,$1d,$1d,$1c,$1c,$1c,$1b,$1b,$1a,$1a,$19
        !byte $19,$19,$18,$18,$17,$17,$17,$16,$16,$15,$15,$15,$14,$14,$14,$13
        !byte $13,$13,$12,$12,$12,$11,$11,$11,$10,$10,$10,$0f,$0f,$0f,$0e,$0e
        !byte $0e,$0e,$0d,$0d,$0d,$0d,$0c,$0c,$0c,$0c,$0b,$0b,$0b,$0b,$0a,$0a
        !byte $0a,$0a,$0a,$09,$09,$09,$09,$09,$08,$08,$08,$08,$08,$08,$07,$07
        !byte $07,$07,$07,$07,$07,$06,$06,$06,$06,$06,$06,$06,$06,$05,$05,$05
        !byte $05,$05,$05,$05,$05,$05,$04,$04,$04,$04,$04,$04,$04,$04,$04,$04
        !byte $04,$04,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03
        !byte $03,$02,$02,$02,$02,$02,$02,$02,$02,$02,$02,$02,$02,$02,$02,$02
        !byte $02,$02,$02,$02,$02,$02,$02,$02,$02,$01,$01,$01,$01,$01,$01,$01
        !byte $01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01
        !byte $01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01
        !byte $01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$00,$00,$00,$00
        !byte $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
        !byte $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
        !byte $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
; 64*sin, 320 Werte
sin64   !byte $00,$02,$03,$05,$06,$08,$09,$0b,$0c,$0e,$10,$11,$13,$14,$16,$17
        !byte $18,$1a,$1b,$1d,$1e,$20,$21,$22,$24,$25,$26,$27,$29,$2a,$2b,$2c
        !byte $2d,$2e,$2f,$30,$31,$32,$33,$34,$35,$36,$37,$38,$38,$39,$3a,$3b
        !byte $3b,$3c,$3c,$3d,$3d,$3e,$3e,$3e,$3f,$3f,$3f,$40,$40,$40,$40,$40
        !byte $40,$40,$40,$40,$40,$40,$3f,$3f,$3f,$3e,$3e,$3e,$3d,$3d,$3c,$3c
        !byte $3b,$3b,$3a,$39,$38,$38,$37,$36,$35,$34,$33,$32,$31,$30,$2f,$2e
        !byte $2d,$2c,$2b,$2a,$29,$27,$26,$25,$24,$22,$21,$20,$1e,$1d,$1b,$1a
        !byte $18,$17,$16,$14,$13,$11,$10,$0e,$0c,$0b,$09,$08,$06,$05,$03,$02
        !byte $00,$fe,$fd,$fb,$fa,$f8,$f7,$f5,$f4,$f2,$f0,$ef,$ed,$ec,$ea,$e9
        !byte $e8,$e6,$e5,$e3,$e2,$e0,$df,$de,$dc,$db,$da,$d9,$d7,$d6,$d5,$d4
        !byte $d3,$d2,$d1,$d0,$cf,$ce,$cd,$cc,$cb,$ca,$c9,$c8,$c8,$c7,$c6,$c5
        !byte $c5,$c4,$c4,$c3,$c3,$c2,$c2,$c2,$c1,$c1,$c1,$c0,$c0,$c0,$c0,$c0
        !byte $c0,$c0,$c0,$c0,$c0,$c0,$c1,$c1,$c1,$c2,$c2,$c2,$c3,$c3,$c4,$c4
        !byte $c5,$c5,$c6,$c7,$c8,$c8,$c9,$ca,$cb,$cc,$cd,$ce,$cf,$d0,$d1,$d2
        !byte $d3,$d4,$d5,$d6,$d7,$d9,$da,$db,$dc,$de,$df,$e0,$e2,$e3,$e5,$e6
        !byte $e8,$e9,$ea,$ec,$ed,$ef,$f0,$f2,$f4,$f5,$f7,$f8,$fa,$fb,$fd,$fe
        !byte $00,$02,$03,$05,$06,$08,$09,$0b,$0c,$0e,$10,$11,$13,$14,$16,$17
        !byte $18,$1a,$1b,$1d,$1e,$20,$21,$22,$24,$25,$26,$27,$29,$2a,$2b,$2c
        !byte $2d,$2e,$2f,$30,$31,$32,$33,$34,$35,$36,$37,$38,$38,$39,$3a,$3b
        !byte $3b,$3c,$3c,$3d,$3d,$3e,$3e,$3e,$3f,$3f,$3f,$40,$40,$40,$40,$40
; Adresse, Masken und Spalte je Bildpunkt x = 0-127
plo     !byte $00,$00,$00,$00,$40,$40,$40,$40,$80,$80,$80,$80,$c0,$c0,$c0,$c0
        !byte $00,$00,$00,$00,$40,$40,$40,$40,$80,$80,$80,$80,$c0,$c0,$c0,$c0
        !byte $00,$00,$00,$00,$40,$40,$40,$40,$80,$80,$80,$80,$c0,$c0,$c0,$c0
        !byte $00,$00,$00,$00,$40,$40,$40,$40,$80,$80,$80,$80,$c0,$c0,$c0,$c0
        !byte $00,$00,$00,$00,$40,$40,$40,$40,$80,$80,$80,$80,$c0,$c0,$c0,$c0
        !byte $00,$00,$00,$00,$40,$40,$40,$40,$80,$80,$80,$80,$c0,$c0,$c0,$c0
        !byte $00,$00,$00,$00,$40,$40,$40,$40,$80,$80,$80,$80,$c0,$c0,$c0,$c0
        !byte $00,$00,$00,$00,$40,$40,$40,$40,$80,$80,$80,$80,$c0,$c0,$c0,$c0
phi     !byte $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
        !byte $01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01
        !byte $02,$02,$02,$02,$02,$02,$02,$02,$02,$02,$02,$02,$02,$02,$02,$02
        !byte $03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03,$03
        !byte $04,$04,$04,$04,$04,$04,$04,$04,$04,$04,$04,$04,$04,$04,$04,$04
        !byte $05,$05,$05,$05,$05,$05,$05,$05,$05,$05,$05,$05,$05,$05,$05,$05
        !byte $06,$06,$06,$06,$06,$06,$06,$06,$06,$06,$06,$06,$06,$06,$06,$06
        !byte $07,$07,$07,$07,$07,$07,$07,$07,$07,$07,$07,$07,$07,$07,$07,$07
lm      !byte $00,$c0,$f0,$fc,$00,$c0,$f0,$fc,$00,$c0,$f0,$fc,$00,$c0,$f0,$fc
        !byte $00,$c0,$f0,$fc,$00,$c0,$f0,$fc,$00,$c0,$f0,$fc,$00,$c0,$f0,$fc
        !byte $00,$c0,$f0,$fc,$00,$c0,$f0,$fc,$00,$c0,$f0,$fc,$00,$c0,$f0,$fc
        !byte $00,$c0,$f0,$fc,$00,$c0,$f0,$fc,$00,$c0,$f0,$fc,$00,$c0,$f0,$fc
        !byte $00,$c0,$f0,$fc,$00,$c0,$f0,$fc,$00,$c0,$f0,$fc,$00,$c0,$f0,$fc
        !byte $00,$c0,$f0,$fc,$00,$c0,$f0,$fc,$00,$c0,$f0,$fc,$00,$c0,$f0,$fc
        !byte $00,$c0,$f0,$fc,$00,$c0,$f0,$fc,$00,$c0,$f0,$fc,$00,$c0,$f0,$fc
        !byte $00,$c0,$f0,$fc,$00,$c0,$f0,$fc,$00,$c0,$f0,$fc,$00,$c0,$f0,$fc
col     !byte $00,$00,$00,$00,$01,$01,$01,$01,$02,$02,$02,$02,$03,$03,$03,$03
        !byte $04,$04,$04,$04,$05,$05,$05,$05,$06,$06,$06,$06,$07,$07,$07,$07
        !byte $08,$08,$08,$08,$09,$09,$09,$09,$0a,$0a,$0a,$0a,$0b,$0b,$0b,$0b
        !byte $0c,$0c,$0c,$0c,$0d,$0d,$0d,$0d,$0e,$0e,$0e,$0e,$0f,$0f,$0f,$0f
        !byte $10,$10,$10,$10,$11,$11,$11,$11,$12,$12,$12,$12,$13,$13,$13,$13
        !byte $14,$14,$14,$14,$15,$15,$15,$15,$16,$16,$16,$16,$17,$17,$17,$17
        !byte $18,$18,$18,$18,$19,$19,$19,$19,$1a,$1a,$1a,$1a,$1b,$1b,$1b,$1b
        !byte $1c,$1c,$1c,$1c,$1d,$1d,$1d,$1d,$1e,$1e,$1e,$1e,$1f,$1f,$1f,$1f
colr    !byte $00,$00,$00,$00,$00,$01,$01,$01,$01,$02,$02,$02,$02,$03,$03,$03
        !byte $03,$04,$04,$04,$04,$05,$05,$05,$05,$06,$06,$06,$06,$07,$07,$07
        !byte $07,$08,$08,$08,$08,$09,$09,$09,$09,$0a,$0a,$0a,$0a,$0b,$0b,$0b
        !byte $0b,$0c,$0c,$0c,$0c,$0d,$0d,$0d,$0d,$0e,$0e,$0e,$0e,$0f,$0f,$0f
        !byte $0f,$10,$10,$10,$10,$11,$11,$11,$11,$12,$12,$12,$12,$13,$13,$13
        !byte $13,$14,$14,$14,$14,$15,$15,$15,$15,$16,$16,$16,$16,$17,$17,$17
        !byte $17,$18,$18,$18,$18,$19,$19,$19,$19,$1a,$1a,$1a,$1a,$1b,$1b,$1b
        !byte $1b,$1c,$1c,$1c,$1c,$1d,$1d,$1d,$1d,$1e,$1e,$1e,$1e,$1f,$1f,$1f
        !byte $1f
rm      !byte $00,$3f,$0f,$03,$00,$3f,$0f,$03,$00,$3f,$0f,$03,$00,$3f,$0f,$03
        !byte $00,$3f,$0f,$03,$00,$3f,$0f,$03,$00,$3f,$0f,$03,$00,$3f,$0f,$03
        !byte $00,$3f,$0f,$03,$00,$3f,$0f,$03,$00,$3f,$0f,$03,$00,$3f,$0f,$03
        !byte $00,$3f,$0f,$03,$00,$3f,$0f,$03,$00,$3f,$0f,$03,$00,$3f,$0f,$03
        !byte $00,$3f,$0f,$03,$00,$3f,$0f,$03,$00,$3f,$0f,$03,$00,$3f,$0f,$03
        !byte $00,$3f,$0f,$03,$00,$3f,$0f,$03,$00,$3f,$0f,$03,$00,$3f,$0f,$03
        !byte $00,$3f,$0f,$03,$00,$3f,$0f,$03,$00,$3f,$0f,$03,$00,$3f,$0f,$03
        !byte $00,$3f,$0f,$03,$00,$3f,$0f,$03,$00,$3f,$0f,$03,$00,$3f,$0f,$03
        !byte $00
yofs    !byte $00,$02,$04,$06,$08,$0a,$0c,$0e,$10,$12,$14,$16,$18,$1a,$1c,$1e
        !byte $20,$22,$24,$26,$28,$2a,$2c,$2e,$30,$32,$34,$36,$38,$3a,$3c,$3e
        !byte $00,$02,$04,$06,$08,$0a,$0c,$0e,$10,$12,$14,$16,$18,$1a,$1c,$1e
        !byte $20,$22,$24,$26,$28,$2a,$2c,$2e,$30,$32,$34,$36,$38,$3a,$3c,$3e
        !byte $00,$02,$04,$06,$08,$0a,$0c,$0e,$10,$12,$14,$16,$18,$1a,$1c,$1e
        !byte $20,$22,$24,$26,$28,$2a,$2c,$2e,$30,$32,$34,$36,$38,$3a,$3c,$3e
third   !byte $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
        !byte $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
        !byte $01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01
        !byte $01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01
        !byte $02,$02,$02,$02,$02,$02,$02,$02,$02,$02,$02,$02,$02,$02,$02,$02
        !byte $02,$02,$02,$02,$02,$02,$02,$02,$02,$02,$02,$02,$02,$02,$02,$02

; ============================================================
;  SID-Musik. x_rate = Aufrufe je Interrupt * 256 (4 Interrupts
;  je Bild): 64 = einmal je Bild, 0 = keine Musik
; ============================================================
zeile   ldx $d012               ; naechste Rasterzeile abwarten
-       cpx $d012
        beq -
        rts
sidstart
        lda x_rate
        beq sidrts
        lda #$35
        sta $01
        lda #0
        ldx #$18
-       sta $d400,x
        dex
        bpl -
        jsr sidswap
        jsr fremdv
        lda x_song
        tax
        tay
        jsr x_init
        sei
        cld
        lda #$35
        sta $01
        lda #$7f
        sta $dc0d
        sta $dd0d
        lda $dc0d
        lda $dd0d
        lda $dd02
        ora #3
        sta $dd02
        jsr sidswap
        lda #$34
        sta $01
sidrts  rts

; Interrupts, die die Musik selbst ausloest: nur bestaetigen
fremdv  lda #<fremd
        sta $fffe
        lda #>fremd
        sta $ffff
        rts
fremd   pha
        lda $01
        pha
        lda #$35
        sta $01
        lda $dc0d
        pla
        sta $01
        pla
        rti

sidslot lda x_rate
        beq sidrts
        ldx ntsc                ; NTSC: jedes 6. Bild aussetzen
        beq +
        ldx ntscc
        beq sidrts
+       clc
        adc sidacc
        sta sidacc
        bcc sidrts
        tya
        pha
        lda #0                  ; solange kein weiterer Interrupt, auch
        sta $d01a               ; wenn die Musik das I-Flag loescht
        lda $fffe
        pha
        lda $ffff
        pha
        jsr fremdv
        jsr sidswap
        tsx
        stx sidsp
        jsr x_play
        ldx sidsp
        sei
        cld
        txs
        lda #$35
        sta $01
        pla
        sta $ffff
        pla
        sta $fffe
        lda #$7f
        sta $dc0d
        lda $dc0d
        jsr sidswap
        lda #1
        sta $d01a
        pla
        tay
        rts

; Zeropage der Musik gegen die der Grafik tauschen
sidswap ldx x_nzp
        beq +
-       ldy x_zp-1,x
        lda+2 $0000,y
        pha
        lda zpsave-1,x
        sta+2 $0000,y
        pla
        sta zpsave-1,x
        dex
        bne -
+       rts
sidacc  !byte 192               ; erster Aufruf gleich im ersten Bild
bitb    !byte $80               ; angefangenes Byte des Bitstroms
hsy     !byte 0
sidsp   !byte 0
schnell !byte 0               ; 1 = CPU schneller als 1 MHz
cbyt    !byte 0
hroot   !for .n, 0, 15 { !byte .n*15 }
zpsave  !fill 64,0

; ============================================================
;  Figur verdoppeln
; ============================================================
; Zeichenmatrix: welche Spalte des Bildpuffers steht wo auf dem Bildschirm?
; Die Figur belegt die Pufferspalten 1-15, das Spiegelbild 16-30.
; Erst in Ruhe vorbereiten (mxbau), dann in einem Zug zeigen (mxzeig)
matrix  jsr mxbau
        jmp mxzeig
; Tabelle mxt: 8 Zeilen zu 32 Spalten, danach wiederholt sich das Muster
mxbau   lda x_dbl
        bne +
        rts
+       ldx #0
mb1     txa
        and #31
        tay                     ; Bildschirmspalte
        beq mb4
        cpy #31
        bcs mb4
        lda x_dbl
        cmp #2
        bcs +
        tya                     ; in der Mitte: 7 Spalten weiter rechts
        sbc #6
        bcc mb4
        beq mb4
        cmp #16
        bcc mb3
        bcs mb4
+       bne mb2                 ; Spiegelbild: eigene Spalten 16-30
        cpy #16
        bcc mb2
        tya                     ; dieselben Zeichen noch einmal
        sbc #15
        bne mb3
mb2     tya
mb3     asl                     ; Zeichen = Spalte*8 + Zeile
        asl
        asl
        sta mxz
        txa
        lsr
        lsr
        lsr
        lsr
        lsr
        ora mxz
        bne mb5
mb4     lda #0                  ; leere Spalte
mb5     sta mxt,x
        inx
        bne mb1
        rts
; Von oben nach unten, etwas schneller als der Strahl
mxzeig  lda x_dbl
        bne +
        rts
+       !for .n, 0, 3 {
        lda #<(SCREEN+44+8*.n-.n/3)
        sta mz1+1+6*.n
        lda #>(SCREEN+44+8*.n-.n/3)
        sta mz1+2+6*.n
        }
        lda #7
        sta mxz
        ldx #0                  ; Zeile
mz0     stx mxe
        cpx mxr0
        bcc mz5
        cpx mxr1
        bcs mz5
        ldy mxz
        ldx #7
mz2     lda mxt,y
mz1     sta $ffff,x
        lda mxt+8,y
        sta $ffff,x
        lda mxt+16,y
        sta $ffff,x
        lda mxt+23,y
        sta $ffff,x
        dey
        dex
        bpl mz2
mz5     clc
        lda mxz
        adc #32
        sta mxz
        !for .n, 0, 3 {
        clc
        lda mz1+1+6*.n
        adc #40
        sta mz1+1+6*.n
        bcc +
        inc mz1+2+6*.n
+
        }
        ldx mxe
        inx
        cpx #24
        bne mz0
        rts
; Spiegelbild: die Spalten x_mc bis x_mn des fertigen Puffers seitenverkehrt
; in die Spalten 31-x_mc bis 31-x_mn kopieren
spiegel lda x_dbl
        cmp #3
        beq +
        rts
+       lda x_rev
        sta sg2+1
        lda x_rev+1
        sta sg2+2
        lda #2                  ; drei Zeichensaetze je Puffer
        sta sgt
sg0     ldx sgt
        lda x_mh,x
        cmp #255
        beq sg9
        pha
        lda x_ml,x
        and #$fe
        sta sgl                 ; erste Zeile, gerade
        pla
sgm     ora #1                  ; letzte Zeile, mit freien Zeilen: and #$fe
        sec
        sbc sgl
        sta sgh
        ldy back
        txa
        asl
        asl
        asl
        clc
        adc sgb,y
        sta sgs                 ; Seite dieses Zeichensatzes
        lda x_mc
        sta sgc
sg1     lda sgc                 ; Quelle: Spalte sgc
        lsr
        lsr
        clc
        adc sgs
        sta sg5+2
        lda sgc
        and #3
        tay
        lda sg64,y
        ora sgl
        sta sg5+1
        lda #31                 ; Ziel: Spalte 31 - sgc
        sec
        sbc sgc
        pha
        lsr
        lsr
        clc
        adc sgs
        sta sg3+2
        pla
        and #3
        tay
        lda sg64,y
        ora sgl
        sta sg3+1
        ldy sgh
sg5     ldx $ffff,y
sg2     lda $ffff,x
sg3     sta $ffff,y
        dey
sgn     nop                     ; mit freien Zeilen: noch ein dey
        bpl sg5
        lda sgc
        inc sgc
        cmp x_mn
        bne sg1
sg9     dec sgt
        bmi +
        jmp sg0
+       rts
sgb     !byte $d0,$e8
sg64    !byte 0,64,128,192
sgt     !byte 0
sgh     !byte 0
sgl     !byte 0
sgs     !byte 0
sgc     !byte 0
kadd    !byte 46
kx0     !byte 0
kx1     !byte 0
kxm     !byte 0
mxe     !byte 0
mxz     !byte 0
mxr0    !byte 0                 ; Zeilen der Figur im Fenster
mxr1    !byte 24
mxt     !fill 256,0

; ============================================================
;  Angaben zu Musik und Packung (von der App)
; ============================================================
ext
;@EXT@
x_str   !word 0                 ; Anfang der gepackten Bewegung
x_rate  !byte 0
x_song  !byte 0
x_init  jmp $0000
x_play  jmp $0000
x_nzp   !byte 0
x_nc    !byte 0                 ; Koordinaten je Schritt
x_nb    !byte 0                 ; Steuerbytes je Schritt
x_zp    !fill 64,0              ; benutzte Zeropage der Musik
hch0    !fill 240,0             ; 16 Baeume zu 15 Knoten: Ziel bei Bit 0
hch1    !fill 240,0             ; Ziel bei Bit 1, ab 240 = fertige Stufe
x_dbl   !byte 0                 ; 0 = eine Figur, 1 = Mitte, 2 = doppelt, 3 = gespiegelt
x_rev   !word 0                 ; Tabelle: Byte von links nach rechts gedreht
x_mc    !byte 0                 ; Spiegelbild: erste und letzte Spalte
x_mn    !byte 0
x_ml    !fill 3,0               ; erste und letzte Zeile je Drittel, 255 = leer
x_mh    !fill 3,255
;@EXTEND@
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
;@DATA@
