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
;   7. The sequence: transitions, texts, beat
;   8. The effects and their records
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
;      In front of it VORHER checks if a new entry of the sequence
;      begins and switches the drawing over if needed.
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
;   line 254  irq0  swap buffers, new effects (SZENE), beat (TAKT),
;                   time, joystick, music
;   line  36  irq3  sprites for the top text and the heads (OBEN)
;   line  63  irqm  background colour below the top text, sprites of the
;                   flying objects, top text (PEND, TFARB), moire (TTAKT)
;   line 121  irq1  character set of the middle third, scroller (LAUF),
;                   light organ (LEDS)
;   line 185  irq2  character set of the lower third, flying objects
;                   (FLIEGEN)
;   line 216  irqt  sprites for the scroller
;   line 234  irqu  black behind the scroller, paint the tunnel (TMALEN)
;   colour stripes add up to seven more interrupts (irqs)
;  Long jobs (scroller, objects, tunnel) run inside an interrupt but
;  allow others again with CLI. A line with a fixed time is therefore
;  never missed.
;  GENAU: sprites stop the CPU for a varying time. So that $D018 always
;  changes at the same place, timer A of CIA 2 counts along with the
;  raster line. GENAU reads it and waits exactly the missing cycles.
;  EICH starts the timer once at the beginning.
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
;   TXT          1 KB sprites for both texts, 256 bytes shapes of the
;                flying objects behind it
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
;   stil       set the figure of the next entry (byte 23, see 8.)
;   sttau      swap the shading of two body models
;   knochen    draw the stick figure from the points of the body
;   k_line     thick line, k_joint one joint, k_kreis the head
;   matrix     arrange the characters: one figure, centred, twice, mirrored
;   spiegel    copy the figure mirrored into the right half
;  interrupts and music
;   irq0       line 254, see 3.
;   flipdone   things to do right after the swap
;   sidstart   prepare the music
;   sidslot    call the music if it is due
;   sidswap    swap the zero page
;  sequence and texts
;   jinit      prepare texts and effects
;   pausz      count the frames of a break, see 7.
;   mstep      one step of a transition
;   oben       sprites at the top edge
;   pend       swing of the top text
;   lauf       move the scroller, fill the next sprite
;   gput       draw one character into a sprite
;   bfarb      colours of the scroller
;   tfarb      colours of the top text
;  effects
;   szene      take over the record of a new entry
;   takt       find the beat, pulse and stripes
;   leds       light organ
;   stimme     envelope of one SID voice, calculated along
;   regen      rainbow figure
;   regweg     colour the figure row by row
;   strnext    next colour stripe
;  flying objects
;   fstart     new flight plan
;   flade      copy one shape into its sprite
;   flieg      move all objects
;   fbeweg     one step of flight
;   fort       position, size, shape and colour of one object
;   fcos       distance * cosine, by adding logarithms
;  tunnel and moire
;   vorher     before drawing: does a new entry need another way to draw?
;   umsch      after drawing: show the picture
;   wende      switch the drawing between "set pixels" and "cut out"
;   fuelle     fill a whole buffer
;   tunan      set up tunnel or moire
;   ttakt      is the next step due?
;   tmalen     paint the next step
;   tschub     move the pointer in the gradient
;   tunnel     paint all cells of the tunnel
;   mofarb     paint the moire rings
;   moire      calculate the next moire picture
;
; ------------------------------------------------------------
;  7. THE SEQUENCE: TRANSITIONS, TEXTS, BEAT
; ------------------------------------------------------------
;   j_no         number of entries
;   j_ord, j_rep which motion, how many times
;   j_plo/j_phi  start pose of each motion, j_slo/j_shi packed data,
;                j_klo/j_khi number of steps
;  TRANSITIONS: between two motions there are a few extra steps (table
;  e_mp, one byte per change, 0 = hard cut). In every step each
;  coordinate moves by a share of the remaining way. The share is
;  bigger at the end: 1.7 / (steps left + 0.7).
;  BEAT: takl/takh is a phase of 16 bits. e_tr is added in every
;  frame, an overflow is a beat ("trig"). If e_tk = 1, the player
;  listens to the envelope of the third SID voice ($D41C) instead.
;  BREAK: fire stops the figure, the music goes on. PAUSZ counts the
;  frames. After the second press the figure waits until the break is
;  a whole number of beats long (e_bl = frames per beat * 256). So it
;  dances on the beat again.
;  TEXTS: the characters are drawn into sprites, each line twice. For
;  running colours the sprites are black and the letters are cut out.
;  Solid characters behind them show the colours of the colour RAM.
;
; ------------------------------------------------------------
;  8. THE EFFECTS AND THEIR RECORDS
; ------------------------------------------------------------
;  Every entry of the sequence points to a record of 27 bytes (tables
;  e_xl, e_xh). Equal records exist only once.
;    0  switches: 1 light organ, 2 pulse, 4 flying objects,
;       8 rainbow figure, 16 colour stripes, 32 tunnel or moire
;    1  number of colours of the figure, 2 speed, 3-4 address
;    5  speed of the stripes, 6 number of colours, 7-8 address
;    9-18 offset in the gradient for each of the ten stripes,
;       255 = this stripe stays black
;   19-21 colour of the figure: colour RAM, $D022, $D023
;   22  1 = figure in the centre, 2 = twice, 3 = mirrored
;   23  figure (low poly only): bits 0-2 0 fine, 1 simpler, 2 39 polygons,
;       3 31 polygons, 5 shadow, 6 Bones, 7 Bones+; bit 3 every other
;       line blank, bit 4 half height
;   24-25 address of the flight plan
;   With tunnel or moire these bytes have another meaning:
;    3-4 painting code, 7-8 start and 9-10 end of the gradient,
;    11 colours per step, 12 frames per step, 13 0 = tunnel 1 = moire,
;    14 1 = backwards, 15-16 speed of the two centres, 17 depths - 1
;
;  FLYING OBJECTS: 8 sprites, one object each. A flight plan has 80
;  bytes, 8 general ones and then 9 lists with one byte per sprite:
;    0  0 = mirror ball, 1 = straight on, 2 = circle
;    1  0 = rotate, 1 = pulse on the beat, 2 = fixed shape
;    2  switches: 1 small at the edges, 8 inwards
;    3  number of shapes, 4-5 their address, 6 centre line
;    8  colour, then position x (2 bytes), y, speed x (3 bytes),
;       speed y (2 bytes). The speeds are meant for four frames.
;  In each frame two of the sprites get a new target, four frames
;  ahead (fort). All of them glide there with fractions of a pixel, so
;  each object moves evenly in every frame. Straight flight only uses
;  whole pixels per frame, anything else would judder. On the beat hearts
;  turn pink and large, everything else flashes white.
;
;  TUNNEL: each of the cells has a depth 0-12. The colour of a cell is
;        gradient[pointer + depth]
;  When the pointer moves on, the colours flow through the tunnel. The
;  figure is drawn "cut out": the background consists of set pixels and
;  gets its colour from the colour RAM, the figure consists of cleared
;  pixels and gets its colour from $D021. WENDE changes all drawing
;  instructions from ORA to AND for this. The app has turned the map of
;  the depths into finished code: LDA colour, STA cell, STA cell ...
;  MOIRE: two points wander. For each cell the squared distances to both
;  are added. If bit 4 of the sum is set, the cell lies on a ring and
;  gets its colour, otherwise it is black.
;  Both run so that the beam never sees a half finished picture.
;
; ------------------------------------------------------------
;  9. WHAT YOU CAN CHANGE EASILY
; ------------------------------------------------------------
;  In the part behind "cfg":
;   byte 0       brightest colour + 8 (8-15), bytes 2 and 3 the others
;   byte 1       screen frames per key pose: bigger = slower motion
;  Border and background: $D020 and $D021 in "start".
;  In the part behind "ext" or "j_first":
;   j_tc, j_bc   colours of the texts (without running colours)
;   j_bs         speed of the scroller in pixels
;   j_rep        repeats of each entry
;   e_tr         speed of a fixed beat: 65536 * beats per second / 50.12
;   e_ts, e_bs   speed of the text colours
;   records      switches, speeds and colours, see 8.
;  Colour gradients are plain lists of C64 colours and may be edited.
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
; zero page of the stick figures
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
TXT  = $c300       ; sprites for the texts, 1 KB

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
        jsr stil
        !for .n, 0, NC-1 { +inter .n }
        lda cfg_fast            ; stick figures only need the points
        cmp #6
        bcs +
        jsr body
        jsr calcarms
