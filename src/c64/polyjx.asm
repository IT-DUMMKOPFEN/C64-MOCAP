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
;      Davor prueft VORHER, ob ein neuer Eintrag des Ablaufs beginnt,
;      und stellt das Zeichnen um, wenn es noetig ist.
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
;   $0002-$00ff  Zeropage, ab $40 die Kanten des Vierecks
;   $0200-$03ff  Eckpunkte, Posen und Variablen
;   $0400-$07ff  Tabelle der Quadrate
;   $c800-$cbff  Tabelle der Quadrate, gerundet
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
;   stil       Figur des naechsten Eintrags einstellen (Byte 23, siehe 8.)
;   sttau      Schattierung zweier Koerpermodelle austauschen
;   knochen    Strichmaennchen aus den Punkten des Koerpers zeichnen
;   k_line     dicke Linie, k_joint ein Gelenk, k_kreis der Kopf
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
;   Byte 0       hellste Farbe + 8 (8-15), Bytes 2 und 3 die anderen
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
; Zeropage der Strichmaennchen
k_NB = 16
k_NJ = 17
k_JS = 8
k_p1 = $42
k_pc_ = $44
k_pt = $46
k_vec = $48
k_ye = $4a
k_yfin = $4b
k_dx = $4c
k_dxm1 = $4d
k_dy = $4e
k_tmp = $4f
k_lx0 = $50
k_ly0 = $51
k_lx1 = $52
k_ly1 = $53
k_yc = $54
k_cnt = $55
k_lmask = $56
k_m = $57
k_toflo = $58
k_tofhi = $5b
k_i = $5e
k_sub = $5f
k_rowi = $60
k_stp = $61
k_tx = $62
k_sx = $63
k_sy = $74
TXT  = $c300       ; Sprites fuer die Texte, 1 KB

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
        jsr eich
        jsr wsuch
        jsr k_wsuch
        jsr stilan
        jsr jinit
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
        jsr stil
        !for .n, 0, NC-1 { +inter .n }
        lda cfg_fast            ; Strichmaennchen brauchen nur die Punkte
        cmp #6
        bcs +
        jsr body
        jsr calcarms
+
-       lda flipreq             ; der fertige Puffer noch gezeigt werden muss
        bne -
        jsr vorher
        lda cfg_fast
        cmp #6
        bcc +
        jsr knochen
        jmp fertig
+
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
fertig
prof3   jsr spiegel
        lda back
        eor #1
        sta back
        jsr umsch
frames_done
        jmp main                ; naechste Pose schon rechnen, waehrend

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
        lsr
        sta mhalb
        lda e_mc                ; Steuerbytes der neuen Bewegung
        sta jc1+1
        lda e_mc+1
        sta jc1+2
        ldx jclip
        beq jc0
jc2     lda jc1+1
        clc
        adc x_nb
        sta jc1+1
        bcc jc3
        inc jc1+2
jc3     dex
        bne jc2
jc0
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
        lda #0
        sta mz
        cpy mhalb               ; zur Haelfte: Reihenfolge und Drehung der neuen Bewegung
        bne ++
        ldx x_nb
        dex
jc1     lda $ffff,x
        sta b0,x
        dex
        bpl jc1
++
        ldy #0
mloop
        ldx #0
        lda mz                  ; ab Koordinate 32 sind die Werte vorzeichenbehaftet
        cmp #32
        bcc +
        ldx #$80
+       stx mx
        inc mz
        lda mz
        cmp #40
        bne +
        lda #0
        sta mz
+       lda base,y
        eor mx
        sta mt
jz1     lda $ffff,y             ; Weg bis zur neuen Startpose
        eor mx
        sec
        sbc mt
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
        and #7
        beq clfirst
        lda m
        !for .n, 0, 3 { sta clst+2+3*.n }
cls1    !for .n, 0, 3 { sta clx+2+3*.n }
        lda leer
cly     nop                     ; mit freien Zeilen: dey
clst    !for .n, 0, 3 { sta $d000+64*.n,y }
        dey
clx     !for .n, 0, 3 { sta $d000+64*.n,y }
        dey
        dex
        bne clst
        rts
clfirst tya                     ; Spalte 0 enthaelt die Zeichen fuer Rand und Texte
        clc
        adc #64
        tay
cllast  lda m                   ; drei Spalten ab Y
        !for .n, 0, 2 { sta cl4+2+3*.n }
