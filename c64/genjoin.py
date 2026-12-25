# Player fuer "Join": mehrere Bewegungen nach einer Ablaufliste, dazu zwei Sprite-Texte.
# Entsteht aus den vier fertigen Playern: bones -> bonesj, poly -> polyj, bonesn -> bonesnj, polyn -> polynj
import os,re
D=os.path.dirname(os.path.abspath(__file__))+'/../src/c64/'
BASE={'bones':'$c6c0','bonesn':'$c000','poly':'$c300','polyn':'$c200'}
REW="""; Eine Bewegung ist zu Ende: die naechste bestimmen und dorthin uebergehen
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
        stx swreq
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
;@HALB@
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
;@STEUER@
        ldy #0
mloop
;@VORZ@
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
nextkey lda jmorph
        beq +
        jsr jadd
        dec jmorph
        bne mstep2
        jmp jload
mstep2  jmp mstep
+
"""
BVZ="""jz1     lda $ffff,y             ; Weg bis zur neuen Startpose
        sec
        sbc base,y
"""
PVZ="""        ldx #0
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
"""
HALB="""        lsr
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
"""
STEUER="""        lda #0
        sta mz
        cpy mhalb               ; zur Haelfte: Reihenfolge und Drehung der neuen Bewegung
        bne ++
        ldx x_nb
        dex
jc1     lda $ffff,x
        sta @CT@,x
        dex
        bpl jc1
++
"""
CODE="""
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
        ; Lichtpunkt und Discokugel (Formen von der App)
        lda e_sm
        beq +
        lda e_sp
        sta p0
        lda e_sp+1
        sta p0+1
        ldy #191
-       lda (p0),y
        sta TXT+$400,y
        dey
        cpy #255
        bne -
+       ; Lauftext: 8 leere Sprites (mit laufenden Farben: ganz gefuellt)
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
;@HIRES@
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
;@KOPF@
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
;@HIRESU@
        lda e_fl
        and #16
        beq irqt2
-       lda $d012               ; hinter dem Lauftext wieder dunkel
        cmp #235
        bcc -
        lda hgf
        sta $d021
irqt2   jsr regen
irqtx   pla
        sta $01
        pla
        tay
        pla
        tax
        pla
        rti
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
er5     lda e_al                ; Farbstreifen: je eine schwarze Linie neben den
        and #16                 ; Texten deckt den Farbwechsel mitten in der Zeile ab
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
        bpl er1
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
        lda e_xl
        sta sx1+1
        lda e_xl+1
        sta sx1+2
        lda e_xh
        sta sx2+1
        lda e_xh+1
        sta sx2+2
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
        and #27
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
+       lda hgf
        sta $d021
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
str1    lda $ffff,y
        sta strf,x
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
        ldy #18
sz1     lda $ffff,y
        sta szn,y
        dey
        bpl sz1
        lda e_fl
        sta szalt
        lda szn
        sta e_fl
        and #4                  ; Discokugel
        beq +
        lda smax
+       sta e_sm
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
;@FIGNEU@
        lda #0
        sta rfe
        lda e_fl
        and #8
        bne szx
        lda szalt
        and #8
        beq szx
        lda e_r1                ; Figur Zeile fuer Zeile zurueck in ihre Farbe
        sta rfe
;@FIGALT@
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
;@REGEN@
; Zeile 64: oberer Text ist fertig. Lichtpunkte der Discokugel einstellen,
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
+       lda #122
        sta $d012
        lda #<irq1
        sta $fffe
        lda #>irq1
        sta $ffff
        lsr $d019
;@MULTI@
        lda e_fl
        and #16
        beq +
        lda #88                 ; naechster Farbstreifen
        ldx #1
        jsr strnext
        ldx strf
-       lda $d012               ; in Zeile 67 haelt der VIC die CPU an
        cmp #66
        bcc -
        stx $d021
+
;@MULTI2@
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
        lda e_sm
        sta $d01b               ; hinter der Figur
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
        inc spz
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
snl     !byte 0,104,122,0,152,168,186,0,216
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
szn     !fill 19,0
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
spx     !byte 40,130,220,10,170,90,240,66
spy     !byte 160,86,150,190,144,128,96,75
spp     !fill 7,(TXT & $3fff)/64+16
        !byte (TXT & $3fff)/64+17
spc     !byte 1,7,3,13,15,14,10,15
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
;@JOINEND@
"""
KOPF="""        ldx j_first             ; Koepfe: Sprites 0 bis j_first-1
        beq ++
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
++"""
ROW="""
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
"""
MOOD="""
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
"""
HO="""        lda #$18                ; laufende Farben brauchen einfarbige Zeichen
        ldx e_tm
        cpx #2
        bne +
        lda #$08
+       sta $d016
"""
HU="""        lda e_bm
        cmp #2
        bne +
        lda #$08
        sta $d016
+
"""
MU="""        lda e_tm                ; Mehrfarbenmodus erst einschalten, wenn der Text fertig ist
        cmp #2                  ; (eine schnelle CPU ist hier schon zu frueh)
        bne ++
-       lda $d012
        cmp #67
        bcc -
++      lda #$18
        sta $d016
"""
FNB="""        lda #0                  ; Verlauf von vorn
        sta ridx
        sta rfa
        lda e_r0
        sta rrow
"""
FNP="""        lda e_fn                ; neue Farbstimmung mit dem naechsten Schlag
        sec
        sbc #3
        sta ridx
        ldx e_fs
        dex
        stx rfa
        lda e_r1
        sta rrow
"""
FAP="""        lda schnell
        beq +
        jsr farb
+       lda cfg_col1
        sta $d022
        lda schnell
        beq +
        jsr farb
+       lda cfg_col2
        sta $d023
"""
def flip(n):
    k=range(n-1,-1,-1);z=lambda b,i:b if i==0 else f'{b}+{i}'
    s="        lda #0\n        sta flipreq\n        sta t_km\n"
    for i in k: s+=f"        lda {z('hx',i)}\n        clc\n        adc #46\n        sta {z('t_kx',i)}\n        sta $d0{2*i:02x}\n        rol t_km\n        lda {z('hy',i)}\n        clc\n        adc #48\n        sta {z('t_ky',i)}\n        sta $d0{2*i+1:02x}\n"
    return "flipdone\n        lda flipreq\n        beq +\n"+s+"        lda t_km\n        ora zmsb\n        sta $d010\n+       rts\nirq0    pha"
