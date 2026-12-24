# Letzte Stufe: gepackte Bewegungsdaten und SID-Musik in alle vier Player einbauen
import os;H=os.path.dirname(os.path.abspath(__file__));W=H+'/build/';O=H+'/../src/c64/'
S=W;D=O
for n in ('bones','poly','bonesn','polyn'):
    t=open(S+n+'.asm').read();multi=n.endswith('n');poly=n.startswith('poly')
    def r(a,b,c=1):
        global t
        assert t.count(a)==c,(n,t.count(a),a); t=t.replace(a,b)
    cnt='cpx x_nc' if multi else 'cpx #NC'
    r(";  Assembler: ACME",";  Bewegung gepackt (Huffman), SID-Musik im Hintergrund\n;  Assembler: ACME")
    r("Player + Bewegungsdaten","Player, Musik und Bewegungsdaten")
    r("        jsr rewind\n","        jsr sidstart\n        jsr rewind\n")
    a=('        lda cfg_pstr\n        sta str\n        lda cfg_pstr+1\n        sta str+1\n' if multi else '        lda #<stream\n        sta str\n        lda #>stream\n        sta str+1\n')
    r(a,'''        lda x_str
        sta str
        lda x_str+1
        sta str+1
        lda #$80
        sta bitb
        ldx #0
        txa
-       sta lvl,x               ; Vorgeschichte loeschen
        inx
        %s
        bne -
'''%cnt)
    i=t.index('\nfetch   ')+1;j=t.index('nextkey ',i)
    ctrl='''        ; Steuerbytes: 1 Bit "neu", dann 8 Bit
        ldx #0
--      jsr getbit
        bcc +
        lda #1
        sta cbyt
-       jsr getbit
        rol cbyt
        bcc -
        lda cbyt
        sta %s,x
+       inx
        cpx %s
        bne --
'''%(('ppb','x_nb') if multi else ('b0','#3'))
    f='''; Naechsten Schritt auspacken. Die letzte Stufe jeder Koordinate
; waehlt den Huffman-Baum fuer die neue.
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
fleaf   and #15                 ; 240-255 = Blatt
        sta lvl,x
        inx
        %s
        bne fnext
%s        rts
frefil  jsr getbyte
        jmp fhave
getbit  asl bitb
        bne +
getbyte sty hsy                 ; Carry = naechstes Bit
        ldy #0
        lda (str),y
        inc str
        bne ++
        inc str+1
++      ldy hsy
        sec                     ; Endmarke nachschieben
        rol
        sta bitb
+       rts
'''%(cnt,ctrl if poly else '')
    t=t[:i]+f+t[j:]
    if n=='bones': r('        beq rewind              ; Ende: von vorn\n','        bne +\n        jmp rewind              ; Ende: von vorn\n+\n')
    if n=='bonesn': r('        beq rewind              ; Ende: von vorn\n','        bne +\n        jmp rewind              ; Ende: von vorn\n+\n')
    r('\nfdone\n','\nfdone   jsr sidslot\n')
    k=t.count('        lsr $d019\n        pla\n        sta $01\n');assert k==(2 if poly else 1),k
    t=t.replace('        lsr $d019\n        pla\n        sta $01\n','        lsr $d019\n        jsr sidslot\n        pla\n        sta $01\n')
    for l in ('stream    = cfg_init+NC\n','stream    = cfg_init+NC ; je Schritt FB Bytes, 4 Bit je Koordinate\n','cfg_pstr  = cfg+220     ; Adresse der Bewegung\n','cfg_pstr  = cfg+228     ; Adresse der Bewegung\n'): t=t.replace(l,'')
    h='; ============================================================\n;  Ab hier: Einstellungen'
    r(h,'''; ============================================================
;  SID-Musik. x_rate = Aufrufe je Interrupt * 256 (4 Interrupts
;  je Bild): 64 = einmal je Bild, 0 = keine Musik
; ============================================================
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

sidslot lda x_rate
        beq sidrts
        ldx ntsc                ; NTSC: jedes 6. Bild aussetzen
        beq +
        ldx ntscc
        beq sidrts
+       clc
        adc sidacc
        sta sidacc
        bcc sidrts
        tya
        pha
        jsr sidswap
        jsr x_play
        sei
        cld
        lda #$35
        sta $01
        jsr sidswap
        pla
        tay
        rts

; Zeropage der Musik gegen die der Grafik tauschen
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
sidacc  !byte 192               ; erster Aufruf gleich im ersten Bild
bitb    !byte $80               ; angefangenes Byte des Bitstroms
hsy     !byte 0
cbyt    !byte 0
hroot   !for .n, 0, 15 { !byte .n*15 }
zpsave  !fill 64,0

; ============================================================
;  Angaben zu Musik und Packung (von der App)
; ============================================================
ext
;@EXT@
x_str   !word 0                 ; Anfang der gepackten Bewegung
x_rate  !byte 0
x_song  !byte 0
x_init  jmp $0000
x_play  jmp $0000
x_nzp   !byte 0
x_nc    !byte 0                 ; Koordinaten je Schritt
x_nb    !byte 0                 ; Steuerbytes je Schritt
x_zp    !fill 64,0              ; benutzte Zeropage der Musik
hch0    !fill 240,0             ; 16 Baeume zu 15 Knoten: Ziel bei Bit 0
hch1    !fill 240,0             ; Ziel bei Bit 1, ab 240 = fertige Stufe
;@EXTEND@
'''+h)
    # ---- Taktunabhaengig (Turbo, schnellere CPUs) ----
    # Umschalten erst, wenn die letzte Zeile des Drittels ganz gezeichnet ist: auf den Wechsel von $d012 warten
    import re
    old="        nop\n        nop\n        nop\n        sta $d018\n"
    k=t.count(old);assert k==(2 if poly else 1),k
    t=t.replace(old,"""!if .wait > 0 {
        ldx schnell             ; normale CPU: hier ist die Zeile gerade fertig
        beq +
        ldx #.wait              ; schnelle CPU: warten, bis sie fertig ist
-       cpx $d012
        bcs -
+
}
        sta $d018
""")
    t=t.replace('!macro split .tab, .next, .line {','!macro split .tab, .next, .line, .wait {').replace('!macro splitr .tab, .next, .line {','!macro splitr .tab, .next, .line, .wait {')
    m='splitr' if poly else 'split'
    r('irq1    +%s d018b, irq2, 186'%m,'irq1    +%s d018b, irq2, 186, 122'%m)
    r('irq2    +%s d018c, irq0, 254'%m,'irq2    +%s d018c, irq0, 254, 186'%m)
    r('irq3    +split d018a, irq1, 122 ','irq3    +split d018a, irq1, 122, 0 ')
    # Interrupt ohne Rasteranforderung (Nachzuegler bei schneller CPU): Kette nicht weiterschalten
    q="        lda #$35\n        sta $01\n        lda shown\n"
    k=t.count(q);assert k==(3 if poly else 2),k
    i=t.index('irq0    pha');j=t.index(q,i);chk="        lda #$35\n        sta $01\n        lda $d019\n        lsr\n        bcs +\n        lda $dc0d\n        jmp %s\n+\n        lda shown\n"
    t=t[:j]+(chk%'irq0x')+t[j+len(q):]
    t=t.replace(q,chk%'.weg')
    k=t.count('        jsr sidslot\n        pla\n');t=t.replace('        jsr sidslot\n        pla\n','        jsr sidslot\n.weg    pla\n')
    r('fdone   jsr sidslot\n\n        pla\n','fdone   jsr sidslot\n\nirq0x   pla\n')
    r('        sta $ffff\n        lsr $d019\n\n','''        sta $ffff
        lsr $d019
        ; Laeuft die CPU schneller als 1 MHz (Turbo)? CIA-Timer zaehlt mit 1 MHz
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

''')
    r('        lda #254\n        sta $d012\n','''        lda #$ff                ; Vergleichsuhr fuer die Turbo-Erkennung
        sta $dd06
        sta $dd07
        lda #$11
        sta $dd0f
        lda #254
        sta $d012
''')
    # Farben einzeln, je eine Zeile Abstand
    r('        sta $d020\n        sta $d021\n','        sta $d020\n        jsr zeile\n        sta $d021\n        jsr zeile\n')
    if poly: r('        sta $d022\n','        sta $d022\n        jsr zeile\n')
    r("\nsidstart\n","""
zeile   ldx $d012               ; naechste Rasterzeile abwarten
-       cpx $d012
        beq -
        rts
sidstart
""")
    if n=='bonesn': r('        sta $d027\n        sta $d028\n        sta $d029\n','        sta $d027\n        jsr zeile\n        sta $d028\n        jsr zeile\n        sta $d029\n        jsr zeile\n')
    # Musik abschirmen
    r("        jsr sidswap\n        jsr x_play\n        sei\n        cld\n        lda #$35\n        sta $01\n        jsr sidswap\n","""        lda #0                  ; solange kein weiterer Interrupt, auch
        sta $d01a               ; wenn die Musik das I-Flag loescht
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
""")
    r("        lda x_song\n        tax\n","        jsr fremdv\n        lda x_song\n        tax\n")
    r("\nsidslot lda x_rate","""
; Interrupts, die die Musik selbst ausloest: nur bestaetigen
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

sidslot lda x_rate""")
    r("hsy     !byte 0\n","hsy     !byte 0\nsidsp   !byte 0\nschnell !byte 0               ; 1 = CPU schneller als 1 MHz\n")
    open(D+n+'.asm','w').write(t)
