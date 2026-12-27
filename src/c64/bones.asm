; ============================================================
;  C64-MOCAP PLAYER  -  Bones-Figur auf dem C64
;  Bewegung gepackt (Huffman), SID-Musik im Hintergrund
;  Assembler: ACME      acme -f cbm -o mocap.prg mocap.asm
;
;  Bones-Figur mit 17 Gelenken, Kopf wahlweise als grosser Kreis
;  Joystick Port 2: Feuer = Pause
;
;  Speicher:
;   $0200-$07ff  Tabellen und Variablen (zur Laufzeit gefuellt)
;   $0801-$cbbf  Player, Musik und Bewegungsdaten
;   $cbc0-$cbff  Sprite: grosser Kopf
;   $cc00-$cfff  Bildschirm (32x24 Zeichen Fenster)
;   $d000-$ffff  zwei Bildpuffer zu je 6 KB (RAM unter I/O+KERNAL)
;
;  Jeder Puffer besteht aus 3 Zeichensaetzen. Zwei Raster-Splits
;  schalten sie um, das ergibt 256x192 Pixel frei ansprechbar.
;  In einer Spalte liegen 64 Zeilen direkt hintereinander.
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
;  Die Figur besteht aus 17 Gelenken und 16 Knochen. Jeder Knochen ist
;  eine 3 Pixel breite Linie (LINE), gezeichnet von ausgerolltem Code
;  mit einer Fassung je Bitposition. Jedes Gelenk ist ein Punkt von 7
;  Pixeln (JOINT). Der grosse Kopf ist ein Sprite.
;  Den ganzen Puffer zu loeschen dauert zu lange. Beim Zeichnen notiert
;  der Player, welche Bytes er benutzt hat (segl, segh, segs, sege).
;  Vor dem naechsten Bild werden nur diese Bytes geloescht.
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
;   e) Erst alle Knochen, dann alle Gelenke werden gezeichnet.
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
;   $0002-$006e  Zeropage des Players, siehe Liste unten
;   $0100-$0165  Adressen der gemalten Gelenke (untere Stackhaelfte)
;   $0200-$02bf  flag: liegt eine Zeile an einer Drittelgrenze?
;   $0340-$03ff  Posen: base (Schluesselpose), lvl (Stufen), cur (jetzt)
;   $0400-$07ff  Liste der Bytes, die zu loeschen sind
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
;   scan       jede zweite Zeile frei: stellt den Code beim Start um
;   zeilen     ungerade Zeilen der neuen Figur wieder frei machen
;   setptr     A = x, Y = Zeile -> Adresse p0, Nachbarspalte p1, X = Bit
;   line       dicke Linie von lx0/ly0 nach lx1/ly1
;   shallow    flache Linien, Byte fuer Byte gesammelt
;   joint      Gelenk i als Punkt
;   rec0       Bytes der Spalte p0 fuers Loeschen merken (rec1: p1)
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
;   Byte 0       Farbe der Figur (0-15)
;   Byte 4       0 = kleiner Kopf wie die anderen Gelenke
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

 NC = 34   ; Koordinaten je Pose
FB = (NC+1)/2                            ; Bytes je Schluesselbild
 JS = 8   ; Zeilenabstand der Punktmasken
NJ = 17                                  ; Gelenke
NB = 16                                  ; Knochen

; --- Zeropage ---
p0 = $02
p1 = $04
pc_ = $06          ; Spaltenadresse ohne Drittel-Versatz
pt = $08
str = $0a          ; Zeiger in die Bewegungsdaten
vec = $0c
ye = $0e
yfin = $0f
dx = $10
dxm1 = $11
dy = $12
tmp = $13
lx0 = $14
ly0 = $15
lx1 = $16
ly1 = $17
yc = $18
cnt = $19
lmask = $1a
m = $1b
toflo = $1c        ; 3 Bytes
tofhi = $1f        ; 3 Bytes, enthaelt den Puffer
back = $22         ; Puffer, in den gezeichnet wird
flipreq = $23
ticks = $24
phase = $25
ph16 = $26
keys = $27         ; 16 Bit, restliche Schluesselbilder
i = $29
shown = $2a
c0 = $2b
c1 = $2c
ya = $2d
yb = $2e
joy = $2f
ntsc = $30
ntscc = $31
xa = $32
xb = $33
paused = $34
firel = $35
d1 = $36           ; $D018-Werte fuer die Splits
d2 = $37
ang = $38          ; 8.8 Winkel
autor = $3a
q1l = $3c
q1h = $3e
q2l = $40
q2h = $42
s1l = $44
s1h = $46
s2l = $48
s2h = $4a
sub = $4c
rowi = $4d
rx = $4e
rz = $4f
dn = $50
c2l = $52
c2h = $54
c3l = $56
c3h = $58
s3 = $5a
stp = $5c           ; restliche x-Schritte der Linie
ys0 = $5d           ; erste benutzte Zeile in Spalte p0
ys1 = $5e           ; dito p1
segn = $5f          ; naechster freier Listenplatz
seglim = $60
segcnt = $61        ; 2 Bytes: Listenende je Puffer
tx = $63
jo = $64
hx = $65            ; Kopfmitte fuer das Sprite
hy = $66

