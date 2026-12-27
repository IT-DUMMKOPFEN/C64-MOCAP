; ============================================================
;  C64-MOCAP PLAYER  -  Bones-Figur auf dem C64
;  Bewegung gepackt (Huffman), SID-Musik im Hintergrund
;  Assembler: ACME      acme -f cbm -o mocap.prg mocap.asm
;
;  Bones-Figur mit 17 Gelenken, Kopf wahlweise als grosser Kreis
;  Join: mehrere Bewegungen nach Ablaufliste, zwei Sprite-Texte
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
;   7. Der Ablauf: Uebergaenge, Texte, Takt
;   8. Die Effekte und ihre Datensaetze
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
;      Davor prueft VORHER, ob ein neuer Eintrag des Ablaufs beginnt,
;      und stellt das Zeichnen um, wenn es noetig ist.
;   e) Erst alle Knochen, dann alle Gelenke werden gezeichnet.
;   f) SPIEGEL macht eine gespiegelte Kopie, wenn die Figur so
;      verdoppelt wird.
;   g) flipreq bittet um den Tausch der Puffer, dann weiter bei a).
;
; ------------------------------------------------------------
;  3. DIE INTERRUPTS EINES BILDES
; ------------------------------------------------------------
;  Jeder Interrupt traegt Zeile und Adresse des naechsten ein.
;   Zeile 254  irq0  Puffer tauschen, neue Effekte (SZENE), Takt
;                    (TAKT), Zeit, Joystick, Musik
;   Zeile  36  irq3  Sprites fuer oberen Text und Koepfe (OBEN)
;   Zeile  63  irqm  Hintergrund unter dem oberen Text, Sprites der
;                    fliegenden Objekte, oberer Text (PEND, TFARB),
;                    Moire (TTAKT)
;   Zeile 121  irq1  Zeichensatz des mittleren Drittels, Lauftext
;                    (LAUF), Lichtorgel (LEDS)
;   Zeile 185  irq2  Zeichensatz des unteren Drittels, fliegende
;                    Objekte (FLIEGEN)
;   Zeile 216  irqt  Sprites fuer den Lauftext
;   Zeile 234  irqu  schwarz hinter dem Lauftext, Tunnel malen (TMALEN)
;   Farbstreifen bringen bis zu sieben weitere Interrupts mit (irqs)
;  Lange Arbeiten (Lauftext, Objekte, Tunnel) laufen im Interrupt,
;  erlauben aber mit CLI wieder andere. So wird keine Zeile mit fester
;  Zeit verpasst.
;  GENAU: Sprites halten die CPU verschieden lange an. Damit $D018
;  trotzdem immer an derselben Stelle wechselt, zaehlt Timer A von
;  CIA 2 im Takt der Rasterzeile mit. GENAU liest ihn und wartet genau
;  die fehlenden Takte ab. EICH startet den Timer einmal am Anfang.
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
;   TXT          1 KB Sprites fuer beide Texte, dahinter 256 Bytes
;                Formen der fliegenden Objekte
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
;  Ablauf und Texte
;   jinit      Texte und Effekte vorbereiten
;   pausz      Bilder einer Pause zaehlen, siehe 7.
;   mstep      ein Schritt eines Uebergangs
;   oben       Sprites am oberen Rand
;   pend       Pendeln des oberen Texts
;   lauf       Lauftext schieben, naechstes Sprite fuellen
;   gput       ein Zeichen in ein Sprite malen
;   bfarb      Farben des Lauftexts
;   tfarb      Farben des oberen Texts
;  Effekte
;   szene      Datensatz eines neuen Eintrags uebernehmen
;   takt       Schlag finden, Puls und Streifen
;   leds       Lichtorgel
;   stimme     Huellkurve einer SID-Stimme mitrechnen
;   regen      Regenbogen-Figur
;   regweg     Figur Zeile fuer Zeile umfaerben
;   strnext    naechster Farbstreifen
;  fliegende Objekte
;   fstart     neuer Flugplan
;   flade      eine Form in ihr Sprite kopieren
;   flieg      alle Objekte bewegen
;   fbeweg     ein Schritt des Flugs
;   fort       Ort, Groesse, Form und Farbe eines Objekts
;   fcos       Entfernung * Cosinus, mit addierten Logarithmen
;  Tunnel und Moire
;   vorher     vor dem Zeichnen: braucht ein Eintrag eine andere Art?
;   umsch      nach dem Zeichnen: Bild zeigen
;   wende      Zeichnen umstellen: Pixel setzen oder ausstanzen
;   fuelle     einen ganzen Puffer fuellen
;   tunan      Tunnel oder Moire einstellen
;   ttakt      ist der naechste Schritt faellig?
;   tmalen     den naechsten Schritt malen
;   tschub     Zeiger im Verlauf weiterruecken
;   tunnel     alle Zellen des Tunnels malen
;   mofarb     Moire-Ringe malen
;   moire      naechstes Moire-Bild berechnen
;
; ------------------------------------------------------------
;  7. DER ABLAUF: UEBERGAENGE, TEXTE, TAKT
; ------------------------------------------------------------
;   j_no         Anzahl der Eintraege
;   j_ord, j_rep welche Bewegung, wie oft
;   j_plo/j_phi  Startpose jeder Bewegung, j_slo/j_shi gepackte Daten,
;                j_klo/j_khi Anzahl der Schritte
;  UEBERGAENGE: Zwischen zwei Bewegungen liegen ein paar zusaetzliche
;  Schritte (Tabelle e_mp, ein Byte je Wechsel, 0 = harter Schnitt). In
;  jedem Schritt geht jede Koordinate einen Teil des Restwegs. Der Teil
;  wird zum Ende hin groesser: 1.7 / (restliche Schritte + 0.7).
;  TAKT: takl/takh ist eine Phase von 16 Bit. In jedem Bild kommt e_tr
;  dazu, ein Ueberlauf ist ein Schlag ("trig"). Mit e_tk = 1 hoert der
;  Player stattdessen auf die Huellkurve der dritten SID-Stimme ($D41C).
;  PAUSE: Feuer haelt die Figur an, die Musik laeuft weiter. PAUSZ
;  zaehlt die Bilder. Nach dem zweiten Druck wartet die Figur, bis die
;  Pause ein Vielfaches der Schlaege lang ist (e_bl = Bilder je Schlag
;  * 256). So tanzt sie wieder im Takt.
;  TEXTE: Die Zeichen werden in Sprites gemalt, jede Zeile doppelt. Fuer
;  laufende Farben sind die Sprites schwarz und die Buchstaben
;  ausgestanzt. Volle Zeichen dahinter zeigen die Farben des Farb-RAMs.
;
; ------------------------------------------------------------
;  8. DIE EFFEKTE UND IHRE DATENSAETZE
; ------------------------------------------------------------
;  Jeder Eintrag des Ablaufs zeigt auf einen Datensatz von 27 Bytes
;  (Tabellen e_xl, e_xh). Gleiche Datensaetze gibt es nur einmal.
;    0  Schalter: 1 Lichtorgel, 2 Puls, 4 fliegende Objekte,
;       8 Regenbogen-Figur, 16 Farbstreifen, 32 Tunnel oder Moire
;    1  Anzahl Farben der Figur, 2 Tempo, 3-4 Adresse
;    5  Tempo der Streifen, 6 Anzahl Farben, 7-8 Adresse
;    9-18 Versatz im Verlauf fuer jeden der zehn Streifen,
;       255 = dieser Streifen bleibt schwarz
;   19-21 Farbe der Figur: Farb-RAM, $D022, $D023
;   22  1 = Figur in der Mitte, 2 = doppelt, 3 = gespiegelt
;   23  Figur (nur Low Poly): Bits 0-2 0 fein, 1 einfacher, 2 39 Polygone,
;       3 31 Polygone, 5 Schatten, 6 Bones, 7 Bones+; Bit 3 jede zweite
;       Zeile frei, Bit 4 halbe Hoehe
;   24-25 Adresse des Flugplans
;   Bei Tunnel und Moire bedeuten diese Bytes etwas anderes:
;    3-4 Malcode, 7-8 Anfang und 9-10 Ende des Verlaufs,
;    11 Farben je Schritt, 12 Bilder je Schritt, 13 0 = Tunnel
;    1 = Moire, 14 1 = rueckwaerts, 15-16 Tempo der beiden
;    Mittelpunkte, 17 Anzahl Tiefen - 1
;
;  FLIEGENDE OBJEKTE: 8 Sprites mit je einem Objekt. Ein Flugplan hat
;  80 Bytes, erst 8 allgemeine, dann 9 Listen mit einem Byte je Sprite:
;    0  0 = Discokugel, 1 = geradeaus, 2 = Kreisbahn
;    1  0 = drehen, 1 = Herzschlag im Takt, 2 = feste Form
;    2  Schalter: 1 am Rand klein, 8 nach innen
;    3  Anzahl Formen, 4-5 ihre Adresse, 6 Zeile der Mitte
;    8  Farbe, dann Ort x (2 Bytes), y, Tempo x (3 Bytes),
;       Tempo y (2 Bytes). Die Tempi gelten fuer vier Bilder.
;  Je Bild bekommen zwei der Sprites ein neues Ziel, vier Bilder weit
;  (fort). Dorthin gleiten alle mit Bruchteilen von Pixeln, so bewegt
;  sich jedes Objekt in jedem Bild gleichmaessig. Geradeaus gibt
;  es nur ganze Pixel je Bild, alles andere wuerde ruckeln. Auf dem
;  Schlag werden Herzen gross und rosa, alles andere blitzt weiss auf.
;
;  TUNNEL: Jede Zelle hat eine Tiefe von 0 bis 12. Ihre Farbe ist
;        Verlauf[Zeiger + Tiefe]
;  Rueckt der Zeiger weiter, fliessen die Farben durch den Tunnel. Die
;  Figur wird "ausgestanzt" gezeichnet: Der Hintergrund besteht aus
;  gesetzten Pixeln mit der Farbe aus dem Farb-RAM, die Figur aus
;  geloeschten Pixeln mit der Farbe aus $D021. WENDE macht dafuer aus
;  allen ORA beim Zeichnen ein AND. Aus der Karte der Tiefen hat die App
;  fertigen Code gemacht: LDA Farbe, STA Zelle, STA Zelle ...
;  MOIRE: Zwei Punkte wandern. Fuer jede Zelle werden die Quadrate der
;  Abstaende zu beiden addiert. Ist Bit 4 der Summe gesetzt, liegt die
;  Zelle auf einem Ring und bekommt ihre Farbe, sonst ist sie schwarz.
;  Beide malen so, dass der Strahl nie ein halb fertiges Bild zeigt.
;
; ------------------------------------------------------------
;  9. WAS MAN LEICHT AENDERN KANN
; ------------------------------------------------------------
;  Im Teil hinter "cfg":
;   Byte 0       Farbe der Figur (0-15)
;   Byte 4       0 = kleiner Kopf wie die anderen Gelenke
;   Byte 1       Bildschirmbilder je Schluesselpose: mehr = langsamer
;  Rahmen und Hintergrund: $D020 und $D021 in "start".
;  Im Teil hinter "ext" oder "j_first":
;   j_tc, j_bc   Farben der Texte (ohne laufende Farben)
;   j_bs         Tempo des Lauftexts in Pixeln
;   j_rep        Wiederholungen je Eintrag
;   e_tr         festes Tempo: 65536 * Schlaege je Sekunde / 50.12
;   e_ts, e_bs   Tempo der Textfarben
;   Datensaetze  Schalter, Tempo und Farben, siehe 8.
;  Farbverlaeufe sind einfache Listen von C64-Farben und duerfen
;  geaendert werden.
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
TXT  = $c6c0       ; Sprites fuer die Texte, 1 KB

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
        jsr eich
        jsr wsuch
        jsr jinit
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

        jsr vorher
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
        jsr umsch
