// Zeichnet jede Zwischenpose eines PRG auf einem 6502-Kern und meldet verbotene Schreibzugriffe, Haenger und Ausbrueche
// gcc -O2 -o frames test/frames.c; frames x.prg labels.txt Bilder
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
typedef uint8_t u8;typedef uint16_t u16;static u8 m[65536],orig[65536];static u16 pc;static u8 a,x,y,s,C,Z,N,V,D;static long cyc;static int bad;
static int lab(const char*f,const char*n){FILE*h=fopen(f,"r");char l[300];while(fgets(l,300,h)){char k[100];unsigned v;if(sscanf(l," %99s = $%x",k,&v)==2&&!strcmp(k,n)){fclose(h);return v;}}fclose(h);return -1;}
static int Lmain,Lflip,Lticks,Lext,Lcode0,Ldone;static long frame;static u8 allow[65536];
static u8 io[4096];static u8 rd(u16 p){if((m[1]&3)&&p==0xd012)return cyc/63%312;return m[p];}
static void wr(u16 p,u8 v){if(p>=0xd000&&p<0xe000&&(m[1]&3)&&(m[1]&4)){io[p-0xd000]=v;return;}/* I/O */if(!allow[p]&&m[p]!=v){if(bad++<8)printf("  Bild %ld: Schreibzugriff $%04x=%02x bei PC $%04x (x=%02x y=%02x)\n",frame,p,v,pc,x,y);}m[p]=v;}
static void nz(u8 v){N=v>>7;Z=!v;}
static void adc(u8 v){int r=a+v+C;V=(~(a^v)&(a^r)&128)!=0;C=r>255;a=r;nz(a);}
static void cmp(u8 r,u8 v){int d=r-v;C=d>=0;nz(d);}
#define W(p) (m[p]|m[(u16)((p)+1)]<<8)
#define ZW(p) (m[(u8)(p)]|m[(u8)((p)+1)]<<8)
static int step(){u8 o=m[pc];u16 p=pc;u8 b=m[(u16)(p+1)];u16 w=W((u16)(p+1)),e=0;int cc=o&3,md=o>>2&7,op=o>>5;cyc+=3;
 switch(o){case 0x20:m[0x100+s--]=(p+2)>>8;m[0x100+s--]=(p+2);pc=w;return 1;case 0x4c:pc=w;return 1;case 0x6c:pc=W(w);return 1;case 0x60:pc=m[0x100+(u8)(s+1)]|m[0x100+(u8)(s+2)]<<8;pc++;s+=2;return 1;
 case 0x48:m[0x100+s--]=a;pc++;return 1;case 0x68:a=m[0x100+ ++s];nz(a);pc++;return 1;case 0x08:m[0x100+s--]=N<<7|V<<6|0x30|D<<3|Z<<1|C;pc++;return 1;case 0x28:{u8 f=m[0x100+ ++s];N=f>>7;V=f>>6&1;Z=f>>1&1;C=f&1;pc++;return 1;}
 case 0x18:C=0;pc++;return 1;case 0x38:C=1;pc++;return 1;case 0x58:case 0x78:case 0xea:case 0xd8:pc++;return 1;case 0xb8:V=0;pc++;return 1;
 case 0xaa:x=a;nz(x);pc++;return 1;case 0xa8:y=a;nz(y);pc++;return 1;case 0x8a:a=x;nz(a);pc++;return 1;case 0x98:a=y;nz(a);pc++;return 1;case 0xba:x=s;nz(x);pc++;return 1;case 0x9a:s=x;pc++;return 1;
 case 0xe8:nz(++x);pc++;return 1;case 0xca:nz(--x);pc++;return 1;case 0xc8:nz(++y);pc++;return 1;case 0x88:nz(--y);pc++;return 1;
 case 0x0a:C=a>>7;a<<=1;nz(a);pc++;return 1;case 0x4a:C=a&1;a>>=1;nz(a);pc++;return 1;case 0x2a:{u8 c=C;C=a>>7;a=a<<1|c;nz(a);pc++;return 1;}case 0x6a:{u8 c=C;C=a&1;a=a>>1|c<<7;nz(a);pc++;return 1;}}
 if((o&0x1f)==0x10){int f=op>>1==0?N:op>>1==1?V:op>>1==2?C:Z;pc+=2;if(f==(op&1))pc+=(int8_t)b;return 1;}
 int len=2,imm=0;
 if(cc==1){switch(md){case 0:e=ZW(b+x);break;case 1:e=b;break;case 2:imm=1;break;case 3:e=w;len=3;break;case 4:e=ZW(b)+y;break;case 5:e=(u8)(b+x);break;case 6:e=w+y;len=3;break;case 7:e=w+x;len=3;}
  pc+=len;if(op==4){if(imm)return 0;u16 q=pc;pc=p;wr(e,a);pc=q;return 1;}u8 v=imm?b:rd(e);switch(op){case 0:nz(a|=v);break;case 1:nz(a&=v);break;case 2:nz(a^=v);break;case 3:adc(v);break;case 5:nz(a=v);break;case 6:cmp(a,v);break;case 7:adc(~v);}return 1;}
 int isx=o==0x96||o==0xb6||o==0xbe;switch(md){case 0:imm=1;break;case 1:e=b;break;case 3:e=w;len=3;break;case 5:e=(u8)(b+(isx?y:x));break;case 7:e=w+(isx?y:x);len=3;break;default:return 0;}
 pc+=len;
 if(cc==2){if(imm){if(o==0xa2){nz(x=b);return 1;}return 0;}if(op==4){if(md==7)return 0;u16 q=pc;pc=p;wr(e,x);pc=q;return 1;}u8 v=rd(e),c=C;if(op==5){nz(x=v);return 1;}switch(op){case 0:C=v>>7;v<<=1;break;case 1:C=v>>7;v=v<<1|c;break;case 2:C=v&1;v>>=1;break;case 3:C=v&1;v=v>>1|c<<7;break;case 6:v--;break;case 7:v++;}nz(v);u16 q=pc;pc=p;wr(e,v);pc=q;return 1;}
 if(cc==0){if(imm){if(o==0xa0){nz(y=b);return 1;}if(o==0xc0){cmp(y,b);return 1;}if(o==0xe0){cmp(x,b);return 1;}return 0;}if(op==4){if(md==7)return 0;u16 q=pc;pc=p;wr(e,y);pc=q;return 1;}u8 v=rd(e);switch(op){case 1:if(md>3)return 0;N=v>>7;V=v>>6&1;Z=!(a&v);return 1;case 5:nz(y=v);return 1;case 6:if(md>3)return 0;cmp(y,v);return 1;case 7:if(md>3)return 0;cmp(x,v);return 1;}}
 return 0;}