; --- RAM-Tabellen ---
flag = $0200       ; 192 Bytes: Zeile an einer Drittelgrenze?
jpl  = $0100       ; 2x17 Gelenke im Puffer: Adresse und Zeile
jph  = $0122       ; (untere Haelfte der Stackseite)
jpy  = $0144
 SEG = $0400 
segl = SEG         ; Loeschliste: Adresse, erste Zeile, Endzeile
segh = SEG+$100    ; je Puffer 128 Eintraege
segs = SEG+$200
sege = SEG+$300
SPR  = $cbc0       ; Sprite fuer den grossen Kopf
base = $0340       ; Pose am letzten Schluesselbild
lvl  = $0374       ; Stufe bis zum naechsten
cur  = $03a8       ; aktuelle Pose (interpoliert)
sx   = $03dc       ; 17
sy   = $03ed       ; 17 -> $03fd
sqlo = $0400       ; x*x/2, 512 Werte (nur 3D)
sqhi = $0600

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
        lda #$08
        sta $d016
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
        ldy #30                 ; Spalte 31 bleibt schwarz (Vektoren)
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
        cpy #32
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
        jsr matrix
        ; Kopf-Sprite: Kreis, 21 Pixel
        ldx #62
-       lda headspr,x
        sta SPR,x
        dex
        bpl -
        lda #(SPR & $3fff)/64
        sta SCREEN+$3f8
        sta SCREEN+$3f9
        lda #$35
        sta $01
        ldx cfg_weg             ; Bones+: Schultern direkt mit der Huefte verbinden
        bmi ++
        ldx #2
-       lda plusa,x
        sta bonea+7,x
        lda plusb,x
        sta boneb+7,x
        dex
        bpl -
++      lda cfg_color
        sta $d027
        sta $d028
        lda cfg_head
        beq +
        ldx x_dbl               ; doppelt: zwei Koepfe
        cpx #2
        bcc +
        lda #3
+       sta $d015
        lda #0
        sta $d001
        sta $d003
        sta $d017
        sta $d01b
        sta $d01c
        sta $d01d
        lda #$34
        sta $01
        lda cfg_scan
        beq +
        jsr scan
+
        ; Grenztabelle
        ldx #191
-       txa
        asl
        rol
        rol
        and #3
        tay                     ; Drittel 0-2
        txa
        and #63
        beq +
        cmp #63
        bne ++
+       tya
        ora #$80                ; Zeile liegt an der Grenze
        tay
++      tya
        sta flag,x
        dex
        cpx #255
        bne -
        ldx #33
        lda #0
-       sta jph,x
        dex
        bpl -
        sta segcnt
        lda #128
        sta segcnt+1


        ldx #0
        stx shown
        stx flipreq
        stx ticks
        stx phase
        stx ph16
        stx paused
        stx firel
        stx ang
        stx ang+1
        stx ntscc
        inx
        stx back
        jsr sidstart
        jsr rewind
        ; Vektoren im RAM (letztes Zeichen, wird nie bemalt)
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

!macro inter .n, .ziel {
        lda lvl+.n
        ora ph16
        tax
        lda base+.n
        clc
        adc cfg_frac,x
        sta .ziel
}
; ============================================================
;  Hauptschleife
; ============================================================
main
        ; --- Zeit weiterschalten: Tempo stimmt immer ---
        sei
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
        ; --- Zwischenpose ---
        
          !for .n, 0, NJ-1 {
          +inter .n*2, sx+.n
          +inter .n*2+1, sy+.n
          }
        
        ; --- Pufferadressen ---
        ldy back
        lda bufhi,y
        sta tofhi
        clc
        adc #$07
        sta tofhi+1
        adc #$08
        sta tofhi+2
        lda #0
        sta toflo
        lda #$c0
        sta toflo+1
        lda #$80
        sta toflo+2

        jsr clearbuf