+
-       lda flipreq             ; the finished buffer still has to be shown
        bne -
        jsr vorher
        lda cfg_fast
        cmp #6
        bcc +
        jsr knochen
        jmp fertig
+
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
fertig
prof3   jsr spiegel
        lda back
        eor #1
        sta back
        jsr umsch
frames_done
        jmp main                ; calculate the next pose while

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
        stx swnext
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
        lsr
        sta mhalb
        lda e_mc                ; control bytes of the new motion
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
        lda #0
        sta mz
        cpy mhalb               ; halfway: order and rotation of the new motion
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
        lda mz                  ; from coordinate 32 on the values are signed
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
jz1     lda $ffff,y             ; way to the new start pose
        eor mx
        sec
        sbc mt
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
        and #7
        beq clfirst
        lda m
        !for .n, 0, 3 { sta clst+2+3*.n }
cls1    !for .n, 0, 3 { sta clx+2+3*.n }
        lda leer
cly     nop                     ; with blank lines: dey
clst    !for .n, 0, 3 { sta $d000+64*.n,y }
        dey
clx     !for .n, 0, 3 { sta $d000+64*.n,y }
        dey
        dex
        bne clst
        rts
clfirst tya                     ; column 0 holds the characters for the edges and texts
        clc
        adc #64
        tay