cls2    !for .n, 0, 2 { sta cl5+2+3*.n }
        lda leer                ; nur Spalten 28-30 loeschen, $ffc0-$ffff bleibt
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
        sta cls2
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
        sta cls2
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
; ============================================================
;  Strichmaennchen im Low-Poly-Player (nur bei gemischtem Ablauf)
;  Es entsteht aus denselben Punkten wie der Koerper. Seine Zeropage
;  liegt da, wo der Fueller sonst die Kanten der Flaechen hat
; ============================================================
knochen ldx #7                  ; Kopf bis Haende
-       ldy k_k2,x
        lda cur,y
        sta k_sx,x
        lda cur+1,y
        sta k_sy,x
        dex
        bpl -
        ldx #7                  ; Hueften bis Zehen
-       ldy k_k2+8,x
        lda cur,y
        sta k_sx+9,x
        lda cur+1,y
        sta k_sy+9,x
        dex
        bpl -
        lda k_sx+9                ; Beckenmitte
        clc
        adc k_sx+10
        ror
        sta k_sx+8
        lda k_sy+9
        clc
        adc k_sy+10
        ror
        sta k_sy+8
        ldy back
        lda k_bufhi,y
        sta k_tofhi
        clc
        adc #$07
        sta k_tofhi+1
        adc #$08
        sta k_tofhi+2
        lda #0
        sta k_toflo
        lda #$c0
        sta k_toflo+1
        lda #$80
        sta k_toflo+2
        lda #k_NB-1
        sta k_i
k_kn1   ldx k_i
        ldy k_boneb,x
        lda k_bonea,x
        ldx cfg_fast            ; Bones+: Schultern direkt mit der Huefte verbinden
        cpx #7
        bne +
        ldx k_i
        cpx #7
        bcc +
        cpx #10
        bcs +
        ldy k_plusb-7,x
        lda k_plusa-7,x
+       tax
        lda k_sx,x
        sta k_lx0
        lda k_sy,x
        sta k_ly0
        lda k_sx,y
        sta k_lx1
        lda k_sy,y
        sta k_ly1
        jsr k_stutz
        dec k_i
        bpl k_kn1
        lda #k_NJ-1
        sta k_i
k_kn2   lda cfg_fast            ; Bones+: ohne Beckenmitte
        cmp #7
        bne +
        lda k_i
        cmp #8
        beq k_kn3
+       ldx k_i
        lda cfg_clip-1          ; Gelenke unter der Schnittkante fehlen
        cmp k_sy,x
        bcc k_kn3
        jsr k_joint
k_kn3   dec k_i
        bmi k_kn4
        bne k_kn2
        lda e_kr                ; Gelenk 0 = Kopf: Punkt oder Kreis
        beq k_kn2
        jsr k_kreis
k_kn4   lda cfg_scan            ; jede zweite Zeile wieder frei machen
        lsr
        bcc +
        jmp k_zeilen
+       rts
; Linie an der Schnittkante abschneiden: Punkt 0 innen, Punkt 1 aussen,
; der Schnitt wird durch Halbieren gesucht
k_stutz lda cfg_clip-1
        cmp k_ly0
        bcs k_stu1
        cmp k_ly1
        bcc k_stu4                ; beide Enden darunter: nichts zu sehen
        ldx k_ly0                 ; Enden tauschen
        ldy k_ly1
        stx k_ly1
        sty k_ly0
        ldx k_lx0
        ldy k_lx1
        stx k_lx1
        sty k_lx0
k_stu1  cmp k_ly1
        bcs k_stu3                ; beide Enden sichtbar
        lda k_lx0
        sta k_dx
        lda k_ly0
        sta k_dy
        ldy #7
k_stu2  lda k_dy                  ; Mitte zwischen innen und aussen
        clc
        adc k_ly1
        ror
        tax
        lda k_dx
        clc
        adc k_lx1
        ror
        cpx cfg_clip-1
        bcs +
        sta k_dx                  ; Mitte ist innen
        stx k_dy
        jmp ++
+       sta k_lx1
        stx k_ly1
++      dey
        bne k_stu2
        lda k_dx
        sta k_lx1
        lda k_dy
        sta k_ly1
k_stu3  jmp k_line
k_stu4  rts
; Kopf: Kreis mit Radius e_kr um Punkt 0, Zeile fuer Zeile gefuellt
k_kreis lda e_kr
        asl
        sta k_cnt                 ; noch so viele Zeilen + 1
        sec
        lda k_sy
        sbc e_kr
        sta k_yc
        ldx e_kr                ; halbe Breiten fuer diesen Radius
        lda k_krtab-4,x
        sta k_tx
        ldx #0
        stx k_rowi
