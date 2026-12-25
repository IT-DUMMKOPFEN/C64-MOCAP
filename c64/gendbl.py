# Figur verdoppeln: ein zweites Bild derselben Figur, gleich oder gespiegelt. Nur fuer die Player mit einer Person.
# Die Figur wird immer in die linke Haelfte des Fensters gezeichnet (Spalten 1-15). Die Zeichenmatrix zeigt sie dann
# einmal in der Mitte (x_dbl = 1), zweimal nebeneinander (2) oder links und als Spiegelbild rechts (3).
import os
D=os.path.dirname(os.path.abspath(__file__))+'/../src/c64/'
FELD="""x_dbl   !byte 0                 ; 0 = eine Figur, 1 = Mitte, 2 = doppelt, 3 = gespiegelt
x_rev   !word 0                 ; Tabelle: Byte von links nach rechts gedreht
x_mc    !byte 0                 ; Spiegelbild: erste und letzte Spalte
x_mn    !byte 0
x_ml    !fill 3,0               ; erste und letzte Zeile je Drittel, 255 = leer
x_mh    !fill 3,255
"""
CODE="""; ============================================================
;  Figur verdoppeln
; ============================================================
; Zeichenmatrix: welche Spalte des Bildpuffers steht wo auf dem Bildschirm?
; Die Figur belegt die Pufferspalten 1-15, das Spiegelbild 16-30.
matrix  ldx x_dbl
        bne +
        rts
+       lda #46                 ; Kopf-Sprite: Verschiebung der ersten Figur
        ldy #1
        cpx #1
        bne +
        lda #102                ; in der Mitte: 7 Spalten weiter rechts
        ldy #8
+       sta kadd
        sty mxa
        lda #<(SCREEN+44)
        sta p0
        lda #>(SCREEN+44)
        sta p0+1
        ldx #0                  ; Zeile
mx1     cpx mxr0
        bcc mx5
        cpx mxr1
        bcs mx5
        ldy #30                 ; Zeile leeren
        lda #0
-       sta (p0),y
        dey
        bpl -
        txa
        and #7
        clc
        adc #8                  ; Zeichen = Spalte*8 + Zeile, ab Spalte 1
        sta mxz
        ldy mxa
        jsr mxs
        lda x_dbl
        cmp #2
        bcc mx5
        beq +
        lda mxz                 ; Spiegelbild: eigene Spalten 16-30
        clc
        adc #120
        jmp ++
+       lda mxz                 ; dieselben Zeichen noch einmal
++      ldy #16
        jsr mxs
mx5     lda p0
        clc
        adc #40
        sta p0
        bcc +
        inc p0+1
+       inx
        cpx #24
        bne mx1
        rts
; 15 Spalten ab Bildschirmspalte Y, erstes Zeichen in A
mxs     sty mxe
        pha
        tya
        clc
        adc #15
        sta mxe
        pla
-       sta (p0),y
        clc
        adc #8
        iny
        cpy mxe
        bne -
        rts
; Kopf-Sprites: x der ersten und zweiten Figur, kxm = obere x-Bits
kopfpos lda #0
        sta kxm
        ldx x_dbl
        cpx #2
        bcc ++
        bne +
        lda hx                  ; zweite Figur 120 Pixel weiter rechts
        clc
        adc #166
        jmp kp1
+       lda #45                 ; Spiegelbild: 301 - x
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
; Spiegelbild: die Spalten x_mc bis x_mn des fertigen Puffers seitenverkehrt
; in die Spalten 31-x_mc bis 31-x_mn kopieren
spiegel lda x_dbl
        cmp #3
        beq +
        rts
+       lda x_rev
        sta sg2+1
        lda x_rev+1
        sta sg2+2
        lda #2                  ; drei Zeichensaetze je Puffer
        sta sgt
sg0     ldx sgt
        lda x_mh,x
        cmp #255
        beq sg9
        sta sgh
        lda x_ml,x
        sec
        sbc #1
        sta sg4+1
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
        sta sg3+1
        ldy sgh
sg5     ldx $ffff,y
sg2     lda $ffff,x
sg3     sta $ffff,y
        dey
sg4     cpy #255
        bne sg5
        lda sgc
        inc sgc
        cmp x_mn
        bne sg1
sg9     dec sgt
        bpl sg0
        rts
sgb     !byte $d0,$e8
sg64    !byte 0,64,128,192
sgt     !byte 0
sgh     !byte 0
sgs     !byte 0
sgc     !byte 0
kadd    !byte 46
kx0     !byte 0
kx1     !byte 0
kxm     !byte 0
mxa     !byte 0
mxe     !byte 0
mxz     !byte 0
mxr0    !byte 0                 ; Zeilen der Figur im Fenster
mxr1    !byte 24

"""
for n in ('bones','poly','bonesn','polyn'):
    t=open(D+n+'.asm').read()
    def r(a,b,c=1):
        global t
        assert t.count(a)==c,(n,t.count(a),a);t=t.replace(a,b)
    r(';@EXTEND@',FELD+';@EXTEND@')
    if not n.endswith('n'):
        k='; ============================================================\n;  Angaben zu Musik und Packung (von der App)';c=CODE if n=='bones' else CODE[:CODE.index('; Kopf-Sprites: x')]+CODE[CODE.index('; Spiegelbild: die Spalten'):];r(k,c+k)
        if n=='poly':
            r('        ; Quadrattabellen:','        jsr matrix\n        ; Quadrattabellen:')
            r('prof3   lda back\n','prof3   jsr spiegel\n        lda back\n')
        else:
            r('        ; Kopf-Sprite: Kreis, 21 Pixel\n','        jsr matrix\n        ; Kopf-Sprite: Kreis, 21 Pixel\n')
            r('        sta SCREEN+$3f8\n','        sta SCREEN+$3f8\n        sta SCREEN+$3f9\n')
            r('        sta $d027\n        lda cfg_head\n        sta $d015\n        lda #0\n        sta $d001\n','        sta $d027\n        sta $d028\n        lda cfg_head\n        beq +\n        ldx x_dbl               ; doppelt: zwei Koepfe\n        cpx #2\n        bcc +\n        lda #3\n+       sta $d015\n        lda #0\n        sta $d001\n        sta $d003\n')
            r('prof3   ; --- umschalten ---\n','prof3   jsr spiegel\n        ; --- umschalten ---\n')
            i=t.index('\nflipdone\n')+1;j=t.index('irq0    pha',i)
            t=t[:i]+"""flipdone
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
"""+t[j:]
    open(D+n+'.asm','w').write(t)
