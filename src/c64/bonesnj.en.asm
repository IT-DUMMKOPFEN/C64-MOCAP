; ============================================================
;  C64-MOCAP PLAYER  -  bones figure on the C64
;  motion packed (Huffman), SID music in the background
;  Assembler: ACME      acme -f cbm -o mocap.prg mocap.asm
;
;  version for 1-3 people at the same time
;  bones figure with 17 joints, head optionally as a large circle
;  Join: several motions from a sequence list, two sprite texts
;  joystick port 2: fire = pause
;
;  Memory:
;   $0200-$07ff  tables and variables (filled at run time)
;   $0801-$cbbf  player, music and motion data
;   $cbc0-$cbff  sprite: large head
;   $cc00-$cfff  screen (window of 32x24 characters)
;   $d000-$ffff  two picture buffers of 6 KB each (RAM below I/O+KERNAL)
;
;  Each buffer consists of 3 character sets. Two raster splits
;  switch between them, which gives 256x192 freely addressable pixels.
;  A column holds 64 lines one after the other.
; ============================================================
!cpu 6502

 NC = 34   ; coordinates per pose
FB = (NC+1)/2                            ; bytes per key frame
 JS = 8   ; line distance of the dot masks
NJ = 17                                  ; joints
NB = 16                                  ; bones

; --- zero page ---
p0 = $02
p1 = $04
pc_ = $06          ; column address without the offset of the third
pt = $08
str = $0a          ; pointer into the motion data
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
toflo = $1c        ; 3 bytes
tofhi = $1f        ; 3 bytes, contains the buffer
back = $22         ; buffer being drawn to
flipreq = $23
ticks = $24
phase = $25
ph16 = $26
keys = $27         ; 16 bits, key frames left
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
d1 = $36           ; $D018 values for the splits
d2 = $37
ang = $38          ; 8.8 angle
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
stp = $5c           ; x steps left in the line
ys0 = $5d           ; first used line in column p0
ys1 = $5e           ; same for p1
segn = $5f          ; next free place in the list
seglim = $60
segcnt = $61        ; 2 bytes: end of list per buffer
tx = $63
jo = $64
hx = $65            ; centres of the heads for the sprites (3)
hy = $68
pn = $6b            ; current person
ptr = $6c
sprm = $6e

; --- RAM tables ---
flag = $0200       ; 192 bytes: line at the border of a third?
jpl  = $c500       ; 2x3x17 joints in the buffer: address and line
jph  = $c566
jpy  = $c5cc
base = $c632       ; pose at the last key frame (3x34)
lvl  = $c698       ; level to the next one
segl = $0400       ; erase list of buffer 0: address, first line, end line
segh = $0500       ; buffer 1 is at $c700-$caff
segs = $0600
sege = $0700
SPR  = $cbc0       ; sprite for the large head
sx   = $03dc       ; 17
sy   = $03ed       ; 17 -> $03fd

SCREEN = $cc00
TXT  = $c000       ; sprites for the texts, 1 KB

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
        sta $d011               ; screen off during setup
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
        and #$fc                ; VIC bank 3
        sta $dd00
        ; PAL or NTSC?
rast1   lda $d012
rast2   cmp $d012
        beq rast2
        bmi rast1
        and #$20                ; last line: PAL $37, NTSC $05/$06
        eor #$20
        sta ntsc
        ; colours: black outside, window in the figure colour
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
        ldy #30                 ; column 31 stays black (vectors)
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
        lda #$34                ; only RAM visible from now on
        sta $01
        ; clear the buffer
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
        ; character matrix: column*8 + row
        lda #<(SCREEN+44)
        sta p0
        lda #>(SCREEN+44)
        sta p0+1
        ldx #0                  ; line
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
        ; head sprite: circle, 21 pixels
        ldx #62
-       lda headspr,x
        sta SPR,x
        dex
        bpl -
        lda #(SPR & $3fff)/64
        sta SCREEN+$3f8
        sta SCREEN+$3f9
        sta SCREEN+$3fa
        lda #$35
        sta $01
        ldx cfg_weg             ; Bones+: connect the shoulders directly to the hips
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
        jsr zeile
        sta $d028
        jsr zeile
        sta $d029
        jsr zeile
        lda cfg_head
        beq +
        ldx cfg_np
        lda sprmask,x