prof1   ; --- Knochen ---
        lda #NB-1
        sta i
-       ldx i
        ldy bonea,x
        lda sx,y
        sta lx0
        lda sy,y
        sta ly0
        ldy boneb,x
        lda sx,y
        sta lx1
        lda sy,y
        sta ly1
        jsr line
        dec i
        bpl -
prof2   ; --- Gelenke ---
        lda #NJ-1
        sta i
        ldy back
        clc
        adc jbase,y
        sta jo
-       lda i
        cmp cfg_weg             ; Bones+: ohne Beckenmitte
        beq ++
        jsr joint
++      dec jo
        dec i
        bmi +
        bne -
        lda cfg_head            ; Gelenk 0 = Kopf: Punkt oder Sprite
        beq -
+       lda sx
        sta hx
        lda sy
        and hym
        sta hy
        ldy back
        lda segn
        sta segcnt,y

prof3   jsr zeilen
        jsr spiegel
        ; --- umschalten ---
        lda back
        eor #1
        sta back
        lda #1
        sta flipreq
-       lda flipreq
        bne -
frames_done
        jmp main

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
        ; faellt durch: Stufen des ersten Schritts holen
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
        jmp rewind              ; Ende: von vorn
+
        ldy #NC-1
-       ldx lvl,y
        lda base,y
        clc
        adc cfg_step,x
        sta base,y
        dey
        bpl -
        jmp fetch

; ============================================================
;  Alte Figur im Puffer punktgenau loeschen
; ============================================================
clearbuf
        ldy back
        ldx jbase,y
        lda #NJ
        sta cnt
cljnt   lda jph,x
        beq +
        sta p0+1
        sta p1+1
        lda jpl,x
        sta p0
        clc
        adc #64
        sta p1
        bcc ++
        inc p1+1
++      ldy jpy,x
        lda #0
        sta jph,x
        !for .n, 0, 6 {
        sta (p0),y
        sta (p1),y
        !if .n < 6 { iny }
        }
+       inx
        dec cnt
        bne cljnt
        ldy back
        ldx segbase,y
        stx segn
        txa
        clc
        adc #127
        sta seglim
        lda segcnt,y
        sta cnt
        cpx cnt
        beq clrts
        lda #>clrun
        sta vec+1
clseg   lda segl,x
        sta p0
        lda segh,x
        sta p0+1
        lda sege,x
        sec
        sbc segs,x              ; Anzahl Zeilen 1-64
        tay
        lda cltab,y
        sta vec
        ldy sege,x
        dey
clsw    lda #0
        jmp (vec)
clrts   rts
; Fassung fuer freie Zeilen: nur gerade (bcc) oder ungerade (bcs) Zeilen
clsc    tya
        lsr
clpb    bcc +
        dey
+       lda #0
        jmp (vec)
; Beim Start: das Loeschen auf jede zweite Zeile umstellen
scan    ldx #0
-       lda #$91                ; 32-mal sta (p0),y / dey / dey
        sta clend-128,x
        lda #p0
        sta clend-127,x
        lda #$88
        sta clend-126,x
        sta clend-125,x
        inx
        inx
        inx
        inx
        bpl -
        ldx #0                  ; Einsprung fuer 0 bis 64 Zeilen
        lda #<clend
-       sta cltab,x
        inx
        sec
        sbc #4
        sta cltab,x
        inx
        cpx #64
        bcc -
        sta cltab,x
        lda #$4c                ; jmp clsc
        sta clsw
        lda #<clsc
        sta clsw+1
        lda #>clsc
        sta clsw+2
        lda #$fe                ; Kopf nur auf geraden Zeilen
        sta hym
        sta sgm+1
        lda #$29                ; and
        sta sgm
        lda #$88                ; dey
        sta sgn
        rts
hym     !byte 255
; Nach dem Zeichnen: ungerade Zeilen der neuen Figur wieder frei machen.
; Die geraden loescht clearbuf erst vor dem naechsten Bild
zeilen  lda cfg_scan
        bne +
        rts
+       lda #$b0
        sta clpb
        ldy back
        ldx jbase,y
        lda #NJ
        sta cnt
ze1     lda jph,x
        beq ++
        sta p0+1
        sta p1+1
        lda jpl,x
        sta p0
        clc
        adc #64
        sta p1
        bcc +
        inc p1+1
