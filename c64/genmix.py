# Gemischter Ablauf: baut das Zeichenprogramm der Strichmaennchen aus bones.asm in die Low-Poly-Player fuer Join ein.
# polyj -> polyjx, polynj -> polynjx. Alle Namen aus bones.asm bekommen den Vorsatz k_.
# Adds the drawing code of the stick figures (from bones.asm) to the low poly players for Join. Its names get the prefix k_.
import os,re
H=os.path.dirname(os.path.abspath(__file__))+'/';D=H+'../src/c64/'
b=open(H+'bones.asm').read()
def cut(a,z): i=b.index(a);return b[i:b.index(z,i)]
def sub(t,a,z,c=1):
    assert t.count(a)==c,(t.count(a),a);return t.replace(a,z)
# ---- Teile aus bones.asm
ptr=cut('; ============================================================\n;  Zeiger setzen:','; ============================================================\n;  Dicke Linie')
line=cut('; ============================================================\n;  Dicke Linie','; Segmentende: fertig')
i=line.index('        lda ly1                 ; bleibt die Linie im selben Drittel?');j=line.index('+       lda jtab,x',i)
line=line[:i]+line[j+1:].replace('       lda jtab,x','        lda jtab,x',1)
line=sub(line,'        sty ys0\n        sty ys1\n','')
seg='''; Segmentende: fertig oder ins naechste Drittel
nextseg cpy yfin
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
        jsr setye
        clc
        rts

; Spaltenwechsel; A bleibt erhalten, Carry ist und bleibt 0
!macro kright {
        sta tmp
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
!macro kleft {
        sta tmp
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
'''
st=cut('; Ein Zustand je Bitposition','; Schnelle Fassung ohne Zeilenvergleich')
st=st.replace('!macro st ','!macro kst ').replace('+colright','+kright').replace('+colleft','+kleft').replace('!if .mr { jsr nextsg2 } else { jsr nextseg }','jsr nextseg')
st=re.sub(r' else \{ \+spill [^}]*\}','',st);assert 'spill' not in st
tab=cut('!align 255,0\njtab ','\njtabf ')+'\n'+cut('nr0     +st','\nfnr0').replace('+st ','+kst ')
sh=cut('; ------------------------------------------------------------\n;  flache Linie','; Spalte abgeschlossen')
sh=sub(sh,'        sty ys0\n','')
sh+=cut('; A = Maske bis zum aktuellen Bit','!macro sh .k')
i=sh.index('        stx tx\n        ldx segn\n');j=sh.index('+       ldx tx\n        dex\n        bne -\n',i);sh=sh[:i]+'        iny\n        dex\n        bne -\n'+sh[j+len('+       ldx tx\n        dex\n        bne -\n'):]
sh=sub(sh,'        pha\n        jsr shrec\n        pla\n','');sh=sub(sh,'shcol   jsr shrec\n        lda #$ff\n','shcol   lda #$ff\n')
sh+=cut('!macro sh .k','; ============================================================\n;  Gelenk i').replace('        jmp shrec\n','        rts\n').replace('!macro sh ','!macro ksh ').replace('+sh ','+ksh ')
jt=cut('; ============================================================\n;  Gelenk i','; ============================================================\n;  3D:')
jt=sub(jt,'''+       ldy jo
        lda p0
        sta jpl,y
        lda p0+1
        sta jph,y
        lda yc
        sta jpy,y
        tay
''','+       ldy yc\n')
jt=sub(jt,'        sty ys0\n        sty ys1\n','');jt=sub(jt,'        jsr nextsg2\n','        jsr nextseg\n');jt=sub(jt,'        jsr rec1\n        jmp rec0\n','        rts\n')
jt=jt.replace('!macro jrow','!macro kjrow').replace('+jrow','+kjrow')
sh=sub(sh,'flush   and lmask\n        sta m\n','flush   and lmask\ninv1    eor #0\n        sta m\n')
jt=sub(jt,'        lda jr+3*JS,x           ; ragt der Punkt ins naechste Byte?\n','        lda jr+3*JS,x           ; ragt der Punkt ins naechste Byte?\ninv2    eor #0\n')
g=open(H+'genjoin.py').read();i=g.index("WB='''")+6;wb=g[i:g.index("'''",i)]
wb=sub(wb,'wende   lda leer\n        eor #255\n        sta leer\n        sta inv1+1\n','wende   lda leer                ; WENDE hat ihn schon umgedreht\n        sta inv1+1\n').replace('!fill 180,0','!fill 100,0')
# ---- Kopf als Kreis und die Schleife
own='''; ============================================================
;  Strichmaennchen im Low-Poly-Player (nur bei gemischtem Ablauf)
;  Es entsteht aus denselben Punkten wie der Koerper. Seine Zeropage
;  liegt da, wo der Fueller sonst die Kanten der Flaechen hat
; ============================================================
knochen ldx #7                  ; Kopf bis Haende
-       ldy k2,x
        lda cur,y
        sta sx,x
        lda cur+1,y
        sta sy,x
        dex
        bpl -
        ldx #7                  ; Hueften bis Zehen
-       ldy k2+8,x
        lda cur,y
        sta sx+9,x
        lda cur+1,y
        sta sy+9,x
        dex
        bpl -
        lda sx+9                ; Beckenmitte
        clc
        adc sx+10
        ror
        sta sx+8
        lda sy+9
        clc
        adc sy+10
        ror
        sta sy+8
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
        lda #NB-1
        sta i
kn1     ldx i
        ldy boneb,x
        lda bonea,x
        ldx cfg_fast            ; Bones+: Schultern direkt mit der Huefte verbinden
        cpx #7
        bne +
        ldx i
        cpx #7
        bcc +
        cpx #10
        bcs +
        ldy plusb-7,x
        lda plusa-7,x
+       tax
        lda sx,x
        sta lx0
        lda sy,x
        sta ly0
        lda sx,y
        sta lx1
        lda sy,y
        sta ly1
        jsr stutz
        dec i
        bpl kn1
        lda #NJ-1
        sta i
kn2     lda cfg_fast            ; Bones+: ohne Beckenmitte
        cmp #7
        bne +
        lda i
        cmp #8
        beq kn3
+       ldx i
        lda cfg_clip-1          ; Gelenke unter der Schnittkante fehlen
        cmp sy,x
        bcc kn3
        jsr joint
kn3     dec i
        bmi kn4
        bne kn2
        lda e_kr                ; Gelenk 0 = Kopf: Punkt oder Kreis
        beq kn2
        jsr kreis
kn4     lda cfg_scan            ; jede zweite Zeile wieder frei machen
        lsr
        bcc +
        jmp zeilen
+       rts
; Linie an der Schnittkante abschneiden: Punkt 0 innen, Punkt 1 aussen,
; der Schnitt wird durch Halbieren gesucht
stutz   lda cfg_clip-1
        cmp ly0
        bcs stu1
        cmp ly1
        bcc stu4                ; beide Enden darunter: nichts zu sehen
        ldx ly0                 ; Enden tauschen
        ldy ly1
        stx ly1
        sty ly0
        ldx lx0
        ldy lx1
        stx lx1
        sty lx0
stu1    cmp ly1
        bcs stu3                ; beide Enden sichtbar
        lda lx0
        sta dx
        lda ly0
        sta dy
        ldy #7
stu2    lda dy                  ; Mitte zwischen innen und aussen
        clc
        adc ly1
        ror
        tax
        lda dx
        clc
        adc lx1
        ror
        cpx cfg_clip-1
        bcs +
        sta dx                  ; Mitte ist innen
        stx dy
        jmp ++
+       sta lx1
        stx ly1
++      dey
        bne stu2
        lda dx
        sta lx1
        lda dy
        sta ly1
stu3    jmp line
stu4    rts
; Kopf: Kreis mit Radius e_kr um Punkt 0, Zeile fuer Zeile gefuellt
kreis   lda e_kr
        asl
        sta cnt                 ; noch so viele Zeilen + 1
        sec
        lda sy
        sbc e_kr
        sta yc
        ldx e_kr                ; halbe Breiten fuer diesen Radius
        lda krtab-4,x
        sta tx
        ldx #0
        stx rowi
kr1     lda rowi                ; Abstand zur Mitte
        sec
        sbc e_kr
        bcs +
        eor #$ff
        adc #1
+       clc
        adc tx
        tax
        lda krw,x
        sta m
        lda sx                  ; rechts, dann links
        clc
        adc m
        sta lx1
        lda sx
        sec
        sbc m
        ldy yc
        jsr setptr
        lda lmtab,x
        sta lmask
        lda sub                 ; Anzahl der Bytes
        lsr
        lsr
        lsr
        sta tmp
        lda lx1
        lsr
        lsr
        lsr
        sec
        sbc tmp
        sta stp
        ldy yc
kr2     lda #$ff
        ldx stp
        bne +
        lda lx1                 ; letztes Byte: rechten Rand abschneiden
        and #7
        tax
        lda krr,x
+       and lmask
inv3    eor #0
        sta m
        lda (p0),y
        ora m
        sta (p0),y
        lda #$ff
        sta lmask
        lda p0
        clc
        adc #64
        sta p0
        bcc +
        inc p0+1
+       dec stp
        bpl kr2
        inc yc
        inc rowi
        dec cnt
        bpl kr1
        rts
krr     !byte $80,$c0,$e0,$f0,$f8,$fc,$fe,$ff
krtab   @KRTAB@
krw     @KRW@
k2      !for .n, 0, 15 { !byte 2*.n }
bufhi   !byte $d0,$e8
flag    !for .n, 0, 191 { !byte (.n>>6)|(((.n&63)=0)|((.n&63)=63))*128 }
'''
tb='';w=[];o=[]
for R in range(4,11):
    o.append(len(w));w+=[max(x for x in range(R+1) if x*x+y*y<=R*R+R) for y in range(R+1)]