cllast  lda m                   ; three columns from Y on
        !for .n, 0, 2 { sta cl4+2+3*.n }
cls2    !for .n, 0, 2 { sta cl5+2+3*.n }
        lda leer                ; clear only columns 28-30, $ffc0-$ffff is kept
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
        sta cls2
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
        sta cls2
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
; ============================================================
;  Stick figures in the low poly player (only for mixed sequences)
;  They are made from the same points as the body. Their zero page
;  is where the filler keeps the edges of the faces otherwise
; ============================================================
knochen ldx #7                  ; head to hands
-       ldy k_k2,x
        lda cur,y
        sta k_sx,x
        lda cur+1,y
        sta k_sy,x
        dex
        bpl -
        ldx #7                  ; hips to toes
-       ldy k_k2+8,x
        lda cur,y
        sta k_sx+9,x
        lda cur+1,y
        sta k_sy+9,x
        dex
        bpl -
        lda k_sx+9                ; centre of the pelvis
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
        ldx cfg_fast            ; Bones+: connect the shoulders directly to the hips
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
k_kn2   lda cfg_fast            ; Bones+: without the centre of the pelvis
        cmp #7
        bne +
        lda k_i
        cmp #8
        beq k_kn3
+       ldx k_i
        lda cfg_clip-1          ; joints below the cut line are left out
        cmp k_sy,x
        bcc k_kn3
        jsr k_joint
k_kn3   dec k_i
        bmi k_kn4
        bne k_kn2
        lda e_kr                ; joint 0 = head: dot or circle
        beq k_kn2
        jsr k_kreis
k_kn4   lda cfg_scan            ; blank every other line again
        lsr
        bcc +
        jmp k_zeilen
+       rts
; cut a line at the cut line: point 0 inside, point 1 outside,
; the crossing is found by halving
k_stutz lda cfg_clip-1
        cmp k_ly0
        bcs k_stu1
        cmp k_ly1
        bcc k_stu4                ; both ends below: nothing to see
        ldx k_ly0                 ; swap the ends
        ldy k_ly1
        stx k_ly1
        sty k_ly0
        ldx k_lx0
        ldy k_lx1
        stx k_lx1
        sty k_lx0
k_stu1  cmp k_ly1
        bcs k_stu3                ; both ends visible
        lda k_lx0
        sta k_dx
        lda k_ly0
        sta k_dy
        ldy #7
k_stu2  lda k_dy                  ; middle between inside and outside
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
        sta k_dx                  ; middle is inside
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
; Head: circle with radius e_kr around point 0, filled line by line
k_kreis lda e_kr
        asl
        sta k_cnt                 ; lines left + 1
        sec
        lda k_sy
        sbc e_kr
        sta k_yc
        ldx e_kr                ; half widths for this radius
        lda k_krtab-4,x
        sta k_tx
        ldx #0
        stx k_rowi
k_kr1   lda k_rowi                ; distance to the centre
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
        lda k_sx                  ; right, then left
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
        lda k_sub                 ; number of bytes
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
        lda k_lx1                 ; last byte: cut off at the right edge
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
;  set the pointers: A = x (left edge), Y = line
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
;  thick line lx0/ly0 - lx1/ly1
; ============================================================
k_line  lda k_ly1
        cmp k_ly0
        bcs +
        ldx k_ly0                 ; swap so that y increases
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
        ldy #0                  ; direction: 0 right, 16 left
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
        ldx k_dy                  ; vertical: never a step
        lda #1
+       sec
        sbc #1
        sta k_dxm1
        jmp (k_vec)

; ye = min(yfin, next border of a third)
k_setye tya
        ora #63
        clc
        adc #1
        cmp k_yfin
        bcc +
        lda k_yfin
+       sta k_ye
        rts

; end of segment: done or on to the next third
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

