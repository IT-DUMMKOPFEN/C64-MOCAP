# Setzt die Dokumentation (doc.de.txt, doc.en.txt) an den Anfang jedes Players und prueft, dass jede genannte Routine existiert.
# Zeilen "@if bedingung" ... "@end" gelten nur fuer passende Player, ":label  Text" beschreibt eine Routine.
import os,re,sys
H=os.path.dirname(os.path.abspath(__file__));O=H+'/../src/c64/';bad=0
for lang,end in (('de',''),('en','.en')):
    D=open(H+'/doc.%s.txt'%lang).read().split('\n')
    for n in ('bones','poly','bonesn','polyn','bonesj','polyj','bonesnj','polynj','polyjx','polynjx'):
        f=O+n+end+'.asm';s=open(f).read();on={'bones':n[:5]=='bones','poly':n[:4]=='poly','join':'j' in n,'nojoin':'j' not in n,'mix':n[-1]=='x'};k=n.rstrip('jx');on['multi']=k[-1]=='n';on['single']=not on['multi']
        L=set(re.findall(r'^([A-Za-z_]\w*)',s,re.M));out=[];st=[True]
        for l in D:
            if l.startswith('@if '): st.append(st[-1] and on[l[4:].strip()]);continue
            if l.startswith('@end'): st.pop();continue
            if not st[-1]: continue
            if l.startswith(':'):
                a,t=l[1:].split(None,1)
                if a not in L: print(n,lang,'fehlt:',a);bad=1
                l=';   %-10s %s'%(a,t)
            if len(l)>78 or not l.isascii(): print(lang,'Zeile:',l);bad=1
            out.append(l)
        i=s.index('!cpu 6502');s=s[:i]+'\n'.join(out).rstrip('\n')+'\n'+s[i:];open(f,'w').write(s)
sys.exit(bad)