-       lda flipreq
        bne -
frames_done
        jmp main

; ============================================================
;  Bewegungsdaten
; ============================================================
; Eine Bewegung ist zu Ende: die naechste bestimmen und dorthin uebergehen
rewind  dec jrep                ; diese Bewegung noch einmal?
        bne jagain
        inc jpos                ; sonst weiter in der Ablaufliste
        lda jpos
        cmp j_no
        bcc +
        lda #255
        sta jinst
        lda e_mr                ; Rest bis zum Schlag
        sta warte
        lda #0                  ; am Ende von vorn
        sta jpos
+       tax
        lda j_rep,x
        sta jrep
        lda j_ord,x
        sta jclip
        inx                     ; Effekte dieses Eintrags beim naechsten Bild
        stx swnext
jagain  ldx jinst               ; Laenge des Uebergangs aus der Tabelle
        inx
        cpx e_mn
        bcc +
        dex
+       stx jinst
        lda e_mp
        sta jm1+1
        lda e_mp+1
        sta jm1+2
        ldy jclip
        lda j_plo,y             ; Startpose der neuen Bewegung
        sta jpose+1
        sta jz1+1
        lda j_phi,y
        sta jpose+2
        sta jz1+2
        lda jerst               ; ganz am Anfang ohne Uebergang
        bne jerst1
jm1     lda $ffff,x
        beq jload
        sta jmorph
        jmp mstep
jerst1  lda #0
        sta jerst
; Startpose uebernehmen und mit dem Auspacken beginnen
jload   ldx jclip
        lda j_slo,x             ; ihre gepackten Daten
        sta str
        lda j_shi,x
        sta str+1
        lda j_klo,x             ; ihre Laenge
        sta keys
        lda j_khi,x
        sta keys+1
        ldy #0
jpose   lda $ffff,y
        sta base,y
        lda #0                  ; Vorgeschichte loeschen
        sta lvl,y
        iny
        cpy x_nc
        bne jpose
        lda #$80
        sta bitb
        jmp fetch
; Uebergang: fuer jede Koordinate die Stufe waehlen, die am besten zum Rest passt
mstep   ldy jmorph
        lda mgew,y              ; Anteil am Restweg, zum Ende hin langsamer
        sta mw
        lda e_ml
        sta jl1+1
        lda e_ml+1
        sta jl1+2
        ldy #0
mloop
jz1     lda $ffff,y             ; Weg bis zur neuen Startpose
        sec
        sbc base,y
        ldx #0
        bcs +
        eor #$ff
        adc #1
        ldx #32                 ; zweite Haelfte der Tabelle: rueckwaerts
+       stx mvz
        lsr                     ; Weg * Anteil / 256
        sta mt
        lda #0
        ldx #8
-       bcc +
        clc
        adc mw
+       ror
        ror mt
        dex
        bne -
        asl mt
        adc #0
        cmp #32
        bcc +
        lda #31
+       ora mvz
        tax
jl1     lda $ffff,x
        sta lvl,y
        iny
        cpy x_nc
        bne mloop
        rts
; Schritt ausfuehren
jadd    ldy x_nc
        dey
-       ldx lvl,y
        lda base,y
        clc
        adc cfg_step,x
        sta base,y
        dey
        cpy #255
        bne -
        rts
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
nextkey lda jmorph
        beq +
        jsr jadd
        dec jmorph
        bne mstep2
        jmp jload
mstep2  jmp mstep
+
lda keys
        bne +
        dec keys+1
+       dec keys
        lda keys
        ora keys+1
        bne +
        jsr jadd                ; noch bis zur letzten Pose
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
        lda leer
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
clsw    lda leer
        jmp (vec)
clrts   rts
; Fassung fuer freie Zeilen: nur gerade (bcc) oder ungerade (bcs) Zeilen
clsc    tya
        lsr
clpb    bcc +
        dey
+       lda leer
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
        lda leer                ; leere Zeile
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
WVON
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
inv1    eor #0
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
inv2    eor #0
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
WBIS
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
        beq fd9
        lda #0
        sta flipreq
        jsr kopfpos
        lda kx0
        sta t_kx
        sta $d000
        lda hy
        clc
        adc #48
        sta t_ky
        sta $d001
        ldx j_first
        cpx #2                  ; doppelte Figur: zweiter Kopf in Sprite 1
        bne +
        sta t_ky+1
        sta $d003
        lda kx1
        sta t_kx+1
        sta $d002
        lda #1                  ; zweiter Kopf nur bei zwei Figuren
        ldx x_dbl
        cpx #2
        bcc ++
        lda #3
++      sta j_hm
+       lda kxm
        sta t_km
        ora zmsb
        sta $d010
fd9     rts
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
        lda umreq               ; Bild, Farben und Effekte zugleich umschalten
        beq +
        lda swnext
        sta swreq
        lda #1
        sta flipreq
        lda #0
        sta swnext
        sta umreq
+
        lda shown
        eor flipreq
        sta shown
        tax
        lda d018a,x
        sta $d018
        jsr flipdone
        lda #36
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
        beq +
        jsr pausz
        jmp ++
+
        lda warte               ; die erste Bewegung beginnt auf dem Schlag
        beq +
        dec warte
        bne ++
        beq ++
+       inc ticks
++
        ; Joystick Port 2
        lda $dc00
        sta joy
        and #$10
        bne nofire
        lda firel
        bne fdone
        inc firel

        lda paused              ; 0 = laeuft, 1 = Pause, 2 = gleich weiter
        beq +
        eor #3
        sta paused
        jmp fdone
+       inc paused

        jmp fdone
nofire  lda #0
        sta firel
fdone   jsr takt
        lda #1                  ; hier ist Platz fuer die Musik
        sta sidhier
        jsr sidslot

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
        ldx schnell
        bne +
        ldx #.wait-1            ; normale CPU: auf den Takt genau am Zeilenende
        jsr genau
        jmp ++
+       ldx #.wait              ; schnelle CPU: warten, bis die Zeile fertig ist
-       cpx $d012
        bcs -
}
        sta $d018
++
!if .wait = 122 {
        lda sc3
spl1    sta $d021
}
!if .wait = 186 {
        lda sc7
spl2    sta $d021
}
        jsr flipdone
        lda #.line
        sta $d012
        lda #<.next
        sta $fffe
        lda #>.next
        sta $ffff
        lsr $d019
!if .wait = 122 {
        jsr str4
        cli
        jsr lauf
        jsr leds
        sei
}
!if .wait = 186 {
        jsr str8
        cli
        jsr bfarb
        tya
        pha
        jsr fliegen
        pla
        tay
        sei
}
!if .wait = 0 { jsr oben }
        jsr sidslot
.weg    pla
        sta $01
        pla
        tax
        pla
        rti
}
irq1    +split d018b, irq2, 185, 122
irq2    +split d018c, irqt, 216, 186
irq3    +split d018a, irqm, 63, 0          ; oberer Rand: weitere Gelegenheit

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
        cmp #64                 ; einmal je Bild: nur im Interrupt 254 spielen,
        bne +                   ; dann stoert die Musik die anderen nicht
        lda sidhier
        beq sidrts
        lda #0
        sta sidhier
        lda #192
        sta sidacc
        lda x_rate
+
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
sidhier !byte 0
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
mb4     lda leer                ; leere Spalte
        and #1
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
;  Ablauf und Texte (Join)
;  Oben ein kurzer Text aus Sprites, der hin und her pendelt,
;  unten ein endloser Lauftext aus 8 breiten Sprites.
;  Die Sprites werden je Bild zweimal benutzt: oben Text und
;  Koepfe, ab Zeile 216 der Lauftext.
; ============================================================
jinit   lda #255
        sta jpos
        lda #1
        sta jrep
        lda #$35
        sta $01
        lda #0
        sta $d017
        sta $d01b
        sta $d01c
        lda #$34
        sta $01
        jsr einr
        lda j_tn
        ora j_bo
        ora e_sm
        bne +                   ; ohne Texte liegen dort Bewegungsdaten
        rts
+       lda #0
        tax
-       sta TXT,x
        sta TXT+$100,x
        sta TXT+$200,x
        sta TXT+$300,x
        sta TXT+$400,x
        inx
        bne -
        lda j_txt
        sta sct+1
        lda j_txt+1
        sta sct+2
        ; Lauftext: 8 leere Sprites (mit laufenden Farben: ganz gefuellt)
        lda e_bi
        sta gxor+1
        lda j_bo
        beq +
        lda #15
        sta t_jb
--      lda #2
        sta t_jc
-       lda #0
        jsr gput
        dec t_jc
        bpl -
        dec t_jb
        lda t_jb
        cmp #8
        bcs --
+       ; oberen Text einmal in seine Sprites zeichnen
        lda e_ti
        sta gxor+1
        lda #0
        sta t_jb
        sta t_jn
--      lda t_jb
        cmp j_tn
        beq jrts
        lda #0
        sta t_jc
-       ldx t_jn
        lda j_top,x
        jsr gput
        inc t_jn
        inc t_jc
        lda t_jc
        cmp #3
        bne -
        inc t_jb
        bne --
jrts    lda e_bi                ; ab jetzt zeichnet nur noch der Lauftext
        sta gxor+1
        rts

; Zeichen A in Sprite t_jb, Spalte t_jc zeichnen, jede Zeile doppelt
gput    sta gs+1
        lda #0
        sta gs+2
        asl gs+1
        rol gs+2
        asl gs+1
        rol gs+2
        asl gs+1
        rol gs+2
        lda gs+1
        clc
        adc j_font
        sta gs+1
        lda gs+2
        adc j_font+1
        sta gs+2
        lda t_jb
        and #3
        tax
        lda t_jb
        lsr
        lsr
        sta gd+2
        lda j64,x
        clc
        adc t_jc
        adc #<TXT
        sta gd+1
        lda gd+2
        adc #>TXT
        sta gd+2
        lda gd+1
        clc
        adc #3
        sta ge+1
        lda gd+2
        adc #0
        sta ge+2
        ldx #0
        ldy #0
gs      lda $ffff,y
gxor    eor #0
gd      sta $ffff,x
ge      sta $ffff,x
        txa
        clc
        adc #6
        tax
        iny
        cpy #8
        bne gs
        rts

; Naechste drei Zeichen des Lauftexts in Sprite A
scload  clc
        adc #8
        sta t_jb
        lda #0
        sta t_jc
-       jsr sct
        jsr gput
        inc t_jc
        lda t_jc
        cmp #3
        bne -
        rts
sct     lda $ffff
        cmp #255                ; Textende: von vorn
        bne +
        lda j_txt
        sta sct+1
        lda j_txt+1
        sta sct+2
        jmp sct
+       inc sct+1
        bne +
        inc sct+2
+       rts

; Lauftext einen Schritt weiter, Positionen fuer dieses Bild
lauf    lda j_bo
        bne +
        rts
+       tya
        pha
        lda scoff
        clc
        adc j_bs
        cmp #48
        bcc +
        sbc #48
        sta scoff
        lda scst                ; links hinaus: rechts neu fuellen
        jsr scload
        ldx scst
        inx
        txa
        and #7
        sta scst
        lda scoff