k_kr1   lda k_rowi                ; Abstand zur Mitte
        sec
        sbc e_kr
        bcs +
        eor #$ff
        adc #1
+       clc
        adc k_tx
        tax
        lda k_krw,x
        sta k_m
        lda k_sx                  ; rechts, dann links
        clc
        adc k_m
        sta k_lx1
        lda k_sx
        sec
        sbc k_m
        ldy k_yc
        jsr k_setptr
        lda k_lmtab,x
        sta k_lmask
        lda k_sub                 ; Anzahl der Bytes
        lsr
        lsr
        lsr
        sta k_tmp
        lda k_lx1
        lsr
        lsr
        lsr
        sec
        sbc k_tmp
        sta k_stp
        ldy k_yc
k_kr2   lda #$ff
        ldx k_stp
        bne +
        lda k_lx1                 ; letztes Byte: rechten Rand abschneiden
        and #7
        tax
        lda k_krr,x
+       and k_lmask
k_inv3  eor #0
        sta k_m
        lda (p0),y
        ora k_m
        sta (p0),y
        lda #$ff
        sta k_lmask
        lda p0
        clc
        adc #64
        sta p0
        bcc +
        inc p0+1
+       dec k_stp
        bpl k_kr2
        inc k_yc
        inc k_rowi
        dec k_cnt
        bpl k_kr1
        rts
k_krr   !byte $80,$c0,$e0,$f0,$f8,$fc,$fe,$ff
k_krtab !byte 0,5,11,18,26,35,45
k_krw   !byte 4,4,4,3,2,5,5,5,4,3,2,6,6,6,5,5,4,2,7,7,7,6,6,5,4,2,8,8,8,7,7,6,6,4,2,9,9,9,9,8,8,7,6,5,3,10,10,10,10,9,9,8,7,6,5,3
k_k2    !for .n, 0, 15 { !byte 2*.n }
k_bufhi !byte $d0,$e8
k_flag  !for .n, 0, 191 { !byte (.n>>6)|(((.n&63)=0)|((.n&63)=63))*128 }
; ============================================================
;  Zeiger setzen: A = x (linke Kante), Y = Zeile
;  -> p0, p1 = p0+64, pc_ , X = Bit 0-7
; ============================================================
k_setptr sta k_sub
        lsr
        lsr
        lsr
        tax
        lda k_flag,y
        and #3
        tay
        lda k_collo,x
        sta k_pc_
        clc
        adc k_toflo,y
        sta p0
        lda k_colhi,x
        sta k_pc_+1
        adc k_tofhi,y
        sta p0+1
        lda p0
        clc
        adc #64
        sta k_p1
        lda p0+1
        adc #0
        sta k_p1+1
        lda k_sub
        and #7
        tax
        rts

; ============================================================
;  Dicke Linie lx0/ly0 - lx1/ly1
; ============================================================
k_line  lda k_ly1
        cmp k_ly0
        bcs +
        ldx k_ly0                 ; so tauschen, dass y waechst
        sta k_ly0
        stx k_ly1
        lda k_lx0
        ldx k_lx1
        stx k_lx0
        sta k_lx1
+       lda k_ly1
        sec
        sbc k_ly0
        sta k_dy
        ldy #0                  ; Richtung: 0 rechts, 16 links
        lda k_lx1
        sec
        sbc k_lx0
        bcs +
        eor #$ff
        adc #1
        ldy #16
+       sta k_dx
        cmp k_dy
        beq k_steep
        bcc k_steep
        lsr
        adc #0
        cmp k_dy
        bcc k_wide
        beq k_wide
        jmp k_shallow

k_wide  tya
        ora #32
        tay
        lda k_lx0
        sec
        sbc #2
        jmp +
k_steep lda k_lx0
        sec
        sbc #1
+       sty k_tmp
        ldy k_ly0
        jsr k_setptr
        txa
        asl
        ora k_tmp
        tax
        ldy k_ly0
        lda k_jtab,x
        sta k_vec
        lda k_jtab+1,x
        sta k_vec+1
        lda k_ly1
        clc
        adc #1
        sta k_yfin
        jsr k_setye
        lda k_dy
        lsr
        tax
        lda k_dx
        bne +
        ldx k_dy                  ; senkrecht: nie einen Schritt
        lda #1
+       sec
        sbc #1
        sta k_dxm1
        jmp (k_vec)

