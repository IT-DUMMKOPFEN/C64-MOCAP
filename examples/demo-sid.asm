
* = $1000
        jmp init
        jmp play
init    lda #0
        ldx #vend-vars-1
-       sta vars,x
        dex
        bpl -
        lda #$1f
        sta $d418
        lda #$f2
        sta $d417
        lda #1
        sta tick
        rts
play    dec tick
        beq +
        jmp frame
+       lda #6
        sta tick
        ldx step                ; Bass, Stimme 2
        ldy bar
        tya
        and #3
        asl
        asl
        asl
        asl
        ora step
        tax
        lda bass,x
        beq ++
        tay
        lda flo-1,y
        sta $d407
        lda fhi-1,y
        sta $d408
        lda #$08
        sta $d40a
        lda #$09
        sta $d40c
        lda #$a8
        sta $d40d
        lda #$40
        sta $d40b
        lda #$41
        sta $d40b
        lda #$60
        sta cut
++      lda bar                 ; Melodie ab Takt 5
        and #7
        sta tmp
        lda song
        beq ++
        lda tmp
        asl
        asl
        asl
        asl
        ora step
        tax
        lda lead,x
        beq ++
        cmp #255
        bne +
        lda #$20
        sta lwave
        bne ++
+       sta lnote
        lda #$20
        sta $d404
        lda #$29
        sta $d405
        lda #$8a
        sta $d406
        lda #$21
        sta lwave
++      lda step                ; Schlagzeug und Akkorde, Stimme 3
        and #3
        bne +
        lda #1
        sta drum
        lda step
        and #4
        beq ++
        lda #20
        sta drum
        bne ++
+       lda #40
        sta drum
++      lda #0
        sta dcnt
        inc step
        lda step
        cmp #16
        bne frame
        lda #0
        sta step
        inc bar
        lda bar
        and #3
        bne frame
        lda bar
        cmp #4
        bcc frame
        lda #1
        sta song
frame   inc vib                 ; Melodie mit Vibrato
        ldy lnote
        beq ++
        lda vib
        and #7
        tax
        lda flo-1,y
        clc
        adc vtab,x
        sta $d400
        lda fhi-1,y
        adc #0
        sta $d401
        lda lwave
        sta $d404
++      lda cut
        sta $d416
        cmp #$18
        bcc +
        sbc #5
        sta cut
+       lda drum                ; 1 = Bassdrum, 20 = Snare, 40 = Akkord
        cmp #40
        beq chord
        ldx dcnt
        cpx #5
        bcs dend
        cmp #1
        bne +
        lda kf,x
        sta $d40f
        lda kw,x
        jmp ++
+       lda sf,x
        sta $d40f
        lda sw,x
++      sta $d412
        lda #$00
        sta $d413
        lda #$f8
        sta $d414
        inc dcnt
        rts
dend    lda #$10
        sta $d412
        rts
chord   lda bar
        and #3
        sta tmp
        asl
        adc tmp
        adc acnt
        tax
        ldy chords,x
        lda flo+36,y
        sta $d40e
        lda fhi+36,y
        sta $d40f
        ldx acnt
        inx
        cpx #3
        bne +
        ldx #0
+       stx acnt
        lda #$07
        sta $d413
        lda #$00
        sta $d414
        lda dcnt
        bne +
        lda #$10
        sta $d412
+       lda #$11
        sta $d412
        inc dcnt
        rts
vtab    !byte 0,4,8,12,16,12,8,4
kf      !byte $40,$14,$0c,$08,$05
kw      !byte $81,$41,$11,$11,$10
sf      !byte $50,$18,$40,$48,$40
sw      !byte $81,$41,$81,$80,$80
bass
        !byte 22,0,22,34,0,22,20,22,22,0,22,34,0,29,32,34
        !byte 18,0,18,30,0,18,17,18,18,0,18,30,0,25,29,30
        !byte 25,0,25,37,0,25,24,25,25,0,25,37,0,32,34,37
        !byte 20,0,20,32,0,20,18,20,20,0,20,32,0,27,30,32
lead
        !byte 58,0,0,61,0,0,65,0,63,0,61,0,60,0,61,0
        !byte 58,0,0,54,0,0,61,0,60,0,58,0,56,0,58,0
        !byte 56,0,0,61,0,0,65,0,68,0,65,0,63,0,61,0
        !byte 60,0,0,63,0,0,56,0,58,0,60,0,63,0,60,255
        !byte 65,0,65,0,63,0,61,0,0,0,58,0,61,0,63,0
        !byte 61,0,61,0,58,0,54,0,0,0,58,0,60,0,61,0
        !byte 65,0,68,0,65,0,61,0,0,0,63,0,65,0,68,0
        !byte 63,0,60,0,56,0,60,0,63,0,0,0,68,0,255,0
chords
        !byte 9,12,16,5,9,12,0,4,7,7,11,14
flo
        !byte 22,39,57,75,95,116,138,161,186,212,240,14,45,78,113,150
        !byte 190,231,20,66,116,169,224,27,90,156,226,45,123,207,39,133
        !byte 232,81,193,55,180,56,196,89,247,157,78,10,208,162,129,109
        !byte 103,112,137,178,237,59,156,19,160,69,2,218,206,224,17,100
        !byte 218,118,57,38,64,137,4,180,156,192,35,200,180,235,114,76
        !byte 128,18,8,104,57,128,69,144,104,214,227,153,0,36,16,255
fhi
        !byte 1,1,1,1,1,1,1,1,1,1,1,2,2,2,2,2
        !byte 2,2,3,3,3,3,3,4,4,4,4,5,5,5,6,6
        !byte 6,7,7,8,8,9,9,10,10,11,12,13,13,14,15,16
        !byte 17,18,19,20,21,23,24,26,27,29,31,32,34,36,39,41
        !byte 43,46,49,52,55,58,62,65,69,73,78,82,87,92,98,104
        !byte 110,117,124,131,139,147,156,165,175,185,196,208,221,234,248,255
vars
tick !byte 0
step !byte 0
bar !byte 0
song !byte 0
tmp !byte 0
lnote !byte 0
lwave !byte 0
vib !byte 0
cut !byte 0
drum !byte 0
dcnt !byte 0
acnt !byte 0
vend