; change of column; A is kept, carry is and stays 0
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
; One state per bit position: the masks are fixed in the code.
; X = error value, Y = line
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
        sbc k_dxm1                ; carry is 0, so - dx
        bcc .step
        tax
        bcs .plot               ; always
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
        !if .n1 = (7*.left) { jmp (.tab+.n1*2) }  ; otherwise go straight on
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
;  shallow line: 3 lines high, pixels are collected per byte
; ------------------------------------------------------------
k_shallow ldx #$e6                ; INC zp
        cpy #0
        beq +
        lda k_lx1                 ; go from left to right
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

; A = mask up to the current bit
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
;  joint i as a dot, 7 pixels wide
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
        lda k_jr+3*k_JS,x           ; does the dot reach the next byte?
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
+       lda #255                ; only advance the pointer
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
k_plusa !byte 2,3,9             ; Bones+: replaces 1-8, 8-9 and 8-10
k_plusb !byte 9,10,10

; Switch the drawing instructions: ORA (set) <-> AND (cut out). The places
; are found once at the start by wsuch: LDA (zp),y / ORA ... / STA (zp),y
k_wende lda leer                ; WENDE has already inverted it
        sta k_inv1+1
        sta k_inv2+1
        sta k_inv3+1
        ldx #111                ; masks of the joint dots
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
        lda (k_p1),y              ; the mask is inside the instruction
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
; After drawing: blank the odd lines of the new figure again.
; For this CLEARBUF clears once more, but starts one line lower
k_zeilen
        lda #$ea                ; nop
        sta cly
        sta clz
        jsr clearbuf
        lda #$88                ; dey
        sta cly
        sta clz
        rts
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
        lda umreq               ; switch frame, colours and effects at the same time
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
        beq +
        jsr pausz
        jmp ++
+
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

        lda paused              ; 0 = running, 1 = pause, 2 = about to go on
        beq +
        eor #3
        sta paused
        jmp fdone
+       inc paused

        jmp fdone
nofire  lda #0
        sta firel
fdone   jsr takt
        lda #1                  ; there is room for the music here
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
        ldx schnell
        bne +
        ldx #.wait-1            ; normal CPU: at the end of the line, exact to the cycle
        jsr genau
        jmp ++
+       ldx #.wait              ; fast CPU: wait until the line is finished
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
        ldx #.wait-1            ; normal CPU: at the end of the line, exact to the cycle
        jsr genau
        jmp ++
+       ldx #.wait              ; fast CPU: wait until the line is finished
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
irq3    +split d018a, irqm, 63, 0          ; upper border: another chance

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
        cmp #64                 ; once per frame: only play in interrupt 254,
        bne +                   ; then the music does not disturb the others
        lda sidhier
        beq sidrts
        lda #0
        sta sidhier
        lda #192
        sta sidacc
        lda x_rate
+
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
sidhier !byte 0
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
mb4     lda leer                ; empty column
        and #1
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
        lda cfg_fast            ; stick figures: their own table behind it
        cmp #6
        lda x_rev+1
        adc #0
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
        ; scroller: 8 empty sprites (with running colours: completely filled)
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
        lda d16                 ; running colours need single-colour characters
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
        lda strf+9              ; last strip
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
        lda e_bm
        cmp #2
        bne +
        lda #$08
        sta $d016
+
        lda e_fl
        and #50
        beq irqt2
        lda #234                ; dark again behind the scroller
        sta $d012
        lda #<irqu
        sta $fffe
        lda #>irqu
        sta $ffff
irqt2   lda tlauf               ; tunnel and moire do their own colouring
        beq +
        lda j_bo
        bne irqtx
        lda #251                ; without a scroller the picture reaches down to line 250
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
; line 234/235: background below the figure black again, paint the tunnel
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
er5     cpx #24                 ; there is no figure below the scroller
        bne +
        lda j_bo
        beq er4
        lda #0
        jmp er6
+       lda e_al                ; stripes, pulse: one black line each next to the
        and #50                 ; hides the colour change in the middle of the line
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
        lda #$2c                ; without colour stripes: STA becomes BIT, otherwise there is
        sta spl1                ; a grey dot at the edge on the C64C
        sta spl2
+       lda j_tc
        sta tcol
        lda j_bc
        sta bcol
        lda e_sm
        sta smax
        lda #0
        sta e_sm
        lda e_yb                ; limits at which objects become small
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
+       lda hgf                 ; it stays dark behind the top text
        ldx j_tn
        beq +
        lda #0
+       sta $d021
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
        lda #0
        cpy #255                ; this stripe stays black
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
; light organ (runs after the scroller)
leds    lda e_al
        and #1
        bne +
        rts
+       lda e_fl                ; gone at once in the tunnel, rand then paints the border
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
        ldy #25
sz1     lda $ffff,y
        sta szn,y
        dey
        bpl sz1
        lda e_fl
        sta szalt
        lda szn
        sta e_fl
        and #4                  ; flying objects
        beq +
        lda szn+24
        ldy szn+25
        jsr fstart
        jmp ++
