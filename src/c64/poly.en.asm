; ============================================================
;  C64-MOCAP PLAYER  -  low-poly figure on the C64
;  motion packed (Huffman), SID music in the background
;  Assembler: ACME      acme -f cbm -o mocap.prg mocap.asm
;
;  Filled, shaded faces in multicolour character mode,
;  two picture buffers. Joystick port 2: fire = pause
;
;  Calculated with 128x96 square pixels: each
;  line is written twice, with two offset patterns.
;
;  Memory:
;   $0200-$02ff  vertices and variables
;   $0400-$07ff  table of squares, $c800-$cbff rounded version
;   $0801-$c7ff  player, music and motion data
;   $cc00-$cfff  screen (window of 32x24 characters)
;   $d000-$ffff  two picture buffers of 6 KB each (RAM below I/O+KERNAL)
; ============================================================
; ============================================================
;  DOCUMENTATION
; ============================================================
;  This file is complete: player, settings, music and motion. ACME
;  turns it into exactly the PRG that the app saves.
;
;  CONTENTS
;   1. How the picture is made
;   2. One frame, step by step
;   3. The interrupts of one frame
;   4. Memory
;   5. The packed motion
;   6. Routines from top to bottom
;   9. What you can change easily
;  10. Rules to keep when you change the code
;
; ------------------------------------------------------------
;  1. HOW THE PICTURE IS MADE
; ------------------------------------------------------------
;  The C64 has no fast full-screen bitmap for this, so the player uses
;  characters. The screen shows a window of 32 x 24 characters, and
;  every cell of a third of the window (8 rows) uses another character:
;        character = column * 8 + row
;  So the 64 pixel lines of one column lie one behind the other in
;  memory. A line can be drawn downwards with INY alone:
;        address = buffer + third * $0800 + column * 64 + (y & 63)
;  One character set only has 256 characters = one third. Raster
;  interrupts therefore switch the character set ($D018) twice per
;  frame, at line 122 and at line 186.
;  There are two such buffers of 6 KB: $D000-$E7FF and $E800-$FFFF.
;  One is shown while the other is cleared and drawn. "back" is the
;  number of the hidden one. The swap (flipreq) is done by an
;  interrupt, so you never see a half finished figure.
;  The buffers lie in the RAM below I/O and KERNAL. That is why the
;  main program runs with $01 = $34 (RAM everywhere) and every
;  interrupt switches to $35 (I/O visible) and back at its end.
;
;  The figure is a body model of rings and strips. For every ring the
;  player gets the centre and the direction and calculates the corner
;  points with a table of squares (a*b = f(a+b) - f(a-b)). The strips
;  between two rings are filled as polygons with four corners (FILL).
;  Every polygon gets a brightness from its angle to the light. Eight
;  dither patterns made of three colours give the shading.
;  Calculated is a picture of 128 x 96 points, each of them is written
;  as 2 x 2 pixels in multicolour mode.
;  With half height it is 128 x 48 points of 2 x 4 pixels.
;  The buffer is divided into 8 strips of 4 columns. For each strip
;  cmin/cmax hold the first and last used line, only this part is
;  cleared.
;  The app marks in every pose whether torso and head are straight.
;  Then a simple comparison is enough to find hidden faces.
;
; ------------------------------------------------------------
;  2. ONE FRAME, STEP BY STEP (label MAIN)
; ------------------------------------------------------------
;   a) "ticks" holds how many screen frames have passed since the last
;      picture. The motion moves on by exactly this time. So the speed
;      is always right, no matter how long the drawing takes.
;   b) If a key pose has been passed, NEXTKEY adds the last steps to
;      the pose and FETCH unpacks the next ones.
;   c) The pose between two key poses is interpolated with cfg_frac
;      (macro INTER).
;   d) CLEARBUF removes the old figure from the hidden buffer.
;   e) The parts of the body are drawn from back to front. The app has
;      worked out the order and packed it into the control bytes
;      (b0, b1, b2).
;   f) SPIEGEL makes a mirrored copy if the figure is doubled so.
;   g) flipreq asks for the swap of the buffers, then back to a).
;
; ------------------------------------------------------------
;  3. THE INTERRUPTS OF ONE FRAME
; ------------------------------------------------------------
;  Each interrupt enters the line and the address of the next one.
;   line 254  irq0  swap buffers, count time, joystick, music
;   line  40  irq3  second chance for the swap
;   line 122  irq1  character set for the middle third
;   line 186  irq2  character set for the lower third
;
; ------------------------------------------------------------
;  4. MEMORY
; ------------------------------------------------------------
;   $0002-$00ff  zero page, from $40 on the edges of the polygon
;   $0200-$03ff  corner points, poses and variables
;   $0400-$07ff  table of squares
;   $c800-$cbff  table of squares, rounded
;   $0801-....   BASIC line, player, settings, tables
;   behind it    music and packed motion, wherever there is room
;   $cc00-$cfe7  screen, $cff8-$cfff sprite pointers
;   $d000-$ffff  two picture buffers. The last 6 bytes hold the
;                interrupt vectors, so column 31 is never drawn.
;
;  When the music plays, its zero page is swapped with that of the
;  player (SIDSWAP). So both can use the same addresses.
;
; ------------------------------------------------------------
;  5. THE PACKED MOTION (label "stream", unpacked by FETCH)
; ------------------------------------------------------------
;  A pose is a list of coordinates. Stored is only the start pose,
;  after that only changes from key pose to key pose. Each change is
;  one of 16 levels (table cfg_step), for example 0, 1, 2, 4 ... -1,
;  -2 ... The levels are packed with Huffman codes: frequent levels
;  get short codes. The previous level of the same coordinate selects
;  one of 16 trees, because motions rarely change abruptly.
;   hch0, hch1   the trees, 15 nodes each. For the next bit (0 or 1)
;                they give the next node or, from 240 on, the finished
;                level (value - 240).
;   GETBIT       next bit, highest bit first
;   x_nc         coordinates per step
;   x_nb         control bytes per step. Before each of them one bit:
;                0 = as before, 1 = eight new bits follow.
;   cfg_k        screen frames per key pose
;   cfg_keys     number of steps
;
; ------------------------------------------------------------
;  6. ROUTINES FROM TOP TO BOTTOM
; ------------------------------------------------------------
;  start and time
;   start      switch the screen off, PAL or NTSC?, clear, start interrupts
;   main       main loop, see 2.
;   nextkey    pose := next key pose, then FETCH
;   rewind     the motion is over: start again
;   fetch      unpack the levels of the next step
;  drawing
;   clearbuf   clear the old figure in the hidden buffer
;   colrange   remember strips and lines of the new figure for clearing
;   scan       half height, blank lines: changes the code at the start
;   body       centres and directions of the ten body rings
;   mkpoint    one corner point of a ring
;   fill       fill one polygon, X = brightness, corners in qx/qy
;   fills      the same, but the left edge is that of the last polygon
;   schatt     shadow: one polygon from the outermost corners of two rings
;   matrix     arrange the characters: one figure, centred, twice, mirrored
;   spiegel    copy the figure mirrored into the right half
;  interrupts and music
;   irq0       line 254, see 3.
;   flipdone   things to do right after the swap
;   sidstart   prepare the music
;   sidslot    call the music if it is due
;   sidswap    swap the zero page
;
; ------------------------------------------------------------
;  9. WHAT YOU CAN CHANGE EASILY
; ------------------------------------------------------------
;  In the part behind "cfg":
;   byte 0       brightest colour + 8 (8-15), bytes 2 and 3 the others
;   byte 1       screen frames per key pose: bigger = slower motion
;  Border and background: $D020 and $D021 in "start".
;
; ------------------------------------------------------------
;  10. RULES TO KEEP WHEN YOU CHANGE THE CODE
; ------------------------------------------------------------
;   - Do not touch I/O in the main program without setting $01 to $35
;     first, and set it back to $34 afterwards.
;   - Main program and interrupts share the zero page. Use a free
;     address or save the old value.
;   - Code that writes into itself has labels in front of the
;     instruction, for example "sta label+1".
;   - Parts with !align must stay inside one page, their timing
;     depends on it. ACME reports an error if something does not fit.
;   - The packed motion fits exactly to cfg_step, cfg_k, hch0 and hch1.
;     Change it in the app, not here.
!cpu 6502
NC = 40                 ; coordinates per pose (20 points/vectors)
FB = 23                 ; bytes per key frame: 20 + 3