+       sta $d015
        lda #0
        sta $d001
        sta $d003
        sta $d005
        sta $d017
        sta $d01b
        sta $d01c
        sta $d01d
        lda #$34
        sta $01
        ; border table
        ldx #191
-       txa
        asl
        rol
        rol
        and #3
        tay                     ; third 0-2
        txa
        and #63
        beq +
        cmp #63
        bne ++
+       tya
        ora #$80                ; line is at the border
        tay
++      tya
        sta flag,x
        dex
        cpx #255
        bne -
        ldx #101
        lda #0
-       sta jph,x
        dex
        bpl -
        sta segcnt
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
        jsr jinit
        jsr rewind
        ; vectors in RAM (last character, never painted)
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
        lda #$ff                ; reference clock for the turbo detection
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
;  main loop
; ============================================================
main
        ; --- advance time: the tempo is always right ---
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
        ; --- in-between pose ---
        
        ; --- buffer addresses ---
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
        ldx cfg_np
        dex
        stx pn
person  ldy pn                  ; in-between pose of this person to sx/sy
        lda mul34,y
        tay
        lda #0
        sta i
-       !for .n, 0, 1 {
        lda lvl,y
        ora ph16
        tax
        lda base,y
        clc
        adc cfg_frac,x
        ldx i
        !if .n { sta sy,x } else { sta sx,x }
        iny
        }
        inx
        stx i
        cpx #NJ
        bne -
prof1   ; --- bones ---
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
prof2   ; --- joints ---
        lda #NJ-1
        sta i
        ldy back
        clc
        adc jbase,y
        ldy pn
        adc mul17,y
        sta jo
-       lda i
        cmp cfg_weg             ; Bones+: no pelvis centre
        beq ++
        jsr joint
++      dec jo
        dec i
        bmi +
        bne -
        lda cfg_head            ; joint 0 = head: dot or sprite
        beq -
+       ldx pn
        lda sx
        sta hxn,x
        lda sy
        sta hyn,x
        dec pn
        bmi +
        jmp person
+       ldx #2
-       lda hxn,x
        sta hx,x
        lda hyn,x
        sta hy,x
        dex
        bpl -
        ldy back
        lda segn
        sta segcnt,y

prof3   ; --- switch over ---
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
;  motion data
; ============================================================
; A motion has ended: find the next one and move over to it
rewind  dec jrep                ; this motion once more?
        bne jagain
        inc jpos                ; otherwise go on in the sequence list
        lda jpos
        cmp j_no
        bcc +
        lda #255
        sta jinst
        lda e_mr                ; rest until the beat
        sta warte
        lda #0                  ; at the end start again
        sta jpos
+       tax
        lda j_rep,x
        sta jrep
        lda j_ord,x
        sta jclip
        inx                     ; effects of this entry from the next frame on
        stx swreq
jagain  ldx jinst               ; length of the transition from the table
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
        lda j_plo,y             ; start pose of the new motion
        sta jpose+1
        sta jz1+1
        lda j_phi,y
        sta jpose+2
        sta jz1+2
        lda jerst               ; no transition at the very beginning
        bne jerst1
jm1     lda $ffff,x
        beq jload
        sta jmorph
        jmp mstep
jerst1  lda #0
        sta jerst
; take the start pose and begin to unpack
jload   ldx jclip
        lda j_slo,x             ; its packed data
        sta str
        lda j_shi,x
        sta str+1
        lda j_klo,x             ; its length
        sta keys
        lda j_khi,x
        sta keys+1
        ldy #0
jpose   lda $ffff,y
        sta base,y
        lda #0                  ; clear the history
        sta lvl,y
        iny
        cpy x_nc
        bne jpose
        lda #$80
        sta bitb
        jmp fetch
; transition: for each coordinate choose the level that fits the remaining way best
mstep   ldy jmorph
        lda mgew,y              ; share of the remaining way, slower towards the end
        sta mw
        lda e_ml
        sta jl1+1
        lda e_ml+1
        sta jl1+2
        ldy #0
mloop
jz1     lda $ffff,y             ; way to the new start pose
        sec
        sbc base,y
        ldx #0
        bcs +
        eor #$ff
        adc #1
        ldx #32                 ; second half of the table: backwards
+       stx mvz
        lsr                     ; way * share / 256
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
; perform the step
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
; Unpack the next step. The last level of each coordinate
; selects the Huffman tree for the new one.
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
fleaf   and #15                 ; 240-255 = leaf
        sta lvl,x
        inx
        cpx x_nc
        bne fnext
        rts