; ye = min(yfin, naechste Drittelgrenze)
k_setye tya
        ora #63
        clc
        adc #1
        cmp k_yfin
        bcc +
        lda k_yfin
+       sta k_ye
        rts

; Segmentende: fertig oder ins naechste Drittel
k_nextseg cpy k_yfin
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
        lda k_p1
        clc
        adc #$c0
        sta k_p1
        lda k_p1+1
        adc #$07
        sta k_p1+1
        jsr k_setye
        clc
        rts

; Spaltenwechsel; A bleibt erhalten, Carry ist und bleibt 0
!macro kright {
        sta k_tmp
        lda k_p1+1
        sta p0+1
        lda k_p1
        sta p0
        adc #64
        sta k_p1
        bcc +
        inc k_p1+1
        clc
+       lda k_tmp
}
!macro kleft {
        sta k_tmp
        lda p0+1
        sta k_p1+1
        lda p0
        sta k_p1
        sec
        sbc #64
        sta p0
        bcs +
        dec p0+1
+       clc
        lda k_tmp
}
; Ein Zustand je Bitposition: Masken stehen fest im Code.
; X = Fehlerwert, Y = Zeile
!macro kst .w, .left, .k, .tab {
        !if .w { .bits = $f8 } else { .bits = $e0 }
        !if .w { .g = 4 } else { .g = 6 }
        .mr = (.bits << (8-.k)) & 255
.plot   lda (p0),y
        ora #.bits >> .k
        sta (p0),y
        !if .mr {
        lda (k_p1),y
        ora #.mr
        sta (k_p1),y
        }
        iny
        cpy k_ye
        bne +
        jsr k_nextseg
+       txa
        sbc k_dxm1                ; Carry ist 0, also - dx
        bcc .step
        tax
        bcs .plot               ; immer
.step
        !if .left {
          .n1 = (.k+7)&7
          .n2 = (.k+6)&7
          !if .k = 0 { +kleft }
        } else {
          .n1 = (.k+1)&7
          .n2 = (.k+2)&7
          !if .k = 7 { +kright }
        }
        adc k_dy
        !if .w {
        bcs .one
        !if .left {
          !if .k = 1 { +kleft }
        } else {
          !if .k = 6 { +kright }
        }
        adc k_dy
        tax
        jmp (.tab+.n2*2)
.one
        }
        tax
        !if .n1 = (7*.left) { jmp (.tab+.n1*2) }  ; sonst direkt weiter
}


k_WVON
!align 255,0
k_jtab  !word k_nr0,k_nr1,k_nr2,k_nr3,k_nr4,k_nr5,k_nr6,k_nr7
        !word k_nl0,k_nl1,k_nl2,k_nl3,k_nl4,k_nl5,k_nl6,k_nl7
        !word k_wr0,k_wr1,k_wr2,k_wr3,k_wr4,k_wr5,k_wr6,k_wr7
        !word k_wl0,k_wl1,k_wl2,k_wl3,k_wl4,k_wl5,k_wl6,k_wl7

k_nr0   +kst 0,0,0,k_jtab
k_nr1   +kst 0,0,1,k_jtab
k_nr2   +kst 0,0,2,k_jtab
k_nr3   +kst 0,0,3,k_jtab
k_nr4   +kst 0,0,4,k_jtab
k_nr5   +kst 0,0,5,k_jtab
k_nr6   +kst 0,0,6,k_jtab
k_nr7   +kst 0,0,7,k_jtab
k_nl7   +kst 0,1,7,k_jtab+16
k_nl6   +kst 0,1,6,k_jtab+16
k_nl5   +kst 0,1,5,k_jtab+16
k_nl4   +kst 0,1,4,k_jtab+16
k_nl3   +kst 0,1,3,k_jtab+16
k_nl2   +kst 0,1,2,k_jtab+16
k_nl1   +kst 0,1,1,k_jtab+16
k_nl0   +kst 0,1,0,k_jtab+16
k_wr0   +kst 1,0,0,k_jtab+32
k_wr1   +kst 1,0,1,k_jtab+32
k_wr2   +kst 1,0,2,k_jtab+32
k_wr3   +kst 1,0,3,k_jtab+32
k_wr4   +kst 1,0,4,k_jtab+32
k_wr5   +kst 1,0,5,k_jtab+32
k_wr6   +kst 1,0,6,k_jtab+32
k_wr7   +kst 1,0,7,k_jtab+32
k_wl7   +kst 1,1,7,k_jtab+48
k_wl6   +kst 1,1,6,k_jtab+48
k_wl5   +kst 1,1,5,k_jtab+48
k_wl4   +kst 1,1,4,k_jtab+48
k_wl3   +kst 1,1,3,k_jtab+48
k_wl2   +kst 1,1,2,k_jtab+48
k_wl1   +kst 1,1,1,k_jtab+48
k_wl0   +kst 1,1,0,k_jtab+48