+       sta scoff
        lda #72
        sec
        sbc scoff
        sta t_jl
        lda #0
        sta t_jh
        sta bmsb
        ldy #7
        ldx scst
-       inx
        txa
        and #7
        tax
        lda t_jl
        sta t_bx,x
        lda t_jh
        beq +
        lda bmsb
        ora jbit,x
        sta bmsb
+       lda t_jl
        clc
        adc #48
        sta t_jl
        bcc +
        inc t_jh
+       dey
        bne -
        ldx scst                ; das linke Sprite steckt halb im Rand
        lda #24
        sec
        sbc scoff
        bcs +
        ldy ntsc                ; PAL zaehlt x nur bis 503
        bne ++
        sbc #7
++      tay
        lda bmsb
        ora jbit,x
        sta bmsb
        tya
+       sta t_bx,x
        pla
        tay
        rts

; Oberer Text: naechste Stelle der Pendelbewegung (Tabelle von der App)
pend    lda j_tn
        beq pendx
        ldx tidx
        lda tdir
        bne +
        inx
        cpx j_sn
        bcc ++
        dex
        inc tdir
        bne ++
+       dex
        cpx #255
        bne ++
        inx
        dec tdir
++      stx tidx
        lda j_sw,x
        sta t_jl
        lda #0
        cpx j_sh
        bcc +
        lda #1
+       sta t_jh
        lda t_jl
        sta tpl
        lda t_jh
        sta tph
        lda #0
        sta tmsb
        ldy j_tn
        ldx j_first
-       lda t_jl
        sta txs_,x
        lda t_jh
        beq +
        lda tmsb
        ora jbit,x
        sta tmsb
+       lda t_jl
        clc
        adc j_tw
        sta t_jl
        bcc +
        inc t_jh
+       inx
        dey
        bne -
pendx   rts

; Oberer Rand: Sprites fuer den oberen Text und die Koepfe einstellen
oben    tya
        pha
        lda j_tn
        beq ob2
        ldx #7
-       txa
        asl
        tay
        lda txs_,x
        sta $d000,y
        lda #50
        sta $d001,y
        txa
        sec
        sbc j_first
        clc
        adc #(TXT & $3fff)/64
        sta SCREEN+$3f8,x
        lda tcol
        sta $d027,x
        lda schnell
        beq +
        jsr farb
+       dex
        bmi ob2
        cpx j_first
        bcs -
ob2
        lda #0
        sta $d01b
        lda tmsb
        sta zmsb
        ora t_km
        sta $d010
        lda j_tx
        sta $d01d
        lda j_tm
        ora j_hm
        sta $d015
        ldx j_first             ; Koepfe: Sprites 0 bis j_first-1
        beq +++
-       dex
        txa
        asl
        tay
        lda t_kx,x
        sta $d000,y
        lda t_ky,x
        sta $d001,y
        lda #(SPR & $3fff)/64
        sta SCREEN+$3f8,x
        lda e_fl                ; Regenbogen: Farbe der Zeile, in der der Kopf sitzt
        and #8
        beq +
        lda t_ky,x
        sec
        sbc #41
        lsr
        lsr
        lsr
        tay
        lda rowc,y
        jmp ++
+       lda cfg_color
++      sta $d027,x
        lda schnell
        beq +
        jsr farb
+       txa
        bne -
+++        pla
        tay
        rts
; Schnelle CPU: je Zeile nur eine Farbe setzen
farb    stx t_jx
        jsr zeile
        ldx t_jx
        rts

; Zeile 216: alle 8 Sprites fuer den Lauftext einstellen
irqt    pha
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
        jmp irqtx
+       lda #254
        sta $d012
        lda #<irq0
        sta $fffe
        lda #>irq0
        sta $ffff
        lsr $d019
        lda e_fl
        and #16
        beq ++
        lda strf+9              ; letzter Streifen
        ldx $d012
-       cpx $d012
        beq -
        sta $d021
++      lda j_bo
        beq irqt2
        ldx #7
-       jsr unten
        dex
        bmi +
        cpx j_first
        bcs -
+       ldx j_first
        beq +
-       lda $d012               ; die Koepfe noch fertig zeichnen lassen
        cmp #228
        bcc -
-       dex
        jsr unten
        txa
        bne -
+       lda bmsb
        sta $d010
        lda #0
        sta $d01b
        lda #255
        sta $d01d
        sta $d015
        lda e_fl
        and #50
        beq irqt2
        lda #234                ; hinter dem Lauftext wieder dunkel
        sta $d012
        lda #<irqu
        sta $fffe
        lda #>irqu
        sta $ffff
irqt2   lda tlauf               ; Tunnel und Moire faerben selbst
        beq +
        lda j_bo
        bne irqtx
        lda #251                ; ohne Lauftext reicht das Bild bis Zeile 250
        sta $d012
        lda #<irqu
        sta $fffe
        lda #>irqu
        sta $ffff
        jmp irqtx
+       jsr regen
irqtx   pla
        sta $01
        pla
        tay
        pla
        tax
        pla
        rti
; Zeile 234/235: Hintergrund unter der Figur wieder schwarz, Tunnel malen
irqu    pha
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
        jmp iux
+       lda #254
        sta $d012
        lda #<irq0
        sta $fffe
        lda #>irq0
        sta $ffff
        lsr $d019
-       lda $d012
        cmp #235
        bcc -
        lda #0
        sta $d021
        jsr tmalen
iux     jmp irqtx
unten   txa
        asl
        tay
        lda t_bx,x
        sta $d000,y
        lda #234
        sta $d001,y
        txa
        clc
        adc #(TXT & $3fff)/64+8
        sta SCREEN+$3f8,x
        lda bcol
        sta $d027,x
        lda schnell
        beq +
        jmp farb
+       rts

; ============================================================
;  Farben und Effekte (Join)
;  Laufende Farben: Die Text-Sprites sind schwarz, die Buchstaben
;  ausgestanzt. Dahinter stehen volle Zeichen, deren Farben im
;  Farb-RAM nach links wandern.
; ============================================================
; Einmal am Anfang: Zeichen 0 leer, 1 voll, 2 Leuchtsegment, 3 und 4 Linie
einr    ldx #5
-       lda zsatz,x
        sta p0+1
        lda #0
        sta p0
        ldy #39
--      lda zform,y
        sta (p0),y
        dey
        bpl --
        dex
        bpl -
        lda #24                 ; Spalten neben dem Fenster leeren
        sta tmp
er1     ldx tmp
        jsr zeiger
        ldy #4
        lda #0
-       sta (p0),y
        dey
        bpl -
        ldy #39
-       sta (p0),y
        dey
        cpy #34
        bne -
er2     lda e_tm                ; laufende Farben: Textzeilen voll
        cmp #2
        bne +
        cpx #2
        bcc er3
+       lda e_bm
        cmp #2
        bne er5
        cpx #23
        bcs er3
er5     cpx #24                 ; unter dem Lauftext gibt es keine Figur
        bne +
        lda j_bo
        beq er4
        lda #0
        jmp er6
+       lda e_al                ; Farbstreifen, Puls: je eine schwarze Linie neben den
        and #50                 ; Texten deckt den Farbwechsel mitten in der Zeile ab
        beq er4
        cpx #1
        bne +
        lda j_tn
        beq er4
        lda #3
        bne er6
+       cpx #23
        bne er4
        lda j_bo
        beq er4
        lda #4
        bne er6
er3     lda #1
er6     ldy #39
-       sta (p0),y
        dey
        bpl -
        lda #$35                ; und zuerst schwarz
        sta $01
        lda p0+1
        clc
        adc #$0c
        sta p0+1
        lda #0
        ldy #39
-       sta (p0),y
        dey
        bpl -
        lda #$34
        sta $01
er4     lda cfg_color
        sta rowc,x
        dec tmp
        bmi +
        jmp er1
+
        lda e_tp
        sta tt1+1
        lda e_tp+1
        sta tt1+2
        lda e_bp
        sta bt1+1
        lda e_bp+1
        sta bt1+2
        lda e_fp
        sta rt1+1
        lda e_fp+1
        sta rt1+2
        lda e_fl
        and #16
        bne +
        lda #$2c                ; ohne Farbstreifen: aus STA wird BIT, sonst gibt es
        sta spl1                ; auf dem C64C einen grauen Punkt am Rand
        sta spl2
+       lda j_tc
        sta tcol
        lda j_bc
        sta bcol
        lda e_sm
        sta smax
        lda #0
        sta e_sm
        lda e_yb                ; Grenzen, an denen Objekte klein werden
        sec
        sbc #5
        sta fyb1
        sbc #5
        sta fyb2
        sbc #7
        sta fyb3
        lda e_et
        sta flt2+1
        lda e_et+1
        sta flt2+2
        lda e_lt
        sta flt1+1
        lda e_lt+1
        sta flt1+2
        lda e_xl
        sta sx1+1
        sta bu1+1
        sta bu3+1
        lda e_xl+1
        sta sx1+2
        sta bu1+2
        sta bu3+2
        lda e_xh
        sta sx2+1
        sta bu2+1
        sta bu4+1
        lda e_xh+1
        sta sx2+2
        sta bu2+2
        sta bu4+2
        ldx e_r0
        dex
        stx mxr0
        ldx e_r1
        dex
        stx mxr1
        lda e_vs                ; Kopie der SID-Register 4 bis 6
        clc
        adc #4
        sta vs1+1
        lda e_vs+1
        adc #0
        sta vs1+2
        lda e_vs
        clc
        adc #5
        sta vs2+1
        sta vs4+1
        lda e_vs+1
        adc #0
        sta vs2+2
        sta vs4+2
        lda e_vs
        clc
        adc #6
        sta vs3+1
        sta vs5+1
        lda e_vs+1
        adc #0
        sta vs3+2
        sta vs5+2
        ldx e_tn                ; der erste Schritt beginnt bei Farbe 0
        dex
        stx tfa
        ldx e_bn
        dex
        stx bfa
        lda e_mw
        sta warte
        lda e_r0
        sta rrow
        lda e_ph
        sta takl
        lda e_ph+1
        sta takh
        rts
; p0 = Bildschirmzeile X
zeiger  lda zlo,x
        sta p0
        lda zhi,x
        sec
        sbc #$0c
        sta p0+1
        rts

; Unterer Text: blinken (Farbe der Sprites) oder Farben laufen lassen
bfarb   lda e_bm
        beq bfx
        lda bacc
        clc
        adc e_bs
        sta bacc
        bcc bfx
        ldx bfa
        inx
        cpx e_bn
        bcc +
        ldx #0
+       stx bfa
        lda e_bm
        cmp #2
        beq bf2
bt1     lda $ffff,x
        sta bcol
bfx     rts
bf2     txa
        clc
        adc e_bp
        sta bt2+1
        lda e_bp+1
        adc #0
        sta bt2+2
        ldx #39
bt2     lda $ffff,x
        sta $d800+23*40,x
        sta $d800+24*40,x
        dex
        bpl bt2
tfr     rts

; Oberer Text: ebenso, aber nur unter den Sprites
tfarb   lda e_tm
        beq tfr
        ldy #0                  ; Y = 1: neu malen
        lda tacc
        clc
        adc e_ts
        sta tacc
        bcc tf1
        iny
        ldx tfa
        inx
        cpx e_tn
        bcc +
        ldx #0
+       stx tfa
        lda e_tm
        cmp #2
        beq tf1
tt1     lda $ffff,x
        sta tcol