frefil  jsr getbyte
        jmp fhave
getbit  asl bitb
        bne +
getbyte sty hsy                 ; carry = next bit
        ldy #0
        lda (str),y
        inc str
        bne ++
        inc str+1
++      ldy hsy
        sec                     ; shift in the end marker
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
        jsr jadd                ; on to the last pose
        jmp rewind              ; end: start over
+
        ldx cfg_np
        ldy mul34,x
        dey
-       ldx lvl,y
        lda base,y
        clc
        adc cfg_step,x
        sta base,y
        dey
        bpl -
        jmp fetch

; ============================================================
;  erase the old figure in the buffer pixel by pixel
; ============================================================
clearbuf
        ldy back
        lda jbase,y
        ldx cfg_np
        ldy mul17,x
        sty cnt
        tax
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
        lda segpage,y           ; use the erase list of this buffer
        sta sm0_0+2
        sta sm0_1+2
        sta sm0_2+2
        sta sm0_3+2
        clc
        adc #1
        sta sm1_0+2
        sta sm1_1+2
        sta sm1_2+2
        sta sm1_3+2
        clc
        adc #1
        sta sm2_0+2
        sta sm2_1+2
        sta sm2_2+2
        clc
        adc #1
        sta sm3_0+2
        sta sm3_1+2
        sta sm3_2+2
        sta sm3_3+2
        ldx #0
        stx segn
        lda #255
        sta seglim
        lda segcnt,y
        sta cnt
        cpx cnt
        beq clrts
        lda #>clrun
        sta vec+1
clseg
sm0_0   lda segl,x
        sta p0
sm1_0   lda segh,x
        sta p0+1
sm3_0   lda sege,x
        sec
sm2_0   sbc segs,x              ; number of lines 1-64
        tay
        lda cltab,y
        sta vec
sm3_1   ldy sege,x
        dey
        lda #0
        jmp (vec)
clrts   rts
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

; entry in the erase list: p0 or p1, lines ys..Y-1
; X is kept, carry is 0 afterwards
rec1    stx tx
        ldx segn
        lda p1
sm0_1   sta segl,x
        lda p1+1
sm1_1   sta segh,x
        lda ys1
        jmp +
rec0    stx tx
        ldx segn
        lda p0
sm0_2   sta segl,x
        lda p0+1
sm1_2   sta segh,x
        lda ys0
+       ; 
sm2_1   sta segs,x
        tya
sm3_2   sta sege,x
        inx
        cpx seglim
        bcs +
        stx segn
+       ldx tx
        clc
        rts

; ============================================================
;  set the pointers: A = x (left edge), Y = line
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
;  thick line lx0/ly0 - lx1/ly1
; ============================================================
line    lda ly1
        cmp ly0
        bcs +
        ldx ly0                 ; swap so that y increases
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
        ldy #0                  ; direction: 0 right, 16 left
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
        lda ly1                 ; does the line stay in the same third?
        eor ly0
        and #$c0
        bne +
        lda dy
        beq +
        ; fast version: the end is exactly at the last x step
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
        iny                     ; the joint dot covers the top line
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
        ldx dy                  ; vertical: never a step
        lda #1
+       sec
        sbc #1
        sta dxm1
        jmp (vec)

; ye = min(yfin, next border of a third)
setye   tya
        ora #63
        clc
        adc #1
        cmp yfin
        bcc +
        lda yfin
+       sta ye
        rts

; end of segment: done or on to the next third
nextsg2 jsr rec1                ; the right column was used too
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

; change of column; A is kept, carry is and stays 0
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
; if the stroke reaches the next byte, an entry starts/ends there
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

; One state per bit position: the masks are fixed in the code.
; X = error value, Y = line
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
        sbc dxm1                ; carry is 0, so - dx
        bcc .step
        tax
        bcs .plot               ; always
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
        !if .n1 = (7*.left) { jmp (.tab+.n1*2) }  ; otherwise go straight on
}

; fast version without line compare; step number dx = end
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
        sbc dx                  ; carry is 1
        bcc .step
        tax
        bcs .plot               ; always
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
;  shallow line: 3 lines high, pixels are collected per byte
; ------------------------------------------------------------
shallow ldx #$e6                ; INC zp
        cpy #0
        beq +
        lda lx1                 ; go from left to right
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