+       sta e_sm
        sta fpalt+1             ; load again later
++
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
        lda e_fn                ; new colour mood with the next beat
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
        lda szn+23              ; stick figures have one colour in full resolution
        and #7
        cmp #6
        bcc +
        lda szn                 ; in the tunnel multicolour mode stays on: colours
        and #32                 ; 0-7 show every single pixel there as well
        bne +
        lda #$08
        bne ++
+       lda #$18
++      sta d16
        lda szn+23              ; another figure: its colours apply at once
        cmp stfarb
        sta stfarb
        bne szfarb
        lda e_fl
        and #8
        bne szx
szfarb
        lda szn+19              ; colour of the figure
        sta cfg_color
        lda e_fl                ; tunnel, moire: it comes from $D021
        and #32
        beq +
        lda cfg_color
        sta hgf
+
        lda szn+20
        sta cfg_col1
        lda szn+21
        sta cfg_col2
        lda e_fl                ; recolour row by row, except in the tunnel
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
; ============================================================
;  Flying objects: pixel stars, stars, hearts, floppy disks
;  Each of the up to 8 sprites carries one object and, where there is room,
;  a second one further down in the same frame. They are switched in the
;  interrupts 122 and 186, when the upper one has been drawn.
; ============================================================
; Switch the character set at the end of line X+1, A = value. Sprites
; stop the CPU for varying times, so CIA 2, timer A, counts along with
; the raster lines and tells how many cycles are still missing.
GN = 32
GK = 3
!if (* & 255) > 160 { !align 255,0 }
genau   sta gzw+1
-       cpx $d012
        bcs -
gzc      lda #255                ; set by eich
        sec
        sbc $dd04
        cmp #GN+2
        bcs gzw                  ; already too late
        sta gzj+1
        sec
gzj      bcs gzs                  ; each byte further to the front takes one cycle more
gzs      !fill GN,$c9
        !byte $c5,$ea
gzw      lda #0
gzr     sta $d018
        rts
!if >gzs != >(gzs+GN+2) { !error "genau: Seitengrenze" }
; Once at the start: start the timer so that it is near 0 at the end of a line
eich    lda #$35
        sta $01
        lda #62                 ; one line: PAL 63, NTSC 65 cycles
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
ei2     lda $d012               ; in the border, nothing disturbs there
        cmp #251
        bne ei2
        lda #0
        sta gmax
        lda #255
        sta gmin
        ldy #40
        ldx #$ff
ei3     lda $d012               ; look for the change of line, the earliest one counts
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
ei4     ldx gver                ; does not fit: start again later
-       dex
        bne -
        dec gver
        bne ei1
        beq ei5
gver    !byte 0
gmax    !byte 0
gmin    !byte 0

; Never twice at once
fliegen lda trig                ; remember the beat
        beq +
        sta ftrig
+       lda fbusy
        bne flg9
        inc fbusy
        jsr flieg
        lda #0
        sta fbusy
flg9    rts
; prepare the next frame: load or move
flieg   lda e_fl
        and #4
        beq fl9
        lda fsn
        beq fg1
        jmp flade
fg1     lda fplan
        bne +
fl9     rts                     ; mirror ball: see irqm
+       inc ftime
        lda ftrig               ; beat: big hearts, everything else flashes
        beq ++
        lda #3
        sta fhb
        lda #4
        sta fhc
        lda #0
        sta ftrig
        ldx #7
        ldy fplan+1             ; the colour at once for all of them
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
; In each frame two of the eight sprites get a new target, four frames ahead.
; All of them glide there with fractions, a bit in every frame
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
fg7     lda fua,x               ; collect the upper x bits
        lsr
        rol smsb
        dex
        bpl fg6
        lda fsn                 ; did a new flight plan just arrive?
        bne +
        lda e_fl                ; or an entry without objects?
        and #4
        beq +
        lda smax
        sta e_sm
+       rts

; object X one step on (the speed is meant for four frames)
fbeweg  lda fplan
        cmp #2
        beq fb5
        lda fxl,x               ; straight on: x = 0-367, 24 bits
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
        lda fxm,x               ; out on the left: + 368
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
        sbc #112                ; out on the right: - 368
        sta fxm,x
        lda #0
        sta fxh,x
fb3     lda fplan+2
        lsr
        bcc fb4                 ; sideways: height stays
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
fb5     lda fyl,x               ; out of the centre or into it: fym = angle
        clc
        adc fvyl,x
        sta fyl,x
        lda fym,x
        adc fvym,x
        sta fym,x
        lda fxl,x               ; fxm = logarithm of the distance
        clc
        adc fvxl,x
        sta fxl,x
        lda fxm,x
        adc fvxm,x
        sta fxm,x
        lda fplan+2
        and #8
        bne fb6
        bcc fb4                 ; outwards: completely out, start again in the centre
        jmp fneu