own=own.replace('@KRTAB@','!byte '+','.join(map(str,o))).replace('@KRW@','!byte '+','.join(map(str,w)))
tabs=cut('collo   !for','; Gelenke: 0 head')+cut('bonea   !byte','\n; ====')+'\n'
wb=sub(wb,'        sta inv2+1\n','        sta inv2+1\n        sta inv3+1\n')
code=own+ptr+line+seg+st+'''
WVON
'''+tab.split('nr0     ')[0]+'nr0     '+tab.split('nr0     ',1)[1]+'\n'+sh+jt.split('!macro kjrow')[0]+'WBIS\n!macro kjrow'+jt.split('!macro kjrow')[1]+tabs+wb
# der Kreis braucht seinen ORA-Befehl auch in der Liste: er liegt davor, darum eigener Eintrag
code=sub(code,'wsuch   lda #<WVON','wsuch   lda #<kreis').replace('lda #>WVON','lda #>kreis')
zp='p1 pc_:2 pt:2 vec:2 ye yfin dx dxm1 dy tmp lx0 ly0 lx1 ly1 yc cnt lmask m toflo:3 tofhi:3 i sub rowi stp tx sx:17 sy:17'.split()
names=set(re.findall(r'^([A-Za-z_]\w*)',code,re.M))|{z.split(':')[0] for z in zp}|{'NB','NJ','JS'}
names-={'knochen'}
code=re.sub(r'(?m)^([^;\n]*)',lambda m:re.sub(r'(?<![\w.$%#!])([A-Za-z_]\w*)',lambda q:'k_'+q[1] if q[1] in names else q[1],re.sub(r'#([A-Za-z_]\w*)',lambda q:'#'+('k_'+q[1] if q[1] in names else q[1]),m[1])),code)
code=re.sub(r'(?m)^(k_\w+)( +)',lambda m:m[1]+(m[2][2:] if len(m[2])>2 else ' '),code)
at=0x42;Z='; Zeropage der Strichmaennchen\nk_NB = 16\nk_NJ = 17\nk_JS = 8\n'
for z in zp:
    n,l=(z.split(':')+['2' if z=='p1' else '1'])[:2];Z+='k_%s = $%02x\n'%(n,at);at+=int(l)