+       lda jpy,x
        ora #1
        tay
        lda #0                  ; leere Zeile
        !for .n, 0, 3 {
        sta (p0),y
        sta (p1),y
        !if .n < 3 {
        iny
        iny
        }
        }
++      inx
        dec cnt
        bne ze1
        ldy back
        ldx segbase,y
        lda segcnt,y
        sta cnt
        cpx cnt
        beq +
        lda #>clrun
        sta vec+1
        jsr clseg
+       lda #$90
        sta clpb
        rts
!align 255,0
clrun   !for .n, 1, 64 {
        sta (p0),y
        dey
        }
clend   inx
        cpx cnt
        beq +
        jmp clseg
+       rts
cltab   !for .n, 0, 64 { !byte <(clend-3*.n) }

; Eintrag in die Loeschliste: p0 bzw. p1, Zeilen ys..Y-1
; X bleibt, Carry danach 0
rec1    stx tx
        ldx segn
        lda p1
        sta segl,x
        lda p1+1
        sta segh,x
        lda ys1
        jmp +
rec0    stx tx
        ldx segn
        lda p0
        sta segl,x
        lda p0+1
        sta segh,x
        lda ys0
+       sta segs,x
        tya
        sta sege,x
        inx
        cpx seglim
        bcs +
        stx segn
+       ldx tx
        clc
        rts

; ============================================================
;  Zeiger setzen: A = x (linke Kante), Y = Zeile
;  -> p0, p1 = p0+64, pc_ , X = Bit 0-7
; ============================================================
setptr  sta sub
        lsr
        lsr
        lsr
        tax
        lda flag,y
        and #3
        tay
        lda collo,x
        sta pc_
        clc
        adc toflo,y
        sta p0
        lda colhi,x
        sta pc_+1
        adc tofhi,y
        sta p0+1
        lda p0
        clc
        adc #64
        sta p1
        lda p0+1
        adc #0
        sta p1+1
        lda sub
        and #7
        tax
        rts

; ============================================================
;  Dicke Linie lx0/ly0 - lx1/ly1
; ============================================================
line    lda ly1
        cmp ly0
        bcs +
        ldx ly0                 ; so tauschen, dass y waechst
        sta ly0
        stx ly1
        lda lx0
        ldx lx1
        stx lx0
        sta lx1
+       lda ly1
        sec
        sbc ly0
        sta dy
        ldy #0                  ; Richtung: 0 rechts, 16 links
        lda lx1
        sec
        sbc lx0
        bcs +
        eor #$ff
        adc #1
        ldy #16
+       sta dx
        cmp dy
        beq steep
        bcc steep
        lsr
        adc #0
        cmp dy
        bcc wide
        beq wide
        jmp shallow

wide    tya
        ora #32
        tay
        lda lx0
        sec
        sbc #2
        jmp +
steep   lda lx0
        sec
        sbc #1
+       sty tmp
        ldy ly0
        jsr setptr
        txa
        asl
        ora tmp
        tax
        ldy ly0
        lda ly1                 ; bleibt die Linie im selben Drittel?
        eor ly0
        and #$c0
        bne +
        lda dy
        beq +
        ; schnelle Fassung: das Ende faellt genau auf den letzten x-Schritt
        lda jtabf,x
        sta vec
        lda jtabf+1,x
        sta vec+1
        ldx dy
        dex
        lda dx
        bne lf
        lda #1
        sta dx
lf      sta stp
        iny                     ; oberste Zeile deckt der Gelenkpunkt
        sty ys0
        sty ys1
        sec
        jmp (vec)
+       lda jtab,x
        sta vec
        lda jtab+1,x
        sta vec+1
        lda ly1
        clc
        adc #1
        sta yfin
        sty ys0
        sty ys1
        jsr setye
        lda dy
        lsr
        tax
        lda dx
        bne +
        ldx dy                  ; senkrecht: nie einen Schritt
        lda #1
+       sec
        sbc #1
        sta dxm1
        jmp (vec)

; ye = min(yfin, naechste Drittelgrenze)
setye   tya
        ora #63
        clc
        adc #1
        cmp yfin
        bcc +
        lda yfin
+       sta ye
        rts

; Segmentende: fertig oder ins naechste Drittel
nextsg2 jsr rec1                ; auch die rechte Spalte war belegt
nextseg jsr rec0
        cpy yfin
        bne +
        pla
        pla
        rts