; --- zero page ---
p0 = $02
vec = $04
q1l = $06               ; pointers for the multiplication
q1h = $08
q2l = $0a
q2h = $0c
str = $0e
pa = $10                ; fill pattern even / odd line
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
qx = $1d                ; 4 corners
qy = $21
tb = $25                ; memory page of the third
lc = $26                ; column p0 points to
rr = $27
i = $28
j = $29
tmp = $2a
tmp2 = $2b
cx = $2c                ; ring centre
cy = $2d
ca = $2e                ; angle, width
cw = $2f
sa = $30                ; angle for the shading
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
ledge = $40             ; left edge per line  (96)
redge = $a0             ; right edge per line (96)

; --- RAM ---
vx = $0200              ; vertices: 60 body/head, 36 arms, 18 leg/neck
vy = $0272
cur = $02e4             ; current pose (40)
b0 = $03d0              ; order of the parts
b1 = $03d1              ; rotation chest/pelvis
b2 = $03d2              ; rotation of the head, head behind
gx = $0310              ; ring centres (10)
gy = $031a
ux = $0324              ; U per ring, V per ring
uy = $032e
wx = $0338
wy = $0342
kx = $034c              ; products per factor (6)
ky = $0352
joy = $0368
base = $0370
lvl = $0398             ; 40 (+1)
an1 = $03c2             ; arm angles L/R
an2 = $03c4
sh2 = $03c6
armb = $03c7
sure = $03cb
shared = $03cc
fset = $03cd
prevf = $03ce
la1 = $03c8              ; leg angles
la2 = $03c9
la3 = $03ca
F0L = $0400             ; x*x
F0H = $0600
F1L = $c800             ; x*x + 128 (rounds)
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
        sta $d011               ; screen off during setup
        sta $d015
        sta $d01a
        lda #$ff
        sta $d019
        lda #$18                ; multicolour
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
        cpy #31                 ; column 31 stays empty (vectors)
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
        ; tables of squares: index i+256 with i = -256..255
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
; set factor A (signed) for mul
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
; A = (Y^$80) * factor / 64, rounded
!macro mul {
        lda (q1l),y
        sec
        sbc (q2l),y
        lda (q1h),y
        sbc (q2h),y
}