tf1     lda e_tm
        cmp #2
        bne tfr
        lda tpl                 ; erste ganz bedeckte Spalte
        clc
        adc #7
        sta t_jl
        lda tph
        adc #0
        lsr
        ror t_jl
        lda t_jl
        lsr
        lsr
        sec
        sbc #3
        bcs +
        lda #0
+       cmp tc0
        beq +
        iny
        sta tc0
+       lda tpl                 ; Spalte hinter der letzten
        clc
        adc e_tb
        sta t_jl
        lda tph
        adc e_tb+1
        lsr
        ror t_jl
        lda t_jl
        lsr
        lsr
        sec
        sbc #3
        cmp #40
        bcc +
        lda #40
+       cmp tc1
        beq +
        iny
        sta tc1
+       tya
        beq tfx
        lda tfa
        clc
        adc e_tp
        sta tt2+1
        lda e_tp+1
        adc #0
        sta tt2+2
        ldx tc1
        cpx #40
        bcs +
        lda #0
        sta $d800,x
        sta $d828,x
+       dex
tt2     lda $ffff,x
        sta $d800,x
        sta $d828,x
        dex
        bmi tfx
        cpx tc0
        bcs tt2
        lda #0
        sta $d800,x
        sta $d828,x
tfx     rts

; Takt: fester Takt oder Anschlag der dritten Stimme, dann der Hintergrund
takt    jsr szene
        lda e_al
        bne +
        rts
+       tya
        pha
        lda #0
        sta trig
        lda e_tk
        bne tk1
        ldx ntsc                ; NTSC: jedes 6. Bild aussetzen, wie die Musik
        beq +
        ldx ntscc
        beq tk3
+       lda takl
        clc
        adc e_tr
        sta takl
        lda takh
        adc e_tr+1
        sta takh
        bcc tk3
        bcs tk2
tk1     lda tkpau
        beq +
        dec tkpau
+       lda $d41c               ; Huellkurve der dritten Stimme
        tax
        sec
        sbc tkalt
        stx tkalt
        bcc tk3
        cmp #20
        bcc tk3
        lda tkpau
        bne tk3
        lda #16                 ; hoechstens 3 Schlaege je Sekunde
        sta tkpau
tk2     inc trig
tk3     lda e_fl
        and #2
        beq tk4
        lda trig                ; Puls: neue dunkle Farbe, die in vier Stufen ausgeht
        beq +
        lda pfa
        clc
        adc #4
        cmp #24
        bcc ++
        lda #0
++      sta pfa
        lda #0
        sta pst
+       ldx pst
        cpx #16
        bcs tk4
        inc pst
        txa
        and #3
        bne tk4                 ; nur jedes 4. Bild
        txa
        lsr
        lsr
        clc
        adc pfa
        tax
        lda pulsf,x
        sta hgf
tk4     lda schnell
        beq +
        jsr farb
+       lda hgf                 ; hinter dem oberen Text bleibt es dunkel
        ldx j_tn
        beq +
        lda #0
+       sta $d021
        lda e_fl                ; Farbstreifen: Verlauf weiterschieben
        and #16
        bne +
        lda hgf
        sta sc3
        sta sc7
        jmp tkx
+       lda gacc
        clc
        adc e_gs
        sta gacc
        bcc tkx
        ldx gfa
        inx
        cpx e_gn
        bcc ++
        ldx #0
++      stx gfa
        txa
        clc
        adc e_gp
        sta str1+1
        lda e_gp+1
        adc #0
        sta str1+2
        ldx #9                  ; Farben der 10 Streifen, e_gm legt die Richtung fest
-       ldy e_gm,x
        lda #0
        cpy #255                ; dieser Streifen bleibt schwarz
        beq +
str1    lda $ffff,y
+       sta strf,x
        dex
        bpl -
        lda strf+3
        sta sc3
        lda strf+7
        sta sc7
tkx     pla
        tay
        rts
; Lichtorgel (laeuft nach dem Lauftext)
leds    lda e_al
        and #1
        bne +
        rts
+       lda e_fl                ; im Tunnel sofort weg, den Rand malt dann rand
        and #32
        ora lhalt
        beq +
        ldx #2
        lda #0
-       sta lcur,x
        sta lziel,x
        dex
        bpl -
        rts
+       tya
        pha
        ldx #2                  ; ein Balken je Stimme
ld1     lda e_fl
        and #1
        bne +
        sta lziel,x             ; ausgeschaltet: Balken sinken auf 0
        jmp ld4
+       lda e_vc
        beq ldz
        jsr stimme
        sta vt2
        lda #6                  ; hoechstens 6 Segmente hinauf
        sta t_jl
ldv     ldy lcur,x
        cpy vt2
        beq ldw
        bcs ldab
        iny
        tya
        sta lcur,x
        lda ledf-1,y
        jsr ledz
        dec t_jl
        bne ldv
ldw     jmp ld5
ldab    lda #0                  ; oder 2 herunter
        jsr ledz
        dec lcur,x
        ldy lcur,x
        cpy vt2
        beq ldw
        lda #0
        jsr ledz
        dec lcur,x
        jmp ld5
ldz     lda trig
        beq ld2
        lda zufall              ; neue Hoehe 7-20
        asl
        bcc +
        eor #$1d
+       sta zufall
        and #15
        cmp #14
        bcc +
        sbc #7
+       clc
        adc #7
        cmp lcur,x
        bcc ld2
        sta lziel,x
ld2     lda lziel,x
        beq ld4
        lda #2                  ; schnell hinauf
        sta t_jl
ld3     ldy lcur,x
        iny
        tya
        sta lcur,x
        lda ledf-1,y
        jsr ledz
        lda lcur,x
        cmp lziel,x
        bcs +
        dec t_jl
        bne ld3
        beq ld5
+       lda #0
        sta lziel,x
        beq ld5
ld4     ldy lcur,x              ; langsam herunter
        beq ld5
        lda #0
        jsr ledz
        dec lcur,x
ld5     dex
        bmi ld6
        jmp ld1
ld6
        pla
        tay
        rts
; Huellkurve der Stimme X nachrechnen: die Register des SIDs lassen sich nicht
; lesen, darum schreibt die Musik sie zusaetzlich ins RAM. Ergebnis 0-19
stimme  ldy v7,x
vs1     lda $ffff,y             ; Steuerung: klingt eine Wellenform?
        sta vt1
        and #$f0
        beq v0
        lda vt1
        and #1
        beq v0
        lda von,x
        bne +
        lda #1                  ; neuer Ton: ansteigen
        sta von,x
        sta vup,x
+       lda vup,x
        beq vfall
vs2     lda $ffff,y
        lsr
        lsr
        lsr
        lsr
        tay
        lda vlo,x
        clc
        adc auflo,y
        sta vlo,x
        lda vhi,x
        adc aufhi,y
        sta vhi,x
        bcc vout
        lda #255                ; oben angekommen
        sta vlo,x
        sta vhi,x
        lda #0
        sta vup,x
        beq vout
vfall
vs3     lda $ffff,y             ; Abfall bis zum Haltepegel
        sta vt1
        lsr
        lsr
        lsr
        lsr
        sta vt
        lda vt1
        and #$f0
        ora vt
        sta vt
vs4     lda $ffff,y
        jmp vab
v0      lda #0                  ; Ausklang
        sta von,x
        sta vup,x
        sta vt
vs5     lda $ffff,y
vab     and #15
        tay
        lda vhi,x
        cmp vt
        bcc vout
        lda vlo,x
        sec
        sbc ablo,y
        sta vlo,x
        lda vhi,x
        sbc abhi,y
        bcc +
        sta vhi,x
        cmp vt
        bcs vout
+       lda vt
        sta vhi,x
        lda #0
        sta vlo,x
vout    lda vhi,x
        lsr
        lsr
        lsr
        lsr
        sta vt
        lsr
        lsr
        clc
        adc vt
        sta vt1
        lda vt
        lsr
        lsr
        lsr
        clc
        adc vt1
        rts
; Naechster Eintrag im Ablauf: seine Effekte einschalten, die alten aufraeumen
szene   ldx swreq
        bne +
        rts
+       lda #0
        sta swreq
        dex
sx1     lda $ffff,x
        sta sz1+1
sx2     lda $ffff,x
        sta sz1+2
        cmp szh
        bne sz0
        lda sz1+1
        cmp szl
        bne sz0
        rts                     ; dieselben Effekte: einfach weiter
sz0     lda sz1+1
        sta szl
        lda sz1+2
        sta szh
        ldy #25
sz1     lda $ffff,y
        sta szn,y
        dey
        bpl sz1
        lda e_fl
        sta szalt
        lda szn
        sta e_fl
        and #4                  ; fliegende Objekte
        beq +
        lda szn+24
        ldy szn+25
        jsr fstart
        jmp ++
+       sta e_sm
        sta fpalt+1             ; spaeter neu laden
++
        lda szn+1               ; Figur
        sta e_fn
        lda szn+2
        sta e_fs
        lda szn+3
        sta rt1+1
        lda szn+4
        sta rt1+2
        lda szn+5               ; Farbstreifen
        sta e_gs
        ldx szn+6
        stx e_gn
        dex
        stx gfa
        lda #255
        sta gacc
        lda szn+7
        sta e_gp
        lda szn+8
        sta e_gp+1
        ldy #9
-       lda szn+9,y
        sta e_gm,y
        dey
        bpl -
        ldx #$2c                ; ohne Streifen: BIT statt STA
        lda e_fl
        and #16
        beq +
        ldx #$8d
+       stx spl1
        stx spl2
        lda e_fl                ; Puls aus: Hintergrund schwarz
        and #2
        bne +
        sta hgf
        lda #16
        sta pst
+
        lda #0                  ; Verlauf von vorn
        sta ridx
        sta rfa
        lda e_r0
        sta rrow
        lda #0
        sta rfe
        lda e_fl
        and #8
        bne szx
szfarb
        lda szn+19              ; Farbe der Figur
        sta cfg_color
        lda e_fl                ; Tunnel, Moire: sie kommt aus $D021
        and #32
        beq +
        lda cfg_color
        sta hgf
+
        lda e_fl                ; Zeile fuer Zeile umfaerben, ausser im Tunnel
        and #32
        bne +
        lda e_r1
        sta rfe
+
szx     rts
; Regenbogen ist aus: je Bild zwei Zeilen der Figur zuruecksetzen
regweg  lda rfe
        beq rwx
        lda #2
        sta t_jn
rw1     ldy rfe
        dey
        cpy e_r0
        bcc rw3
        sty rfe
        lda zlo,y
        sta rw2+1
        lda zhi,y
        sta rw2+2
        lda cfg_color
        sta rowc,y
        ldx #34
rw2     sta $d800,x
        dex
        cpx #4
        bne rw2
        dec t_jn
        bne rw1
rwx     rts
rw3     lda #0
        sta rfe
        rts
; ============================================================
;  Fliegende Objekte: Pixelsterne, Sterne, Herzen, Disketten
;  Jedes der bis zu 8 Sprites traegt ein Objekt und, wo Platz ist,
;  weiter unten im selben Bild ein zweites. Umgeschaltet wird in den
;  Interrupts 122 und 186, wenn das obere fertig gezeichnet ist.
; ============================================================
; Den Zeichensatz am Ende der Zeile X+1 umschalten, A = Wert. Sprites
; halten die CPU verschieden lange an, darum zaehlt CIA 2, Timer A, im
; Takt der Rasterzeilen mit und sagt, wie viele Takte noch fehlen.
GN = 32
GK = 3
!if (* & 255) > 160 { !align 255,0 }
genau   sta gzw+1
-       cpx $d012
        bcs -