+       lda p0
        clc
        adc #$c0
        sta p0
        lda p0+1
        adc #$07
        sta p0+1
        lda p1
        clc
        adc #$c0
        sta p1
        lda p1+1
        adc #$07
        sta p1+1
        sty ys0
        sty ys1
        jsr setye
        clc
        rts

; Spaltenwechsel; A bleibt erhalten, Carry ist und bleibt 0
!macro colright {
        sta tmp
        jsr rec0
        lda ys1
        sta ys0
        lda p1+1
        sta p0+1
        lda p1
        sta p0
        adc #64
        sta p1
        bcc +
        inc p1+1
        clc
+       lda tmp
}
!macro colleft {
        sta tmp
        lda ys0
        sta ys1
        sty ys0
        lda p0+1
        sta p1+1
        lda p0
        sta p1
        sec
        sbc #64
        sta p0
        bcs +
        dec p0+1
+       clc
        lda tmp
}
; Ragt der Strich ins naechste Byte, beginnt/endet dort ein Eintrag
!macro spill .g, .left, .a, .b {
        !if .left {
          !if .a >= .g { !if .b < .g {
          sta tmp
          jsr rec1
          lda tmp
          } }
        } else {
          !if .a < .g { !if .b >= .g { sty ys1 } }
        }
}

; Ein Zustand je Bitposition: Masken stehen fest im Code.
; X = Fehlerwert, Y = Zeile
!macro st .w, .left, .k, .tab {
        !if .w { .bits = $f8 } else { .bits = $e0 }
        !if .w { .g = 4 } else { .g = 6 }
        .mr = (.bits << (8-.k)) & 255
.plot   lda (p0),y
        ora #.bits >> .k
        sta (p0),y
        !if .mr {
        lda (p1),y
        ora #.mr
        sta (p1),y
        }
        iny
        cpy ye
        bne +
        !if .mr { jsr nextsg2 } else { jsr nextseg }
+       txa
        sbc dxm1                ; Carry ist 0, also - dx
        bcc .step
        tax
        bcs .plot               ; immer
.step
        !if .left {
          .n1 = (.k+7)&7
          .n2 = (.k+6)&7
          !if .k = 0 { +colleft } else { +spill .g,1,.k,.n1 }
        } else {
          .n1 = (.k+1)&7
          .n2 = (.k+2)&7
          !if .k = 7 { +colright } else { +spill .g,0,.k,.n1 }
        }
        adc dy
        !if .w {
        bcs .one
        !if .left {
          !if .k = 1 { +colleft } else { +spill .g,1,.n1,.n2 }
        } else {
          !if .k = 6 { +colright } else { +spill .g,0,.n1,.n2 }
        }
        adc dy
        tax
        jmp (.tab+.n2*2)
.one
        }
        tax
        !if .n1 = (7*.left) { jmp (.tab+.n1*2) }  ; sonst direkt weiter
}

; Schnelle Fassung ohne Zeilenvergleich; dx-ter Schritt = Ende
!macro sf .w, .left, .k, .tab {
        !if .w { .bits = $f8 } else { .bits = $e0 }
        !if .w { .g = 4 } else { .g = 6 }
        .mr = (.bits << (8-.k)) & 255
.plot   lda (p0),y
        ora #.bits >> .k
        sta (p0),y
        !if .mr {
        lda (p1),y
        ora #.mr
        sta (p1),y
        }
        iny
        txa
        sbc dx                  ; Carry ist 1
        bcc .step
        tax
        bcs .plot               ; immer
.step
        dec stp
        bne +
        !if .mr { jsr rec1 }
        jmp rec0
+       !if .left {
          .n1 = (.k+7)&7
          .n2 = (.k+6)&7
          !if .k = 0 { +colleft } else { +spill .g,1,.k,.n1 }
        } else {
          .n1 = (.k+1)&7
          .n2 = (.k+2)&7
          !if .k = 7 { +colright } else { +spill .g,0,.k,.n1 }
        }
        adc dy
        !if .w {
        bcs .one
        dec stp
        bne +
        !if .n1 >= .g { jsr rec1 }
        jmp rec0
+
        !if .left {
          !if .k = 1 { +colleft } else { +spill .g,1,.n1,.n2 }
        } else {
          !if .k = 6 { +colright } else { +spill .g,0,.n1,.n2 }
        }
        adc dy
        tax
        jmp (.tab+.n2*2)
.one
        }
        tax
        !if .n1 = (7*.left) { jmp (.tab+.n1*2) } else { jmp .weiter }
.weiter
}