assert at<0x100
for n in ('polyj','polynj'):
    t=open(D+n+'.asm').read();mu=n=='polynj'
    def r(a,z,c=1):
        global t
        assert t.count(a)==c,(n,t.count(a),a);t=t.replace(a,z)
    r(';  Low-Poly-Figur auf dem C64' if ';  Low-Poly-Figur auf dem C64' in t else 'NC = 40 ',(';  Low-Poly-Figur auf dem C64' if ';  Low-Poly-Figur auf dem C64' in t else 'NC = 40 '))
    r('SCREEN = $cc00\n','SCREEN = $cc00\n'+Z)
    if mu: r('        jsr body\n        jmp calcarms\n','        lda cfg_fast            ; Strichmaennchen brauchen nur die Punkte\n        cmp #6\n        bcs +\n        jsr body\n        jmp calcarms\n+       rts\n')
    else: r('        jsr body\n        jsr calcarms\n','        lda cfg_fast            ; Strichmaennchen brauchen nur die Punkte\n        cmp #6\n        bcs +\n        jsr body\n        jsr calcarms\n+\n')
    r('        ; ---- Reihenfolge wie von der App vorgegeben ----\n','        lda cfg_fast\n        cmp #6\n        bcc +\n        jsr knochen\n        jmp fertig\n+\n        ; ---- Reihenfolge wie von der App vorgegeben ----\n')
    r('        dec pn\n        bmi prof3\n' if mu else 'prof3   jsr spiegel\n','fertig\n'+('        dec pn\n        bmi prof3\n' if mu else 'prof3   jsr spiegel\n'))
    r('        sta fuell\n        sta pend2\n','        sta fuell\n        sta pend2\n')
    r('        jsr wsuch\n','        jsr wsuch\n        jsr k_wsuch\n');r('        jsr wende\n','        jsr wende\n        jsr k_wende\n')
    if not mu: r('+       lda x_rev\n        sta sg2+1\n        lda x_rev+1\n','+       lda x_rev\n        sta sg2+1\n        lda cfg_fast            ; Strichmaennchen: eigene Tabelle dahinter\n        cmp #6\n        lda x_rev+1\n        adc #0\n')
    # freie Zeilen: ungerade Zeilen im Bereich der neuen Figur loeschen
    z='''; Nach dem Zeichnen: ungerade Zeilen der neuen Figur wieder frei machen.
; Dafuer loescht CLEARBUF noch einmal, nur beginnt es eine Zeile tiefer
k_zeilen
@SICH@        lda #$ea                ; nop
        sta cly
        sta clz
        jsr clearbuf
        lda #$88                ; dey
        sta cly
        sta clz
@HOL@        rts
'''
    if mu: z=z.replace('@SICH@','''        ldx pn                  ; erst nach der letzten Person
        beq +
        rts
+       ldx #47                 ; Bereiche merken, sie gelten weiter
-       lda cmin,x
        sta k_alt,x
        lda cmax,x
        sta k_alt+48,x
        dex
        bpl -
''').replace('@HOL@','''        ldx #47
-       lda k_alt,x
        sta cmin,x
        lda k_alt+48,x
        sta cmax,x
        dex
        bpl -
''')+'k_alt   !fill 96,0\n'
    else: z=z.replace('@SICH@','').replace('@HOL@','')
    k='; Je Flaeche: Volltonfarben laufen';i=t.index(k);c=code.replace('jmp zeilen','jmp k_zeilen')
    t=t[:i]+c+z+t[i:]
    open(D+n+'x.asm','w').write(t)