gzc      lda #255                ; stellt eich ein
        sec
        sbc $dd04
        cmp #GN+2
        bcs gzw                  ; schon zu spaet
        sta gzj+1
        sec
gzj      bcs gzs                  ; je Byte weiter vorn einen Takt laenger
gzs      !fill GN,$c9
        !byte $c5,$ea
gzw      lda #0
gzr     sta $d018
        rts
!if >gzs != >(gzs+GN+2) { !error "genau: Seitengrenze" }
; Einmal am Anfang: Timer so starten, dass er am Zeilenende nahe 0 steht
eich    lda #$35
        sta $01
        lda #62                 ; eine Zeile: PAL 63, NTSC 65 Takte
        ldx ntsc
        beq +
        lda #64
+       sta $dd04
        lda #0
        sta $dd05
        lda #60
        sta gver
ei1     lda #$11
        sta $dd0e
ei2     lda $d012               ; im Rand, dort stoert nichts
        cmp #251
        bne ei2
        lda #0
        sta gmax
        lda #255
        sta gmin
        ldy #40
        ldx #$ff
ei3     lda $d012               ; Zeilenwechsel suchen, der frueheste zaehlt
-       cmp $cf13,x
        beq -
        lda $dd04
        cmp gmax
        bcc +
        sta gmax
+       cmp gmin
        bcs +
        sta gmin
+       dey
        bne ei3
        lda gmax
        sec
        sbc gmin
        cmp #14
        bcs ei4
        lda gmax
        cmp #50
        bcc ei4
        cmp #62
        bcs ei4
        clc
        adc #GK
        sta gzc+1
ei5     lda #$34
        sta $01
        rts
ei4     ldx gver                ; passt nicht: spaeter noch einmal starten
-       dex
        bne -
        dec gver
        bne ei1
        beq ei5
gver    !byte 0
gmax    !byte 0
gmin    !byte 0

; Nie zweimal zugleich
fliegen lda trig                ; Schlag merken
        beq +
        sta ftrig
+       lda fbusy
        bne flg9
        inc fbusy
        jsr flieg
        lda #0
        sta fbusy
flg9    rts
; Naechstes Bild vorbereiten: laden oder bewegen
flieg   lda e_fl
        and #4
        beq fl9
        lda fsn
        beq fg1
        jmp flade
fg1     lda fplan
        bne +
fl9     rts                     ; Discokugel: siehe irqm
+       inc ftime
        lda ftrig               ; Schlag: Herzen gross, alles andere blitzt auf
        beq ++
        lda #3
        sta fhb
        lda #4
        sta fhc
        lda #0
        sta ftrig
        ldx #7
        ldy fplan+1             ; die Farbe gleich bei allen
        lda #1
        dey
        bne +
        lda #10
+
-       sta spc,x
        dex
        bpl -
        bmi fg3
++      lda fhb
        beq fg3
        dec fhc
        bne fg3
        lda #4
        sta fhc
        dec fhb
; Je Bild bekommen zwei der acht Sprites ein neues Ziel, vier Bilder weit.
; Dorthin gleiten alle mit Nachkommastellen, in jedem Bild ein Stueck
fg3     ldx fstart2
        cpx j_first
        bcc +
        jsr fbeweg
        jsr fort
+       lda fstart2
        clc
        adc #4
        tax
        jsr fbeweg
        jsr fort
        dec fstart2
        bpl +
        lda #3
        sta fstart2
+       ldx #7
fg6     lda spy,x
        cmp #255
        beq fg7
        lda sfx,x
        clc
        adc fdxl,x
        sta sfx,x
        lda spx,x
        adc fdxh,x
        sta spx,x
        lda fua,x
        adc fdxs,x
        sta fua,x
        lda sfy,x
        clc
        adc fdyl,x
        sta sfy,x
        lda spy,x
        adc fdyh,x
        sta spy,x
fg7     lda fua,x               ; obere x-Bits sammeln
        lsr
        rol smsb
        dex
        bpl fg6
        lda fsn                 ; kam gerade ein neuer Flugplan?
        bne +
        lda e_fl                ; oder ein Eintrag ohne Objekte?
        and #4
        beq +
        lda smax
        sta e_sm
+       rts

; Objekt X einen Schritt weiter (das Tempo gilt fuer vier Bilder)
fbeweg  lda fplan
        cmp #2
        beq fb5
        lda fxl,x               ; geradeaus: x = 0-367, 24 Bit
        clc
        adc fvxl,x
        sta fxl,x
        lda fxm,x
        adc fvxm,x
        sta fxm,x
        lda fxh,x
        adc fvxh,x
        sta fxh,x
        bpl fb2
        lda fxm,x               ; links hinaus: + 368
        clc
        adc #112
        sta fxm,x
        lda fxh,x
        adc #1
        sta fxh,x
        jmp fb3
fb2     beq fb3
        lda fxm,x
        cmp #112
        bcc fb3
        sbc #112                ; rechts hinaus: - 368
        sta fxm,x
        lda #0
        sta fxh,x
fb3     lda fplan+2
        lsr
        bcc fb4                 ; seitlich: Hoehe bleibt
        lda fyl,x               ; y = 46-233
        clc
        adc fvyl,x
        sta fyl,x
        lda fym,x
        adc fvym,x
        cmp #46
        bcs +
        adc #188
        bne ++
+       cmp #234
        bcc ++
        sbc #188
++      sta fym,x
fb4     rts
fb5     lda fyl,x               ; aus der Mitte oder in die Mitte: fym = Winkel
        clc
        adc fvyl,x
        sta fyl,x
        lda fym,x
        adc fvym,x
        sta fym,x
        lda fxl,x               ; fxm = Logarithmus der Entfernung
        clc
        adc fvxl,x
        sta fxl,x
        lda fxm,x
        adc fvxm,x
        sta fxm,x
        lda fplan+2
        and #8
        bne fb6
        bcc fb4                 ; nach aussen: ganz draussen, neu in der Mitte
        jmp fneu
fb6     lda fxm,x               ; nach innen: angekommen, neu am Rand
        cmp #24
        bcs fb4
; neuer Anfang, 137 Grad weiter
fneu    ldy #0
        lda fplan+2
        and #8
        beq +
        ldy #255
+       tya
        sta fxm,x
        lda fym,x
        clc
        adc #97
        sta fym,x
        rts

; Objekt X: Ort, Groesse, Form und Farbe
fort    lda fplan
        cmp #2
        bne +
        jmp fo5
+
        lda fxm,x
        sta fax
        lda fxh,x
        sta fah
        lda fym,x
        sta fay
        jmp fo9
; Kreisbahn: x = Mitte + r * cos, gerechnet mit Logarithmen
fo5     lda fym,x
        jsr fcos
        sta fay                 ; |dx|
        bcs +
        lda #172
        adc fay
        sta fax
        lda #0
        adc #0
        sta fah
        jmp ++
+       lda #172
        sbc fay
        sta fax
        lda #0
        sta fah
        bcs ++
        lda #255
        sta fah
++      lda fym,x
        sec
        sbc #64
        jsr fcos
        sta fay                 ; |dy|
        bcs +
        lda fplan+6
        adc fay
        bcc fo6
        lda #255
        bne fo6
+       lda fplan+6
        sbc fay
        bcs fo6
        lda #255
fo6     sta fay
        lda fah
        bmi fo7
        beq +
        lda fax
        cmp #88                 ; rechts hinaus
        bcs fo7
+       lda fay
        cmp #78
        bcc fo7
        cmp e_yb
        bcc fo8
fo7     lda #255                ; nicht zu sehen
        sta fay
        lda fplan+2
        and #8
        bne fo9
        jsr fneu
        jmp fo9
; Neues Ziel. Los geht es am alten, je Bild ein Viertel des Weges
fo8
fo9     lda fay
        cmp #78
        bcc +
        cmp e_yb
        bcc ++
+       lda #255
        sta fay
++      ldy foy1,x              ; Start oder Ziel nicht zu sehen: noch warten
        sta foy1,x
        cpy #255
        beq fo10
        cmp #255
        beq fo10
        sty fby
        sec
        sbc fby
        cmp #128                ; Weg * 64 = Tempo mit Nachkommastellen
        ror
        ror fdyl,x
        cmp #128
        ror
        sta fdyh,x
        lda fdyl,x
        ror
        and #192
        sta fdyl,x
        lda fax
        sec
        sbc fox1,x
        ldy fplan
        cpy #2
        beq +
        cmp #64                 ; geradeaus: am Rand herum, nicht zeigen
        bcc +
        cmp #193
        bcc fo10
+       cmp #128
        ror
        ror fdxl,x
        cmp #128
        ror
        sta fdxh,x
        lda fdxl,x
        ror
        and #192
        sta fdxl,x
        lda fdxh,x
        asl
        lda #0
        sta sfx,x
        sta sfy,x
        adc #255
        eor #255
        sta fdxs,x
        lda fby
        sta spy,x
        lda fox1,x
        sta spx,x
        lda foh1,x
        sta fua,x
        jmp +
fo10    lda #255
        sta spy,x
+       lda fax
        sta fox1,x
        lda fah
        sta foh1,x
        lda fay
        jsr fform
        sta spp,x
        ldy fplan+1
        lda fhb                 ; auf dem Schlag blitzt es auf
        cmp #2
        bcc +
        lda #1
        dey
        bne fo14
        lda #10                 ; Herzen in Rosa
        bne fo14
+       lda fcol,x              ; Farbe
        cpy #2
        bne fo14
        ldy fplan
        cpy #2
        bne fo14
        ldy fgr                 ; Pixelsterne: in der Mitte dunkler
        lda fgrau,y
fo14    sta spc,x
        rts
; Form fuer Hoehe A: Groesse 0-3, dann das passende Bild
fform   tay
        lda fplan
        cmp #2
        beq ff2
        lda fplan+2
        and #1
        beq ff1
        lda #0                  ; am oberen und unteren Rand klein
        cpy #82
        bcc ff3
        cpy fyb1
        bcs ff3
        lda #1
        cpy #87
        bcc ff3
        cpy fyb2
        bcs ff3
        lda #2
        cpy #94
        bcc ff3
        cpy fyb3
        bcs ff3
ff1     lda #3
        bne ff3
ff2     lda fxm,x               ; je weiter weg von der Mitte, desto groesser
        rol
        rol
        rol
        and #3
ff3     sta fgr
        cmp #2
        bcs +
        eor #7                  ; 1 -> 6, 0 -> 7
        tay
        lda fpv,y
        rts
+       ldy fplan+1
        bne +
        lda ftime               ; drehen
        lsr
        lsr
        stx fby2
        clc
        adc fby2
        jmp ff4
+       dey
        bne +
        lda fhb                 ; im Takt
        ldy fgr
        cpy #3
        beq ff4
        lsr
        jmp ff4
+       txa                     ; feste Form je Sprite
ff4     ldy fgr
        cpy #3
        beq +
        and #1
        ora #4
        bne ++
+       and #3
++      tay
        lda fpv,y
        rts
; A = Winkel: A = r * |cos|, Carry = negativ
fcos    pha
        tay
        sec
        lda fxm,x
flt1    sbc $ffff,y
        bcs +
        lda #0
+       tay
        pla
        clc
        adc #64
        asl                     ; Winkel 64-191: negativ
flt2    lda $ffff,y
        rts