; ------------------------------------------------------------
;  flache Linie: 3 Zeilen hoch, Pixel werden je Byte gesammelt
; ------------------------------------------------------------
k_shallow ldx #$e6                ; INC zp
        cpy #0
        beq +
        lda k_lx1                 ; von links nach rechts laufen
        sta k_lx0
        lda k_ly1
        sta k_ly0
        ldx #$c6                ; DEC zp
+       stx k_shdir
        lda k_dx
        clc
        adc #1
        sta k_cnt
        ldy k_ly0
        sty k_yc
        lda k_lx0
        jsr k_setptr
        lda k_lmtab,x
        sta k_lmask
        txa
        asl
        tax
        lda k_shtab,x
        sta k_vec
        lda k_shtab+1,x
        sta k_vec+1
        lda k_dx
        lsr
        tax
        sec
        jmp (k_vec)

; A = Maske bis zum aktuellen Bit
k_flush and k_lmask
k_inv1  eor #0
        sta k_m
        ldy k_yc
        lda k_flag,y
        bmi k_slowfl
        dey
        lda (p0),y
        ora k_m
        sta (p0),y
        iny
        lda (p0),y
        ora k_m
        sta (p0),y
        iny
        lda (p0),y
        ora k_m
        sta (p0),y
        rts
k_slowfl stx k_tmp
        dey
        ldx #3
-       tya
        pha
        lda k_flag,y
        and #3
        tay
        lda k_pc_
        clc
        adc k_toflo,y
        sta k_pt
        lda k_pc_+1
        adc k_tofhi,y
        sta k_pt+1
        pla
        tay
        lda (k_pt),y
        ora k_m
        sta (k_pt),y
        iny
        dex
        bne -
        ldx k_tmp
        rts

k_stepy
k_shdir inc k_yc
        ldy k_yc
        lda k_flag,y
        bpl +
        and #3
        tay
        lda k_pc_
        clc
        adc k_toflo,y
        sta p0
        lda k_pc_+1
        adc k_tofhi,y
        sta p0+1
+       rts

k_shcol lda #$ff
        sta k_lmask
        lda k_pc_
        clc
        adc #64
        sta k_pc_
        bcc +
        inc k_pc_+1
        clc
+       lda p0
        adc #64
        sta p0
        bcc +
        inc p0+1
+       rts

!macro ksh .k {
        dec k_cnt
        bne +
        lda #($ff << (7-.k)) & 255
        jsr k_flush
        rts
+       txa
        sec
        sbc k_dy
        bcc .s
        tax
        !if .k = 7 {
        lda #$ff
        jsr k_flush
        jsr k_shcol
        jmp k_sh0
        } else {
        jmp .nx
        }
.s      adc k_dx
        tax
        lda #($ff << (7-.k)) & 255
        jsr k_flush
        jsr k_stepy
        !if .k = 7 {
        jsr k_shcol
        jmp k_sh0
        } else {
        lda #$ff >> (.k+1)
        sta k_lmask
        }
.nx
}
k_sh0   +ksh 0
k_sh1   +ksh 1
k_sh2   +ksh 2
k_sh3   +ksh 3
k_sh4   +ksh 4
k_sh5   +ksh 5
k_sh6   +ksh 6
k_sh7   +ksh 7
k_shtab !word k_sh0,k_sh1,k_sh2,k_sh3,k_sh4,k_sh5,k_sh6,k_sh7
k_lmtab !byte $ff,$7f,$3f,$1f,$0f,$07,$03,$01

; ============================================================
;  Gelenk i als Punkt mit 7 Pixel Durchmesser
; ============================================================
k_joint ldx k_i
        lda k_sy,x
        sec
        sbc #3
        sta k_yc
        tay
        lda k_sx,x
        sec
        sbc #3
        jsr k_setptr

        lda k_yc
        and #63
        cmp #58
        bcc +
        jmp k_jslow
