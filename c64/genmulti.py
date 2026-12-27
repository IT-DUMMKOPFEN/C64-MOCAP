import os;H=os.path.dirname(os.path.abspath(__file__));W=H+'/build/';O=H+'/../src/c64/'
import re
D=W
class T:
    def __init__(s,p): s.t=open(p).read()
    def r(s,a,b,n=1):
        assert s.t.count(a)==n,(s.t.count(a),a); s.t=s.t.replace(a,b)
    def cut(s,a,b,new):
        assert a in s.t,a; i=s.t.index(a); j=s.t.index(b,i+1); s.t=s.t[:i]+new+s.t[j:]
# =====================  Bones, mehrere Personen
x=T(D+'bones.asm'); r=x.r
r(";  Bones-Figur mit 17 Gelenken",";  Fassung fuer 1-3 Personen gleichzeitig\n;  Bones-Figur mit 17 Gelenken")
x.cut("jpl  = $0100","SPR  =","""jpl  = $c500       ; 2x3x17 Gelenke im Puffer: Adresse und Zeile
jph  = $c566
jpy  = $c5cc
base = $c632       ; Pose am letzten Schluesselbild (3x34)
lvl  = $c698       ; Stufe bis zum naechsten
segl = $0400       ; Loeschliste Puffer 0: Adresse, erste Zeile, Endzeile
segh = $0500       ; Puffer 1 liegt bei $c700-$caff
segs = $0600
sege = $0700
""")
x.cut("base = $0340","sx   = $03dc","")
x.cut("sqlo = $0400","\nSCREEN","")
r("hx = $65            ; Kopfmitte fuer das Sprite\nhy = $66\n","hx = $65            ; Kopfmitten fuer die Sprites (3)\nhy = $68\npn = $6b            ; aktuelle Person\nptr = $6c\n")
r("        sta SCREEN+$3f8\n","        sta SCREEN+$3f8\n        sta SCREEN+$3f9\n        sta SCREEN+$3fa\n")
r("        sta $d027\n        lda cfg_head\n        sta $d015\n        lda #0\n        sta $d001\n","        sta $d027\n        sta $d028\n        sta $d029\n        lda cfg_head\n        beq +\n        ldx cfg_np\n        lda sprmask,x\n+       sta $d015\n        lda #0\n        sta $d001\n        sta $d003\n        sta $d005\n")
r("        ldx #33\n        lda #0\n-       sta jph,x","        ldx #101\n        lda #0\n-       sta jph,x")
r("        sta segcnt\n        lda #128\n        sta segcnt+1\n","        sta segcnt\n        sta segcnt+1\n")
x.cut("          !for .n, 0, NJ-1 {\n          +inter","        ; --- Pufferadressen","")
x.cut("prof1   ; --- Knochen","-       ldx i\n        ldy bonea,x","""        ldx cfg_np
        dex
        stx pn
person  ldy pn                  ; Zwischenpose dieser Person nach sx/sy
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
prof1   ; --- Knochen ---
        lda #NB-1
        sta i
""")
r("        ldy back\n        clc\n        adc jbase,y\n        sta jo\n","        ldy back\n        clc\n        adc jbase,y\n        ldy pn\n        adc mul17,y\n        sta jo\n")
r("+       lda sx\n        sta hx\n        lda sy\n        and hym\n        sta hy\n        ldy back\n","+       ldx pn\n        lda sx\n        sta hxn,x\n        lda sy\n        and hym\n        sta hyn,x\n        dec pn\n        bmi +\n        jmp person\n+       ldx #2\n-       lda hxn,x\n        sta hx,x\n        lda hyn,x\n        sta hy,x\n        dex\n        bpl -\n        ldy back\n")
x.cut("rewind  ldx #NC-1","; ============================================================\n;  Alte Figur","""rewind  lda cfg_pinit
        sta ptr
        lda cfg_pinit+1
        sta ptr+1
        ldx cfg_np
        ldy mul34,x
        dey
-       lda (ptr),y
        sta base,y
        dey
        bpl -
        lda cfg_pstr
        sta str
        lda cfg_pstr+1
        sta str+1
        lda cfg_keys
        sta keys
        lda cfg_keys+1
        sta keys+1
fetch   ldx cfg_np
        ldy mul17,x
        lda mul34,x
        tax
-       dey
        dex
        dex
        lda (str),y
        pha
        and #15
        sta lvl+1,x
        pla
        lsr
        lsr
        lsr
        lsr
        sta lvl,x
        cpy #0
        bne -
        ldx cfg_np
        lda str
        clc
        adc mul17,x
        sta str
        bcc +
        inc str+1
+       rts

nextkey lda keys
        bne +
        dec keys+1
+       dec keys
        lda keys
        ora keys+1
        beq rewind              ; Ende: von vorn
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

""")
r("        ldx jbase,y\n        lda #NJ\n        sta cnt\n","        lda jbase,y\n        ldx cfg_np\n        ldy mul17,x\n        sty cnt\n        tax\n",2)
r("        ldy back\n        ldx segbase,y\n        lda segcnt,y\n        sta cnt\n","        ldy back\n        ldx #0\n        lda segcnt,y\n        sta cnt\n")
x.cut("        ldx segbase,y\n        stx segn","        sta cnt\n        cpx cnt\n        beq clrts","""        lda segpage,y           ; Loeschliste dieses Puffers einsetzen
        !for .n, 0, 4 { sta @@0 }
        ldx #0
        stx segn
        lda #255
        sta seglim
        lda segcnt,y
""")
# Listenzugriffe: High-Bytes werden je Puffer umgeschaltet
sites={0:[],1:[],2:[],3:[]};out=[]
for l in x.t.split('\n'):
    m=re.match(r'^(\S*)\s+((?:lda|sta|sbc|ldy) (seg[lhs]|sege),x.*)$',l)
    if m:
        k=['segl','segh','segs','sege'].index(m[3]);n='sm%d_%d'%(k,len(sites[k]));sites[k].append(n)
        if m[1] and m[1] not in('+','-','++'): out.append(m[1]);out.append(n.ljust(8)+m[2])
        elif m[1]: out.append(m[1].ljust(8)+'; ');out.append(n.ljust(8)+m[2])
        else: out.append(n.ljust(8)+m[2])
    else: out.append(l)