; je Bild eine Form in ihr Sprite kopieren
flade   ldy fsn
        dey
        lda fslo,y
        sta fd2+1
        lda fshi,y
        sta fd2+2
        tya                     ; Quelle = Formen + 64 * Nummer
        ldx #0
        stx fd1+2
        asl
        asl
        asl
        asl
        rol fd1+2
        asl
        rol fd1+2
        asl
        rol fd1+2
        clc
        adc fplan+4
        sta fd1+1
        lda fd1+2
        adc fplan+5
        sta fd1+2
        lda $01
        pha
        lda #$34                ; vier Formen liegen im Bildpuffer
        sta $01
        ldy #63
fd1     lda $ffff,y
fd2     sta $ffff,y
        dey
        bpl fd1
        pla
        sta $01
        dec fsn
        bne +
        lda fplan
        bne +
        lda smax                ; Discokugel: gleich zeigen
        sta e_sm
+       rts
; neuer Flugplan ab A/Y: Tabellen holen, Formen nachladen
fstart  cmp fpalt
        bne +
        cpy fpalt+1
        beq fs9                 ; derselbe: einfach weiterfliegen
+       sta fpalt
        sty fpalt+1
        sta fs1+1
        sty fs1+2
        ldy #79
fs1     lda $ffff,y
        sta fplan,y
        dey
        bpl fs1
        lda #0
        sta e_sm
        ldx #7
-       lda #255                ; noch nicht zu sehen
        sta spy,x
        sta foy1,x
        lda #0
        sta fxl,x
        sta fyl,x
        dex
        bpl -
        lda fplan+3
        sta fsn
        lda fplan
        bne fs9
        ldx #7                  ; Discokugel: Anfangsorte
-       lda bax,x
        sta spx,x
        lda bay,x
        sta spy,x
        lda bac,x
        sta spc,x
        ldy #0
        cpx #7
        bne +
        iny
+       lda fpv,y
        sta spp,x
        dex
        bpl -
        lda #0
        sta smsb
fs9     rts

; ============================================================
;  Farbtunnel und Moire-Ringe hinter der Figur
;  (nach TUNNEL.ASM: die Animation entsteht nur im Farb-RAM)
;
;  Die Figur wird dafuer ausgestanzt gezeichnet: Der Hintergrund besteht
;  aus gesetzten Pixeln und nimmt die Farbe aus dem Farb-RAM, die Figur
;  aus geloeschten Pixeln und nimmt die Farbe aus $D021.
;    Tunnel:  Farbe = Verlauf[Zeiger + Tiefe der Zelle]
;    Moire:   ebenso, aber nur auf den Ringen, sonst schwarz
; ============================================================
; Zeichenbefehle umstellen: ORA (setzen) <-> AND (ausstanzen). Die Stellen
; sucht wsuch einmal am Anfang: LDA (zp),y / ORA ... / STA (zp),y
wende   lda leer
        eor #255
        sta leer
        sta inv1+1
        sta inv2+1
        ldx #111                ; Masken der Gelenkpunkte
-       lda jl,x
        eor #255
        sta jl,x
        dex
        bpl -
        ldx wn
we1     dex
        lda wlo,x
        sta p1
        lda whi,x
        sta p1+1
        ldy #0
        lda (p1),y
        eor #$20                ; ORA $09/$05/$1D <-> AND $29/$25/$3D
        sta (p1),y
        and #$0f
        cmp #$09
        bne +
        iny
        lda (p1),y              ; Maske steht im Befehl
        eor #255
        sta (p1),y
+       cpx #0
        bne we1
        rts
wsuch   lda #<WVON
        sta p1
        lda #>WVON
        sta p1+1
        ldx #0
ws1     ldy #0
        lda (p1),y
        cmp #$b1
        bne ws3
        ldy #2
        lda (p1),y
        ldy #4
        cmp #$05
        beq ws2
        cmp #$09
        beq ws2
        cmp #$1d
        bne ws3
        iny
ws2     lda (p1),y
        cmp #$91
        bne ws3
        lda p1
        clc
        adc #2
        sta wlo,x
        lda p1+1
        adc #0
        sta whi,x
        inx
ws3     inc p1
        bne +
        inc p1+1
+       lda p1
        cmp #<WBIS
        lda p1+1
        sbc #>WBIS
        bcc ws1
        stx wn
        rts
wn      !byte 0
wlo     !fill 180,0
whi     !fill 180,0
; Vor dem Zeichnen: Hat ein neuer Eintrag begonnen, Puffer umstellen
vorher  lda swnext
        beq vo5
        ldx jpos                ; p0 = Datensatz des Eintrags
bu1     lda $ffff,x
        sta p0
bu2     lda $ffff,x
        sta p0+1
        ldy #22
        lda (p0),y
        sta buz
        ldy #0
        lda (p0),y
        and #32
        sta but
        lda buz
        cmp x_dbl
        beq bu7
-       ldx flipreq             ; das letzte Bild gilt noch fuer die alte Zahl
        bne -
        sta x_dbl
        inc mtneu
bu7
        lda but
        cmp invan
        bne vo2
        lda but                 ; Tunnel nach Tunnel: nur neu einstellen
        beq +
        jsr tunan
        jmp vo1
+       lda mtneu               ; andere Zahl Figuren: Effekte erst nach dem
        bne vo5                 ; neuen Bild umschalten
vo1     lda swnext              ; Effekte gleich im naechsten Bild
        sta swreq
        lda #0
        sta swnext
        beq vo5
vo2     sta invan               ; Zeichnen umstellen, beide Puffer neu fuellen
        jsr wende
vo3
        lda #2
        sta fuell
        sta pend2
vo5     lda fuell
        beq vo9
        dec fuell
        jsr fuelle
vo9     jmp clearbuf

; Puffer ganz mit dem Loeschwert fuellen, Spalten 1 bis 30
fuelle  ldy back
        ldx sgbj,y
        lda #3
        sta t_fu
fu1     txa
        sta fu3+2
        clc
        adc #1
        !for .n, 0, 5 {
        sta fu2+2+3*.n
        adc #1
        }
        sta fu4+2
        dec fu4+2
        lda leer
        ldx #0
fu2     !for .n, 0, 5 { sta $ff00,x }
        dex
        bne fu2
        ldx #$c0
fu3     sta $ff3f,x
fu4     sta $feff,x
        dex
        bne fu3
        lda fu3+2
        clc
        adc #8
        tax
        dec t_fu
        bne fu1
        ldy back                ; nichts mehr zu loeschen
        lda segbase,y
        sta segcnt,y
        ldx jbase,y
        ldy #NJ
        lda #0
-       sta jph,x
        inx
        dey
        bne -
        rts
sgbj    !byte $d0,$e8

; Fertiges Bild zeigen. Beim Wechsel von oder zu Tunnel und Moire muessen
; Bild, Hintergrundfarbe und Farb-RAM genau zusammen umschalten
umsch   lda pend2
        bne um1
        lda mtneu
        bne +
        lda #1
        sta flipreq
        rts
+
        jsr mxbau
        lda #0
        jsr umzug
        lda swnext              ; Effekte erst jetzt, das Laden braucht Zeit
        beq +
        sta swreq
        lda #0
        sta swnext
+       jmp um4
um1     lda #1                  ; so lange keine Balken zeichnen
        sta lhalt
        lda #0
        sta pend2
        sta tlauf
        lda invan
        beq +
        jsr tunan               ; Farben schon einmal ganz malen
+
        jsr mxbau
-       lda flipreq
        bne -
        lda #1                  ; der Interrupt 254 schaltet alles zugleich um
        jsr umzug
        lda leer                ; Zeichen fuer den Rand: 0 leer, 1 voll
        and #1
        sta rzc
        jsr rand
        lda invan
        bne um4
        jsr fneu2
um4     lda #0
        sta mtneu
        sta lhalt
        rts

; Bild anmelden (A = 1: mit Farben und Effekten) und die Zeichenmatrix im
; selben Bild umbauen. Das geht nur dicht hinter dem Strahl: Die Zeilen
; sind schon gezeigt, bis zum naechsten Bild ist alles fertig
umzug   sta umz
        lda schnell             ; schnelle CPU: ueberholt den Strahl, daher
        bne uz2                 ; erst nach dem Umschalten
        lda #$35
        sta $01
-       lda $d012
        cmp #80
        bcc -
        cmp #100
        bcs -
        lda #$34
        sta $01
        jsr uzan
        jsr mxzeig
        jmp uzwart
uz2     jsr uzan
        jsr uzwart
        jmp mxzeig
uzan    ldx umz
        beq +
        lda #1
        sta umreq
        rts
+       lda #1
        sta flipreq
        rts
uzwart  lda umreq
        bne uzwart
-       lda flipreq
        bne -
        rts
umz     !byte 0
; Rand neben der Figur mit Zeichen rzc fuellen
rand    ldx e_ra
ra1     jsr zeiger
        lda rzc
        ldy #4
-       sta (p0),y
        dey
        bpl -
        ldy #39
-       sta (p0),y
        dey
        cpy #34
        bne -
        cpx #0
        bne +
-       sta (p0),y              ; Zeile 0 liegt ganz ueber der Figur
        dey
        bpl -
+       inx
        cpx e_rz
        bcc ra1
        rts
; Farb-RAM der Figur wieder einfarbig
fneu2   ldx e_ra
fn1     lda zlo,x
        sta fn2+1
        lda zhi,x
        sta fn2+2
        lda #$35
        sta $01
        lda cfg_color
        ldy #34
fn2     sta $ffff,y
        dey
        cpy #4
        bne fn2
        lda #$34
        sta $01
        inx
        cpx e_rz
        bcc fn1
        rts

; Tunnel oder Moire aus dem Datensatz p0 des Eintrags jpos einstellen
tunan   lda #0
        sta tlauf
-       lda tbusy               ; ein laufender Durchgang endet zuerst
        bne -
        ldx jpos
bu3     lda $ffff,x
        sta p0
bu4     lda $ffff,x
        sta p0+1
        ldy #18
-       lda (p0),y
        sta tun,y
        dey
        cpy #2
        bne -
        jsr tadr
        lda tun+7               ; Zeiger auf den Anfang des Verlaufs
        sta tptr
        lda tun+8
        sta tptr+1
        lda #0
        sta win1
        sta win2
        lda #1
        sta tzeit
        lda #$35
        sta $01
        lda tun+13
        beq +
        jsr tunnel
        jsr moire
        jsr mofarb
        jsr tschub
        jsr tunnel
        jsr moire
        jmp ++
+       jsr tunnel
++      lda #$34
        sta $01
        lda #1
        sta tlauf
        rts

; Im Interrupt 63: Ist es Zeit fuer den naechsten Schritt? Der Tunnel ist
; schneller als der Strahl und malt darum erst unter dem Bild (tmalen in irqu),
; Moire ist langsamer und laeuft gleich ab hier hinter ihm her
ttakt   lda tlauf
        beq ttx
        dec tzeit
        bne ttx
        lda tun+12
        sta tzeit
        lda tbusy               ; noch nicht fertig: im naechsten Bild wieder fragen
        beq +
        lda #1
        sta tzeit
        rts
+       lda #1
        sta tfaell
        lda tun+13
        beq ttx
        lda schnell
        bne ttx
-       lda $d012               ; der Strahl muss die erste Zeile verlassen haben
        cmp #75
        bcc -
tmalen  lda tfaell
        beq ttx
        lda tlauf
        beq ttx
        lda #0
        sta tfaell
        inc tbusy
        cli
        lda tun+13
        beq +
        jsr mofarb              ; zeigen, dann das naechste rechnen
        jsr tschub
        jsr tunnel
        jsr moire
        jmp ++