; column finished: lines ys0..yc (+/-1) into the list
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

; A = mask up to the current bit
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
sm0_3   sta segl,x
        lda pt+1
sm1_3   sta segh,x
        tya
sm2_2   sta segs,x
        iny
        tya
sm3_3   sta sege,x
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
;  joint i as a dot, 7 pixels wide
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
        lda jr+3*JS,x           ; does the dot reach the next byte?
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
+       lda #255                ; only advance the pointer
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
;  3D: rotation around the vertical axis + perspective
; ============================================================


; ============================================================
;  interrupts
; ============================================================
; after switching: move the head sprite along
flipdone
        lda flipreq
        beq +
        lda #0
        sta flipreq
        sta t_km
        lda hx+2
        clc
        adc #46
        sta t_kx+2
        sta $d004
        rol t_km
        lda hy+2
        clc
        adc #48
        sta t_ky+2
        sta $d005
        lda hx+1
        clc
        adc #46
        sta t_kx+1
        sta $d002
        rol t_km
        lda hy+1
        clc
        adc #48
        sta t_ky+1
        sta $d003
        lda hx
        clc
        adc #46
        sta t_kx
        sta $d000
        rol t_km
        lda hy
        clc
        adc #48
        sta t_ky
        sta $d001
        lda t_km
        ora zmsb
        sta $d010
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
        lda #36
        sta $d012
        lda #<irq3
        sta $fffe
        lda #>irq3
        sta $ffff
        lsr $d019
        ; is the CPU faster than 1 MHz (turbo)? the CIA timer counts at 1 MHz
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

        ; time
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
        lda warte               ; the first motion starts on the beat
        beq +
        dec warte
        bne ++
        beq ++
+       inc ticks
++
        ; joystick port 2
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
fdone   jsr takt
        jsr sidslot

irq0x   pla
        sta $01
        pla
        tay
        pla
        tax
        pla
nmi     rti

; Splits: change $D018 in the right border of the last line.
; A finished buffer is shown at the next split already.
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
        eor flipreq             ; 0 or 1
        sta shown
        tax
        lda .tab,x
!if .wait > 0 {
        ldx schnell             ; normal CPU: the line has just finished here
        beq +
        ldx #.wait              ; fast CPU: wait until it has finished
-       cpx $d012
        bcs -
+
}
        sta $d018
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
irq1    +split d018b, irq2, 186, 122
irq2    +split d018c, irqt, 216, 186
irq3    +split d018a, irqm, 64, 0          ; upper border: another chance

; ============================================================
;  tables
; ============================================================
bufhi   !byte $d0,$e8
jbase   !byte 0,3*NJ
segpage !byte >segl,$c7
mul17   !byte 0,17,34,51
mul34   !byte 0,34,68,102
sprmask !byte 0,1,3,7
hxn     !byte 0,0,0
hyn     !byte 0,0,0
d018a   !byte $34,$3a
d018b   !byte $36,$3c
d018c   !byte $38,$3e
collo   !for .n, 0, 31 { !byte (.n & 3)*64 }
colhi   !for .n, 0, 31 { !byte .n >> 2 }
; joints: 0 head 1 thorax 2 lclavicle 3 rclavicle 4 lhumerus 5 rhumerus
;          6 lhand 7 rhand 8 root 9 lhipjoint 10 rhipjoint 11 lfemur
;          12 rfemur 13 ltibia 14 rtibia 15 lfoot 16 rfoot
bonea   !byte 0,1,1,2,3,4,5,1,8,8,9,10,11,12,13,14
boneb   !byte 1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16
plusa   !byte 2,3,9             ; Bones+: replaces 1-8, 8-9 and 8-10
plusb   !byte 9,10,10

; ============================================================
;  SID music. x_rate = calls per interrupt * 256 (4 interrupts
;  per frame): 64 = once per frame, 0 = no music
; ============================================================
zeile   ldx $d012               ; wait for the next raster line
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

; interrupts triggered by the music itself: just acknowledge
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
        ldx ntsc                ; NTSC: skip every 6th frame
        beq +
        ldx ntscc
        beq sidrts
+       clc
        adc sidacc
        sta sidacc
        bcc sidrts
        tya
        pha
        lda #0                  ; no other interrupt meanwhile, even
        sta $d01a               ; if the music clears the I flag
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