fb6     lda fxm,x               ; inwards: arrived, start again at the edge
        cmp #24
        bcs fb4
; new start, 137 degrees further on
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

; object X: position, size, shape and colour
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
; orbit: x = centre + r * cos, calculated with logarithms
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
        cmp #88                 ; out on the right
        bcs fo7
+       lda fay
        cmp #78
        bcc fo7
        cmp e_yb
        bcc fo8
fo7     lda #255                ; not visible
        sta fay
        lda fplan+2
        and #8
        bne fo9
        jsr fneu
        jmp fo9
; New target. It starts at the old one, a quarter of the way per frame
fo8
fo9     lda fay
        cmp #78
        bcc +
        cmp e_yb
        bcc ++
+       lda #255
        sta fay
++      ldy foy1,x              ; start or target not visible: keep waiting
        sta foy1,x
        cpy #255
        beq fo10
        cmp #255
        beq fo10
        sty fby
        sec
        sbc fby
        cmp #128                ; way * 64 = speed with fractions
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
        cmp #64                 ; straight on: around the edge, do not show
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
        lda fhb                 ; it flashes on the beat
        cmp #2
        bcc +
        lda #1
        dey
        bne fo14
        lda #10                 ; hearts in pink
        bne fo14
+       lda fcol,x              ; colour
        cpy #2
        bne fo14
        ldy fplan
        cpy #2
        bne fo14
        ldy fgr                 ; pixel stars: darker in the centre
        lda fgrau,y
fo14    sta spc,x
        rts
; shape for height A: size 0-3, then the matching image
fform   tay
        lda fplan
        cmp #2
        beq ff2
        lda fplan+2
        and #1
        beq ff1
        lda #0                  ; small at the upper and lower edge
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
ff2     lda fxm,x               ; the further from the centre, the bigger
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
        lda ftime               ; rotate
        lsr
        lsr
        stx fby2
        clc
        adc fby2
        jmp ff4
+       dey
        bne +
        lda fhb                 ; on the beat
        ldy fgr
        cpy #3
        beq ff4
        lsr
        jmp ff4
+       txa                     ; fixed shape per sprite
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
; A = angle: A = r * |cos|, carry = negative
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
        asl                     ; angle 64-191: negative
flt2    lda $ffff,y
        rts

; copy one shape per frame into its sprite
flade   ldy fsn
        dey
        lda fslo,y
        sta fd2+1
        lda fshi,y
        sta fd2+2
        tya                     ; source = shapes + 64 * number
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
        lda #$34                ; four shapes are inside the picture buffer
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
        lda smax                ; mirror ball: show at once
        sta e_sm
+       rts
; new flight plan at A/Y: fetch the tables, load the shapes
fstart  cmp fpalt
        bne +
        cpy fpalt+1
        beq fs9                 ; the same one: just fly on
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
-       lda #255                ; not visible yet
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
        ldx #7                  ; mirror ball: start positions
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
;  Colour tunnel and moire rings behind the figure
;  (after TUNNEL.ASM: the animation only happens in the colour RAM)
;
;  For this the figure is drawn cut out: the background consists of
;  set pixels and takes its colour from the colour RAM, the figure of
;  cleared pixels and takes its colour from $D021.
;    tunnel:  colour = gradient[pointer + depth of the cell]
;    moire:   the same, but only on the rings, black elsewhere
; ============================================================
; Switch the fill patterns: colour code 3 (colour RAM) <-> 0 (background)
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
wsuch   ldx #15                 ; second version of the patterns
we1     lda cfg_pat,x
        sta p0
        ldy #4
-       asl p0                  ; upper bit pair to A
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
; Figure of the entry: bits 0-2 kind (0 fine, 1 simpler, 2 39 polygons,
; 3 31 polygons, 5 shadow, 6 Bones, 7 Bones+), bit 3 every other line
; blank, bit 4 half height. Change before the pose is calculated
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
        lda e_r0f+1             ; only one kind of body in the sequence?
        ora e_r1f+1
        beq st9
        ldx cfg_fast
        ldy stfam,x
        bmi st9                 ; stick figures need no model
        cpy #4
        beq st5                 ; shadow: no shading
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
st5     lda e_r0f,y             ; rings and widths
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
; Swap the shading of both bodies, 768 bytes per person
sttau   lda e_sa
        sta p0
        lda e_sa+1
        sta p0+1
        jsr stziel
        lda st_eins
        sta stn
