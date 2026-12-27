# Englische Fassung der Player: gleicher Code, uebersetzte Kommentare
import os,re,sys
H=os.path.dirname(os.path.abspath(__file__));O=H+'/../src/c64/'
T=dict(l.rstrip('\n').split(' => ',1) for l in open(H+'/comments.en.txt') if ' => ' in l);miss=set()
def tr(m):
    k=m[2].strip()
    if k in T: return m[1]+T[k]
    if re.search(r'[A-Za-z]{3}',k) and not k.startswith('@'): miss.add(k)
    return m[0]
for n in ('bones','poly','bonesn','polyn','bonesj','polyj','bonesnj','polynj','polyjx','polynjx'):
    s=open(O+n+'.asm').read();open(O+n+'.en.asm','w').write(re.sub(r'(; *)([^\n]*)',tr,s))
if miss: print('nicht uebersetzt:',*sorted(miss),sep='\n  ')
if '--streng' in sys.argv and any(re.search(r'\b(der|die|das|und|je|zu|fuer|von|ist)\b',m) for m in miss): sys.exit(1)
