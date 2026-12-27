// Fertige Bilder der Vorschau für test/frames.c: Low Poly in allen Stufen, mit halber Höhe und freien Zeilen, 1 und 2 Personen, mit und ohne Join
const fs=require('fs'),A=__dirname+'/../',O=(process.argv[2]||'out/pix')+'/',Core=require(A+'src/core.js'),{person}=require(A+'test/demo.js');fs.mkdirSync(O,{recursive:true});const L=[];
const base=np=>({np,aspect:16/9,smooth:.045,follow:true,level:true,flat:true,bigHead:true,sexes:['w','m','w'],sex:'w',theme:'grau',color:1,size:1}),spot=(p,np)=>.5+(p-(np-1)/2)*.22;
const T=n=>new Uint8Array(fs.readFileSync(A+'src/c64/'+n+'.bin'));
for(const np of [1,2])for(const j of [0,1])for(const fast of [0,1,2,3])for(const m of [0,1,2,3]){const nm=(j?'j':'e')+np+'f'+fast+'m'+m;const S=[...Array(np).keys()].flatMap(p=>person(12,p,{per:p,cx:spot(p,np),sec:0}));
 const join=j?{n:1,order:[[0,1]],morph:.4,fit:'off',top:{text:''},bottom:{text:''},bg:{}}:null;const o={...base(np),kind:'poly',fast,scan:!!(m&1),low:!!(m&2),sections:[{start:0,end:12,aspect:16/9,clip:0}],...(np>1?{size:.8}:{}),...(j?{join}:{})};
 const tn=Core.tplName('poly',np,join),t=T(tn);const e=Core.make(S,{...o,tpl:t.length}).enc;fs.writeFileSync(O+`${nm}.prg`,Core.buildPRG(t,e));
 const s=new Core.Sim(e),n=Math.min(500,j?e.join.ticks-e.join.rest:e.steps*e.k),rec=s.NC+3*np,b=new Uint8Array(4+n*rec);b.set([s.NC,rec,e.k]);const px=Buffer.alloc(n*6144),buf=new Uint8Array(49152);
 for(let i=0;i<n;i++){const w=s.at(i);w.v.forEach((v,c)=>b[4+i*rec+c]=v&255);for(let p=0;p<np;p++)b.set(e.stream.subarray(w.i*s.FB+p*23+20,w.i*s.FB+p*23+23),4+i*rec+s.NC+3*p);
  s.draw(buf,i);for(let y=0;y<192;y++)for(let x=0;x<128;x++){const c=buf[y*256+x*2];if(c)px[i*6144+(y>>6)*2048+(x>>2)*64+(y&63)]|=c<<(6-(x&3)*2)}}
 fs.writeFileSync(O+`${nm}.pose`,b);fs.writeFileSync(O+`${nm}.pix`,px);L.push(nm+':'+tn)}
fs.writeFileSync(O+'list',L.join('\n'));