; ============================================================
;  main loop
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
-       lda flipreq             ; the finished buffer still has to be shown
        bne -
        jsr clearbuf
        ; ---- order as given by the app ----
        lda #0
        jsr drawarms            ; arms behind the body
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
        jmp main                ; calculate the next pose while

; ============================================================
;  motion data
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
-       sta lvl,x               ; clear the history
        inx
        cpx #NC
        bne -
        lda cfg_keys
        sta keys
        lda cfg_keys+1
        sta keys+1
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
        cpx #NC
        bne fnext
        ; control bytes: 1 bit "new", then 8 bits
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
;  Clear the buffer: the picture is divided into 8 strips of 4 columns.
;  For each strip only from the first to the last used line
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
        lda cmin,x              ; first line, 255 = strip is empty
        cmp #255
        beq cl3
        sta tmp
        lda cmax,x
        sta tmp2                ; last line
        lda #255
        sta cmin,x
        lda #0
        sta cmax,x
cl2     lda tmp2                ; third by third, from bottom to top
        and #$c0
        cmp tmp
        bcs +
        lda tmp
+       sta rc                  ; first line in this third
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
        sta m                   ; memory page
        lda tmp2
        sec
        sbc rc
        lsr
        tax
        inx                     ; number of pairs of lines
        lda tmp2
        and #63
        tay
        jsr clpage
        lda rc
        cmp tmp
        beq cl3
        sbc #1                  ; carry is 1 here
        sta tmp2
        jmp cl2