!align 255,0
jtab    !word nr0,nr1,nr2,nr3,nr4,nr5,nr6,nr7
        !word nl0,nl1,nl2,nl3,nl4,nl5,nl6,nl7
        !word wr0,wr1,wr2,wr3,wr4,wr5,wr6,wr7
        !word wl0,wl1,wl2,wl3,wl4,wl5,wl6,wl7

jtabf   !word fnr0,fnr1,fnr2,fnr3,fnr4,fnr5,fnr6,fnr7
        !word fnl0,fnl1,fnl2,fnl3,fnl4,fnl5,fnl6,fnl7
        !word fwr0,fwr1,fwr2,fwr3,fwr4,fwr5,fwr6,fwr7
        !word fwl0,fwl1,fwl2,fwl3,fwl4,fwl5,fwl6,fwl7
nr0     +st 0,0,0,jtab
nr1     +st 0,0,1,jtab
nr2     +st 0,0,2,jtab
nr3     +st 0,0,3,jtab
nr4     +st 0,0,4,jtab
nr5     +st 0,0,5,jtab
nr6     +st 0,0,6,jtab
nr7     +st 0,0,7,jtab
nl7     +st 0,1,7,jtab+16
nl6     +st 0,1,6,jtab+16
nl5     +st 0,1,5,jtab+16
nl4     +st 0,1,4,jtab+16
nl3     +st 0,1,3,jtab+16
nl2     +st 0,1,2,jtab+16
nl1     +st 0,1,1,jtab+16
nl0     +st 0,1,0,jtab+16
wr0     +st 1,0,0,jtab+32
wr1     +st 1,0,1,jtab+32
wr2     +st 1,0,2,jtab+32
wr3     +st 1,0,3,jtab+32
wr4     +st 1,0,4,jtab+32
wr5     +st 1,0,5,jtab+32
wr6     +st 1,0,6,jtab+32
wr7     +st 1,0,7,jtab+32
wl7     +st 1,1,7,jtab+48
wl6     +st 1,1,6,jtab+48
wl5     +st 1,1,5,jtab+48
wl4     +st 1,1,4,jtab+48
wl3     +st 1,1,3,jtab+48
wl2     +st 1,1,2,jtab+48
wl1     +st 1,1,1,jtab+48
wl0     +st 1,1,0,jtab+48

fnr0     +sf 0,0,0,jtabf
fnr1     +sf 0,0,1,jtabf
fnr2     +sf 0,0,2,jtabf
fnr3     +sf 0,0,3,jtabf
fnr4     +sf 0,0,4,jtabf
fnr5     +sf 0,0,5,jtabf
fnr6     +sf 0,0,6,jtabf
fnr7     +sf 0,0,7,jtabf
fnl7     +sf 0,1,7,jtabf+16
fnl6     +sf 0,1,6,jtabf+16
fnl5     +sf 0,1,5,jtabf+16
fnl4     +sf 0,1,4,jtabf+16
fnl3     +sf 0,1,3,jtabf+16
fnl2     +sf 0,1,2,jtabf+16
fnl1     +sf 0,1,1,jtabf+16
fnl0     +sf 0,1,0,jtabf+16
fwr0     +sf 1,0,0,jtabf+32
fwr1     +sf 1,0,1,jtabf+32
fwr2     +sf 1,0,2,jtabf+32
fwr3     +sf 1,0,3,jtabf+32
fwr4     +sf 1,0,4,jtabf+32
fwr5     +sf 1,0,5,jtabf+32
fwr6     +sf 1,0,6,jtabf+32
fwr7     +sf 1,0,7,jtabf+32
fwl7     +sf 1,1,7,jtabf+48
fwl6     +sf 1,1,6,jtabf+48
fwl5     +sf 1,1,5,jtabf+48
fwl4     +sf 1,1,4,jtabf+48
fwl3     +sf 1,1,3,jtabf+48
fwl2     +sf 1,1,2,jtabf+48
fwl1     +sf 1,1,1,jtabf+48
fwl0     +sf 1,1,0,jtabf+48

; ------------------------------------------------------------
;  flache Linie: 3 Zeilen hoch, Pixel werden je Byte gesammelt
; ------------------------------------------------------------
shallow ldx #$e6                ; INC zp
        cpy #0
        beq +
        lda lx1                 ; von links nach rechts laufen
        sta lx0
        lda ly1
        sta ly0
        ldx #$c6                ; DEC zp
