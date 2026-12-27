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
; Erst in Ruhe vorbereiten (mxbau), dann in einem Zug zeigen (mxzeig)
matrix  jsr mxbau
        jmp mxzeig
; Tabelle mxt: 8 Zeilen zu 32 Spalten, danach wiederholt sich das Muster
mxbau   lda x_dbl
        bne +
        rts
+       ldx #0
mb1     txa
        and #31
        tay                     ; Bildschirmspalte
        beq mb4
        cpy #31
        bcs mb4
        lda x_dbl
        cmp #2
        bcs +
        tya                     ; in der Mitte: 7 Spalten weiter rechts
        sbc #6
        bcc mb4
        beq mb4
        cmp #16
        bcc mb3
        bcs mb4
+       bne mb2                 ; Spiegelbild: eigene Spalten 16-30
        cpy #16
        bcc mb2
        tya                     ; dieselben Zeichen noch einmal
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
mb4     lda #0                  ; leere Spalte
mb5     sta mxt,x
        inx
        bne mb1
        rts
; Von oben nach unten, etwas schneller als der Strahl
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
        ldx #0                  ; Zeile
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
; Kopf-Sprites: x der ersten und zweiten Figur, kxm = obere x-Bits
kopfpos lda #0
        sta kxm
        lda #46                 ; Verschiebung der ersten Figur
        ldx x_dbl
        cpx #1
        bne +
        lda #102                ; in der Mitte: 7 Spalten weiter rechts
+       sta kadd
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
        pha
        lda x_ml,x
        and #$fe
        sta sgl                 ; erste Zeile, gerade
        pla
sgm     ora #1                  ; letzte Zeile, mit freien Zeilen: and #$fe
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
        ora sgl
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
        ora sgl
        sta sg3+1
        ldy sgh
sg5     ldx $ffff,y
sg2     lda $ffff,x
sg3     sta $ffff,y
        dey
sgn     nop                     ; mit freien Zeilen: noch ein dey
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
mxr0    !byte 0                 ; Zeilen der Figur im Fenster
mxr1    !byte 24
mxt     !fill 256,0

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
            r('        lda #$88                ; Loeschen: nur gerade Zeilen (dey)\n'.replace('        ','+       ',1),'+       lda #$29                ; and\n        sta sgm\n        lda #$fe\n        sta sgm+1\n        lda #$88                ; Loeschen: nur gerade Zeilen (dey)\n        sta sgn\n');r('        sta cly                 ; wieder alle Zeilen\n','        sta cly                 ; wieder alle Zeilen\n        sta sgn\n        lda #$09\n        sta sgm\n        lda #1\n        sta sgm+1\n        lda #$ea\n')
        else:
            r('        ; Kopf-Sprite: Kreis, 21 Pixel\n','        jsr matrix\n        ; Kopf-Sprite: Kreis, 21 Pixel\n')
            r('        sta SCREEN+$3f8\n','        sta SCREEN+$3f8\n        sta SCREEN+$3f9\n')
            r('        sta $d027\n        lda cfg_head\n        sta $d015\n        lda #0\n        sta $d001\n','        sta $d027\n        sta $d028\n        lda cfg_head\n        beq +\n        ldx x_dbl               ; doppelt: zwei Koepfe\n        cpx #2\n        bcc +\n        lda #3\n+       sta $d015\n        lda #0\n        sta $d001\n        sta $d003\n')
            r('        sta hym\n        rts\n','        sta hym\n        sta sgm+1\n        lda #$29                ; and\n        sta sgm\n        lda #$88                ; dey\n        sta sgn\n        rts\n')
            r('prof3   jsr zeilen\n        ; --- umschalten ---\n','prof3   jsr zeilen\n        jsr spiegel\n        ; --- umschalten ---\n')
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