cl3     inc j
        lda j
        cmp #8
        bne cl1
        jmp colrange
; Which lines does the new figure use in each strip? From the bones plus a margin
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
        sta ex1                 ; last strip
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
        sta ex0                 ; first strip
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
        sta ey1                 ; last line, always odd
        lda ey0
        sec
        sbc segm,y
        bcs +
        lda #0
+       cmp #190                ; entirely below the picture
        bcc +
        lda #190
+       and #$fe
        sta ey0                 ; first line, always even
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

; On memory page m clear X pairs of lines from line Y upwards
clpage  lda m
        cmp #$ff                ; last page: the vectors are at its end
        beq cllast
        !for .n, 0, 3 { sta clst+2+3*.n }
cls1    !for .n, 0, 3 { sta clx+2+3*.n }
        lda #0
cly     nop                     ; with blank lines: dey
clst    !for .n, 0, 3 { sta $d000+64*.n,y }
        dey
clx     !for .n, 0, 3 { sta $d000+64*.n,y }
        dey
        dex
        bne clst
        rts
cllast  lda #0                  ; clear only columns 28-30, $ffc0-$ffff is kept
clz     nop
cl4     !for .n, 0, 2 { sta $ff00+64*.n,y }
        dey
cl5     !for .n, 0, 2 { sta $ff00+64*.n,y }
        dey
        dex
        bne cl4
        rts

; ============================================================
;  torso and head: 10 rings of 6 points
; ============================================================
body    ; S = middle of the shoulders, H = middle of the hips (half sums)
        ldx #1
-       lda cur+4,x
        clc
        adc cur+6,x
        ror
        sta gx+1,x              ; temporary: S in gx+1/gx+2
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
        sta ex1,x               ; direction of the neck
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
        ; U and V vectors per ring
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
        lda cfg_fast            ; box model: rings 2, 5 and 8 are missing
        cmp #2
        bcc +
        lda uring,x
        beq +
        jmp rnext
+
        cpx #5                  ; rings 5 and 6 are tips
        beq rpoint
        cpx #6
        bne rfull
rpoint  ldy ring6,x
        lda gx,x
        lsr
        pha
        lda gy,x
        lsr