+       stx shdir
        lda dx
        clc
        adc #1
        sta cnt
        ldy ly0
        sty yc
        sty ys0
        lda lx0
        jsr setptr
        lda lmtab,x
        sta lmask
        txa
        asl
        tax
        lda shtab,x
        sta vec
        lda shtab+1,x
        sta vec+1
        lda dx
        lsr
        tax
        sec
        jmp (vec)

; Spalte abgeschlossen: Zeilen ys0..yc (+/-1) in die Liste
shrec   ldy yc
        cpy ys0
        bcs +
        lda ys0
        sty ys0
        tay
+       dec ys0
        iny
        iny
        jsr rec0
        lda yc
        sta ys0
        rts

; A = Maske bis zum aktuellen Bit
flush   and lmask
        sta m
        ldy yc
        lda flag,y
        bmi slowfl
        dey
        lda (p0),y
        ora m
        sta (p0),y
        iny
        lda (p0),y
        ora m
        sta (p0),y
        iny
        lda (p0),y
        ora m
        sta (p0),y
        rts
slowfl  stx tmp
        dey
        ldx #3
-       tya
        pha
        lda flag,y
        and #3
        tay
        lda pc_
        clc
        adc toflo,y
        sta pt
        lda pc_+1
        adc tofhi,y
        sta pt+1
        pla
        tay
        lda (pt),y
        ora m
        sta (pt),y
        stx tx
        ldx segn
        lda pt
        sta segl,x
        lda pt+1
        sta segh,x
        tya
        sta segs,x
        iny
        tya
        sta sege,x
        inx
        cpx seglim
        bcs +
        stx segn
+       ldx tx
        dex
        bne -
        ldx tmp
        rts

stepy
shdir   inc yc
        ldy yc
        lda flag,y
        bpl +
        pha
        jsr shrec
        pla
        and #3
        tay
        lda pc_
        clc
        adc toflo,y
        sta p0
        lda pc_+1
        adc tofhi,y
        sta p0+1
+       rts

shcol   jsr shrec
        lda #$ff
        sta lmask
        lda pc_
        clc
        adc #64
        sta pc_
        bcc +
        inc pc_+1
        clc
+       lda p0
        adc #64
        sta p0
        bcc +
        inc p0+1
+       rts

!macro sh .k {
        dec cnt
        bne +
        lda #($ff << (7-.k)) & 255
        jsr flush
        jmp shrec
+       txa
        sec
        sbc dy
        bcc .s
        tax
        !if .k = 7 {
        lda #$ff
        jsr flush
        jsr shcol
        jmp sh0
        } else {
        jmp .nx
        }
.s      adc dx
        tax
        lda #($ff << (7-.k)) & 255
        jsr flush
        jsr stepy
        !if .k = 7 {
        jsr shcol
        jmp sh0
        } else {
        lda #$ff >> (.k+1)
        sta lmask
        }
.nx
}
sh0     +sh 0
sh1     +sh 1
sh2     +sh 2
sh3     +sh 3
sh4     +sh 4
sh5     +sh 5
sh6     +sh 6
sh7     +sh 7
shtab   !word sh0,sh1,sh2,sh3,sh4,sh5,sh6,sh7
lmtab   !byte $ff,$7f,$3f,$1f,$0f,$07,$03,$01

; ============================================================
;  Gelenk i als Punkt mit 7 Pixel Durchmesser
; ============================================================
joint   ldx i
        lda sy,x
        sec
        sbc #3
        sta yc
        tay
        lda sx,x
        sec
        sbc #3
        jsr setptr

        lda yc
        and #63
        cmp #58
        bcc +
        jmp jslow
+       ldy jo
        lda p0
        sta jpl,y
        lda p0+1
        sta jph,y
        lda yc
        sta jpy,y
        tay
        !for .r, 0, 6 {
        lda (p0),y
        ora jl+.r*JS,x
        sta (p0),y
        !if .r < 6 { iny }
        }
        lda jr+3*JS,x           ; ragt der Punkt ins naechste Byte?
        bne +
        rts
+       !for .r, 6, 0 {
        lda (p1),y
        ora jr+.r*JS,x
        sta (p1),y
        !if .r > 0 { dey }
        }
        rts
jslow   lda #7
        sta rowi
        stx tmp
        ldy yc
        sty ys0
        sty ys1
-       ldx tmp
        lda (p0),y
        ora jl,x
        sta (p0),y
        lda (p1),y
        ora jr,x
        sta (p1),y
        txa
        clc
        adc #JS
        sta tmp
        iny
        cpy #64
        beq +
        cpy #128
        bne ++
