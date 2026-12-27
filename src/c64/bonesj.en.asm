; ============================================================
;  C64-MOCAP PLAYER  -  bones figure on the C64
;  motion packed (Huffman), SID music in the background
;  Assembler: ACME      acme -f cbm -o mocap.prg mocap.asm
;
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
;      In front of it VORHER checks if a new entry of the sequence
;      begins and switches the drawing over if needed.
;   e) All bones, then all joints are drawn.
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
;   $0002-$006e  zero page of the player, see the list below
;   $0100-$0165  addresses of the drawn joints (lower half of the stack)
;   $0200-$02bf  flag: does a line lie on the border of a third?
;   $0340-$03ff  poses: base (key pose), lvl (steps), cur (now)
;   $0400-$07ff  list of the bytes to be cleared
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
;   byte 0       colour of the figure (0-15)
;   byte 4       0 = small head like the other joints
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
TXT  = $c6c0       ; sprites for the texts, 1 KB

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
        jsr eich
        jsr wsuch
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

        jsr vorher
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
        jsr umsch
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
        sbc segs,x              ; number of lines 1-64
        tay
        lda cltab,y
        sta vec
        ldy sege,x
        dey
clsw    lda leer
        jmp (vec)
clrts   rts
; version for blank lines: only even (bcc) or odd (bcs) lines
clsc    tya
        lsr
clpb    bcc +
        dey
+       lda leer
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
        lda leer                ; blank line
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
;  3D: rotation around the vertical axis + perspective
; ============================================================


; ============================================================
;  interrupts
; ============================================================
; after switching: move the head sprite along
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
        cpx #2                  ; doubled figure: second head in sprite 1
        bne +
        sta t_ky+1
        sta $d003
        lda kx1
        sta t_kx+1
        sta $d002
        lda #1                  ; second head only with two figures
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
irq3    +split d018a, irqm, 63, 0          ; upper border: another chance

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
+++        pla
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
szfarb
        lda szn+19              ; colour of the figure
        sta cfg_color
        lda e_fl                ; tunnel, moire: it comes from $D021
        and #32
        beq +
        lda cfg_color
        sta hgf
+
        lda e_fl                ; recolour row by row, except in the tunnel
        and #32
        bne +
        lda e_r1
        sta rfe
+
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
; Switch the drawing instructions: ORA (set) <-> AND (cut out). The places
; are found once at the start by wsuch: LDA (zp),y / ORA ... / STA (zp),y
wende   lda leer
        eor #255
        sta leer
        sta inv1+1
        sta inv2+1
        ldx #111                ; masks of the joint dots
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
        lda (p1),y              ; the mask is inside the instruction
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
mring   !for .n, 0, 63 { !byte ((.n >> 4) & 1) * (255-0) + 0 }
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
fpv     !byte 43,44,45,46,95,127,159,191
fslo    !byte 192,0,64,128,192,192,192,192
fshi    !byte 202,203,203,203,215,223,231,239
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