+       jsr tschub
        jsr tunnel
tfertig
++      sei
        lda #0
        sta tbusy
ttx     rts
; Zeiger um tun+11 weiter oder zurueck, am Ende von vorn
tschub  lda tun+14
        bne ts2
        lda tptr
        clc
        adc tun+11
        sta tptr
        bcc +
        inc tptr+1
+       lda tptr                ; hinter dem Ende?
        sec
        sbc tun+9
        tax
        lda tptr+1
        sbc tun+10
        bcc tsend
        sta tptr+1
        txa
        clc
        adc tun+7
        sta tptr
        lda tptr+1
        adc tun+8
        sta tptr+1
tsend   rts
ts2     lda tptr
        sec
        sbc tun+11
        sta tptr
        bcs +
        dec tptr+1
+       lda tptr                ; vor dem Anfang?
        sec
        sbc tun+7
        tax
        lda tptr+1
        sbc tun+8
        bcs tsend
        sta tptr+1
        txa
        clc
        adc tun+9
        sta tptr
        lda tptr+1
        adc tun+10
        sta tptr+1
        rts

; ---- Farbtunnel. Zuerst die Farbe jeder Tiefe nachschlagen, dann malt der
; Code, den die App aus der Karte der Tiefen erzeugt hat (LDA Farbe, STA Zelle,
; STA Zelle ...), alle Zellen, eine Farbe nach der anderen
tunnel  lda tptr
        sta tn1+1
        lda tptr+1
        sta tn1+2
        lda e_tc
        sta tn2+1
        lda e_tc+1
        sta tn2+2
        ldx tun+17              ; Zahl der Tiefen - 1
tn1     lda $ffff,x
tn2     sta $ffff,x
        dex
        bpl tn1
tnc     jmp $ffff               ; endet mit RTS
; Anfang: X = 40 * erste Zeile, tz = Anzahl Zeilen
tzeile  lda e_rz
        sec
        sbc e_ra
        sta tz
        ldx e_ra
        lda zlo,x
        tax
        rts

; ---- Moire: Die Farben des Tunnels liegen in einem Puffer. Ins Farb-RAM
; kommt Farbe UND Maske, die Maske zeigt die Ringe: hinter dem Strahl her
mofarb  lda #0
        sta tzu
        jsr tzeile
mf0     ldy tzu
        inc tzu
        lda moy,y               ; Anteil dieser Zeile
        tay
mf1     !for .n, 0, 39 {
        lda mring,y             ; Maske: Anteil der Spalte im Befehl
        and $ffff,x             ; Puffer
        sta $d800+.n,x
        }
        dec tz
        bne +
        jmp mf3
+
        txa
        clc
        adc #40
        tax
        bcs +
        jmp mf0
+       jsr ms1                 ; X laeuft ueber: Adressen eine Seite weiter
        jmp mf0
mf3     lda #$ce                ; wieder zurueck auf Seite $d8: DEC statt INC
        jsr mseite
-       jsr ms1
        lda mf1+8
        cmp #$d8
        bne -
        lda #$ee
mseite  ldy #0
-       sta ms1,y
        iny
        iny
        iny
        cpy #240
        bne -
        rts
ms1     !for .n, 0, 39 {
        inc mf1+9*.n+5
        inc mf1+9*.n+8
        }
        rts

; ---- Moire: Zwei Punkte wandern; aus der Summe der Abstandsquadrate zeigt
; Bit 4 die Ringe. Anteil der Spalten und Zeilen fuer das naechste Bild
moire   lda win1                ; Lage der beiden Mittelpunkte
        clc
        adc tun+15
        and #63
        sta win1
        lda win2
        clc
        adc tun+16
        and #63
        sta win2
        lda e_mo                ; Tabellen: 81 Quadrate, 64 x, 64 y
        sta mo1+1
        sta mo2+1
        sta mo5+1
        sta mo6+1
        lda e_mo+1
        sta mo1+2
        sta mo2+2
        sta mo5+2
        sta mo6+2
        ldx win1
        ldy win2
        lda #81
        jsr motab
        lda #39                 ; Anteil je Spalte
        sta tz
mo0     lda tz
        clc
        adc mcx1
        tax
        lda tz
        clc
        adc mcx2
        tay
mo1     lda $ffff,x
        clc
mo2     adc $ffff,y
        and #31
        clc
        adc #<mring
        ldx tz
        sta mox,x
        dec tz
        bpl mo0
        !for .n, 0, 39 {        ; in den Code eintragen
        lda mox+.n
        sta mf1+9*.n+1
        }
        ldx win1
        lda win2
        clc
        adc #32
        and #63
        tay
        lda #145
        jsr motab
        lda #24                 ; Anteil je Zeile
        sta tz
mo4     lda tz
        clc
        adc mcx1
        tax
        lda tz
        clc
        adc mcx2
        tay
mo5     lda $ffff,x
        clc
mo6     adc $ffff,y
        and #31
        ldx tz
        sta moy,x
        dec tz
        bpl mo4
        rts
; Einmal je Szene im Hauptprogramm: Adressen in die Malroutinen eintragen
tadr    lda tun+3
        sta tnc+1
        lda tun+4
        sta tnc+2
        lda tun+13
        bne +
        rts
+
        lda #<(mf1+4)           ; Puffer + Spalte
        sta p0
        lda #>(mf1+4)
        sta p0+1
        ldx #0
ta1     txa
        clc
        adc e_mb
        ldy #0
        sta (p0),y
        lda e_mb+1
        adc #0
        iny
        sta (p0),y
        lda p0
        clc
        adc #9
        sta p0
        bcc +
        inc p0+1
+       inx
        cpx #40
        bne ta1
        rts
!if (* & 255) > 190 { !align 255,0 }
mring   !for .n, 0, 63 { !byte ((.n >> 4) & 1) * (255-0) + 0 }
!if >mring != >(mring+63) { !error "mring: Seitengrenze" }
; zwei Werte der Bahntabelle: Versatz A, Winkel X und Y
motab   clc
        adc e_mo
        sta mt1+1
        sta mt2+1
        lda e_mo+1
        adc #0
        sta mt1+2
        sta mt2+2
mt1     lda $ffff,x
        eor #255                ; Quadrat 40 gehoert zum Abstand 0: 40 - Wert
        clc
        adc #41
        sta mcx1
mt2     lda $ffff,y
        eor #255
        clc
        adc #41
        sta mcx2
        rts

; Pause: Bilder zaehlen, damit es genau auf dem Takt weitergeht
pausz   lda e_bl
        ora e_bl+1
        bne +
        lda paused              ; ohne Takt sofort
        cmp #2
        bne pz9
        beq pz8
+       inc pzh
        lda pzl
        sec
        sbc e_bl
        tax
        lda pzh
        sbc e_bl+1
        bcc pz9
        sta pzh
        stx pzl
        lda paused
        cmp #2
        bne pz9
pz8     lda #0
        sta paused
pz9     rts
; Segment Y von Balken X links und rechts in Farbe A
ledz    pha
        tya
        eor #$ff
        clc
        adc #24                 ; Zeile = 23 - Stufe
        tay
        lda zlo,y
        sta lz1+1
        lda zhi,y
        sta lz1+2
        sta lz2+2
        sec
        sbc #$0c
        sta lz3+2
        sta lz4+2
        lda lz1+1
        sta lz3+1
        txa
        eor #$ff
        clc
        adc #40                 ; Spalte 39 - X
        clc
        adc lz1+1
        sta lz2+1
        sta lz4+1
        bcc +
        inc lz2+2
        inc lz4+2
+       pla
lz1     sta $d800,x
lz2     sta $d800
        beq lz3                 ; aus: leeres Zeichen
        lda #2
lz3     sta $cc00,x
lz4     sta $cc00
        rts

regen   lda e_fl
        and #8
        bne +
        jmp regweg
+
        lda #2
        sta t_jn
rg1     ldy rrow                ; eine Zeile der Figur faerben
        ldx ridx
rt1     lda $ffff,x
        sta rowc,y
        pha
        lda zlo,y
        sta rg2+1
        lda zhi,y
        sta rg2+2
        pla
        ldx #34
rg2     sta $d800,x
        dex
        cpx #4
        bne rg2
        ldx ridx
        inx
        cpx e_fn
        bcc +
        ldx #0
+       iny
        cpy e_r1
        bcc +
        lda rfa                 ; unten angekommen: Verlauf rueckt hoch
        clc
        adc e_fs
        cmp e_fn
        bcc ++
        sbc e_fn
++      sta rfa
        tax
        ldy e_r0
+       stx ridx
        sty rrow
        dec t_jn
        bne rg1
rgx     rts
; Zeile 63: oberer Text ist fertig. Lichtpunkte der Discokugel einstellen,
; danach Stelle und Farben des oberen Texts fuer das naechste Bild
irqm    pha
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
        jmp irqtx
+       lda #121
        sta $d012
        lda #<irq1
        sta $fffe
        lda #>irq1
        sta $ffff
        lsr $d019
        lda e_fl
        and #50
        beq +
        ldx hgf                 ; Puls, Tunnel: erst unter dem Text
        and #16
        beq ++
        lda #88                 ; naechster Farbstreifen
        ldx #1
        jsr strnext
        ldx strf
++
        lda e_tm                ; laufende Farben decken den Wechsel ganz ab
        cmp #2
        beq im0
-       lda $d012               ; in Zeile 67 haelt der VIC die CPU an
        cmp #66
        bcc -
im0     stx $d021
+
        lda e_sm
        bne +
        jmp im8
+
-       lda $d012
        cmp #67
        bcc -
        lda smsb
        sta zmsb
        ora t_km
        sta $d010
        lda #0
        sta $d01d
        lda e_fl                ; hinter der Figur; im Tunnel davor
        and #32
        eor #32
        beq +
        lda e_sm
+       sta $d01b
        lda e_sm
        ora j_hm
        sta $d015
        ldx #7
im1     txa
        asl
        tay
        lda spx,x
        sta $d000,y
        lda spy,x
        sta $d001,y
        lda spp,x
        sta SCREEN+$3f8,x
        lda spc,x
        sta $d027,x
        lda schnell
        beq +
        jsr farb
+       dex
        bmi +
        cpx j_first
        bcs im1
+       cli                     ; Farbstreifen duerfen jetzt dazwischen
        lda fplan
        beq +
        jmp im9
+       inc spz
        lda spz                 ; Kugel glitzert: zwei Formen im Wechsel
        and #8
        lsr
        lsr
        lsr
        clc
        adc #(TXT & $3fff)/64+17
        sta spp+7
        ldx #6
im2     lda spx,x
        clc
        adc spv,x
        sta spx,x
        bcc +
        lda smsb
        eor jbit,x
        sta smsb
+       lda smsb
        and jbit,x
        beq +
        lda spx,x
        cmp #104                ; rechts hinaus: links wieder herein
        bcc +
        lda #0
        sta spx,x
        lda smsb
        eor jbit,x
        sta smsb
+       dex
        bmi +
        cpx j_first
        bcs im2
+       lda spz                 ; Farbe wechselt langsam, je Bild hoechstens ein Punkt
        and #7
        tax
        cpx #7
        beq im9
        cpx j_first
        bcc im9
        txa
        asl
        asl
        asl
        asl
        clc
        adc spz
        lsr
        lsr
        lsr
        lsr
        and #7
        tay
        lda spf,y
        sta spc,x