hy1     nop                     ; half height: one more lsr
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
        !if .c%3 = 2 {          ; front and back centre: the shadow does not need them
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
        !macro pt .c, .k, .v, .y {      ; centre axis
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
        lda .c                          ; front: c + b1*V +- a1*U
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
        lda .c                          ; back: c - b2*V +- a2*U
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

; draw the strip between two rings. j = ring index*6,
; ptr = shading table for this strip and this rotation
strip6  lda #5
        sta i
        lda #0
        sta prevf
s6l     ldy i
        lda cfg_fast            ; box: sides 0 and 3 do not exist
        cmp #2
        bcc +
        lda nxtu,y
        bpl +
        jmp s6s
+
        lda (ptr),y             ; bit 7: certainly faces backwards
        bit sure
        bpl +
        cmp #$80
        bcc +
        jmp s6n
+       tya
        clc
        adc j
        tax                     ; point q, upper ring
        ldy i
smnx    lda nxt6,y
        clc
        adc j
        tay                     ; point q+1, upper ring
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
        bit sure                ; if the body is straight, it is enough to
        bvc +                   ; check whether the face runs from left to
        lda qx+1                ; right: B + C > A + E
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
+       ; visible? (C-A) x (E-B) > 0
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
        bmi s6vis               ; visible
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

; Draw a strip: shaded or as a shadow
streif  lda cfg_fast
        cmp #5
        beq schatt
        jmp strip6
; Shadow: from the upper and the lower ring take only the two outermost
; corners, that makes one single polygon. If the strip stands more
; upright, these are left and right, if it lies flat, top and bottom
schatt  ldx rc
        lda uoff,x
        clc
        adc j
        sta shu                 ; the other ring
        tay
        ldx j
        lda vy+1,x             ; centre = half the sum of two opposite corners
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
        lda cfg_scan            ; half height: y counts twice
        and #2
        beq +
        asl shy
+       ldx j
        lda vx+1,x             ; centre = half the sum of two opposite corners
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
        ldx sha                 ; move both pairs to the height of the centre of their ring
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
        lda #3                  ; downwards: top left, top right, ...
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
shmit   sec                     ; (sum - y of X - y of Y) / 2
        sbc vy,x
        sec
        sbc vy,y
        cmp #$80
        ror
        rts
shm     !byte 0,0
shv     !byte 0,0,0,0
sha     !byte 0                 ; corners: ring 1 small, large, ring 2 large, small
shb     !byte 0
shc     !byte 0,0
shu     !byte 0
shx     !byte 0
shy     !byte 0
shd     !byte 0
shr     !byte 0
shp     !byte 0,1,2,3, 1,0,3,2, 0,3,2,1, 3,0,1,2 ; clockwise order
; A = rotation 0-15, Y = strip 0-7 -> ptr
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

; box model: skip strip rc (carry = 1) or make it aim at the
; next ring that exists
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
        lda b2                  ; bit 3: torso upright, back faces are certain
        asl                     ; bit 2: torso is straight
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
        ; neck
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
        lda #224                ; neck always dark so that the head stands out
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
        lda b2                  ; bit 1: head is straight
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
;  limbs: rings of 3 points (left, ridge, right)
; ============================================================
; angle from (ex0,ey0) to (ex1,ey1): 0 = right, 64 = down
angle   ldx #0                  ; remember the sign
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
        eor #$ff                ; shallow
        adc #1
        tay
        lda atn,y
        jmp anq
anst    tay                     ; steep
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
anul    clc                     ; both < 0: 128 + a
        adc #128
        rts

; ring around (ex0,ey0) or (ex1,ey1), angle ca, width cw, vertices from X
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
        eor #$7f                ; -cos, offset by $80
        clc
        adc #1
        pha
        lda sin64,y
        eor #$80
        tay
        +mul
        sta tmp                 ; x offset
        pla
        tay
        +mul
        sta tmp2                ; y offset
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
; tip: all three points are the same (cx,cy)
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

; one face across the whole width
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
sl1     ldx cfg_limb,y          ; shadow: ldx #0
        jmp fill

; two faces between ring X and ring X+3, light by angle sa
strip2  lda cfg_fast            ; levels 1, 3 and 5: limbs in one colour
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

; middle angle between A and tmp (short way)
midang  sta tmp2
        lda tmp
        sec
        sbc tmp2
        cmp #$80
        ror
        clc
        adc tmp2
        rts

; precalculate the arms: vertices 60-77 (L) and 78-95 (R)
calcarms
        ldy #1
ca1     sty armb
        ldx armofs,y            ; shoulder in cur: 4 or 6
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
        jsr ringat0             ; shoulder
        ; cap: 0.7*w against the arm direction (rotated offset)
        ldy tmp                 ; x offset = sin*w, y offset = -cos*w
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
        ; forearm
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
        jsr ringat0             ; elbow
        ldy armb
        lda an2,y
        sta ca
        lda cfg_w+2
        sta cw
        lda armv,y
        clc
        adc #9
        tax
        jsr ringat1             ; wrist
        lda ex1                 ; hand: half a forearm further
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
        ldx cfg_fast            ; box: the forearm reaches to the tip of the hand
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

; A = 0: parts behind the body, 1: in front. The near arm comes last.
drawarms
        sta rr
        lda #0
        bit b0                  ; bit 7: left arm is nearer
        bpl +
        lda #1
+       sta armb
        jsr onearm
        lda armb
        eor #1
        sta armb
onearm  ldy armb                ; upper arm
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
        jsr strip1              ; shoulder cap
++
        ldy armb
        lda armv,y
        clc
        adc #3
        tax
        jsr strip2
+       ldy armb                ; forearm and hand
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
        jsr strip1              ; hand
+       rts

; legs: A = 0 behind the torso, 1 in front
drawlegs
        sta rr
        lda #0
        bit b0
        bvc +                   ; bit 6: left leg is nearer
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
+       ldx legofs,y            ; hip 16/18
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
        jsr ringat0             ; hip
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
        jsr ringat0             ; knee
        lda #19                 ; calf at 0.3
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
        ; extend the shin down to the sole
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
        ldx cfg_fast            ; box: no calf
        lda ankofs,x
        tax
        jsr mkring
        ; centre of the heel, moved back by a quarter of the foot length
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
        sta la3                 ; foot angles
        sta ca
        lda cfg_w+11
        sta cw
        ldx #108
        jsr ringat0             ; heel
        lda cfg_w+8
        sta cw
        ldx #111
        jsr ringat1             ; toes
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
;  fill a face: corners qx/qy 0-3 clockwise, X = shade
; ============================================================
; set one byte in both lines; mask .m = bits to keep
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
; write edge top->bottom into table .t
!macro edge .t, .o, .u {
        lda qy+.u               ; .o = upper, .u = lower point
        cmp clipy
        bcs .clip               ; reaches below the cut line
        sta yend
.go     sec
        sbc qy+.o
        tay                     ; Y = height
        lda qx+.u
        sec
        sbc qx+.o
        beq .vert
        bcs .right
        jmp .neg
.clip   ldx qy+.o               ; enter it only down to the cut line
        cpx clipy
        bcc .cut
        jmp .done
.cut    ldx clipy
        stx yend
        bne .go                 ; always
.right  tax                     ; ---- to the right ----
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
.neg    eor #$ff                ; ---- to the left ----
        adc #1
        tax
        lda lg,x
        sec
        sbc lg,y
        tax
        bcs .lflat
        lda exm,x               ; slope - 1, carry is 0 inside the loop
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

; fill: single face. fills: neighbour of the previous face, whose left
; edge is the right one of this face - the tables swap roles.
!macro filler .rt, .lt, .k {
        lda cfg_pat,x
        sta pa
        !if .k = 1 { set1 = * } else { set2 = * }
        lda cfg_pat+8,x
        sta pb
        lda qy                  ; smallest and largest line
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
        cmp clipy               ; nothing is drawn below the cut line
        bcc +
        lda clipy
        sta ymax
+       cmp ymin
        beq .leer
        bcs +
.leer   rts
+       ; four edges: down = right, up = left
        !for .n, 0, 3 {
        !set .b = (.n+1)&3
        lda qy+.b
        cmp qy+.n
        bne +
        jmp ++++
+       bcs +
        jmp +++
+       !if .n = 1 {
        lda shared              ; right edge is still there from the neighbouring face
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
; ---- fill lines ----
; one pass per third; p0 is kept while the column matches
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
.multi   sbc colr,y              ; carry is 0: -(further columns) - 1
        sta tmp
        lda rm,y
        sta fr
        ldy yofs,x
        +plot2 m
        !if .k = 1 { odd2 = *-10 } else { odd5 = *-10 }
        tya
        !if .k = 1 { add3 = *+1 } else { add4 = *+1 }
        adc #63                 ; carry is always 0 here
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
        lda #255                ; p0 has been changed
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
;  Code changes at the start, depending on the options. This way no
;  version costs a check while drawing:
;  Half height (cfg_scan bit 1): the figure has 48 instead of 96 rows,
;  the filler writes each of them into four screen lines
;  Every other line blank (cfg_scan bit 0): writing the odd lines
;  is skipped, clearing takes only the even ones, and
;  dither patterns alternate from row to row
; ============================================================
scan    lda cfg_clip            ; cut line in rows of the filler
        lsr
        sta clipy
        lda cfg_scan
        and #2
        beq +
        lsr clipy
+       ldy #$bd                ; shadow: arms and legs always with pattern 0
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
        ldy #$4a                ; lsr: halve all y values once more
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
        ldx #7                  ; filler: everything as at the start
-       jsr scort
        ldy #2
--      cpx #6                  ; 6 and 7: full bytes in the middle
        bcs +
        lda sckan,y
        jmp ++
+       lda scmit,y
++      sta (p0),y
        dey
        bpl --
        ldy vib,x
        lda #$b1                ; lda (p0),y and eor
        cpx #6
        bcc +
        lda #$91                ; sta (p0),y and jmp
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
        lda #<(vx+6)            ; strips: the next ring again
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
        sta cls1                ; all lines again
        lda #$ea
        sta cly                 ; all lines again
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
        ldx #95                 ; tables for 96 rows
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
sclow   ldx #47                 ; tables for 48 rows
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
        ldx #7                  ; instead of the second line jump to the pieces
-       jsr scort               ; that write lines 2 to 4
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
        lda #$88                ; clearing: even lines only (dey)
        sta sgn
        sta cly
        sta clz
        lda #$2c                ; bit: this place will hold other code
        sta cls1
        ldx #4                  ; and after the first line of a pair straight
-       lda clx1,x              ; on to the next one: dey, dex, bne, rts
        sta clx,x
        lda clx2,x
        sta cl5,x
        dex
        bpl -
        lda cfg_scan
        and #2
        beq sczwei
        ldx #7                  ; half height: write only the third line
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
        ldy vib,x               ; and return right after it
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
        lda #$d0                ; bne, Y is never 0 here
        sta (p0),y
        iny
        lda scnd,x              ; skip this many bytes
        sta (p0),y
        dex
        bpl -
        lda #$20                ; jsr instead of the second pattern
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
; Place that writes X: address to p0, that of its piece to ptr
scort   lda scnl,x
        sta p0
        lda scnh,x
        sta p0+1
        lda vil,x
        sta ptr
        lda vih,x
        sta ptr+1
        rts
sckan   !byte $b1,p0,$45        ; this is what these places look like at the start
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
vie     !byte 10,10,10,10,10,10,4,4 ; entry at the third line
vib     !byte 22,22,22,22,22,22,10,10 ; start of the fourth line
vir     !byte 10,10,10,10,10,10,4,4 ; length of the replaced part
; Half height: lines 2 to 4 of a byte, patterns 1, 2, 2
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
; For each face: solid colours run at full speed, with dither patterns the
; start of each row (row1, row2) first jumps to scw1 or scw2
!macro scset .row, .lt, .sw {
        lda cfg_pat,x
        sta scq
        eor cfg_pat+8,x
        sta pb                  ; difference of the two patterns
        beq +
        lda #$4c                ; jmp .sw
        sta .row
        lda #<.sw
        sta .row+1
        lda #>.sw
        sta .row+2
        rts
+       lda #$b4                ; ldy .lt,x and tya again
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
;  interrupts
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
        inc ticks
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
fdone   jsr sidslot

irq0x   pla
        sta $01
        pla
        tay
        pla
        tax
        pla
nmi     rti

; Splits: change $D018 in the right border of the last line.
; A finished buffer is only shown in the upper or lower border.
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
        ldx schnell             ; normal CPU: the line has just finished here
        beq +
        ldx #.wait              ; fast CPU: wait until it has finished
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
irq3    +split d018a, irq1, 122, 0          ; upper border: another chance

; ============================================================
;  tables
; ============================================================
d018a   !byte $34,$3a
d018b   !byte $36,$3c
d018c   !byte $38,$3e
tbase   !byte $d0,$d8,$e0,$e8,$f0,$f8
cmin    !fill 16, 255           ; used lines per strip
cmax    !fill 16, 0
segend  !byte 32,64,96
clipy   !byte 96                ; nothing is drawn from this row on
nxt6    !byte 1,2,3,4,5,0
nxtu    !byte 255,2,4,255,5,1 ; box: corners 1,2,4,5
uring   !byte 0,0,1,0,0,1,0,0,1,0
uoff    !byte 6,12,0,6,0,6,12,0 ; distance to the lower ring per strip, 0 = skipped
handofs !byte 12,12,9,9,9,9
ankofs  !byte 105,105,102,102,102,102
ring6   !for .n, 0, 9 { !byte .n*6 }
cent    !byte 0,1,19,40,70,80,63,42,1,<-45 ; ring position *64
armofs  !byte 4,6
; segments for the column ranges: from, to (position in cur), margin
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
; 256*2^((n-256)/32): slope below 1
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
; 2^(n/32): slope from 1 up, integer part and fraction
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
; arctangent via logarithms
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
; 64*sin, 320 values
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
; address, masks and column per pixel x = 0-127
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
;  Doubling the figure
; ============================================================
; Character matrix: which column of the buffer is shown where on the screen?
; The figure uses buffer columns 1-15, the mirror image 16-30.
; First prepare at leisure (mxbau), then show in one go (mxzeig)
matrix  jsr mxbau
        jmp mxzeig
; Table mxt: 8 rows of 32 columns, after that the pattern repeats
mxbau   lda x_dbl
        bne +
        rts
+       ldx #0
mb1     txa
        and #31
        tay                     ; screen column
        beq mb4
        cpy #31
        bcs mb4
        lda x_dbl
        cmp #2
        bcs +
        tya                     ; in the centre: 7 columns further right
        sbc #6
        bcc mb4
        beq mb4
        cmp #16
        bcc mb3
        bcs mb4
+       bne mb2                 ; mirror image: its own columns 16-30
        cpy #16
        bcc mb2
        tya                     ; the same characters again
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
mb4     lda #0                  ; empty column
mb5     sta mxt,x
        inx
        bne mb1
        rts
; From top to bottom, a little faster than the beam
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
        ldx #0                  ; line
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
; Mirror image: copy columns x_mc to x_mn of the finished buffer, reversed,
; into columns 31-x_mc to 31-x_mn
spiegel lda x_dbl
        cmp #3
        beq +
        rts
+       lda x_rev
        sta sg2+1
        lda x_rev+1
        sta sg2+2
        lda #2                  ; three character sets per buffer
        sta sgt
sg0     ldx sgt
        lda x_mh,x
        cmp #255
        beq sg9
        pha
        lda x_ml,x
        and #$fe
        sta sgl                 ; first line, even
        pla
sgm     ora #1                  ; last line, with blank lines: and #$fe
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
        sta sgs                 ; page of this character set
        lda x_mc
        sta sgc
sg1     lda sgc                 ; source: column sgc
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
        lda #31                 ; target: column 31 - sgc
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
sgn     nop                     ; with blank lines: another dey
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
mxr0    !byte 0                 ; rows of the figure in the window
mxr1    !byte 24
mxt     !fill 256,0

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
x_dbl   !byte 0                 ; 0 = one figure, 1 = centre, 2 = twice, 3 = mirrored
x_rev   !word 0                 ; table: byte turned from left to right
x_mc    !byte 0                 ; mirror image: first and last column
x_mn    !byte 0
x_ml    !fill 3,0               ; first and last line per third, 255 = empty
x_mh    !fill 3,255
;@EXTEND@
; ============================================================
;  From here on: settings, model and motion data (from the app)
; ============================================================
cfg
cfg_color = cfg         ; colour RAM (colour 0-7, +8 = multicolour)
cfg_k     = cfg+1       ; screen frames per key frame (2-8)
cfg_col1  = cfg+2       ; $d022
cfg_col2  = cfg+3       ; $d023
cfg_fast  = cfg+4       ; 1 limbs in one colour, 2 = 39 faces, 3 = 31, 5 shadow
cfg_keys  = cfg+5       ; number of steps (16 bits)
segm      = cfg+240     ; margin around each of the 13 bones in colrange
cfg_clip  = cfg+255     ; cut line: screen line where the figure ends
cfg_scan  = cfg+7       ; bit 0: every other line blank, bit 1: half height
cfg_step  = cfg+8       ; 16 motion levels
cfg_frac  = cfg+24      ; in-between values: 8 phases x 16
cfg_rings = cfg+152     ; 10 rings x 6 factors
cfg_w     = cfg+212     ; half widths of the limbs
cfg_shade = cfg+256     ; 8 strips x 16 rotations x 6 sides
cfg_limb  = cfg+1024    ; 64 angles x 2 sides
cfg_pat   = cfg+1152    ; pattern even line (8), odd (8)
cfg_init  = cfg+1200    ; start pose
;@DATA@