; swap the zero page of the music with that of the graphics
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
sidacc  !byte 192               ; first call in the very first frame
bitb    !byte $80               ; current byte of the bit stream
hsy     !byte 0
sidsp   !byte 0
schnell !byte 0               ; 1 = CPU faster than 1 MHz
cbyt    !byte 0
hroot   !for .n, 0, 15 { !byte .n*15 }
zpsave  !fill 64,0

; ============================================================
;  sequence and texts (join)
;  At the top a short sprite text swinging from side to side,
;  at the bottom an endless scroller made of 8 wide sprites.
;  The sprites are used twice per frame: at the top for text and
;  heads, from line 216 on for the scroller.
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
        bne +                   ; without texts there is motion data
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
        ; light spot and mirror ball (shapes from the app)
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
+       ; scroller: 8 empty sprites (with running colours: completely filled)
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
+       ; draw the top text into its sprites once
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
jrts    lda e_bi                ; from now on only the scroller draws
        sta gxor+1
        rts

; draw character A into sprite t_jb, column t_jc, every row twice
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

; next three characters of the scroller into sprite A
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
        cmp #255                ; end of text: start again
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

; advance the scroller, positions for this frame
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
        lda scst                ; left the screen: refill on the right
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
        ldx scst                ; the left sprite is partly inside the border
        lda #24
        sec
        sbc scoff
        bcs +
        ldy ntsc                ; PAL only counts x up to 503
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

; top text: next position of the swing (table from the app)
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

; top of the screen: set the sprites for the top text and the heads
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
        ldx j_first             ; heads: sprites 0 to j_first-1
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
        lda e_fl                ; rainbow: colour of the row the head is in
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
++        pla
        tay
        rts
; fast CPU: set only one colour per line
farb    stx t_jx
        jsr zeile
        ldx t_jx
        rts

; line 216: set all 8 sprites for the scroller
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
        lda strf+9              ; last stripe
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
-       lda $d012               ; let the heads finish first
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
        and #16
        beq irqt2
-       lda $d012               ; dark again behind the scroller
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
;  colours and effects (join)
;  Running colours: the text sprites are black, the letters are
;  cut out. Behind them are solid characters whose colours
;  move to the left in colour RAM.
; ============================================================
; Once at the start: character 0 empty, 1 full, 2 light segment, 3 and 4 line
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
        lda #24                 ; clear the columns beside the window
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
er2     lda e_tm                ; running colours: text rows solid
        cmp #2
        bne +
        cpx #2
        bcc er3
+       lda e_bm
        cmp #2
        bne er5
        cpx #23
        bcs er3
er5     lda e_al                ; colour stripes: one black line next to each text
        and #16                 ; hides the colour change in the middle of the line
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
        lda #$35                ; and black at first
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
        lda #$2c                ; without colour stripes: STA becomes BIT, otherwise there is
        sta spl1                ; a grey dot at the edge on the C64C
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
        lda e_vs                ; copy of the SID registers 4 to 6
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
        ldx e_tn                ; the first step starts at colour 0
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
; p0 = screen row X
zeiger  lda zlo,x
        sta p0
        lda zhi,x
        sec
        sbc #$0c
        sta p0+1
        rts

; bottom text: blink (sprite colour) or let the colours run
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

; top text: the same, but only below the sprites
tfarb   lda e_tm
        beq tfr
        ldy #0                  ; Y = 1: repaint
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
        lda tpl                 ; first column that is fully covered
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
+       lda tpl                 ; column after the last one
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

; beat: fixed tempo or attack of the third voice, then the background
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
        ldx ntsc                ; NTSC: skip every 6th frame, like the music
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
+       lda $d41c               ; envelope of the third voice
        tax
        sec
        sbc tkalt
        stx tkalt
        bcc tk3
        cmp #20
        bcc tk3
        lda tkpau
        bne tk3
        lda #16                 ; at most 3 beats per second
        sta tkpau
tk2     inc trig
tk3     lda e_fl
        and #2
        beq tk4
        lda trig                ; pulse: a new dark colour that fades in four steps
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
        bne tk4                 ; only every 4th frame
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
        lda e_fl                ; colour stripes: move the gradient on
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
        ldx #9                  ; colours of the 10 stripes, e_gm sets the direction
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
; light organ (runs after the scroller)
leds    lda e_al
        and #1
        bne +
        rts
+       tya
        pha
        ldx #2                  ; one bar per voice
