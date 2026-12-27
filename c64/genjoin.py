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
;@MXR@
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
;@FIGNEU@
        lda #0
        sta rfe
;@STILD@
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
;@FIG8@
        sta hgf
+
;@FIGCOL@
        lda e_fl                ; Zeile fuer Zeile umfaerben, ausser im Tunnel
        and #32
        bne +
        lda e_r1
        sta rfe
+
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
GK = @GK@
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
;@WENDE@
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
;@DOPPEL@
;@STILW@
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
;@STILV@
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
;@LEERL@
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
;@MXBAU@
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
;@MXBAU@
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

;@UMZUG@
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
mring   !for .n, 0, 63 { !byte ((.n >> 4) & 1) * (255-@SW@) + @SW@ }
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
;@REGEN@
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
;@MULTI@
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
fpv     !byte @F0@,@F1@,@F2@,@F3@,@F4@,@F5@,@F6@,@F7@
fslo    !byte @L0@,@L1@,@L2@,@L3@,@L4@,@L5@,@L6@,@L7@
fshi    !byte @H0@,@H1@,@H2@,@H3@,@H4@,@H5@,@H6@,@H7@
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
"""
KOPF="""        ldx j_first             ; Koepfe: Sprites 0 bis j_first-1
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
+++"""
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
HO="""        lda d16                 ; laufende Farben brauchen einfarbige Zeichen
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
WB='''; Zeichenbefehle umstellen: ORA (setzen) <-> AND (ausstanzen). Die Stellen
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
'''
WP='''; Fuellmuster umstellen: Farbcode 3 (Farb-RAM) <-> 0 (Hintergrund)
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
'''
# Stil der Figur je Eintrag (nur Low Poly)
STILW='''        lda stneu               ; andere Figur: ebenfalls alles zugleich umschalten
        beq +
        lda #0
        sta stneu
        lda but
        cmp invan
        bne vo2
        jmp vo3
+
'''
STILD='''        lda szn+23              ; Strichmaennchen sind einfarbig in voller Aufloesung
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
'''
STIL='''; Figur des Eintrags: Bits 0-2 Art (0 fein, 1 einfacher, 2 39 Polygone,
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
        lda stpers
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
        lda stpers
        sta stn
st7     lda ptr                 ; sie beginnt STO Bytes hinter den Ringen
        clc
        adc #STO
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
        sbc #STO
        sta ptr
        bcs +
        dec ptr+1
+       jsr stnaech
        dec stn
        bne st7
        rts
stziel
;@STZIEL@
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
d16     !byte $18               ; $D016 im Feld der Figur
'''
LEERL={'bones':'''        ldy back                ; nichts mehr zu loeschen
        lda segbase,y
        sta segcnt,y
        ldx jbase,y
        ldy #NJ
        lda #0
-       sta jph,x
        inx
        dey
        bne -
''','poly':'''        ldy back                ; nichts mehr zu loeschen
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
'''}
LEERL['bonesn']=LEERL['bones'].replace('lda segbase,y','lda #0').replace('ldy #NJ','ldy #3*NJ')
LEERL['polyn']='''        ldy back                ; nichts mehr zu loeschen
        tya
        asl
        asl
        asl
        tax
        ldy #8
        lda #255
-       sta cmin,x
        sta cmin+16,x
        sta cmin+32,x
        inx
        dey
        bne -
'''
# Matrix und Bild zusammen umschalten
UZ=['''; Bild anmelden (A = 1: mit Farben und Effekten) und die Zeichenmatrix im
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
''','''umzug   sta umz
        jsr uzan
        jmp uzwart
''']
UZE='''uzan    ldx umz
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
'''
DOP='''        lda buz
        cmp x_dbl
        beq bu7
-       ldx flipreq             ; das letzte Bild gilt noch fuer die alte Zahl
        bne -
        sta x_dbl
        inc mtneu
bu7
'''
def flip(n):
    if n==1: return """flipdone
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
irq0    pha"""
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
    r('        jsr clearbuf\n','        jsr vorher\n')
    if poly:
        mu=n.endswith('n');
        r('        sta ph16\n'+('        ldx cfg_np\n' if mu else '        !for .n, 0, NC-1 { +inter .n }\n'),'        sta ph16\n        jsr stil\n'+('        ldx cfg_np\n' if mu else '        !for .n, 0, NC-1 { +inter .n }\n'))
    if poly:
        r('        lda #0\ncly ','        lda leer\ncly ');r('cllast  lda #0  ','cllast  lda leer')
    else:
        r('        sta jph,x\n        !for','        sta jph,x\n        lda leer\n        !for');r('clsw    lda #0\n','clsw    lda leer\n');r('+       lda #0\n        jmp (vec)\n','+       lda leer\n        jmp (vec)\n');r('        lda #0                  ; leere Zeile\n','        lda leer                ; leere Zeile\n')
        r('flush   and lmask\n        sta m\n','flush   and lmask\ninv1    eor #0\n        sta m\n')
        r('        lda jr+3*JS,x           ; ragt der Punkt ins naechste Byte?\n','        lda jr+3*JS,x           ; ragt der Punkt ins naechste Byte?\ninv2    eor #0\n')
        r('nr0     +st ','WVON\nnr0     +st ');r('jl      +jrow','WBIS\njl      +jrow')
    r('        lda #1\n        sta flipreq\n','        jsr umsch\n')
    if not n.endswith('n'): r('mb4     lda #0                  ; leere Spalte\n','mb4     lda leer                ; leere Spalte\n        and #1\n')
    r('        jsr rewind\n','        jsr eich\n        jsr wsuch\n        jsr jinit\n        jsr rewind\n')
    if poly: r('        jsr jinit\n','        jsr stilan\n        jsr jinit\n')
    r('SCREEN = $cc00\n','SCREEN = $cc00\nTXT  = %-6s      ; Sprites fuer die Texte, 1 KB\n'%BASE[n])
    r('        lda #40\n        sta $d012\n','        lda #36\n        sta $d012\n')
    r('        lda paused\n        eor #1\n        sta paused\n','        lda paused              ; 0 = laeuft, 1 = Pause, 2 = gleich weiter\n        beq +\n        eor #3\n        sta paused\n        jmp fdone\n+       inc paused\n')
    r('+       lda paused\n        bne ++\n        inc ticks\n','+       lda paused\n        beq +\n        jsr pausz\n        jmp ++\n+\n        lda warte               ; die erste Bewegung beginnt auf dem Schlag\n        beq +\n        dec warte\n        bne ++\n        beq ++\n+       inc ticks\n')
    m='splitr' if poly else 'split'
    r('irq2    +%s d018c, irq0, 254, 186'%m,'irq2    +%s d018c, irqt, 216, 186'%m)
    r('irq1    +%s d018b, irq2, 186, 122'%m,'irq1    +%s d018b, irq2, 185, 122'%m)
    a='''        ldx schnell             ; normale CPU: hier ist die Zeile gerade fertig
        beq +
        ldx #.wait              ; schnelle CPU: warten, bis sie fertig ist
-       cpx $d012
        bcs -
+
}
        sta $d018
''';assert t.count(a)==(2 if poly else 1);t=t.replace(a,'''        ldx schnell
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
''')
    k='        lsr $d019\n        jsr sidslot\n';assert t.count(k)==(2 if poly else 1)
    t=t.replace(k,'        lsr $d019\n!if .wait = 122 {\n        jsr str4\n        cli\n        jsr lauf\n        jsr leds\n        sei\n}\n!if .wait = 186 {\n        jsr str8\n        cli\n        jsr bfarb\n        tya\n        pha\n        jsr fliegen\n        pla\n        tay\n        sei\n}\n!if .wait = 0 { jsr oben }\n        jsr sidslot\n')
    m='        sta $d018\n++\n        lda #.line\n' if poly else '        sta $d018\n++\n        jsr flipdone\n        lda #.line\n'
    assert m in t;t=t.replace(m,m.replace('sta $d018\n++\n','sta $d018\n++\n!if .wait = 122 {\n        lda sc3\nspl1    sta $d021\n}\n!if .wait = 186 {\n        lda sc7\nspl2    sta $d021\n}\n'))
    if not poly:
        i=t.index('\nflipdone\n')+1;j=t.index('irq0    pha',i);t=t[:i]+flip(3 if n=='bonesn' else 1)+t[j+len('irq0    pha'):]
    st=STIL.replace(';@STZIEL@\n','        lda cfg_pmod\n        sta ptr\n        lda cfg_pmod+1\n        sta ptr+1\n' if n=='polyn' else '        lda #<cfg_rings\n        sta ptr\n        lda #>cfg_rings\n        sta ptr+1\n').replace('STO','72' if n=='polyn' else '104').replace('stpers','cfg_np' if n=='polyn' else 'st_eins')
    if n!='polyn': st=st.replace('stn     !byte 0\n','stn     !byte 0\nst_eins !byte 1\n')
    global_code=CODE.replace(';@STILV@\n','').replace(';@STILW@\n',STILW if poly else '').replace(';@STILD@\n',STILD if poly else '').replace('; Vor dem Zeichnen: Hat ein neuer Eintrag begonnen, Puffer umstellen\n',(st if poly else '')+'; Vor dem Zeichnen: Hat ein neuer Eintrag begonnen, Puffer umstellen\n')
    c=global_code.replace(';@KOPF@\n','' if poly else KOPF).replace(';@REGEN@\n',MOOD if poly else ROW).replace(';@HIRES@\n',HO if poly else '').replace(';@HIRESU@\n',HU if poly else '').replace(';@MULTI@\n','').replace(';@MULTI2@\n',MU if poly else '').replace(';@FIGNEU@\n',FNP if poly else FNB).replace(';@FIGALT@\n',FAP if poly else '').replace(';@FIGCOL@\n','        lda szn+20\n        sta cfg_col1\n        lda szn+21\n        sta cfg_col2\n' if poly else '').replace(';@DOPPEL@\n','' if n.endswith('n') else DOP).replace(';@WENDE@\n',WP if poly else WB).replace(';@MXBAU@\n','' if n.endswith('n') else '        jsr mxbau\n').replace(';@UMZUG@\n',UZ[n.endswith('n')]+UZE).replace(';@FIG8@\n','').replace(';@LEERL@\n',LEERL[n]).replace(';@MXR@\n','' if n.endswith('n') else '        ldx e_r0\n        dex\n        stx mxr0\n        ldx e_r1\n        dex\n        stx mxr1\n')
    tx=int(BASE[n][1:],16);sh=[tx+0x400+64*i for i in range(4)]+([tx-0x100+64*i for i in range(4)] if poly else [0xd7c0,0xdfc0,0xe7c0,0xefc0])
    c=c.replace('@GK@','3').replace('@SW@','8' if poly else '0')
    for i,a in enumerate(sh): c=c.replace('@F%d@'%i,str((a&0x3fff)//64)).replace('@L%d@'%i,str(a&255)).replace('@H%d@'%i,str(a>>8))
    if poly: r('''        beq cllast
        !for .n, 0, 3 { sta clst''','''        beq cllast
        and #7
        beq clfirst
        lda m
        !for .n, 0, 3 { sta clst''');r('''cllast  lda leer''','''clfirst tya                     ; Spalte 0 enthaelt die Zeichen fuer Rand und Texte
        clc
        adc #64
        tay
cllast  lda m                   ; drei Spalten ab Y
        !for .n, 0, 2 { sta cl4+2+3*.n }
cls2    !for .n, 0, 2 { sta cl5+2+3*.n }
        lda leer''');r('        sta cls1\n        ldx #4','        sta cls1\n        sta cls2\n        ldx #4');r('        sta cls1                ; wieder alle Zeilen\n','        sta cls1                ; wieder alle Zeilen\n        sta cls2\n')

    r('irq3    +split d018a, irq1, 122, 0 ','irq3    +split d018a, irqm, 63, 0 ')
    i=t.index('irq0    pha');k='        lda shown\n';j=t.index(k,i);t=t[:j]+'''        lda umreq               ; Bild, Farben und Effekte zugleich umschalten
        beq +
        lda swnext
        sta swreq
        lda #1
        sta flipreq
        lda #0
        sta swnext
        sta umreq
+
'''+t[j:]
    r('fdone   jsr sidslot\n','''fdone   jsr takt
        lda #1                  ; hier ist Platz fuer die Musik
        sta sidhier
        jsr sidslot
''')
    r('sidslot lda x_rate\n        beq sidrts\n','''sidslot lda x_rate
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
''')
    r('sidacc  !byte 192','sidhier !byte 0\nsidacc  !byte 192')
    k='\n; ============================================================\n;  Angaben zu Musik und Packung (von der App)'
    r(k,c.rstrip('\n')+k)
    t=re.sub(r'\n;  Joystick Port 2',lambda _:'\n;  Join: mehrere Bewegungen nach Ablaufliste, zwei Sprite-Texte\n;  Joystick Port 2',t,count=1)
    open(D+n+'j.asm','w').write(t)