+       ldy k_yc
        !for .r, 0, 6 {
        lda (p0),y
        ora k_jl+.r*k_JS,x
        sta (p0),y
        !if .r < 6 { iny }
        }
        lda k_jr+3*k_JS,x           ; ragt der Punkt ins naechste Byte?
k_inv2  eor #0
        bne +
        rts
+       !for .r, 6, 0 {
        lda (k_p1),y
        ora k_jr+.r*k_JS,x
        sta (k_p1),y
        !if .r > 0 { dey }
        }
        rts
k_jslow lda #7
        sta k_rowi
        stx k_tmp
        ldy k_yc
-       ldx k_tmp
        lda (p0),y
        ora k_jl,x
        sta (p0),y
        lda (k_p1),y
        ora k_jr,x
        sta (k_p1),y
        txa
        clc
        adc #k_JS
        sta k_tmp
        iny
        cpy #64
        beq +
        cpy #128
        bne ++
+       lda #255                ; nur Zeiger weiter
        sta k_yfin
        jsr k_nextseg
++      dec k_rowi
        bne -
        rts

k_WBIS
!macro kjrow .a, .b, .right {
        !for .s, 0, 7 {
        !if .right { !byte (.a << (8-.s)) & 255 } else { !byte .a >> .s }
        }
        
}
k_jl    +kjrow $38,$00,0
        +kjrow $7c,$38,0
        +kjrow $fe,$7c,0
        +kjrow $fe,$7c,0
        +kjrow $fe,$7c,0
        +kjrow $7c,$38,0
        +kjrow $38,$00,0
k_jr    +kjrow $38,$00,1
        +kjrow $7c,$38,1
        +kjrow $fe,$7c,1
        +kjrow $fe,$7c,1
        +kjrow $fe,$7c,1
        +kjrow $7c,$38,1
        +kjrow $38,$00,1

k_collo !for .n, 0, 31 { !byte (.n & 3)*64 }
k_colhi !for .n, 0, 31 { !byte .n >> 2 }
k_bonea !byte 0,1,1,2,3,4,5,1,8,8,9,10,11,12,13,14
k_boneb !byte 1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16
k_plusa !byte 2,3,9             ; Bones+: Ersatz fuer 1-8, 8-9 und 8-10
k_plusb !byte 9,10,10

; Zeichenbefehle umstellen: ORA (setzen) <-> AND (ausstanzen). Die Stellen
; sucht wsuch einmal am Anfang: LDA (zp),y / ORA ... / STA (zp),y
k_wende lda leer                ; WENDE hat ihn schon umgedreht
        sta k_inv1+1
        sta k_inv2+1
        sta k_inv3+1
        ldx #111                ; Masken der Gelenkpunkte
-       lda k_jl,x
        eor #255
        sta k_jl,x
        dex
        bpl -
        ldx k_wn
k_we1   dex
        lda k_wlo,x
        sta k_p1
        lda k_whi,x
        sta k_p1+1
        ldy #0
        lda (k_p1),y
        eor #$20                ; ORA $09/$05/$1D <-> AND $29/$25/$3D
        sta (k_p1),y
        and #$0f
        cmp #$09
        bne +
        iny
        lda (k_p1),y              ; Maske steht im Befehl
        eor #255
        sta (k_p1),y
+       cpx #0
        bne k_we1
        rts
k_wsuch lda #<k_kreis
        sta k_p1
        lda #>k_kreis
        sta k_p1+1
        ldx #0
k_ws1   ldy #0
        lda (k_p1),y
        cmp #$b1
        bne k_ws3
        ldy #2
        lda (k_p1),y
        ldy #4
        cmp #$05
        beq k_ws2
        cmp #$09
        beq k_ws2
        cmp #$1d
        bne k_ws3
        iny
k_ws2   lda (k_p1),y
        cmp #$91
        bne k_ws3
        lda k_p1
        clc
        adc #2
        sta k_wlo,x
        lda k_p1+1
        adc #0
        sta k_whi,x
        inx
k_ws3   inc k_p1
        bne +
        inc k_p1+1
+       lda k_p1
        cmp #<k_WBIS
        lda k_p1+1
        sbc #>k_WBIS
        bcc k_ws1
        stx k_wn
        rts