ld1     lda e_fl
        and #1
        bne +
        sta lziel,x             ; switched off: bars sink to 0
        jmp ld4
+       lda e_vc
        beq ldz
        jsr stimme
        sta vt2
        lda #6                  ; up to 6 segments up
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
ldab    lda #0                  ; or 2 down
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
        lda zufall              ; new height 7-20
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
        lda #2                  ; quickly up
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
ld4     ldy lcur,x              ; slowly down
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
; Calculate the envelope of voice X: the SID registers cannot be read,
; so the music also writes them to RAM. Result 0-19
stimme  ldy v7,x
vs1     lda $ffff,y             ; control: is a waveform sounding?
        sta vt1
        and #$f0
        beq v0
        lda vt1
        and #1
        beq v0
        lda von,x
        bne +
        lda #1                  ; new note: rise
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
        lda #255                ; reached the top
        sta vlo,x
        sta vhi,x
        lda #0
        sta vup,x
        beq vout
vfall
vs3     lda $ffff,y             ; decay down to the sustain level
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
v0      lda #0                  ; release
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
; Next entry in the sequence: switch its effects on, tidy up the old ones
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
        rts                     ; same effects: just carry on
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
        and #4                  ; mirror ball
        beq +
        lda smax
+       sta e_sm
        lda szn+1               ; figure
        sta e_fn
        lda szn+2
        sta e_fs
        lda szn+3
        sta rt1+1
        lda szn+4
        sta rt1+2
        lda szn+5               ; colour stripes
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
        ldx #$2c                ; without stripes: BIT instead of STA
        lda e_fl
        and #16
        beq +
        ldx #$8d
+       stx spl1
        stx spl2
        lda e_fl                ; pulse off: black background
        and #2
        bne +
        sta hgf
        lda #16
        sta pst
+
        lda #0                  ; gradient from the start
        sta ridx
        sta rfa
        lda e_r0
        sta rrow
        lda #0
        sta rfe
        lda e_fl
        and #8
        bne szx
        lda szalt
        and #8
        beq szx
        lda e_r1                ; figure back to its colour row by row
        sta rfe
szx     rts
; Rainbow is off: reset two rows of the figure per frame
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
; segment Y of bar X left and right in colour A
ledz    pha
        tya
        eor #$ff
        clc
        adc #24                 ; row = 23 - level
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
        adc #40                 ; column 39 - X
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
        beq lz3                 ; off: empty character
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
rg1     ldy rrow                ; colour one row of the figure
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
        lda rfa                 ; bottom reached: the gradient moves up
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
; Line 64: the top text is finished. Set the light spots of the mirror ball,
; then position and colours of the top text for the next frame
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
        lda e_fl
        and #16
        beq +
        lda #88                 ; next colour stripe
        ldx #1
        jsr strnext
        ldx strf
-       lda $d012               ; in line 67 the VIC stops the CPU
        cmp #66
        bcc -
        stx $d021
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
        lda e_sm
        sta $d01b               ; behind the figure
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
+       cli                     ; colour stripes may interrupt from here on
        inc spz
        lda spz                 ; the ball glitters: two shapes take turns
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
        cmp #104                ; left on the right side: enter again on the left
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
+       lda spz                 ; colour changes slowly, at most one spot per frame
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

; colour stripes: change the background colour at the start of a line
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
isw     lda #0                  ; wait until the line before the change has passed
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
; next interrupt = stripe X in line A
strnext sta $d012
        stx strn
        lda #<irqs
        sta $fffe
        lda #>irqs
        sta $ffff
        rts
; after the splits 122 and 186 a stripe comes next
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
strf    !fill 10,0              ; colours of the stripes
sc3     !byte 0                 ; background from the splits on
sc7     !byte 0
gacc    !byte 255
gfa     !byte 0
hgf     !byte 0                 ; background colour (pulse)

zsatz   !byte $d0,$d8,$e0,$e8,$f0,$f8
zform   !fill 8,0
        !fill 8,255
        !byte $7e,$7e,$7e,$7e,$7e,$7e,$7e,0
        !byte 0,0,0,0,0,0,0,255,255,255,0,0,0,0,0,0