st7     lda ptr                 ; it starts 104 bytes behind the rings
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
        dec ptr+1               ; back to the start of the model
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
stnaech lda ptr                 ; model of the next person
        clc
        adc #<840
        sta ptr
        lda ptr+1
        adc #>840
        sta ptr+1
        rts
stilan  lda cfg_scan            ; at the start the style of the first entry applies
        asl
        asl
        asl
        ora cfg_fast
        sta stilw
        sta stfarb
        rts
stfam   !byte 0,0,2,2,2,4,128,128 ; kind -> place of the address of its rings
stilw   !byte 0
stneu   !byte 0
stfarb  !byte 0
stn     !byte 0
st_eins !byte 1
d16     !byte $18               ; $D016 in the field of the figure
; Before drawing: has a new entry begun, switch the buffers over
vorher  lda swnext
        beq vo5
        ldx jpos                ; p0 = record of the entry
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
-       ldx flipreq             ; the last picture still belongs to the old number
        bne -
        sta x_dbl
        inc mtneu
bu7
        lda stneu               ; another figure: also switch everything at the same time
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
        lda but                 ; tunnel after tunnel: only set it up again
        beq +
        jsr tunan
        jmp vo1
+       lda mtneu               ; different number of figures: switch the effects
        bne vo5                 ; right after the new picture
vo1     lda swnext              ; effects right in the next frame
        sta swreq
        lda #0
        sta swnext
        beq vo5
vo2     sta invan               ; switch the drawing over, refill both buffers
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

; Fill the whole buffer with the clear value, columns 1 to 30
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
        ldy back                ; nothing left to clear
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

; Show the finished frame. When changing from or to tunnel and moire,
; frame, background colour and colour RAM have to switch exactly together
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
        lda swnext              ; effects only now, loading them takes time
        beq +
        sta swreq
        lda #0
        sta swnext
+       jmp um4
um1     lda #1                  ; draw no bars during this time
        sta lhalt
        lda #0
        sta pend2
        sta tlauf
        lda invan
        beq +
        jsr tunan               ; paint all colours once in advance
+
        jsr mxbau
-       lda flipreq
        bne -
        lda #1                  ; interrupt 254 switches everything at the same time
        jsr umzug
        lda leer                ; character for the edge: 0 empty, 1 solid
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

; Request the picture (A = 1: with colours and effects) and rebuild the
; character matrix in the same frame. This only works right behind the
; beam: these rows are already shown, all is done by the next frame
umzug   sta umz
        lda schnell             ; fast CPU: overtakes the beam, therefore
        bne uz2                 ; only after switching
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
; Fill the edge beside the figure with character rzc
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
-       sta (p0),y              ; row 0 lies completely above the figure
        dey
        bpl -
+       inx
        cpx e_rz
        bcc ra1
        rts
; Colour RAM of the figure in one colour again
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

; Set up tunnel or moire from the record p0 of entry jpos
tunan   lda #0
        sta tlauf
-       lda tbusy               ; a pass that is running ends first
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
        lda tun+7               ; pointer to the start of the gradient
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

; In interrupt 63: is it time for the next step? The tunnel is faster
; than the beam and therefore only paints below the picture (tmalen in irqu),
; moire is slower and follows it right from here
ttakt   lda tlauf
        beq ttx
        dec tzeit
        bne ttx
        lda tun+12
        sta tzeit
        lda tbusy               ; not finished yet: ask again in the next frame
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
-       lda $d012               ; the beam must have left the first row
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
        jsr mofarb              ; show it, then calculate the next one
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
; Pointer tun+11 forwards or backwards, wraps around at the end
tschub  lda tun+14
        bne ts2
        lda tptr
        clc
        adc tun+11
        sta tptr
        bcc +
        inc tptr+1
+       lda tptr                ; behind the end?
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
+       lda tptr                ; before the start?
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

; ---- Colour tunnel. First look up the colour of each depth, then the code that
; the app made from the map of the depths (LDA colour, STA cell,
; STA cell ...) paints all cells, one colour after the other
tunnel  lda tptr
        sta tn1+1
        lda tptr+1
        sta tn1+2
        lda e_tc
        sta tn2+1
        lda e_tc+1
        sta tn2+2
        ldx tun+17              ; number of depths - 1
tn1     lda $ffff,x
tn2     sta $ffff,x
        dex
        bpl tn1
tnc     jmp $ffff               ; ends with RTS
; start: X = 40 * first row, tz = number of rows
tzeile  lda e_rz
        sec
        sbc e_ra
        sta tz
        ldx e_ra
        lda zlo,x
        tax
        rts

