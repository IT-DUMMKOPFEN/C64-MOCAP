# Player fuer "Join": mehrere Bewegungen nach einer Ablaufliste, dazu zwei Sprite-Texte.
# Entsteht aus den vier fertigen Playern: bones -> bonesj, poly -> polyj, bonesn -> bonesnj, polyn -> polynj
import os,re
D=os.path.dirname(os.path.abspath(__file__))+'/../src/c64/'
BASE={'bones':'$c7c0','bonesn':'$c100','poly':'$c400','polyn':'$c300'}
REW="""rewind  dec jrep                ; diese Bewegung noch einmal?
        bne jagain
        inc jpos                ; sonst weiter in der Ablaufliste
        lda jpos
        cmp j_no
        bcc +
        lda #0                  ; am Ende von vorn
        sta jpos
+       tax
        lda j_rep,x
        sta jrep
        lda j_ord,x
        sta jclip
jagain  ldx jclip
        lda j_plo,x             ; Startpose dieser Bewegung
        sta jpose+1
        lda j_phi,x
        sta jpose+2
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
        lda j_tn
        ora j_bo
        bne +                   ; ohne Texte liegen dort Bewegungsdaten
        rts
+       lda #0
        tax
-       sta TXT,x
        sta TXT+$100,x
        sta TXT+$200,x
        sta TXT+$300,x
        inx
        bne -
        lda j_txt
        sta sct+1
        lda j_txt+1
        sta sct+2
        ; oberen Text einmal in seine Sprites zeichnen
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
jrts    rts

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
        lda j_tc
        sta $d027,x
        lda schnell
        beq +
        jsr farb
+       dex
        bmi ob2
        cpx j_first
        bcs -
ob2
        lda tmsb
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
        lda j_bo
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
        lda #255
        sta $d01d
        sta $d015
irqt2   jsr pend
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
        lda #233
        sta $d001,y
        txa
        clc
        adc #(TXT & $3fff)/64+8
        sta SCREEN+$3f8,x
        lda j_bc
        sta $d027,x
        lda schnell
        beq +
        jmp farb
+       rts

j64     !byte 0,64,128,192
jbit    !byte 1,2,4,8,16,32,64,128
jpos    !byte 0                 ; Stelle in der Ablaufliste
jrep    !byte 0                 ; restliche Wiederholungen
jclip   !byte 0                 ; aktuelle Bewegung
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
        lda cfg_color
        sta $d027,x
        lda schnell
        beq +
        jsr farb
+       txa
        bne -
++"""
def flip(n):
    k=range(n-1,-1,-1);z=lambda b,i:b if i==0 else f'{b}+{i}'
    s="        lda #0\n        sta flipreq\n        sta t_km\n"
    for i in k: s+=f"        lda {z('hx',i)}\n        clc\n        adc #46\n        sta {z('t_kx',i)}\n        sta $d0{2*i:02x}\n        rol t_km\n        lda {z('hy',i)}\n        clc\n        adc #48\n        sta {z('t_ky',i)}\n        sta $d0{2*i+1:02x}\n"
    return "flipdone\n        lda flipreq\n        beq +\n"+s+"        lda t_km\n        ora tmsb\n        sta $d010\n+       rts\nirq0    pha"
for n in BASE:
    t=open(D+n+'.asm').read();poly=n.startswith('poly')
    def r(a,b):
        global t
        assert t.count(a)==1,(n,t.count(a),a);t=t.replace(a,b)
    i=t.index('\nrewind ')+1;j=t.index('; Naechsten Schritt auspacken',i);t=t[:i]+REW+t[j:]
    r('        jsr rewind\n','        jsr jinit\n        jsr rewind\n')
    r('SCREEN = $cc00\n','SCREEN = $cc00\nTXT  = %-6s      ; Sprites fuer die Texte, 1 KB\n'%BASE[n])
    r('        lda #40\n        sta $d012\n','        lda #36\n        sta $d012\n')
    m='splitr' if poly else 'split'
    r('irq2    +%s d018c, irq0, 254, 186'%m,'irq2    +%s d018c, irqt, 216, 186'%m)
    k='        lsr $d019\n        jsr sidslot\n';assert t.count(k)==(2 if poly else 1)
    t=t.replace(k,'        lsr $d019\n!if .wait = 122 { jsr lauf }\n!if .wait = 0 { jsr oben }\n        jsr sidslot\n')
    if not poly:
        i=t.index('\nflipdone\n')+1;j=t.index('irq0    pha',i);t=t[:i]+flip(3 if n=='bonesn' else 1)+t[j+len('irq0    pha'):]
    c=CODE.replace(';@KOPF@\n','' if poly else KOPF)
    k='\n; ============================================================\n;  Angaben zu Musik und Packung (von der App)'
    r(k,c.rstrip('\n')+k)
    t=re.sub(r'\n;  Joystick Port 2',lambda _:'\n;  Join: mehrere Bewegungen nach Ablaufliste, zwei Sprite-Texte\n;  Joystick Port 2',t,count=1)
    open(D+n+'j.asm','w').write(t)
