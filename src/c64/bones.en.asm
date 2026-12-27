; ============================================================
;  C64-MOCAP PLAYER  -  bones figure on the C64
;  motion packed (Huffman), SID music in the background
;  Assembler: ACME      acme -f cbm -o mocap.prg mocap.asm
;
;  bones figure with 17 joints, head optionally as a large circle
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
;  The figure consists of 17 joints and 16 bones. Each bone is a line
;  3 pixels wide (LINE), drawn by unrolled code with one version for
;  each bit position. Each joint is a dot of 7 pixels (JOINT). The big
;  head is a sprite.
;  Clearing the whole buffer would take too long. While drawing, the
;  player writes down which bytes it touched (segl, segh, segs, sege).
;  Before the next picture only these bytes are cleared.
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
;   e) All bones, then all joints are drawn.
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
;   $0002-$006e  zero page of the player, see the list below
;   $0100-$0165  addresses of the drawn joints (lower half of the stack)
;   $0200-$02bf  flag: does a line lie on the border of a third?
;   $0340-$03ff  poses: base (key pose), lvl (steps), cur (now)
;   $0400-$07ff  list of the bytes to be cleared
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
;   scan       every other line blank: changes the code at the start
;   zeilen     blank the odd lines of the new figure again
;   setptr     A = x, Y = line -> address p0, neighbour column p1, X = bit
;   line       thick line from lx0/ly0 to lx1/ly1
;   shallow    flat lines, collected byte by byte
;   joint      joint i as a dot
;   rec0       remember the bytes of column p0 for clearing (rec1: p1)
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
;   byte 0       colour of the figure (0-15)
;   byte 4       0 = small head like the other joints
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
hx = $65            ; centre of the head for the sprite
hy = $66

; --- RAM tables ---
flag = $0200       ; 192 bytes: line at the border of a third?
jpl  = $0100       ; 2x17 joints in the buffer: address and line
jph  = $0122       ; (lower half of the stack page)
jpy  = $0144
 SEG = $0400 
segl = SEG         ; erase list: address, first line, end line
segh = SEG+$100    ; 128 entries per buffer
segs = SEG+$200
sege = SEG+$300
SPR  = $cbc0       ; sprite for the large head
base = $0340       ; pose at the last key frame
lvl  = $0374       ; level to the next one
cur  = $03a8       ; current pose (interpolated)
sx   = $03dc       ; 17
sy   = $03ed       ; 17 -> $03fd
sqlo = $0400       ; x*x/2, 512 values (3D only)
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
        jsr matrix
        ; head sprite: circle, 21 pixels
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
        sta $d028
        lda cfg_head
        beq +
        ldx x_dbl               ; doubled: two heads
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
        
          !for .n, 0, NJ-1 {
          +inter .n*2, sx+.n
          +inter .n*2+1, sy+.n
          }
        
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
        sta jo
-       lda i
        cmp cfg_weg             ; Bones+: without the centre of the pelvis
        beq ++
        jsr joint
++      dec jo
        dec i
        bmi +
        bne -
        lda cfg_head            ; joint 0 = head: dot or sprite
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
        ; --- switch over ---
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
        ; falls through: fetch the levels of the first step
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
        jmp rewind              ; end: start over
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
;  erase the old figure in the buffer pixel by pixel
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
        sbc segs,x              ; number of lines 1-64
        tay
        lda cltab,y
        sta vec
        ldy sege,x
        dey
clsw    lda #0
        jmp (vec)
clrts   rts
; version for blank lines: only even (bcc) or odd (bcs) lines
clsc    tya
        lsr
clpb    bcc +
        dey
+       lda #0
        jmp (vec)
; at the start: switch clearing to every other line
scan    ldx #0
-       lda #$91                ; 32 times sta (p0),y / dey / dey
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
        ldx #0                  ; entry point for 0 to 64 lines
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
        lda #$fe                ; head on even lines only
        sta hym
        sta sgm+1
        lda #$29                ; and
        sta sgm
        lda #$88                ; dey
        sta sgn
        rts
hym     !byte 255
; After drawing: blank the odd lines of the new figure again.
; The even ones are only cleared by clearbuf before the next frame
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
        lda #0                  ; blank line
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

; entry in the erase list: p0 or p1, lines ys..Y-1
; X is kept, carry is 0 afterwards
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
irq3    +split d018a, irq1, 122, 0          ; upper border: another chance

; ============================================================
;  tables
; ============================================================
bufhi   !byte $d0,$e8
jbase   !byte 0,NJ
segbase !byte 0,128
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
; Head sprites: x of the first and second figure, kxm = upper x bits
kopfpos lda #0
        sta kxm
        lda #46                 ; offset of the first figure
        ldx x_dbl
        cpx #1
        bne +
        lda #102                ; in the centre: 7 columns further right
+       sta kadd
        cpx #2
        bcc ++
        bne +
        lda hx                  ; second figure 120 pixels further right
        clc
        adc #166
        jmp kp1
+       lda #45                 ; mirror image: 301 - x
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
cfg_scan  = cfg+215     ; 1 = every other line stays blank
cfg_init  = cfg+216     ; start pose
;@DATA@