int main(int n,char**v){FILE*f=fopen(v[1],"rb");fgetc(f);fgetc(f);int end=0x801+fread(m+0x801,1,65535-0x801,f);char*L=v[2];long mx=atol(v[3]);
 Lmain=lab(L,"main");Lflip=lab(L,"flipreq");Lticks=lab(L,"ticks");Lext=lab(L,"ext");Ldone=lab(L,"frames_done");m[lab(L,"x_rate")]=0;int k=lab(L,"cfg_k");(void)k;
 memset(allow,1,65536);pc=lab(L,"start");s=255;m[1]=0x37;long lim=5000000;while(pc!=Lmain&&lim--)if(!step()){printf("Start scheitert %04x\n",pc);return 1;}
 memcpy(orig,m,65536);int mo=lab(L,"cfg_rings"),cfg=lab(L,"cfg");{int E=lab(L,"ppb")>0?0xc600:0xc800;for(int i=cfg;i<E;i++)allow[i]=0;}if(mo>0)for(int i=0;i<72;i++)allow[mo+i]=1;if(mo>0){for(int i=0xc800;i<0xd000;i++)allow[i]=0;for(int i=0x400;i<0x800;i++)allow[i]=0;}else{memset(allow+cfg,1,65536-cfg);for(int i=cfg;i<end;i++)allow[i]=0;}for(int i=0;i<0x80;i++)allow[0x100+i]=1;
 for(int i=0;i<2;i++)for(int q=0xffc0;q<=0xffff;q++)allow[q]=0;/* Spalte 31 unten */
 /* 4. Angabe: Posen der Vorschau, sie muessen genau stimmen */
 static u8 P[4000000];long pn=0;int Lb=lab(L,"base"),Ll=lab(L,"lvl"),Lp=lab(L,"phase"),Lc=lab(L,"ppb");if(Lc<0)Lc=lab(L,"b0");if(n>4){FILE*h=fopen(v[4],"rb");if(h){pn=(fread(P,1,sizeof P,h)-4)/P[1];fclose(h);}}int off=-1,wrong=0;
 /* Join: Der Interrupt schaltet um, wechselnde Figuren tauschen Modelle */
 int Lum=lab(L,"umreq"),Lsa=lab(L,"e_sa"),Lr0=lab(L,"e_r0f");if(Lsa>0&&(m[Lr0+1]||m[Lr0+3])){int a=cfg+(lab(L,"ppb")>0?400:152),e=a+(lab(L,"ppb")>0?840*3:872);for(int i=a;i<e;i++)allow[i]=1;int z=m[Lsa]|m[Lsa+1]<<8;if(z)for(int i=0;i<2304;i++)allow[z+i]=1;}if(Lsa>0){for(int i=0xcc00;i<0xcfe8;i++)allow[i]=1;allow[cfg+4]=allow[cfg+7]=1;int p=lab(L,"cfg_pat");for(int i=0;i<16;i++)allow[p+i]=1;int t=m[lab(L,"e_tc")]|m[lab(L,"e_tc")+1]<<8;if(t)for(int i=0;i<256;i++)allow[t+i]=1;}
 static u8 X[1000*6144];long xn=0,pixn=0,pixd=0,rest=0,pixw=0,pixf=0;int pix=n>5,Lback=lab(L,"back"),join=lab(L,"jx_first")>0||strstr(L,"j.txt")!=0||strstr(L,"jx.txt")!=0;if(pix){FILE*h=fopen(v[5],"rb");if(h){xn=fread(X,6144,1000,h);fclose(h);}}
 long worst=0;int wf=0;static u8 code[65536];memcpy(code,m,65536);int c0=0x810;static int chg[65536];
 for(frame=0;frame<mx;frame++){m[Lticks]=1;m[Lflip]=0;long t0=cyc;long st=0;do{if(!step()){printf("  Bild %ld: ungueltiger Befehl %02x bei $%04x\n",frame,m[pc],pc);return 2;}if(st%3000==0){if(Lum>0&&m[Lum])m[Lum]=0;if(mo<0||Lum>0)m[Lflip]=0;}if(pc<0x810||(pc>=Lext&&!(Lum>0&&m[lab(L,"invan")])))/* Tunnel: fertiger Malcode liegt hinter dem Player */{printf("  Bild %ld: Ausbruch nach $%04x\n",frame,pc);return 2;}if(++st>4000000){printf("  Bild %ld: HAENGT bei $%04x\n",frame,pc);return 3;}}while(pc!=Lmain);
  if(pn){int same=0;for(int o=off<0?0:off;o<=(off<0?3:off);o++){if(frame+o>=pn)continue;u8*q=P+4+(frame+o)*P[1];int eq=1;for(int i=0;i<P[0];i++){u8 w=m[Lb+i]+(m[Lp]?m[cfg+24+16*m[Lp]+m[Ll+i]]:0);if(w!=q[i])eq=0;}for(int i=P[0];i<P[1];i++)if(m[Lc+i-P[0]]!=q[i])eq=0;if(eq){same=1;if(off<0)off=o;break;}}if(!same&&frame+(off<0?0:off)<pn&&wrong++<4)printf("  Bild %ld: Pose weicht von der Vorschau ab\n",frame);}
  /* 5. Angabe: fertige Bilder der Vorschau (Low Poly), 6144 Bytes wie im Speicher des C64 */
  if(pix&&off>=0&&frame+off<xn){u8*q=X+(frame+off)*6144;int b=0xd000+0x1800*(m[Lback]^1),d=0;for(int i=0;i<6144;i++){if((i&0x7c0)==0x7c0||(!(i&0x7c0)&&mo>0&&join))continue;u8 g=m[b+i],e=q[i];for(int k=0;k<8;k+=2)if((g^e)>>k&3){d++;if(!(e>>k&3)&&g>>k&3)rest++;}}pixn++;pixd+=d;if(d>pixw)pixw=d,pixf=frame;}
  if(s!=255){printf("  Bild %ld: Stapel %02x\n",frame,s);return 4;}if(cyc-t0>worst){worst=cyc-t0;wf=frame;}
  for(int i=c0;i<Lext;i++)if(m[i]!=code[i]){chg[i]++;code[i]=m[i];}}
 if(pixn)printf("  Bildpunkte: %ld Bilder verglichen, im Mittel %.1f anders, hoechstens %ld (Bild %ld), zu viel gesetzt %.2f\n",pixn,(double)pixd/pixn,pixw,pixf,(double)rest/pixn);
 int sm=0;for(int i=c0;i<Lext;i++)sm+=chg[i]>0;printf("%s: %ld Bilder, verboten %d, laengstes Bild %d, geaenderte Codebytes %d%s\n",v[1],mx,bad,wf,sm,pn?wrong?", POSEN FALSCH":", Posen genau wie in der Vorschau":"");return bad||wrong||pixw>(strstr(v[1],"/t")?260:160)?5:0;}