k_wn    !byte 0
k_wlo   !fill 100,0
k_whi   !fill 100,0
; Nach dem Zeichnen: ungerade Zeilen der neuen Figur wieder frei machen.
; Dafuer loescht CLEARBUF noch einmal, nur beginnt es eine Zeile tiefer
k_zeilen
        lda #$ea                ; nop
        sta cly
        sta clz
        jsr clearbuf
        lda #$88                ; dey
        sta cly
        sta clz
        rts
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
irq1    +splitr d018b, irq2, 185, 122
irq2    +splitr d018c, irqt, 216, 186
irq3    +split d018a, irqm, 63, 0          ; oberer Rand: weitere Gelegenheit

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
; Spiegelbild: die Spalten x_mc bis x_mn des fertigen Puffers seitenverkehrt
; in die Spalten 31-x_mc bis 31-x_mn kopieren
spiegel lda x_dbl
        cmp #3
        beq +
        rts
+       lda x_rev
        sta sg2+1
        lda cfg_fast            ; Strichmaennchen: eigene Tabelle dahinter
        cmp #6
        lda x_rev+1
        adc #0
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
        lda d16                 ; laufende Farben brauchen einfarbige Zeichen
        ldx e_tm
        cpx #2
        bne +
        lda #$08
+       sta $d016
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
        pla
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
        lda e_bm
        cmp #2
        bne +
        lda #$08
        sta $d016
+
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
        lda e_fn                ; neue Farbstimmung mit dem naechsten Schlag
        sec
        sbc #3
        sta ridx
        ldx e_fs
        dex
        stx rfa
        lda e_r1
        sta rrow
        lda #0
        sta rfe
        lda szn+23              ; Strichmaennchen sind einfarbig in voller Aufloesung
        and #7
        cmp #6
        bcc +
        lda szn                 ; im Tunnel bleibt der Mehrfarbenmodus an: Farben
        and #32                 ; 0-7 zeigen auch dort jedes Pixel einzeln
        bne +
        lda #$08
        bne ++
+       lda #$18
++      sta d16
        lda szn+23              ; andere Figur: ihre Farben gelten sofort
        cmp stfarb
        sta stfarb
        bne szfarb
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
        lda szn+20
        sta cfg_col1
        lda szn+21
        sta cfg_col2
        lda e_fl                ; Zeile fuer Zeile umfaerben, ausser im Tunnel
        and #32
        bne +
        lda e_r1
        sta rfe
+
        lda schnell
        beq +
        jsr farb
+       lda cfg_col1
        sta $d022
        lda schnell
        beq +
        jsr farb
+       lda cfg_col2
        sta $d023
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
; Fuellmuster umstellen: Farbcode 3 (Farb-RAM) <-> 0 (Hintergrund)
wende   lda leer
        eor #255
        sta leer
        ldx #15
-       ldy cfg_pat,x
        lda pat2,x
        sta cfg_pat,x
        tya
        sta pat2,x
        dex
        bpl -
        rts
wsuch   ldx #15                 ; zweite Fassung der Muster
we1     lda cfg_pat,x
        sta p0
        ldy #4
-       asl p0                  ; oberes Bitpaar nach A
        rol
        asl p0
        rol
        and #3
        beq +
        cmp #3
        bne ++
+       eor #3
++      sta p0+1
        asl pat2,x
        asl pat2,x
        lda pat2,x
        ora p0+1
        sta pat2,x
        lda #0
        dey
        bne -
        dex
        bpl we1
        rts
pat2    !fill 16,0
; Figur des Eintrags: Bits 0-2 Art (0 fein, 1 einfacher, 2 39 Polygone,
; 3 31 Polygone, 5 Schatten, 6 Bones, 7 Bones+), Bit 3 jede zweite Zeile
; frei, Bit 4 halbe Hoehe. Schon vor dem Rechnen der Pose umstellen
stil    lda swnext
        bne +
        rts
+       ldx jpos
        lda bu1+1
        sta st1+1
        lda bu1+2
        sta st1+2
        lda bu2+1
        sta st2+1
        lda bu2+2
        sta st2+2
st1     lda $ffff,x
        sta p0
st2     lda $ffff,x
        sta p0+1
        ldy #23
        lda (p0),y
        cmp stilw
        bne +
        rts
+       sta stilw
        inc stneu
        tax
        and #7
        sta cfg_fast
        txa
        lsr
        lsr
        lsr
        sta cfg_scan
;@STILK@
        jsr scan
        lda e_r0f+1             ; nur eine Art Koerper im Ablauf?
        ora e_r1f+1
        beq st9
        ldx cfg_fast
        ldy stfam,x
        bmi st9                 ; Strichmaennchen brauchen kein Modell
        cpy #4
        beq st5                 ; Schatten: keine Schattierung
        tya
        lsr
        cmp e_sf
        beq st5
        sta e_sf
        tya
        pha
        jsr sttau
        pla
        tay
