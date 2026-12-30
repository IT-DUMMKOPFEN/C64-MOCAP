// Fertige Bilder der Vorschau für test/frames.c: Low Poly in allen Stufen, mit halber Höhe und freien Zeilen, 1 und 2 Personen, mit und ohne Join
const fs=require('fs'),A=__dirname+'/../',O=(process.argv[2]||'out/pix')+'/',Core=require(A+'src/core.js'),{person,view,desk}=require(A+'test/demo.js');fs.mkdirSync(O,{recursive:true});const L=[];
const base=np=>({np,aspect:16/9,smooth:.045,follow:true,level:true,flat:true,bigHead:true,sexes:['w','m','w'],sex:'w',theme:'grau',color:1,size:1}),spot=(p,np)=>.5+(p-(np-1)/2)*.22;
const T=n=>new Uint8Array(fs.readFileSync(A+'src/c64/'+n+'.bin'));
const ONLY=process.argv[3]?new RegExp(process.argv[3]):/./; // zum Suchen: nur diese Namen
function run(nm,np,S,o,j){if(!ONLY.test(nm))return; o=Core.settle(o);const tn=Core.tplName(o.kind,np,o.join),t=T(tn);const e=Core.make(S,{...o,tpl:t.length}).enc;fs.writeFileSync(O+`${nm}.prg`,Core.buildPRG(t,e));
 const s=new Core.Sim(e),n=Math.min(500,j?e.join.ticks-e.join.rest:e.steps*e.k),rec=s.NC+3*np,b=new Uint8Array(4+n*rec);b.set([s.NC,rec,e.k]);const px=Buffer.alloc(n*6144),buf=new Uint8Array(49152);
 for(let i=0;i<n;i++){const w=s.at(i);w.v.forEach((v,c)=>b[4+i*rec+c]=v&255);for(let p=0;p<np;p++)b.set(e.stream.subarray(w.i*s.FB+p*23+20,w.i*s.FB+p*23+23),4+i*rec+s.NC+3*p);
  s.draw(buf,i);if((s.style(i)&7)>5){for(let y=0;y<192;y++)for(let x=0;x<256;x++)if(buf[y*256+x])px[i*6144+(y>>6)*2048+(x>>3)*64+(y&63)]|=128>>(x&7);continue}for(let y=0;y<192;y++)for(let x=0;x<128;x++){const c=buf[y*256+x*2];if(c)px[i*6144+(y>>6)*2048+(x>>2)*64+(y&63)]|=c<<(6-(x&3)*2)}}
 // Tunnel: Die Figur ist ausgestanzt, Farbcode 0 und 3 sind vertauscht
 if(e.join)for(let i=0;i<n;i++){const l=e.join.scene.list[e.join.scene.map[s.entry(i).n]];if(!l.pace)continue;for(let q=i*6144;q<i*6144+6144;q++){let v=0;for(let k=0;k<8;k+=2){const c=px[q]>>k&3;v|=(l.knob?3-c:c===0?3:c===3?0:c)<<k}px[q]=v}}
 fs.writeFileSync(O+`${nm}.pose`,b);fs.writeFileSync(O+`${nm}.pix`,px);L.push(nm+':'+tn)}
const crowd=(np,sec)=>[...Array(np).keys()].flatMap(p=>person(12,p+sec*2,{per:p,cx:spot(p,np)}).map(q=>({...q,per:p,sec}))),SEC=n=>[...Array(n).keys()].map(k=>({start:0,end:12,aspect:16/9,clip:k})),J=x=>({n:1,order:[[0,1]],morph:.4,fit:'off',top:{text:''},bottom:{text:''},bg:{},...x});
for(const np of [1,2])for(const j of [0,1])for(const fast of [0,1,2,3,5])for(const m of [0,1,2,3])run((j?'j':'e')+np+'f'+fast+'m'+m,np,crowd(np,0),{...base(np),kind:'poly',fast,scan:!!(m&1),low:!!(m&2),sections:SEC(1),...(np>1?{size:.8}:{}),...(j?{join:J()}:{})},j);
// Figur wechselt mit jedem Eintrag
const short=(np,n)=>[...Array(n).keys()].flatMap(k=>crowd(np,k).filter(q=>q.t<1.6)),SS=n=>SEC(n).map(q=>({...q,end:1.5}));
const W={koerper:[['poly','full'],['shadow','half'],['mini','scan'],['simple','both'],['box','full'],['shadow','both']],gemischt:[['bones','full'],['shadow','half'],['bonesp','scan'],['poly','both'],['box','full'],['bonesp','full']]};
const TU={tunnel:{kind:'tunnel',ramp:'all',pattern:'dither4',speed:4,dir:'out'}},wt=[['bonesp','full',1],['shadow','half',1],['box','full'],['bones','scan'],['poly','both',1],['shadow','scan']];
for(const np of [1,2])run('wt'+np,np,short(np,3),{...base(np),kind:'poly',fast:0,sections:SS(3),...(np>1?{size:.8}:{}),join:J({n:3,order:wt.map(([f,l,t],i)=>[i%3,1,{figure:f,lines:l,color:t?0:3+i,theme:t?'schwarz':'grau',...(t?TU:{})}])})},1);
for(const dbl of ['mirror'])run('wd'+dbl,1,short(1,3),{...base(1),kind:'poly',fast:0,sections:SS(3),join:J({n:3,order:W.gemischt.map(([f,l],i)=>[i%3,1,{figure:f,lines:l,color:3+i,theme:'grau',dbl}])})},1);
for(const np of [1,2])for(const w in W)for(const big of [0,1]){if(big&&w!=='gemischt')continue;const L=W[w];run('w'+np+w+big,np,short(np,3),{...base(np),bigHead:!!big,kind:'poly',fast:0,sections:SS(3),...(np>1?{size:.8}:{}),join:J({n:3,order:L.map(([f,l],i)=>[i%3,1,{figure:f,lines:l,color:3+i,theme:'grau'}])})},1);}
// Nur ein Teil des Körpers im Bild: Brust, Hüfte (Tisch), Oberschenkel, Schienbein; einzeln und gemischt in Join
const V={b:S=>view(S,.1,.42),e:S=>view(S.filter(q=>q.t<1.9),.1,.42),h:desk,k:S=>view(S,.05,.62),s:S=>view(S,.05,.85)};
for(const np of [1,2])for(const c in V)for(const fast of [0,1,2,3,5])for(const m of [0,3])run('t'+np+c+fast+m,np,V[c](crowd(np,0)),{...base(np),kind:'poly',fast,scan:!!(m&1),low:!!(m&2),sections:SEC(1)});
for(const np of [1,2])for(const all of [0,1])run('tw'+np+all,np,short(np,3).map(q=>q.sec===2&&!all?q:V[q.sec?'k':'b']([q])[0]),{...base(np),kind:'poly',fast:0,sections:SS(3),join:J({n:3,order:W.gemischt.map(([f,l],i)=>[i%3,1,{figure:f,lines:l,color:3+i,theme:'grau'}])})},1);
fs.writeFileSync(O+'list',L.join('\n'));