; ---- Moire: the colours of the tunnel are kept in a buffer. The colour RAM
; gets colour AND mask, the mask shows the rings: behind the beam
mofarb  lda #0
        sta tzu
        jsr tzeile
mf0     ldy tzu
        inc tzu
        lda moy,y               ; share of this row
        tay
mf1     !for .n, 0, 39 {
        lda mring,y             ; mask: share of the column inside the instruction
        and $ffff,x             ; buffer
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
+       jsr ms1                 ; X overflows: addresses one page further
        jmp mf0
mf3     lda #$ce                ; back to page $d8: DEC instead of INC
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

; ---- Moire: two points wander; from the sum of the squared distances
; bit 4 shows the rings. Share of columns and rows for the next picture
moire   lda win1                ; position of the two centres
        clc
        adc tun+15
        and #63
        sta win1
        lda win2
        clc
        adc tun+16
        and #63
        sta win2
        lda e_mo                ; tables: 81 squares, 64 x, 64 y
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
        lda #39                 ; share of each column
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
        !for .n, 0, 39 {        ; put into the code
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
        lda #24                 ; share of each row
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
; Once per scene in the main program: put the addresses into the painting routines
tadr    lda tun+3
        sta tnc+1
        lda tun+4
        sta tnc+2
        lda tun+13
        bne +
        rts
+
        lda #<(mf1+4)           ; buffer + column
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
; two values of the orbit table: offset A, angles X and Y
motab   clc
        adc e_mo
        sta mt1+1
        sta mt2+1
        lda e_mo+1
        adc #0
        sta mt1+2
        sta mt2+2
mt1     lda $ffff,x
        eor #255                ; square 40 belongs to distance 0: 40 - value
        clc
        adc #41
        sta mcx1
mt2     lda $ffff,y
        eor #255
        clc
        adc #41
        sta mcx2
        rts

; pause: count frames so that it goes on exactly on the beat
pausz   lda e_bl
        ora e_bl+1
        bne +
        lda paused              ; at once if there is no beat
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

regen   lda e_fl                ; low poly: new colour mood after some beats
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
rg1     ldy rrow                ; update the colour RAM row by row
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
; Line 63: the top text is finished. Set the light spots of the mirror ball,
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
        ldx hgf                 ; pulse, tunnel: only below the text
        and #16
        beq ++
        lda #88                 ; next colour stripe
        ldx #1
        jsr strnext
        ldx strf
++
        lda e_tm                ; running colours hide the change completely
        cmp #2
        beq im0
-       lda $d012               ; in line 67 the VIC stops the CPU
        cmp #66
        bcc -
im0     stx $d021
+
        lda e_tm                ; switch on multicolour mode only when the text is finished
        cmp #2                  ; (a fast CPU is too early here)
        bne ++
        lda schnell
        bne +
        lda #$16                ; at the end of line 66, before that the text would still change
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
        lda e_fl                ; behind the figure; in the tunnel in front of it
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
+       cli                     ; colour stripes may interrupt from here on
        lda fplan
        beq +
        jmp im9
+       inc spz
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
        jsr ttakt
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
snl     !byte 0,104,121,0,152,168,185,0,216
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
szn     !fill 26,0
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
spx     !fill 8,0
spy     !fill 8,0
spp     !fill 8,0
spc     !fill 8,0
fpv     !byte 28,29,30,31,8,9,10,11
fslo    !byte 0,64,128,192,0,64,128,192
fshi    !byte 199,199,199,199,194,194,194,194
fgrau   !byte 11,12,15,1
fsn     !byte 0                 ; shapes still to be loaded
fpalt   !word 0
ftime   !byte 0
fhb     !byte 0                 ; heartbeat 3-0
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
fplan   !fill 8,0               ; flight plan: type, shape, switches, number of shapes, address, centre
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
swnext  !byte 0                 ; next entry + 1, waits for the switch-over
invan   !byte 0                 ; 32 = the figure is drawn cut out
leer    !byte 0                 ; clear value of the buffers: 0 or 255
fuell   !byte 0                 ; this many buffers still to be filled completely
pend2   !byte 0
umreq   !byte 0
mtneu   !byte 0
lhalt   !byte 0
t_fu    !byte 0
buz     !byte 0
but     !byte 0
tlauf   !byte 0                 ; 1 = tunnel or moire is running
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
fstart2 !byte 3                 ; it is the turn of these sprites: X and X + 4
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
tun     !fill 19,0              ; copy of the record: 3 map, 7 start, 9 end,
                                ; 11 step, 12 frames, 13 kind, 14 direction, 15 moire speed
mox     !fill 40,0
moy     !fill 25,0
pzl     !byte 0
pzh     !byte 0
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