im8     cli
im9     jsr pend
        jsr tfarb
        jsr ttakt
        jmp irqtx

; Farbstreifen: am Zeilenanfang die Hintergrundfarbe wechseln
irqs    pha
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
        jmp isx
+       ldx strn
        lda snt,x
        sta isw+1
        lda strf,x
        tax
isw     lda #0                  ; bis zur Zeile vor dem Wechsel warten
-       cmp $d012
        bcs -
        stx $d021
        ldx strn
        inc strn
        lda snl,x
        sta $d012
        lda svl,x
        sta $fffe
        lda svh,x
        sta $ffff
        lsr $d019
isx     pla
        sta $01
        pla
        tax
        pla
        rti
; naechster Interrupt = Streifen X in Zeile A
strnext sta $d012
        stx strn
        lda #<irqs
        sta $fffe
        lda #>irqs
        sta $ffff
        rts
; nach den Splits 122 und 186 geht es mit einem Streifen weiter
str4    lda e_fl
        and #16
        beq +
        lda #136
        ldx #4
        jmp strnext
str8    lda e_fl
        and #16
        beq +
        lda #200
        ldx #8
        jmp strnext
+       rts
snt     !byte 0,89,105,0,137,153,169,0,201
snl     !byte 0,104,121,0,152,168,185,0,216
svl     !byte 0,<irqs,<irq1,0,<irqs,<irqs,<irq2,0,<irqt
svh     !byte 0,>irqs,>irq1,0,>irqs,>irqs,>irq2,0,>irqt
strn    !byte 0
strf    !fill 10,0              ; Farben der Streifen
sc3     !byte 0                 ; Hintergrund ab den Splits
sc7     !byte 0
gacc    !byte 255
gfa     !byte 0
hgf     !byte 0                 ; Hintergrundfarbe (Puls)

zsatz   !byte $d0,$d8,$e0,$e8,$f0,$f8
zform   !fill 8,0
        !fill 8,255
        !byte $7e,$7e,$7e,$7e,$7e,$7e,$7e,0
        !byte 0,0,0,0,0,0,0,255,255,255,0,0,0,0,0,0
zlo     !for .n, 0, 24 { !byte <($d800+40*.n) }
zhi     !for .n, 0, 24 { !byte >($d800+40*.n) }
rowc    !fill 25,0              ; Farbe der Figur je Zeile
pulsf   !byte 4,4,6,0,2,2,9,0,6,6,6,0,5,11,11,0,8,9,9,0,12,11,11,0
ledf    !byte 5,5,5,5,5,5,5,5,5,5,5,7,7,7,7,7,2,2,2,2
lcur    !byte 0,0,0,0           ; Balken: Hoehe jetzt und Ziel
lziel   !byte 0,0,0,0
auflo   !byte 0,0,0,249,224,216,208,151,224,89,45,92,22,178,4,163     ; Anstieg je Bild, 16 Stufen
aufhi   !byte 255,255,255,211,133,90,74,63,50,20,10,6,5,1,1,0
ablo    !byte 0,0,165,195,96,120,144,84,67,78,167,136,212,241,145,90     ; Abfall je Bild
abhi    !byte 255,255,176,117,74,50,41,35,28,11,5,3,2,0,0,0
v7      !byte 0,7,14
vlo     !byte 0,0,0             ; Huellkurven
vhi     !byte 0,0,0
von     !byte 0,0,0
vup     !byte 0,0,0
vt      !byte 0
vt1     !byte 0
vt2     !byte 0
swreq   !byte 0                 ; Eintrag + 1, dessen Effekte jetzt gelten sollen
szl     !byte 0
szh     !byte 0
szn     !fill 26,0
szalt   !byte 0
smax    !byte 0
rfe     !byte 0
zufall  !byte $5a
trig    !byte 0                 ; 1 = Schlag in diesem Bild
takl    !byte 0
takh    !byte 0
tkalt   !byte 0
tkpau   !byte 0
pfa     !byte 0
pst     !byte 16
tacc    !byte 255
tfa     !byte 0
tcol    !byte 0
tpl     !byte 0
tph     !byte 0
tc0     !byte 40
tc1     !byte 0
bacc    !byte 255
bfa     !byte 0
bcol    !byte 0
rrow    !byte 0
ridx    !byte 0
rfa     !byte 0
zmsb    !byte 0                 ; obere x-Bits in der aktuellen Zone
smsb    !byte 0                 ; Lichtpunkte: x, y, Form, Farbe, Tempo
spz     !byte 0
spx     !fill 8,0
spy     !fill 8,0
spp     !fill 8,0
spc     !fill 8,0
fpv     !byte 43,44,45,46,95,127,159,191
fslo    !byte 192,0,64,128,192,192,192,192
fshi    !byte 202,203,203,203,215,223,231,239
fgrau   !byte 11,12,15,1
fsn     !byte 0                 ; Formen, die noch geladen werden
fpalt   !word 0
ftime   !byte 0
fhb     !byte 0                 ; Herzschlag 3-0
fhc     !byte 0
fgr     !byte 0
fby2    !byte 0
fax     !byte 0
fah     !byte 0
fay     !byte 0
fby     !byte 0
fyb1    !byte 0
fyb2    !byte 0
fyb3    !byte 0
fua     !fill 8,0
fxl     !fill 8,0
fyl     !fill 8,0
fplan   !fill 8,0               ; Flugplan: Art, Form, Schalter, Formen, Adresse, Mitte
fcol    !fill 8,0
fxm     !fill 8,0
fxh     !fill 8,0
fym     !fill 8,0
fvxl    !fill 8,0
fvxm    !fill 8,0
fvxh    !fill 8,0
fvyl    !fill 8,0
fvym    !fill 8,0
bax     !byte 40,130,220,10,170,90,240,66
bay     !byte 160,86,150,190,144,128,96,75
bac     !byte 1,7,3,13,15,14,10,15
rzc     !byte 0
swnext  !byte 0                 ; naechster Eintrag + 1, wartet auf das Umschalten
invan   !byte 0                 ; 32 = Figur wird ausgestanzt gezeichnet
leer    !byte 0                 ; Loeschwert der Puffer: 0 oder 255
fuell   !byte 0                 ; so viele Puffer noch ganz fuellen
pend2   !byte 0
umreq   !byte 0
mtneu   !byte 0
lhalt   !byte 0
t_fu    !byte 0
buz     !byte 0
but     !byte 0
tlauf   !byte 0                 ; 1 = Tunnel oder Moire laeuft
tbusy   !byte 0
tfaell  !byte 0
fbusy   !byte 0
fdxl    !fill 8,0
fdxh    !fill 8,0
fdxs    !fill 8,0
fdyl    !fill 8,0
fdyh    !fill 8,0
sfx     !fill 8,0
sfy     !fill 8,0
foh1    !fill 8,0
fox1    !fill 8,0
foy1    !fill 8,0
fstart2 !byte 3                 ; diese Sprites sind dran: X und X + 4
ftrig   !byte 0
tzeit   !byte 0
tz      !byte 0
tzu     !byte 0
tq      !word 0
tptr    !word 0
win1    !byte 0
win2    !byte 0
mcx1    !byte 0
mcx2    !byte 0
tun     !fill 19,0              ; Kopie des Datensatzes: 3 Karte, 7 Anfang, 9 Ende,
                                ; 11 Schritt, 12 Bilder, 13 Art, 14 Richtung, 15 Moire-Tempo
mox     !fill 40,0
moy     !fill 25,0
pzl     !byte 0
pzh     !byte 0
spv     !byte 2,1,3,2,1,2,1,0
spf     !byte 1,7,3,13,1,14,10,15

j64     !byte 0,64,128,192
jbit    !byte 1,2,4,8,16,32,64,128
jpos    !byte 0                 ; Stelle in der Ablaufliste
jrep    !byte 0                 ; restliche Wiederholungen
jclip   !byte 0                 ; aktuelle Bewegung
jinst   !byte 255               ; wievielte Bewegung seit dem Anfang der Liste
jerst   !byte 1
jmorph  !byte 0                 ; restliche Schritte des Uebergangs
mhalb   !byte 0
mw      !byte 0
mvz     !byte 0
mt      !byte 0
mx      !byte 0
mz      !byte 0
warte   !byte 0                 ; Bilder bis zum ersten Schlag
mgew    !byte 0,255,161,118,93,76,65,57,50,45,41,37,34,32,30,28,26,25,23,22,21,20,19,18,18,17,16,16,15,15,14,14,13,13,13,12,12,12,11,11,11,10,10,10,10,10,9,9,9,9,9,8,8,8,8,8,8,8,7,7,7,7,7,7
t_jb    !byte 0
t_jc    !byte 0
t_jn    !byte 0
t_jl    !byte 0
t_jh    !byte 0
t_jx    !byte 0
scoff   !byte 0                 ; Verschiebung des Lauftexts 0-47
scst    !byte 0                 ; Sprite ganz links
bmsb    !byte 0
t_bx    !fill 8,0
tidx    !byte 0                 ; Stelle der Pendelbewegung
tdir    !byte 0
tmsb    !byte 0
txs_    !fill 8,0
t_km     !byte 0                 ; Koepfe: obere x-Bits, x und y
t_kx    !fill 3,0
t_ky     !fill 3,0

; ============================================================
;  Ablauf und Texte (von der App)
; ============================================================
;@JOIN@
j_first !byte 0
j_tn    !byte 0
j_hm    !byte 0
j_tm    !byte 0
j_tw    !byte 0
j_tx    !byte 0
j_tc    !byte 0
j_sn    !byte 0
j_sh    !byte 0
j_bo    !byte 0
j_bs    !byte 0
j_bc    !byte 0
j_no    !byte 0
j_font  !word 0
j_txt   !word 0
j_top   !fill 24,0
j_sw    !fill 250,0
j_ord   !fill 64,0
j_rep   !fill 64,0
j_plo   !fill 24,0
j_phi   !fill 24,0
j_slo   !fill 24,0
j_shi   !fill 24,0
j_klo   !fill 24,0
j_khi   !fill 24,0
e_fl    !byte 0
e_tm    !byte 0
e_ts    !byte 0
e_tn    !byte 0
e_tp    !word 0
e_tb    !word 0
e_bm    !byte 0
e_bs    !byte 0
e_bn    !byte 0
e_bp    !word 0
e_fn    !byte 0
e_fs    !byte 0
e_fp    !word 0
e_tk    !byte 0
e_tr    !word 0
e_ph    !word 0
e_r0    !byte 0
e_r1    !byte 0
e_sm    !byte 0
e_sp    !word 0
e_ti    !byte 0
e_bi    !byte 0
e_gs    !byte 0
e_gn    !byte 0
e_gp    !word 0
e_gm    !fill 10,0
e_mp    !word 0
e_mn    !byte 0
e_ml    !word 0
e_mw    !byte 0
e_mr    !byte 0
e_mc    !word 0
e_vc    !byte 0
e_vs    !word 0
e_al    !byte 0
e_xl    !word 0
e_xh    !word 0
e_yb    !byte 0
e_et    !word 0
e_lt    !word 0
e_bl    !word 0
e_ra    !byte 0
e_rs    !byte 0
e_rz    !byte 0
e_mo    !word 0
e_mb    !word 0
e_tc    !word 0
e_r0f   !word 0
e_r1f   !word 0
e_r2f   !word 0
e_sa    !word 0
e_sf    !byte 0
e_kr    !byte 0
e_frei  !byte 0
;@JOINEND@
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