x.t='\n'.join(out)
patch=''
for k in range(4):
    patch+=''.join('        sta %s+2\n'%n for n in sites[k])
    if k<3: patch+='        clc\n        adc #1\n'
r("        !for .n, 0, 4 { sta @@0 }\n",patch)
r("jbase   !byte 0,NJ\nsegbase !byte 0,128\n","""jbase   !byte 0,3*NJ
segpage !byte >segl,$c7
mul17   !byte 0,17,34,51
mul34   !byte 0,34,68,102
sprmask !byte 0,1,3,7
hxn     !byte 0,0,0
hyn     !byte 0,0,0
""")
x.cut("        lda hx\n        clc\n        adc #46","+       rts\nirq0","""        lda #0
        sta sprm
        !for .n, 2, 0 {
        lda hx+.n
        clc
        adc #46
        sta $d000+2*.n
        rol sprm
        lda hy+.n
        clc
        adc #48
        sta $d001+2*.n
        }
        lda sprm
        sta $d010
""")
r("ptr = $6c\n","ptr = $6c\nsprm = $6e\n")
x.cut("cfg_init  = cfg+216",";@DATA@","""cfg_np    = cfg+216     ; Anzahl Personen
cfg_pinit = cfg+218     ; Adresse der Startposen
cfg_pstr  = cfg+220     ; Adresse der Bewegung
                        ; ab cfg+224: Startposen, je Schritt 17 Bytes je Person
""")
open(D+'bonesn.asm','w').write(x.t)
# =====================  Low Poly, mehrere Personen
x=T(D+'poly.asm'); r=x.r
r(";  Low-Poly-Figur auf dem C64","; ") if False else None
r(";  Gefuellte, schattierte Flaechen",";  Fassung fuer 1-3 Personen gleichzeitig\n;  Gefuellte, schattierte Flaechen")
r("cmin = $0358            ; benutzte Spalten je Puffer und Drittel\ncmax = $0360\n","cmin = $0370            ; benutzte Spalten je Person, Puffer und Drittel\ncmax = $0384\n")
x.cut("base = $0370","an1 = ","base = $c700            ; 3x40\nlvl = $c778             ; 3x40 (+1)\nppb = $c7f1             ; 3x3 Steuerbytes\npn = $0358              ; aktuelle Person\ncofs = $0359\nsbl = $035a             ; Schattentabelle dieser Person\nsbh = $035b\n")
r("$0801-$c7ff  Player","$0801-$c6ff  Player")
x.cut("        ldx #7\n-       lda #255\n        sta cmin,x","        ldx #0\n        stx shown","        ldx #17\n-       lda #255\n        sta cmin,x\n        lda #0\n        sta cmax,x\n        dex\n        bpl -\n")
x.cut("        !for .n, 0, NC-1 { +inter .n }","        ; ---- Reihenfolge","""        ldx cfg_np
        dex
        stx pn
        jsr setperson
-       lda flipreq             ; der fertige Puffer noch gezeigt werden muss
        bne -
        jsr clearbuf
nextp   jsr colrange
""")
r("prof3   lda back\n","        dec pn\n        bmi prof3\n        jsr setperson\n        jmp nextp\nprof3   lda back\n")
r("""; ============================================================
;  Bewegungsdaten
; ============================================================
""","""; ============================================================
;  Person pn: Modell einsetzen, Zwischenpose und Koerper rechnen
; ============================================================
setperson
        ldx pn
        lda cfg_pmod
        clc
        adc modlo,x
        sta p0
        lda cfg_pmod+1
        adc modhi,x
        sta p0+1
        ldy #71                 ; Ringe und Breiten
-       lda (p0),y
        sta cfg_rings,y
        dey
        bpl -
        lda p0
        clc
        adc #72
        sta sbl
        lda p0+1
        adc #0
        sta sbh
        ldy mul3,x
        lda ppb,y
        sta b0
        lda ppb+1,y
        sta b1
        lda ppb+2,y
        sta b2
        lda mul40,x
        clc
        adc #<base
        sta p0
        lda #>base
        adc #0
        sta p0+1
        lda mul40,x
        clc
        adc #<lvl
        sta ptr
        lda #>lvl
        adc #0
        sta ptr+1
        ldy #NC-1
-       lda (ptr),y
        ora ph16
        tax
        lda (p0),y
        clc
        adc cfg_frac,x
        sta cur,y
        dey
        bpl -
        jsr body
        jmp calcarms

; ============================================================
;  Bewegungsdaten
; ============================================================
""")
x.cut("rewind  ldx #NC-1","; ============================================================\n;  Puffer loeschen","""rewind  lda cfg_pinit
        sta ptr
        lda cfg_pinit+1
        sta ptr+1
        ldx cfg_np
        ldy mul40,x
        dey
-       lda (ptr),y
        sta base,y
        dey
        cpy #255
        bne -
        lda cfg_pstr
        sta str
        lda cfg_pstr+1
        sta str+1
        lda cfg_keys
        sta keys
        lda cfg_keys+1
        sta keys+1
fetch   lda #0
        sta tmp                 ; Ziel in lvl
        sta tmp2                ; Person*3
        lda cfg_np
        sta rc
fperson ldy #0
        ldx tmp
-       lda (str),y
        pha
        lsr
        lsr
        lsr
        lsr
        sta lvl,x
        pla
        and #15
        sta lvl+1,x
        inx
        inx
        iny
        cpy #20
        bne -
        stx tmp
        ldx tmp2
-       lda (str),y
        sta ppb,x
        inx
        iny
        cpy #FB
        bne -
        stx tmp2
        lda str
        clc
        adc #FB
        sta str
        bcc +
        inc str+1
+       dec rc
        bne fperson
        rts
nextkey lda keys
        bne +
        dec keys+1
+       dec keys
        lda keys
        ora keys+1
        bne +
        jmp rewind
+       ldx cfg_np
        ldy mul40,x
        dey
-       ldx lvl,y
        lda base,y
        clc
        adc cfg_step,x
        sta base,y
        dey
        cpy #255
        bne -
        jmp fetch

""")
r("clearbuf\n        ldy back\n        lda idx3,y\n        sta i\n        lda #3\n        sta j\n","clearbuf\n        ldy cfg_np              ; je Person ein eigener Bereich\n        dey\n        sty pcl\nclp     ldy pcl\n        lda mul6,y\n        ldy back\n        clc\n        adc idx3,y\n        sta i\n        lda idx3,y\n        sta tbi\n        lda #3\n        sta j\n")
r("        lda tbase,x\n        clc\n        adc tmp\n        sta tmp2\n","        ldy tbi\n        lda tbase,y\n        clc\n        adc tmp\n        sta tmp2\n")
r("cl3     inc i\n        dec j\n        bne cl1\n        jmp colrange\n","cl3     inc i\n        inc tbi\n        dec j\n        bne cl1\n        dec pcl\n        bpl clp\n        rts\n")
r("sbh = $035b\n","sbh = $035b\npcl = $035c\ntbi = $035d\n")
r("colrange\n        lda #NSEG-1\n","colrange\n        ldx pn\n        lda mul6,x\n        ldy back\n        clc\n        adc idx3,y\n        sta cofs\n        lda #NSEG-1\n")
r("        ldy back\n        lda idx3,y\n        clc\n        adc ey1\n        sta ey1\n        lda third,x\n        clc\n        adc idx3,y\n        tax\n","        lda cofs\n        clc\n        adc ey1\n        sta ey1\n        lda third,x\n        clc\n        adc cofs\n        tax\n")
r("        adc shlo,y\n        sta ptr\n        lda shhi,y\n        adc #0\n        sta ptr+1\n","        adc shlo,y\n        sta ptr\n        lda shhi,y\n        adc #0\n        sta ptr+1\n        lda ptr\n        clc\n        adc sbl\n        sta ptr\n        lda ptr+1\n        adc sbh\n        sta ptr+1\n")
r("shlo    !for .n, 0, 7 { !byte <(cfg_shade+96*.n) }\nshhi    !for .n, 0, 7 { !byte >(cfg_shade+96*.n) }\n","shlo    !for .n, 0, 7 { !byte <(96*.n) }\nshhi    !for .n, 0, 7 { !byte >(96*.n) }\nmul3    !byte 0,3,6\nmul6    !byte 0,6,12\nmul40   !byte 0,40,80,120\nmodlo   !byte <0,<840,<1680\nmodhi   !byte >0,>840,>1680\n")
x.cut("cfg_shade = cfg+256",";@DATA@","""cfg_np    = cfg+224     ; Anzahl Personen
cfg_pinit = cfg+226     ; Adresse der Startposen
cfg_pstr  = cfg+228     ; Adresse der Bewegung
cfg_pmod  = cfg+230     ; Adresse der Modelle (je 840 Bytes: Ringe, Breiten, Schatten)
cfg_limb  = cfg+256     ; 64 Winkel x 2 Seiten
cfg_pat   = cfg+384     ; Muster gerade Zeile (8), ungerade (8)
                        ; ab cfg+400: Modelle, Startposen, Bewegung
""")
open(D+'polyn.asm','w').write(x.t)