for n in BASE:
    t=open(D+n+'.asm').read();poly=n.startswith('poly')
    def r(a,b):
        global t
        assert t.count(a)==1,(n,t.count(a),a);t=t.replace(a,b)
    i=t.index('\nrewind ')+1;j=t.index('; Naechsten Schritt auspacken',i);ct='ppb' if n=='polyn' else 'b0'
    rew=REW.replace(';@VORZ@\n',PVZ if poly else BVZ).replace(';@HALB@\n',HALB if poly else '').replace(';@STEUER@\n',STEUER.replace('@CT@',ct) if poly else '')
    k=t.index('\nnextkey lda keys\n');e=rew.index('nextkey lda jmorph')
    t=t[:i]+rew[:e]+t[j:k+1]+rew[e:]+t[k+len('\nnextkey '):]
    r('        ora keys+1\n        bne +\n        jmp rewind','        ora keys+1\n        bne +\n        jsr jadd                ; noch bis zur letzten Pose\n        jmp rewind')
    r('        jsr rewind\n','        jsr jinit\n        jsr rewind\n')
    r('SCREEN = $cc00\n','SCREEN = $cc00\nTXT  = %-6s      ; Sprites fuer die Texte, 1 KB\n'%BASE[n])
    r('        lda #40\n        sta $d012\n','        lda #36\n        sta $d012\n')
    r('+       lda paused\n        bne ++\n        inc ticks\n','+       lda paused\n        bne ++\n        lda warte               ; die erste Bewegung beginnt auf dem Schlag\n        beq +\n        dec warte\n        bne ++\n        beq ++\n+       inc ticks\n')
    m='splitr' if poly else 'split'
    r('irq2    +%s d018c, irq0, 254, 186'%m,'irq2    +%s d018c, irqt, 216, 186'%m)
    k='        lsr $d019\n        jsr sidslot\n';assert t.count(k)==(2 if poly else 1)
    t=t.replace(k,'        lsr $d019\n!if .wait = 122 {\n        jsr str4\n        cli\n        jsr lauf\n        jsr leds\n        sei\n}\n!if .wait = 186 {\n        jsr str8\n        cli\n        jsr bfarb\n        sei\n}\n!if .wait = 0 { jsr oben }\n        jsr sidslot\n')
    m='        sta $d018\n        lda #.line\n' if poly else '        sta $d018\n        jsr flipdone\n        lda #.line\n'
    assert m in t;t=t.replace(m,m.replace('sta $d018\n','sta $d018\n!if .wait = 122 {\n        lda sc3\nspl1    sta $d021\n}\n!if .wait = 186 {\n        lda sc7\nspl2    sta $d021\n}\n'))
    if not poly:
        i=t.index('\nflipdone\n')+1;j=t.index('irq0    pha',i);t=t[:i]+flip(3 if n=='bonesn' else 1)+t[j+len('irq0    pha'):]
    c=CODE.replace(';@KOPF@\n','' if poly else KOPF).replace(';@REGEN@\n',MOOD if poly else ROW).replace(';@HIRES@\n',HO if poly else '').replace(';@HIRESU@\n',HU if poly else '').replace(';@MULTI@\n','').replace(';@MULTI2@\n',MU if poly else '').replace(';@FIGNEU@\n',FNP if poly else FNB).replace(';@FIGALT@\n',FAP if poly else '')
    if poly: r('clpage  lda tmp2\n        cmp #$ff                ; letzte Seite: hinten liegen die Vektoren\n        beq cllast\n','''clfirst lda tmp2                ; Spalte 0 enthaelt die Zeichen fuer Rand und Texte
        sta clf+2
        lda #0
        ldx #$c0
clf     sta $ff3f,x
        dex
        bne clf
        rts
clpage  lda tmp2
        cmp #$ff                ; letzte Seite: hinten liegen die Vektoren
        beq cllast
        and #7
        beq clfirst
        lda tmp2
''')
    r('irq3    +split d018a, irq1, 122, 0 ','irq3    +split d018a, irqm, 64, 0 ')
    r('fdone   jsr sidslot\n','fdone   jsr takt\n        jsr sidslot\n')
    k='\n; ============================================================\n;  Angaben zu Musik und Packung (von der App)'
    r(k,c.rstrip('\n')+k)
    t=re.sub(r'\n;  Joystick Port 2',lambda _:'\n;  Join: mehrere Bewegungen nach Ablaufliste, zwei Sprite-Texte\n;  Joystick Port 2',t,count=1)
    open(D+n+'j.asm','w').write(t)