+       lda #255                ; nur Zeiger weiter
        sta yfin
        jsr nextsg2
++      dec rowi
        bne -
        jsr rec1
        jmp rec0

!macro jrow .a, .b, .right {
        !for .s, 0, 7 {
        !if .right { !byte (.a << (8-.s)) & 255 } else { !byte .a >> .s }
        }
        
}
jl      +jrow $38,$00,0
        +jrow $7c,$38,0
        +jrow $fe,$7c,0
        +jrow $fe,$7c,0
        +jrow $fe,$7c,0
        +jrow $7c,$38,0
        +jrow $38,$00,0
jr      +jrow $38,$00,1
        +jrow $7c,$38,1
        +jrow $fe,$7c,1
        +jrow $fe,$7c,1
        +jrow $fe,$7c,1
        +jrow $7c,$38,1
        +jrow $38,$00,1

; ============================================================
;  3D: Drehung um die Hochachse + Perspektive
; ============================================================


; ============================================================
;  Interrupts
; ============================================================
; Nach dem Umschalten: Kopf-Sprite mitziehen
flipdone
        lda flipreq
        beq +
        lda #0
        sta flipreq
        jsr kopfpos
        lda kx0
        sta $d000
        lda kx1
        sta $d002
        lda kxm
        sta $d010
        lda hy
        clc
        adc #48
        sta $d001
        sta $d003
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
; Ein fertiger Puffer wird schon am naechsten Split gezeigt.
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
irq1    +split d018b, irq2, 186, 122
irq2    +split d018c, irq0, 254, 186
irq3    +split d018a, irq1, 122, 0          ; oberer Rand: weitere Gelegenheit

; ============================================================
;  Tabellen
; ============================================================
bufhi   !byte $d0,$e8
jbase   !byte 0,NJ
segbase !byte 0,128
d018a   !byte $34,$3a
d018b   !byte $36,$3c
d018c   !byte $38,$3e
collo   !for .n, 0, 31 { !byte (.n & 3)*64 }
colhi   !for .n, 0, 31 { !byte .n >> 2 }
; Gelenke: 0 head 1 thorax 2 lclavicle 3 rclavicle 4 lhumerus 5 rhumerus
;          6 lhand 7 rhand 8 root 9 lhipjoint 10 rhipjoint 11 lfemur
;          12 rfemur 13 ltibia 14 rtibia 15 lfoot 16 rfoot
bonea   !byte 0,1,1,2,3,4,5,1,8,8,9,10,11,12,13,14
boneb   !byte 1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16
plusa   !byte 2,3,9             ; Bones+: Ersatz fuer 1-8, 8-9 und 8-10
plusb   !byte 9,10,10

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
; Kopf-Sprites: x der ersten und zweiten Figur, kxm = obere x-Bits
kopfpos lda #0
        sta kxm
        lda #46                 ; Verschiebung der ersten Figur
        ldx x_dbl
        cpx #1
        bne +
        lda #102                ; in der Mitte: 7 Spalten weiter rechts
+       sta kadd
        cpx #2
        bcc ++
        bne +
        lda hx                  ; zweite Figur 120 Pixel weiter rechts
        clc
        adc #166
        jmp kp1
+       lda #45                 ; Spiegelbild: 301 - x
        sec
        sbc hx
kp1     sta kx1
        rol kxm
++      lda hx
        clc
        adc kadd
        sta kx0
        rol kxm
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
;  Ab hier: Einstellungen und Bewegungsdaten (von der App)
; ============================================================
cfg
cfg_color = cfg         ; Farbe der Figur
cfg_k     = cfg+1       ; Bildschirmbilder je Schluesselbild (2-8)
cfg_head  = cfg+4       ; 1 = Kopf als grosser Kreis
cfg_keys  = cfg+5       ; Anzahl Schritte (16 Bit)
cfg_weg   = cfg+7       ; Bones+: 8 = Gelenk ohne Punkt, sonst 255
cfg_step  = cfg+8       ; 16 Bewegungsstufen
cfg_frac  = cfg+24      ; Zwischenstufen: 8 Phasen x 16
headspr   = cfg+152     ; Kopf als Sprite, 63 Bytes
cfg_scan  = cfg+215     ; 1 = jede zweite Zeile bleibt frei
cfg_init  = cfg+216     ; Startpose
;@DATA@