zlo     !for .n, 0, 24 { !byte <($d800+40*.n) }
zhi     !for .n, 0, 24 { !byte >($d800+40*.n) }
rowc    !fill 25,0              ; colour of the figure per row
pulsf   !byte 4,4,6,0,2,2,9,0,6,6,6,0,5,11,11,0,8,9,9,0,12,11,11,0
ledf    !byte 5,5,5,5,5,5,5,5,5,5,5,7,7,7,7,7,2,2,2,2
lcur    !byte 0,0,0,0           ; bars: current height and target
lziel   !byte 0,0,0,0
auflo   !byte 0,0,0,249,224,216,208,151,224,89,45,92,22,178,4,163     ; rise per frame, 16 steps
aufhi   !byte 255,255,255,211,133,90,74,63,50,20,10,6,5,1,1,0
ablo    !byte 0,0,165,195,96,120,144,84,67,78,167,136,212,241,145,90     ; fall per frame
abhi    !byte 255,255,176,117,74,50,41,35,28,11,5,3,2,0,0,0
v7      !byte 0,7,14
vlo     !byte 0,0,0             ; envelopes
vhi     !byte 0,0,0
von     !byte 0,0,0
vup     !byte 0,0,0
vt      !byte 0
vt1     !byte 0
vt2     !byte 0
swreq   !byte 0                 ; entry + 1 whose effects shall apply now
szl     !byte 0
szh     !byte 0
szn     !fill 19,0
szalt   !byte 0
smax    !byte 0
rfe     !byte 0
zufall  !byte $5a
trig    !byte 0                 ; 1 = beat in this frame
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
zmsb    !byte 0                 ; upper x bits in the current zone
smsb    !byte 0                 ; light spots: x, y, shape, colour, speed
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
jpos    !byte 0                 ; position in the sequence list
jrep    !byte 0                 ; repeats left
jclip   !byte 0                 ; current motion
jinst   !byte 255               ; number of the motion since the start of the list
jerst   !byte 1
jmorph  !byte 0                 ; steps left in the transition
mhalb   !byte 0
mw      !byte 0
mvz     !byte 0
mt      !byte 0
mx      !byte 0
mz      !byte 0
warte   !byte 0                 ; frames until the first beat
mgew    !byte 0,255,161,118,93,76,65,57,50,45,41,37,34,32,30,28,26,25,23,22,21,20,19,18,18,17,16,16,15,15,14,14,13,13,13,12,12,12,11,11,11,10,10,10,10,10,9,9,9,9,9,8,8,8,8,8,8,8,7,7,7,7,7,7
t_jb    !byte 0
t_jc    !byte 0
t_jn    !byte 0
t_jl    !byte 0
t_jh    !byte 0
t_jx    !byte 0
scoff   !byte 0                 ; scroller offset 0-47
scst    !byte 0                 ; leftmost sprite
bmsb    !byte 0
t_bx    !fill 8,0
tidx    !byte 0                 ; position of the swing
tdir    !byte 0
tmsb    !byte 0
txs_    !fill 8,0
t_km     !byte 0                 ; heads: upper x bits, x and y
t_kx    !fill 3,0
t_ky     !fill 3,0

; ============================================================
;  sequence and texts (from the app)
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
; ============================================================
;  data about music and packing (from the app)
; ============================================================
ext
;@EXT@
x_str   !word 0                 ; start of the packed motion
x_rate  !byte 0
x_song  !byte 0
x_init  jmp $0000
x_play  jmp $0000
x_nzp   !byte 0
x_nc    !byte 0                 ; coordinates per step
x_nb    !byte 0                 ; control bytes per step
x_zp    !fill 64,0              ; zero page used by the music
hch0    !fill 240,0             ; 16 trees of 15 nodes: target for bit 0
hch1    !fill 240,0             ; target for bit 1, 240 and up = finished level
;@EXTEND@
; ============================================================
;  From here on: settings and motion data (from the app)
; ============================================================
cfg
cfg_color = cfg         ; colour of the figure
cfg_k     = cfg+1       ; screen frames per key frame (2-8)
cfg_head  = cfg+4       ; 1 = head as a large circle
cfg_keys  = cfg+5       ; number of steps (16 bits)
cfg_weg   = cfg+7       ; Bones+: 8 = joint without a dot, otherwise 255
cfg_step  = cfg+8       ; 16 motion levels
cfg_frac  = cfg+24      ; in-between values: 8 phases x 16
headspr   = cfg+152     ; head as a sprite, 63 bytes
cfg_np    = cfg+216     ; number of people
cfg_pinit = cfg+218     ; address of the start poses
                        ; from cfg+224: start poses
;@DATA@