st5     lda e_r0f,y             ; Ringe und Breiten
        sta p0
        lda e_r0f+1,y
        sta p0+1
        jsr stziel
        lda st_eins
        sta stn
st6     ldy #71
-       lda (p0),y
        sta (ptr),y
        dey
        bpl -
        lda p0
        clc
        adc #72
        sta p0
        bcc +
        inc p0+1
+       jsr stnaech
        dec stn
        bne st6
st9     rts
; Schattierung beider Koerper austauschen, 768 Bytes je Person
sttau   lda e_sa
        sta p0
        lda e_sa+1
        sta p0+1
        jsr stziel
        lda st_eins
        sta stn
st7     lda ptr                 ; sie beginnt 104 Bytes hinter den Ringen
        clc
        adc #104
        sta ptr
        bcc +
        inc ptr+1
+       ldx #3
        ldy #0
-       lda (p0),y
        pha
        lda (ptr),y
        sta (p0),y
        pla
        sta (ptr),y
        iny
        bne -
        inc p0+1
        inc ptr+1
        dex
        bne -
        dec ptr+1               ; zurueck zum Anfang des Modells
        dec ptr+1
        dec ptr+1
        lda ptr
        sec
        sbc #104
        sta ptr
        bcs +
        dec ptr+1
+       jsr stnaech
        dec stn
        bne st7
        rts
stziel
        lda #<cfg_rings
        sta ptr
        lda #>cfg_rings
        sta ptr+1
        rts
stnaech lda ptr                 ; Modell der naechsten Person
        clc
        adc #<840
        sta ptr
        lda ptr+1
        adc #>840
        sta ptr+1
        rts
stilan  lda cfg_scan            ; am Anfang gilt der Stil des ersten Eintrags
        asl
        asl
        asl
        ora cfg_fast
        sta stilw
        sta stfarb
        rts
stfam   !byte 0,0,2,2,2,4,128,128 ; Art -> Lage der Adresse ihrer Ringe
stilw   !byte 0
stneu   !byte 0
stfarb  !byte 0
stn     !byte 0
st_eins !byte 1
d16     !byte $18               ; $D016 im Feld der Figur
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
        lda stneu               ; andere Figur: ebenfalls alles zugleich umschalten
        beq +
        lda #0
        sta stneu
        lda but
        cmp invan
        bne vo2
        jmp vo3
+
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
        jsr k_wende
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
        tya
        asl
        asl
        asl
        tax
        ldy #8
        lda #255
-       sta cmin,x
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
mring   !for .n, 0, 63 { !byte ((.n >> 4) & 1) * (255-8) + 8 }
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

regen   lda e_fl                ; Low Poly: neue Farbstimmung nach einigen Schlaegen
        and #8
        bne +
        jmp regweg
+       lda trig
        beq rg1
        inc rfa
        lda rfa
        cmp e_fs
        bcc rg1
        lda #0
        sta rfa
        lda ridx
        clc
        adc #3
        cmp e_fn
        bcc +
        lda #0
+       sta ridx
        tax
        jsr rt1
        sta $d022
        lda schnell
        beq +
        jsr farb
+       inx
        jsr rt1
        sta $d023
        lda e_r0
        sta rrow
rg1     ldy rrow                ; das Farb-RAM Zeile fuer Zeile nachziehen
        cpy e_r1
        bcs rgx
        ldx ridx
        inx
        inx
        lda zlo,y
        sta rg2+1
        lda zhi,y
        sta rg2+2
        jsr rt1
        ldx #34
rg2     sta $d800,x
        dex
        cpx #4
        bne rg2
        inc rrow
rgx     rts
rt1     lda $ffff,x
        rts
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
        lda e_tm                ; Mehrfarbenmodus erst einschalten, wenn der Text fertig ist
        cmp #2                  ; (eine schnelle CPU ist hier schon zu frueh)
        bne ++
        lda schnell
        bne +
        lda #$16                ; am Ende der Zeile 66, davor waere der Text noch bunt
        sta gzr+1
        lda d16
        ldx #65
        jsr genau
        lda #$18
        sta gzr+1
        jmp ++
+
-       lda $d012
        cmp #67
        bcc -
++      lda d16
        sta $d016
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
fpv     !byte 28,29,30,31,8,9,10,11
fslo    !byte 0,64,128,192,0,64,128,192
fshi    !byte 199,199,199,199,194,194,194,194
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
