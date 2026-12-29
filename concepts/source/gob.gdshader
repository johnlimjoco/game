shader_type canvas_item;
render_mode blend_disabled, unshaded;
#include "noise.gdshaderinc"
uniform vec2 res; uniform vec3 view; uniform int mode; uniform int what; uniform int who; uniform float turn;
const float CLOAK=1.,JERKIN=2.,PANEL=3.,SLEEVE=4.,LEATHER=5.,BOOT=6.,TROUSER=7.,SKIN=8.,STEEL=9.,BRASS=10.,GLOVE=11.,BELT=12.,SCARF=13.,HOOD=14.,HAIR=15.,ROBE=16.,INNER=17.,BEARD=18.,HAT=19.,WOOD=20.,EMBER=21.,SHAWL=22.,VOID=28.;
const vec3 EMB=vec3(-.665,1.885,.23);
const vec3 EMBL=vec3(-.520,1.945,.198);
float smin(float a,float b,float k){ float h=max(k-abs(a-b),0.)/k; return min(a,b)-h*h*k*.25; }
float smax(float a,float b,float k){ return -smin(-a,-b,k); }
float ell(vec3 p,vec3 r){ float a=length(p/r),b=length(p/(r*r)); return a*(a-1.)/max(b,1e-4); }
float rbox(vec3 p,vec3 b,float r){ vec3 q=abs(p)-b+r; return length(max(q,0.))+min(max(q.x,max(q.y,q.z)),0.)-r; }
float cap(vec3 p,vec3 a,vec3 b,float ra,float rb){ vec3 q=p-a,d=b-a; float h=clamp(dot(q,d)/dot(d,d),0.,1.); return length(q-d*h)-mix(ra,rb,h); }
vec3 loc(vec3 p,vec3 a,vec3 b,vec3 f){ vec3 y=normalize(b-a),x=normalize(cross(y,f)),z=cross(x,y); p-=a; return vec3(dot(p,x),dot(p,y),dot(p,z)); }
void U(inout vec2 r,float d,float id){ if(d<r.x) r=vec2(d,id); }
float lerp5(float y, vec3 ya, vec3 va, vec2 yb, vec2 vb){ // descending heights
 if(y>ya.y) return mix(va.y,va.x,smoothstep(ya.y,ya.x,y));
 if(y>ya.z) return mix(va.z,va.y,smoothstep(ya.z,ya.y,y));
 if(y>yb.x) return mix(vb.x,va.z,smoothstep(yb.x,ya.z,y));
 return mix(vb.y,vb.x,clamp((y-yb.y)/(yb.x-yb.y),0.,1.)); }
float torso(vec3 p){
 float rx=lerp5(p.y,vec3(1.64,1.50,1.38),vec3(.15,.305,.300),vec2(1.10,.78),vec2(.205,.285));
 float rz=lerp5(p.y,vec3(1.64,1.50,1.38),vec3(.11,.170,.195),vec2(1.10,.78),vec2(.150,.215));
 float k=pow(pow(abs(p.x)/rx,2.5)+pow(abs(p.z)/rz,2.5),.4);
 return (k-1.)*min(rx,rz); }
// A hand in its own space: fingers along y, back towards z, thumb towards x. grip: 0 relaxed, 1 closed.
// Second value: 0 palm and thumb, 1 and 2 for alternating fingers, so ink falls between them.
vec2 hand(vec3 m,float grip){
 vec2 r=vec2(rbox(m-vec3(0.,.050,.002),vec3(.052,.054,.027),.024),0.);
 r.x=smin(r.x,cap(m,vec3(.030,.030,-.006),vec3(.050,.052,-.012),.026,.022),.03);
 vec3 t0=vec3(.046,.044,-.010),t1=mix(vec3(.072,.088,-.022),vec3(.066,.082,-.034),grip),t2=mix(vec3(.066,.130,-.036),vec3(.030,.104,-.066),grip);
 r.x=smin(r.x,min(cap(m,t0,t1,.021,.018),cap(m,t1,t2,.018,.014)),.012);
 for(int k=0;k<4;k++){ float c=float(k); float fx=.0385-.0257*c; float ln=1.-.11*abs(c-1.25)-(k==3?.08:0.);
  vec3 a=vec3(fx,.094,.008),b=mix(vec3(fx*1.05,.094+.052*ln,.000),vec3(fx,.094+.038*ln,-.014),grip),d=mix(vec3(fx*1.02,.094+.086*ln,-.022),vec3(fx,.120,-.056),grip),e=mix(vec3(fx,.094+.104*ln,-.048),vec3(fx,.078,-.064),grip);
  float f=min(cap(m,a,b,.0165,.0155),min(cap(m,b,d,.0155,.0140),cap(m,d,e,.0140,.0115))); f=min(f,length(m-a)-.0185);
  if(f<r.x) r=vec2(f,mod(c,2.)+1.); }
 return r; }
// Leaner below the neck; the head, hood and hat keep their size.
vec3 lean(vec3 p){ float k=mix(.78,1.,smoothstep(1.50,1.70,p.y)); return vec3(p.x/k,p.y,p.z/mix(.86,1.,smoothstep(1.50,1.70,p.y))); }
vec2 ranger(vec3 p0){ vec3 p=lean(p0);
 vec2 r=vec2(9.,0.);
 float wr=n3(p*vec3(9.,16.,9.)), fine=n3(p*38.);
 // ---- torso
 vec3 t=p-vec3(.0,0.,.01);
 float body=torso(t);
 float jr=body;
 float low=smoothstep(1.02,.80,p.y);
 float ang=atan(p.x,p.z);
 jr-=low*.016*sin(ang*13.+wr*3.);
 jr+=(wr-.5)*.012;
 jr-=.006*smoothstep(.0,.02,abs(fract(p.y*13.+.5*abs(p.x)*4.)-.5)-.03)*step(1.12,p.y)*step(.175,abs(p.x));
 float hem=.80+.03*n3(vec3(p.x*30.,1.,p.z*30.))+.03*sin(p.x*9.);
 float j=smax(jr,hem-p.y,.02); j=smax(j,p.y-1.62,.03);
 j=max(j,-max(abs(p.x-.01)-.018-low*.07,max(p.y-.99,-p.z))); // split
 U(r,j,JERKIN);
 // chest panel, stitched on
 float px=abs(t.x)-(.150+.03*smoothstep(1.2,1.5,p.y)), py=abs(p.y-1.345)-.185;
 float pe=smax(px,py,.03);
 float pn=max(smax(body-.017+(wr-.5)*.006,pe,.012),-t.z);
 float rim=max(smax(body-.026,abs(pe+.012)-.011,.008),-t.z);
 U(r,pn,PANEL); U(r,rim,LEATHER);
 // straps over the shoulders
 float st=max(max(body-.030,abs(abs(t.x)-.155+.02*(1.6-p.y))-.022),max(1.50-p.y,p.y-1.55)); U(r,st,LEATHER);
 // ---- belts
 float b1=smax(body-.030,abs(p.y-1.085)-.030,.012); U(r,b1,BELT);
 float y2=p.y-1.005+p.x*.22; float b2=smax(body-.036,abs(y2)-.022,.010); U(r,b2,LEATHER);
 vec3 bq=p-vec3(-.03,1.085,.185); float bk=max(rbox(bq,vec3(.045,.042,.012),.008),-rbox(bq,vec3(.027,.024,.05),.004)); U(r,bk,BRASS);
 U(r,cap(p,vec3(-.03,1.085,.198),vec3(.012,1.085,.198),.006,.005),BRASS);
 vec3 b3=p-vec3(-.085,1.024,.198); b3.xy=mat2(vec2(.976,-.216),vec2(.216,.976))*b3.xy;
 U(r,max(length(b3.xy)-.036,max(abs(b3.z)-.010,.020-length(b3.xy))),BRASS);
 U(r,rbox(p-vec3(-.115+.02*sin(p.y*20.),.925,.215),vec3(.017,.105,.007),.006),LEATHER); // loose end
 vec3 pq=p-vec3(-.225,.985,.115); pq.xz=mat2(vec2(.75,.66),vec2(-.66,.75))*pq.xz;
 float pouch=rbox(pq,vec3(.062,.070,.040),.028); U(r,pouch+(wr-.5)*.008,LEATHER);
 U(r,rbox(pq-vec3(0.,.028,.010),vec3(.067,.046,.042),.020),BELT); U(r,length(pq-vec3(0.,-.010,.054))-.010,BRASS);
 // ---- legs
 for(int i=0;i<2;i++){
  float s=i==0?-1.:1.;
  vec3 hip=vec3(s*.115,.98,.0),kn=vec3(s*(i==0?.185:.215),.545,i==0?.05:.075),an=vec3(s*(i==0?.215:.285),.10,i==0?-.02:.01);
  float th=cap(p,hip,kn,.142,.108);
  vec3 kq=loc(p,hip,kn,vec3(0,0,1));
  th-=.012*sin(kq.y*46.+kq.x*24.*s+wr*5.)*smoothstep(.15,.38,kq.y)+(wr-.5)*.022;
  float ca=cap(p,kn,mix(kn,an,.35),.106,.108); ca-=(wr-.5)*.02;
  U(r,smin(th,ca,.04),TROUSER);
  U(r,smax(smin(th,ca,.04)-.014,max(length((p.xy-kn.xy-vec2(0.,.045))/vec2(1.,1.25))-.078,kn.z-p.z),.012),LEATHER); // knee patch
  // boots: heavy, wide at the turned-down cuff
  vec3 q=loc(p,an,mix(an,kn,.86),vec3(0,0,1)); float bl=length(mix(an,kn,.86)-an);
  float h=clamp(q.y/bl,0.,1.);
  float br=mix(.086,.112,smoothstep(.05,.9,h))+.006*sin(q.y*52.+wr*6.)*(1.-h);
  float shaft=smax(length(q.xz*vec2(1.,.94))-br+(wr-.5)*.012,abs(q.y-bl*.45)-bl*.55,.02);
  U(r,shaft,BOOT);
  float cu=bl*.80-.055*smoothstep(.10,.0,abs(q.x))*step(0.,q.z);
  float cuff=smax(length(q.xz*vec2(1.,.94))-br-.022-.02*smoothstep(bl,cu,q.y),max(cu-q.y+.012*(fine-.5),q.y-bl*1.04),.014); U(r,cuff,LEATHER);
  for(int k=0;k<3;k++){ float yy=.055+float(k)*.085; U(r,smax(length(q.xz*vec2(1.,.94))-br-.013,abs(q.y-yy-q.x*.16*s)-.013,.008),BELT);
   U(r,rbox(q-vec3(.035*s,yy+.006,br*.95+.016),vec3(.016,.017,.007),.004),BRASS); }
  vec3 f=p-vec3(an.x,0.,an.z); float ya=s*.32; f.xz=mat2(vec2(cos(ya),sin(ya)),vec2(-sin(ya),cos(ya)))*f.xz;
  float foot=smin(ell(f-vec3(0.,.055,.12),vec3(.090,.072,.150)),ell(f-vec3(0.,.075,-.01),vec3(.088,.085,.105)),.07);
  foot+=(wr-.5)*.010; foot=smax(foot,-(f.y-.018),.01); U(r,foot,BOOT);
  float sole=smax(max(foot-.012,f.y-.034),-f.y,.006); U(r,sole,BELT);
 }
 // ---- arms
 for(int i=0;i<2;i++){
  float s=i==0?-1.:1.;
  vec3 sh=vec3(s*.318,1.462,-.015),el=i==0?vec3(-.500,1.205,-.01):vec3(.530,1.225,-.02),w=i==0?vec3(-.525,.930,.10):vec3(.415,1.135,.222);
  vec3 q=loc(p,sh,el,vec3(0,0,1));
  float up=cap(p,sh,el,.096,.084); up-=.010*sin(q.y*62.+q.x*20.+wr*5.)+(wr-.5)*.020;
  float fo=cap(p,el,w,.084,.062); fo-=.007*sin(dot(p-el,normalize(w-el))*70.+wr*5.);
  U(r,smin(up,fo,.03),SLEEVE);
  // bracer: broad at the elbow, with three splints
  vec3 g=loc(p,el,w,i==0?vec3(-.5,0,1):vec3(.2,.6,1)); float L=length(w-el); float gh=clamp(g.y/L,0.,1.);
  float gr=mix(.108,.074,gh);
  float top=.055-.055*smoothstep(.09,.0,abs(g.x))*step(0.,g.z);
  float ga=smax(length(g.xz)-gr+(wr-.5)*.008,max(top-g.y,g.y-L*.95),.014); U(r,ga,LEATHER);
  float a=atan(g.x,g.z); float ak=floor(clamp(a/.52+.5,-1.,1.)); float aa=a-ak*.52;
  float sp=smax(length(g.xz)-gr-.013,max(abs(aa)*gr-.017,max(top+.035-g.y,g.y-L*.82)),.008); U(r,sp,STEEL);
  for(int k=0;k<2;k++) U(r,smax(length(g.xz)-gr-.017,abs(g.y-L*(k==0?.36:.76))-.012,.007),BELT);
  // gloves: one hanging loose, one closed on the hilt
  vec3 hd=i==0?normalize(vec3(.04,-1.,.14)):normalize(vec3(-.85,-.20,.45)); vec3 m=loc(p,w,w+hd,i==0?vec3(-.70,0,.72):vec3(.473,-.17,.82)); if(i==0) m.x=-m.x;
  m/=1.50; vec2 ha=hand(m,i==0?.12:1.); U(r,ha.x*1.50,ha.y<.5?GLOVE:(ha.y<1.5?23.:25.));
  U(r,smax(length(m.xz*vec2(.86,1.12))-.056-.05*max(-m.y,0.),abs(m.y+.006)-.026,.010)*1.3,LEATHER);
 }
 // ---- sword at the hip
 vec3 A=vec3(.245,1.205,.285),B=vec3(.300,1.02,.215),C=vec3(.520,.36,-.03);
 U(r,cap(p,A,B,.016,.018)-.002*sin(length(p-A)*220.),BELT); U(r,ell(p-A,vec3(.031,.026,.031)),STEEL);
 vec3 g=loc(p,B,C,vec3(0,0,1)); U(r,rbox(g-vec3(0.,.0+.9*g.x*g.x,0.),vec3(.105,.013,.017),.008),STEEL);
 float sl=length(C-B); float sc=rbox(g-vec3(0.,sl*.5+.012,0.),vec3(.036-.010*g.y/sl,sl*.5,.017),.012); U(r,sc+(wr-.5)*.004,LEATHER);
 U(r,rbox(g-vec3(0.,sl-.03,0.),vec3(.032,.05,.021),.012),STEEL); U(r,rbox(g-vec3(0.,.055,0.),vec3(.041,.028,.022),.010),STEEL);
 // ---- head
 vec3 hq=p-vec3(.012,1.79,.035); hq.xz=mat2(vec2(cos(.42),sin(.42)),vec2(-sin(.42),cos(.42)))*hq.xz;
 U(r,cap(p,vec3(0,1.55,0),vec3(.005,1.74,.0),.080,.062),SKIN);
 // scarf
 vec3 sq=p-vec3(.004,1.655,.035); sq.y+=.10*sq.z-.10*abs(sq.x)+.02*sin(sq.x*14.+1.); float sf=length(vec2(length(sq.xz*vec2(.95,1.))-.078,sq.y*.66))-.042; sf-=.007*sin(sq.y*150.+ang*3.+wr*6.); U(r,sf*.8,SCARF);
 // ---- hood and shoulder cape
 vec3 o=p-vec3(.004,1.815,-.01); o.xz=mat2(vec2(cos(.25),sin(.25)),vec2(-sin(.25),cos(.25)))*o.xz;
 float ho=ell(o-vec3(0.,.015,-.01),vec3(.170,.208,.200)); ho=smin(ho,ell(o-vec3(0.,.115,.10),vec3(.088,.085,.150)),.10);
 ho=smin(ho,min(cap(o,vec3(0.,.09,-.03),vec3(.015,.27,-.10),.135,.066),cap(o,vec3(.015,.27,-.10),vec3(.085,.375,-.20),.066,.010)),.10);
 ho-=.010*sin(o.y*30.+abs(o.x)*34.+wr*7.)*smoothstep(.16,-.10,o.y)+.006*sin(o.z*40.+o.y*22.);
 float iw=.108*sqrt(clamp(1.-pow(clamp((o.y+.02)/.185,-1.,1.),2.),.0,1.))*(1.-.35*smoothstep(-.02,.17,o.y));
 float inn=max(ell(o-vec3(0.,-.005,.14),vec3(.112,.165,.235)),(abs(o.x)-iw)*.7);
 ho=smax(ho,-inn,.016); float hood=ho; U(r,ell(o-vec3(0.,-.010,-.025),vec3(.128,.180,.150)),VOID);
 // ---- cloak
 { float y=p.y; float sh=pow(sin(clamp((1.72-y)/.32,0.,1.)*1.5708),1.1); // neck, slope of the shoulder, then a straight fall
   float rx=.12+.41*sh+.135*smoothstep(1.42,1.08,y)+.065*smoothstep(1.1,.1,y);
   float rz=.12+.125*sh+.045*smoothstep(1.42,1.08,y)+.090*smoothstep(1.1,.1,y);
   vec3 c=p-vec3(0.,0.,-.05); float a=atan(abs(c.x)/rx,c.z/rz); float dn=smoothstep(1.55,.3,y);
   float sa=atan(c.x/rx,-c.z/rz);
   float fold=(.006+.052*dn)*(sin(sa*9.+1.1*sin(y*2.+1.)+wr*.8)+.45*sin(sa*19.+y*3.));
   // cloth pulled from the clasps over the shoulders
   fold+=.006*sin((a*5.+(1.62-y)*13.)*2.2+wr*2.)*smoothstep(1.05,1.4,y)*smoothstep(2.4,1.2,a);
   vec2 e=vec2(rx,rz)+fold; float k0=length(c.xz/e),k1=length(c.xz/(e*e)); float d=k0*(k0-1.)/max(k1,.01);
   d=abs(d*mix(1.,.46,smoothstep(1.42,1.60,y)))-.012;
   float open=mix(1.24,.40,smoothstep(1.34,1.61,y))+.012*sin(y*13.+c.x*4.);
   d=smax(d,(open-a)*min(rx,rz),.014);
   float rag=.15+.09*n3(vec3(sa*6.,2.,3.))+.08*n3(vec3(sa*21.,5.,1.))+.05*n3(vec3(sa*55.,5.,1.));
   d=max(d,rag-y); d=max(d,y-1.70);
   d=smin(d,hood,.075); d=smax(d,-ell(p-vec3(0.,1.60,.20),vec3(.085,.12,.13)),.03);
   U(r,d*.50,CLOAK); }
 // clasp
 U(r,rbox(p-vec3(-.195,1.565,.150),vec3(.026,.026,.012),.012),BRASS); U(r,rbox(p-vec3(.195,1.565,.150),vec3(.026,.026,.012),.012),BRASS); U(r,min(cap(vec3(abs(p.x),p.yz),vec3(.180,1.560,.165),vec3(.085,1.548,.208),.010,.010),cap(vec3(abs(p.x),p.yz),vec3(.085,1.548,.208),vec3(0.,1.542,.214),.010,.010)),BRASS);
 r.x=(r.x+(fine-.5)*.0016)*.80;
 return r; }
// Goblins. K: 0 bearer, 1 mauler, 2 greybeard, 3 sneak, 4 chopper, 5 lancer.
// Ids here: SKIN, 16 cloth, 17 bone, 18 hair, 19 rusty iron, 21 eye, 22 fur, 30 wrappings, VOID dark.
const vec3 GP[6]={vec3(-3.16,0.,.0),vec3(2.26,0.,.15),vec3(3.34,0.,.05),vec3(-.98,0.,.20),vec3(1.16,0.,.15),vec3(-1.80,0.,.05)};
const float GA[6]={.20,-.16,-.20,.10,-.10,.16};
float cone(vec3 p,vec3 a,vec3 b,float r){ return cap(p,a,b,r,.002); }
float spikes(vec3 q,float R){ float d=length(q)-R; vec3 a=abs(q); d=min(d,min(cone(a,vec3(R*.8,0,0),vec3(R*1.7,0,0),R*.27),min(cone(a,vec3(0,R*.8,0),vec3(0,R*1.7,0),R*.27),cone(a,vec3(0,0,R*.8),vec3(0,0,R*1.7),R*.27)))); return min(d,cone(a,vec3(R*.48),vec3(R*.96),R*.25)); }
float axe(vec3 q,float s){ q/=s; float x=clamp(q.x/.17,0.,1.); float hh=.030+.095*x*x+.008*sin(q.y*70.); float d=max(abs(q.y-.012*x)-hh,max(-q.x,length(q.xy+vec2(.13,0.))-.300)); d=smax(d,abs(q.z)-mix(.020,.003,x),.006); return d*s; }
const float GS=.87; // eyes level with the ranger's belt (1.085)
vec2 goblin(vec3 p,int K){ p/=GS;
 // weight on one leg, shoulders slouched forward
 float sw=K==0?.045:K==1?-.05:K==2?.035:K==3?-.075:K==4?.05:-.04; float up=smoothstep(.25,1.05,p.y); p.x-=sw*(up-.55*smoothstep(1.0,1.45,p.y)); p.z-=.045*up; p.y+=.030*sign(sw)*clamp(p.x*3.,-1.,1.)*smoothstep(.7,1.,p.y);
 vec2 r=vec2(9.,0.); float W=K==1?1.12:K==2?1.12:K==3?.88:K==5?1.06:1.;
 float wr=n3(p*vec3(11.,17.,11.)),fine=n3(p*46.); vec3 b=vec3(p.x/W,p.yz); float ang=atan(b.x,b.z);
 // ---- legs: bent, wrapped, big bare feet
 for(int i=0;i<2;i++){ float s=i==0?-1.:1.;
  vec3 hp=vec3(s*.105*W,.60,-.03),kn=vec3(s*.205*W,.345,i==0?.13:.08),an=vec3(s*.190*W,.095,i==0?.02:-.06);
  float lg=smin(cap(p,hp,kn,.092,.060),cap(p,kn,an,.058,.040),.03); lg=smin(lg,ell(p-kn-vec3(0,.005,.022),vec3(.050,.052,.045)),.02);
  vec3 f=p-vec3(an.x,0.,an.z); float ya=s*.38; f.xz=mat2(vec2(cos(ya),sin(ya)),vec2(-sin(ya),cos(ya)))*f.xz;
  float ft=smin(ell(f-vec3(0,.052,.075),vec3(.066,.046,.105)),ell(f-vec3(0,.05,-.02),vec3(.048,.052,.055)),.05);
  for(int k=0;k<3;k++){ float c=float(k)-1.; vec3 a=vec3(c*.045,.040,.145),e=vec3(c*.062,.028,.215-.018*abs(c)); ft=smin(ft,cap(f,a,e,.027,.023),.015); U(r,cap(f,e+vec3(0,.008,.008),e+vec3(c*.008,-.016,.052),.013,.003),17.); }
  ft=max(ft,-f.y+.004); U(r,smin(lg,ft,.035)+(wr-.5)*.008,SKIN);
  vec3 q=loc(p,an,kn,vec3(0,0,1)); float wl=length(q.xz)-.060-.010*smoothstep(0.,.2,q.y)-.007*abs(sin(q.y*62.+q.x*16.*s+wr*2.)); U(r,smax(wl,abs(q.y-.115)-.082-.02*wr,.010),30.);
  if(i==1) U(r,smax(length(q.xz)-.074,abs(q.y-.155+q.x*.2)-.008,.005),LEATHER);
 }
 // ---- trunk: ribs, pot belly
 float bd=smin(ell(b-vec3(0,.685,.030),vec3(.195,.180,.180)),ell(b-vec3(0,.910,-.005),vec3(.225,.170,.155)),.12);
 float nk=cap(p,vec3(0,.98,.02),vec3(0,1.14,.15),.098,.084);
 U(r,smin(bd,nk,.06)+(wr-.5)*.010,SKIN);
 // ragged shirt, belted, falling in strips
 float dn=smoothstep(.66,.40,p.y); float sk=length(b.xz-vec2(0.,.015))-mix(.180,.215,dn); sk=max(sk,abs(p.y-.49)-.20);
 float cl=smin(bd,sk,.05)-.018-(.009+.018*dn)*sin(ang*11.+wr*5.+p.y*6.)-(wr-.5)*.026;
 float rag=.300+.140*n3(vec3(ang*4.+float(K)*3.,2.,1.))+.060*n3(vec3(ang*13.,4.,float(K)))+.03*n3(vec3(ang*31.,4.,1.));
 cl=smax(cl,rag-p.y,.010); float nl=K==5?.655:.985-.20*smoothstep(.13,.0,abs(b.x+.02-.03*sin(p.y*30.)))*step(0.,p.z)+.03*n3(vec3(ang*9.,7.,1.)); cl=smax(cl,p.y-nl,.012);
 cl=max(cl,-max(abs(b.x-.055-.02*sin(p.y*40.))-.028*dn,-p.z)); cl=smax(cl,(n3(b*vec3(13.,8.,13.)+float(K)*5.)-.74)*.10*step(.62,p.y),.006); U(r,cl*.75,16.);
 if(K==4){ vec3 q=b-vec3(0,.850,0); float pl=smax(smin(bd,sk,.05)-.046-(wr-.5)*.008,max(abs(q.x)-.150+.25*max(-q.y,0.),abs(q.y)-.115),.014); U(r,max(pl,-p.z),19.); U(r,length(vec3(abs(q.x)-.125,abs(q.y)-.085,q.z-.170))-.013,BRASS); }
 if(K==1){ float ml=smax(bd-.036-.0055*sin(b.x*105.)*sin(p.y*105.),max(p.y-.965+.06*n3(vec3(ang*8.,1.,3.)),.690+.07*n3(vec3(ang*7.,9.,1.))-p.y),.006); U(r,ml*.7,19.); }
 if(K==5){ float rb=smax(bd-.004-.006*sin(p.y*95.+abs(b.x)*22.),max(abs(p.y-.865)-.075,.045-abs(b.x)),.02); U(r,rb*.8,SKIN);
  float na=atan(b.x,b.z); float nk2=floor(clamp(na/.17,-4.,4.)+.5)*.17; vec3 nc=vec3(sin(nk2)*.205,.945-.075*cos(nk2*1.6)+.05,cos(nk2)*.150+.045); vec3 nq=b-nc; U(r,cap(nq,vec3(0,.01,0),vec3(0,-.050-.02*cos(nk2*2.),.012),.013,.004)*.8,17.); U(r,length(vec2(length(b.xz/vec2(.205,.195))-1.,(p.y-nc.y-.008)*5.))*.17-.006,LEATHER); }
 // patch, belt, bone buckle, loot
 if(K==0||K==2||K==3) U(r,max(smax(smin(bd,sk,.05)-.034-(wr-.5)*.018,rbox(b-vec3(.105,.80,.15),vec3(.052,.058,.12),.01),.006),-p.z),30.);
 float by=p.y-.600-.10*b.x; U(r,smax(smin(bd,sk,.05)-.040,abs(by)-.030,.012),BELT);
 { vec3 q=p-vec3(-.02,.598,.258); float sku=smin(ell(q-vec3(0,.012,0),vec3(.040,.036,.030)),rbox(q-vec3(0,-.026,.004),vec3(.022,.018,.018),.008),.015); sku=max(sku,-(length(vec3(abs(q.x)-.016,q.y-.008,q.z-.028))-.011)); U(r,sku,17.); }
 { vec3 q=p-vec3(.165*W,.530,.165); U(r,rbox(q,vec3(.046,.052,.034),.024)+(wr-.5)*.010,LEATHER); U(r,rbox(q-vec3(0,.026,.007),vec3(.050,.030,.034),.016),BELT); }
 for(int k=0;k<3;k++){ float c=float(k); vec3 a=vec3((-.110-.034*c)*W,.560,.222-.022*c); U(r,cap(p,a,a+vec3(0,-.050,.006),.0045,.0045),LEATHER); U(r,cap(p,a+vec3(0,-.05,.006),a+vec3(.006*(c-1.),-.105-.018*mod(c,2.),.012),.012,.004),17.); }
 // strap and a scrap of plate on the weapon shoulder
 U(r,smax(bd-.032,abs(b.x*.72+(p.y-.83)*.70)-.024,.010),LEATHER);
 if(K!=3){ vec3 q=p-vec3(-.250*W,1.010,.020); q.xy=mat2(vec2(cos(.55),sin(.55)),vec2(-sin(.55),cos(.55)))*q.xy; for(int k=0;k<2;k++){ float c=float(k); vec3 u=q-vec3(-.012*c,-.052*c,0.); float pl=abs(ell(u,vec3(.108,.080,.112)+c*.006))-.007; pl=smax(pl,-u.y+.004+.012*sin(u.z*50.+c),.006); U(r,pl*.8,19.); U(r,length(vec3(u.x+.02,u.y-.052,abs(u.z)-.066))-.011,BRASS); } }
 // fur over the shoulders
 { float fu=ell(b-vec3(0,1.000,-.035),vec3(.265,.090,.165)); fu-=.026*n3(vec3(ang*17.,p.y*9.,2.))+.016*n3(vec3(ang*44.,p.y*20.,2.)); fu=smax(fu,-ell(b-vec3(0,1.00,.17),vec3(.135,.20,.125)),.03); if(K!=5&&K!=3) U(r,fu*.7,22.); if(K==3){ float sc=1e3; for(int k=0;k<2;k++){ float c=float(k); vec3 u=b-vec3(0,1.000-.045*c,.045); u.y+=u.z*.35; sc=min(sc,length(vec2(length(u.xz/vec2(1.,.9))-.130-.035*c,u.y))-.036); } sc-=.007*sin(ang*9.+p.y*70.+wr*5.); U(r,sc*.75,30.); U(r,(smax(rbox(b-vec3(.095+.01*sin(p.y*30.),.850,.205),vec3(.036,.110,.008),.006),.76+.05*n3(vec3(b.x*80.,1.,1.))-p.y,.004))*.7,30.); } }
 // ---- arms. Each grips its weapon along wd
 vec3 wd=K==0?normalize(vec3(-.42,-.86,.30)):K==1?normalize(vec3(-.30,.94,.10)):K==2?normalize(vec3(-.40,.88,.26)):K==3?normalize(vec3(-.62,.70,.34)):K==4?normalize(vec3(-.05,1.,.02)):normalize(vec3(-.06,1.,.0));
 vec3 el0=K==0?vec3(-.415,.760,-.05):K==2?vec3(-.440,.800,-.02):K==3?vec3(-.395,.745,-.06):vec3(-.430,.775,-.03);
 vec3 w0=K==0?vec3(-.500,.590,.130):K==1?vec3(-.500,.760,.200):K==2?vec3(-.500,.850,.200):K==3?vec3(-.470,.640,.170):K==4?vec3(-.480,.860,.190):vec3(-.480,.900,.180);
 el0.x*=W; w0.x*=W;
 for(int i=0;i<2;i++){ float s=i==0?-1.:1.; bool hold=i==0||K==0||K==1;
  vec3 sh=vec3(s*.245*W,.960,.015),el=el0,w=w0,d=wd;
  if(i==1){ el=K==0?vec3(.440,.790,-.02):K==1?vec3(.430,.760,.0):K==4?vec3(.430,.740,-.05):vec3(.420,.735,-.04); w=K==0?vec3(.500,.900,.170):K==1?vec3(.350,.720,.220):K==3?vec3(.440,.600,.180):vec3(.450,.500,.100); el.x*=W; w.x*=W; d=K==0?normalize(vec3(.07,1.,0.)):vec3(0,1,0); }
  float ar=smin(cap(p,sh,el,.066,.046),cap(p,el,w,.054,.040),.025); ar=smin(ar,length(p-el-vec3(0,0,-.012))-.046,.015); U(r,ar+(wr-.5)*.009,SKIN);
  vec3 q=loc(p,w,el,vec3(0,0,1)); float wl=length(q.xz)-.052-.05*max(q.y,0.)-.006*abs(sin(q.y*66.+q.x*18.+wr*2.)); U(r,smax(wl,abs(q.y-.085)-.055,.010),30.);
  vec3 fd=normalize(w-el); vec3 m; vec3 o=w;
  if(hold){ vec3 hd=normalize(fd-d*dot(fd,d)); vec3 f=cross(d,hd)*s; m=loc(p,w,w+hd,f); if(i==0) m.x=-m.x; o=w+hd*.092-f*.034; }
  else { vec3 hd=normalize(fd+vec3(0,-.35,.1)); m=loc(p,w,w+hd,normalize(vec3(.75,.1,.35))); m.x=m.x; }
  vec2 hn=hand(m/1.02,hold?1.:.35)*vec2(1.02,1.); U(r,hn.x,hn.y<.5?24.:hn.y<1.5?26.:27.); r.x=r.x;
  if(!hold){ for(int k=0;k<4;k++){ float fx=.0385-.0257*float(k); U(r,cap(m,vec3(fx,.168-.01*abs(float(k)-1.2),-.040),vec3(fx,.200-.012*abs(float(k)-1.2),-.066),.0095,.002),17.); } }
  // ---- what the hand holds; y runs toward the business end
  if(hold){ vec3 g=loc(p,o,o+d,vec3(0,0,1)); vec3 gw=g+vec3(.006*sin(g.y*11.),0.,.004*sin(g.y*17.)); float len=length(gw.xz);
   if(i==0){
    float y0=K==4?-.80:K==5?-.86:K==0?-.075:-.13,y1=K==0?.08:K==1?.50:K==2?.36:K==3?.36:K==4?.60:.80; if(K==4) gw.xz*=.92;
    U(r,smax(length(gw.xz)-.0195-.003*n3(gw*vec3(60.,14.,60.)),abs(g.y-(y0+y1)*.5)-(y1-y0)*.5,.008),WOOD);
    U(r,smax(len-.0235-.002*sin(g.y*190.+atan(g.x,g.z)),abs(g.y)-.085,.006),LEATHER);
    if(K==0){ float bx=g.x+.018*(abs(fract(g.y*5.2)-.5)*4.-1.)*step(.1,g.y)-.12*max(g.y-.38,0.); float bw=.050-.040*smoothstep(.42,.66,g.y)+.010*smoothstep(.35,.5,g.y)-.010*step(.80,n3(vec3(g.y*42.,3.,1.))); float bl=max(abs(bx)-bw,max(.085-g.y,g.y-.67)); bl=smax(bl,abs(g.z)-mix(.011,.003,clamp(abs(bx)/bw,0.,1.)),.004); U(r,bl*.75,19.); U(r,rbox(g-vec3(0,.085,0),vec3(.085,.018,.022),.010)+.006*sin(g.x*40.),19.); }
    if(K==1){ U(r,spikes(g-vec3(0,.555,0),.098)+(fine-.5)*.006,19.); U(r,smax(len-.032,abs(g.y-.44)-.018,.006),19.); }
    if(K==2){ vec3 c0=o+d*.36; vec3 e=p-c0; U(r,smax(len-.029,abs(g.y-.345)-.022,.006),19.); float cy=clamp(floor(-e.y/.045+.5),0.,4.); vec3 lk=e+vec3(.004*cy,cy*.045,0.); float od=mod(cy,2.); vec2 lx=od<.5?lk.xz:lk.zx; U(r,length(vec2(length(vec2(lx.x,max(abs(lk.y)-.010,0.)))-.014,lx.y))-.0060,STEEL); U(r,spikes(e+vec3(.016,.315,0.),.088)+(fine-.5)*.006,19.); }
    if(K==3){ vec3 a=g-vec3(0,.315,0); U(r,axe(a,1.0)*.7,19.); U(r,rbox(a,vec3(.032,.036,.026),.010),19.); }
    if(K==4){ vec3 a=g-vec3(0,.500,0); a.x=abs(a.x); U(r,axe(a,1.45)*.7,19.); U(r,rbox(a,vec3(.036,.055,.032),.010),19.); U(r,cone(g,vec3(0,.60,0),vec3(0,.74,0),.026),19.); U(r,smax(len-.026,abs(g.y-.34)-.040,.006),30.); }
    if(K==5){ vec3 a=g-vec3(0,.90,0); float hw=.062*smoothstep(.17,-.07,a.y)*smoothstep(-.125,-.065,a.y)+.004; float sp=max(abs(a.x)-hw,abs(a.y-.02)-.15); sp=smax(sp,abs(a.z)-mix(.016,.003,clamp(abs(a.x)/hw,0.,1.)),.004); U(r,sp*.7,19.); U(r,smax(len-.030,abs(g.y-.765)-.030,.006),19.);
     for(int k=0;k<3;k++){ float c=float(k)-1.; U(r,smax(rbox(g-vec3(c*.028-.012,.665-.02*abs(c),.024+.012*c),vec3(.016,.090,.004),.003)-.004*sin(g.y*60.+c*2.),.0,.001),13.); } }
   } else if(K==0){ // banner: a pole and a torn cloth
    U(r,smax(length(gw.xz)-.017,abs(g.y-.08)-.88,.008),WOOD); U(r,smax(len-.022,abs(g.y)-.08,.006),LEATHER); U(r,cone(g,vec3(0,.95,0),vec3(0,1.07,0),.028),17.);
    U(r,cap(g,vec3(-.05,.845,.0),vec3(.33,.86,.0),.011,.009),WOOD);
    float fx=g.x-.17; float hem2=.36+.08*n3(vec3(g.x*16.,1.,1.))+.05*n3(vec3(g.x*52.,3.,1.))+.10*abs(fx)*2.; float z=g.z-.020*sin(g.x*22.+g.y*5.)-.02*sin(g.y*9.)*smoothstep(.85,.5,g.y);
    float fl=max(abs(fx)-.135-.006*sin(g.y*37.),max(hem2-g.y,g.y-.862)); fl=max(fl,-(length((g.xy-vec2(.235,.56))*vec2(1.3,.8))-.026)); fl=smax(fl,abs(z)-.006,.004); U(r,fl*.7,16.);
   } else { // shield: planks in an iron ring
    vec3 u=p-(o+vec3(.030,.0,.045)); u.xz=mat2(vec2(cos(-.22),sin(-.22)),vec2(-sin(-.22),cos(-.22)))*u.xz; float rr=length(u.xy); u.z+=.35*rr*rr; float pk=abs(fract(u.x/.088+.5)-.5)*.088; float pd=smax(rr-.232+.010*n3(vec3(floor(u.x/.088+.5),1.,1.)),abs(u.z)-.016+.010*smoothstep(.008,.0,.044-pk),.005); U(r,pd+(wr-.5)*.006,WOOD);
    float ri=smax(abs(rr-.232)-.020,abs(u.z)-.024,.006); if(sin(atan(u.y,u.x)*1.+2.2)>.90) ri=.05; U(r,ri*.9,19.); U(r,ell(u-vec3(0,0,.012),vec3(.066,.066,.050)),19.); float sa=floor(atan(u.y,u.x)/1.0472+.5)*1.0472; U(r,length(u-vec3(cos(sa)*.232,sin(sa)*.232,.024))-.012,BRASS); }
  } }
 // ---- the head: wide, low, all brow, ears and teeth
 vec3 h=p-vec3(0,1.235,.195); float hy=K==2?-.10:K==3?.16:K==4?.08:-.06,hz=K==3?.12:K==1?-.08:.03; h.xz=mat2(vec2(cos(hy),sin(hy)),vec2(-sin(hy),cos(hy)))*h.xz; h.xy=mat2(vec2(cos(hz),sin(hz)),vec2(-sin(hz),cos(hz)))*h.xy; h.x/=mix(1.,W,.7); vec3 ax=vec3(abs(h.x),h.yz);
 float hd=ell(h-vec3(0,.035,-.025),vec3(.212,.178,.200)); hd=smin(hd,ell(h-vec3(0,-.095,.040),vec3(.178,.088,.152)),.075); hd=smin(hd,ell(ax-vec3(.125,-.030,.105),vec3(.062,.048,.055)),.04);
 hd=smin(hd,cap(ax,vec3(.018,.040,.190),vec3(.150,.086,.134),.036,.028),.026); hd=smin(hd,ell(h-vec3(0,-.160,.150),vec3(.060,.034,.045)),.04);
 hd+=.0035*sin(h.y*150.+ax.x*25.+wr*5.)*smoothstep(.08,.12,h.y)*step(0.,h.z)+(wr-.5)*.010;
 hd=smax(hd,-ell(ax-vec3(.083,.012,.196),vec3(.050,.038,.050)),.016);
 float my=h.y+.100-1.25*h.x*h.x; float gape=K==4||K==1?.030:K==3?.017:.024; float slot=max(abs(my)-gape*smoothstep(.155,.10,ax.x),max(ax.x-.150,-h.z)); float full=hd; hd=smax(hd,-slot,.010);
 // nose: long and hooked
 float ns=smin(cap(h,vec3(0,.030,.180),vec3(0,-.012,.268),.026,.032),cap(h,vec3(0,-.012,.268),vec3(0,-.058,.278),.030,.014),.02); ns=smin(ns,ell(ax-vec3(.030,-.026,.218),vec3(.022,.018,.026)),.014); hd=smin(hd,ns,.016);
 // ears
 { vec3 ea=vec3(.175,.020,-.020),eb=K==3?vec3(.520,.150,-.130):K==2?vec3(.475,-.045,-.090):K==1?vec3(.430,.060,-.110):vec3(.505,.085,-.120); vec3 e=loc(ax,ea,eb,vec3(0,.15,1.)); float L=length(eb-ea),tt=clamp(e.y/L,0.,1.); float ew=.080*pow(1.-tt,.75)*mix(.55,1.,smoothstep(0.,.28,tt))+.003; float nt=step(.0,h.x)*smoothstep(.022,.0,abs(e.y-L*.55)); float ez=e.z+3.2*e.x*e.x*(1.-tt*.5)-.05*tt*tt; float ed=smax(abs(e.x)-ew+nt*.020,abs(ez)-.011,.010); ed=max(ed,max(-e.y-.03,e.y-L)); hd=smin(hd,ed*.75,.022);
  if(K==0||K==2||K==5) U(r,length(vec2(length((ax-mix(ea,eb,.62)-vec3(0,-.052,.02)).xy)-.022,ax.z-mix(ea,eb,.62).z-.02))-.0055,BRASS); }
 U(r,hd*.82,SKIN); U(r,max(full+.026,-h.z),VOID);
 U(r,length(ax-vec3(.080,.010,.138))-.039,21.); U(r,ell(ax-vec3(.076,.007,.1750),vec3(.0080,.0150,.007)),VOID);
 // teeth
 { float c=clamp(floor(h.x/.031+.5),-4.,4.); float x=h.x-.031*c, cx=.031*c; float zz=.040+.150*sqrt(max(1.-cx*cx/.0325,0.))-.020; float y=-.100+1.25*cx*cx; float k1=h31(vec3(c,float(K),1.)),k2=h31(vec3(c,float(K),5.)); vec3 q=vec3(x,h.y-y,h.z-zz);
  if(k1>.12) U(r,cap(q,vec3(0,gape+.012,0),vec3(.003,gape-.026-.024*k1,.006),.0125,.003)*.8,17.); if(k2>.2) U(r,cap(q,vec3(.004,-gape-.012,.004),vec3(-.002,-gape+.020+.026*k2,.010),.0125,.003)*.8,17.);
  if(K==1||K==0) U(r,cap(ax,vec3(.092,-.115,.150),vec3(.104,-.030,.178),.017,.004),17.); }
 // ---- crowns
 float ho=9.;
 if(K==0) ho=smin(cap(ax,vec3(.120,.150,-.010),vec3(.205,.245,.010),.036,.029),smin(cap(ax,vec3(.205,.245,.010),vec3(.215,.350,.0),.029,.018),cap(ax,vec3(.215,.350,.0),vec3(.165,.430,-.02),.018,.003),.01),.01);
 if(K==1) ho=min(cap(ax,vec3(.105,.150,.060),vec3(.135,.265,.070),.036,.005),cap(h,vec3(0,.180,.030),vec3(.006,.285,.030),.032,.005));
 if(K==3){ ho=smin(cap(h,vec3(0,.140,.110),vec3(.010,.250,.155),.040,.028),cap(h,vec3(.010,.250,.155),vec3(0,.360,.120),.028,.003),.012); }
 if(K==4) ho=smin(cap(ax,vec3(.190,.110,-.01),vec3(.300,.155,.0),.042,.034),smin(cap(ax,vec3(.300,.155,.0),vec3(.350,.255,.01),.034,.020),cap(ax,vec3(.350,.255,.01),vec3(.325,.350,.02),.020,.003),.01),.01);
 ho-=.0035*sin((h.y+ax.x*.5)*170.); U(r,ho*.85,17.);
 if(K==4){ vec3 u=h-vec3(0,.060,-.025); float he=ell(u,vec3(.232,.176,.222))+(wr-.5)*.012; he=smax(abs(he)-.008,.028-u.y+.02*smoothstep(.1,.0,ax.x),.008); U(r,he*.85,19.); U(r,smax(abs(ell(u,vec3(.240,.184,.230)))-.010,abs(u.y-.046)-.020,.008)*.85,19.); U(r,max(rbox(h-vec3(0,.045,.216),vec3(.017,.060,.012),.006),-1.),19.); float ra=floor(atan(u.x,u.z)/.5+.5)*.5; U(r,length(u-vec3(sin(ra)*.236,.046,cos(ra)*.226))-.0095,BRASS); }
 if(K==5){ float a=atan(h.z+.02,h.y-.02); float rr=length(h.yz-vec2(.02,-.02)); float kk=floor(a/.20+.5); float ta=a-kk*.20; float tall=.300+.050*sin(clamp((kk*.20+1.0)/2.9,0.,1.)*3.14)+.025*h31(vec3(kk,2.,2.)); float t2=clamp((rr-.15)/(tall-.15),0.,1.); float hw=mix(.036,.004,t2); float mo=max(length(vec2(h.x*(1.1),ta*rr*.85))-hw,rr-tall); mo=max(mo,abs(kk*.20+.55)-1.75); mo-=.003*sin(rr*140.+h.x*200.); U(r,mo*.55,18.); U(r,smax(abs(h.x)-.030,abs(rr-.180)-.020,.012)+(a>1.1||a<-2.2?.2:0.),18.); }
 if(K==2){ float bt=clamp((-.120-h.y)/.36,0.,1.); vec3 bc=vec3(.012*sin(h.y*18.),-.120-.36*bt,mix(.105,.165,bt)); float bw=mix(.135,.018,pow(bt,.85)); float be=length((h-bc)*vec3(1.,.9,1.5))-bw; be-=.0075*sin(h.x*130.+sin(h.y*17.)*2.6+wr*6.); be=smax(be,h.y+.140-1.25*h.x*h.x+.0,.012); U(r,be*.6,18.);
  float mu=min(cap(ax,vec3(.020,-.060,.215),vec3(.095,-.075,.200),.024,.028),cap(ax,vec3(.095,-.075,.200),vec3(.185,-.150,.150),.028,.004)); mu-=.005*sin((h.y+ax.x*.6)*160.); U(r,mu*.7,29.); U(r,smax(length((h-vec3(0,-.385,.158)).xz)-.036,abs(h.y+.385)-.014,.008),BRASS);
  vec3 u=h-vec3(0,.200,-.05); U(r,smax(length(u.xz)-.036,abs(u.y-.018)-.024,.01),LEATHER); float kt=min(cap(u,vec3(0,.03,0),vec3(.01,.130,-.03),.034,.040),cap(u,vec3(.01,.130,-.03),vec3(.06,.06,-.17),.040,.004)); kt=min(kt,cap(u,vec3(0,.10,0),vec3(-.06,.17,.0),.030,.003)); kt-=.005*sin(u.x*150.+u.y*40.+u.z*90.); U(r,kt*.7,18.); }
 r.x=(r.x+(fine-.5)*.0018)*.80*GS; return r; }
vec3 gs(vec3 p,int k){ vec3 a=p-GP[k]; float c=cos(GA[k]),s=sin(GA[k]); a.xz=mat2(vec2(c,s),vec2(-s,c))*a.xz; return a; }
int gk(vec3 p){ if(who<9) return who-3; int b=0; float m=9.; for(int i=0;i<6;i++){ vec3 a=gs(p,i); if(length(a.xz)<1.1){ float d=goblin(a,i).x; if(d<m){m=d;b=i;} } } return b; }
vec2 map(vec3 p){
 if(who<9) return goblin(p,who-3);
 vec2 r=vec2(length(p.xz)-.80,0.); if(r.x<.12) r=ranger(p);
 for(int i=0;i<6;i++){ vec3 a=gs(p,i); float d=length(a.xz)-(i==0?1.02:.80); if(d<.12) { vec2 g=goblin(a,i); if(g.x<r.x) r=g; } else if(d<r.x) r=vec2(d,0.); }
 return r; }
vec3 nrm(vec3 p,float e){ vec2 k=vec2(1.,-1.); return normalize(k.xyy*map(p+k.xyy*e).x+k.yyx*map(p+k.yyx*e).x+k.yxy*map(p+k.yxy*e).x+k.xxx*map(p+k.xxx*e).x); }
float seg(vec2 p,vec2 a,vec2 b){ p-=a;b-=a; return length(p-b*clamp(dot(p,b)/dot(b,b),0.,1.)); }
float emblem(vec2 p){ // three peaks, a road winding up, a low sun
 p/=.115; float d=9.;
 d=min(d,min(seg(p,vec2(-1.,-.55),vec2(0.,.75)),seg(p,vec2(0.,.75),vec2(1.,-.55))));
 d=min(d,min(seg(p,vec2(-1.25,-.2),vec2(-.82,.28)),seg(p,vec2(1.25,-.2),vec2(.82,.28))));
 d=min(d,min(seg(p,vec2(-.82,.28),vec2(-.62,.02)),seg(p,vec2(.82,.28),vec2(.62,.02))));
 d=min(d,min(seg(p,vec2(-.23,.45),vec2(-.05,.22)),min(seg(p,vec2(-.05,.22),vec2(.08,.40)),seg(p,vec2(.08,.40),vec2(.23,.45)))));
 d=min(d,min(seg(p,vec2(.0,.0),vec2(.22,-.25)),min(seg(p,vec2(.22,-.25),vec2(-.28,-.60)),seg(p,vec2(-.28,-.60),vec2(.12,-1.05)))));
 float r=length(p-vec2(0.,.72)); if(p.y>.55) d=min(d,abs(r-.62));
 for(int i=0;i<7;i++){ float a=(float(i)-3.)*.42; vec2 u=vec2(sin(a),cos(a)); d=min(d,seg(p,vec2(0.,.72)+u*.74,vec2(0.,.72)+u*(mod(float(i),2.)<.5?.92:1.05))); }
 return d; }
vec3 tone(float id,vec3 p,out vec3 sh,out vec3 hi){
 vec3 m;
 if(id==CLOAK){m=vec3(0.250,0.270,0.230);sh=vec3(0.120,0.135,0.150);hi=vec3(0.385,0.405,0.335);}
 else if(id==HOOD){m=vec3(0.270,0.288,0.240);sh=vec3(0.112,0.125,0.140);hi=vec3(0.430,0.445,0.365);}
 else if(id==JERKIN){m=vec3(0.300,0.262,0.225);sh=vec3(0.145,0.135,0.150);hi=vec3(0.450,0.395,0.325);}
 else if(id==PANEL){m=vec3(0.345,0.330,0.285);sh=vec3(0.175,0.175,0.190);hi=vec3(0.495,0.470,0.390);}
 else if(id==SLEEVE){m=vec3(0.325,0.330,0.325);sh=vec3(0.155,0.165,0.190);hi=vec3(0.475,0.470,0.435);}
 else if(id==LEATHER){m=vec3(0.335,0.250,0.185);sh=vec3(0.160,0.120,0.125);hi=vec3(0.510,0.400,0.290);}
 else if(id==BOOT){m=vec3(0.290,0.225,0.175);sh=vec3(0.135,0.110,0.118);hi=vec3(0.450,0.360,0.265);}
 else if(id==TROUSER){m=vec3(0.290,0.278,0.255);sh=vec3(0.140,0.140,0.160);hi=vec3(0.425,0.405,0.355);}
 else if(id==SKIN){ int k=gk(p); m=k==0?vec3(.325,.350,.255):k==1?vec3(.420,.330,.320):k==2?vec3(.430,.340,.250):k==3?vec3(.395,.395,.265):k==4?vec3(.300,.340,.325):vec3(.405,.250,.230); sh=m*vec3(.42,.41,.45)+vec3(.01,.01,.02); hi=m*1.38+vec3(.06,.06,.045);}
 else if(id==STEEL){m=vec3(0.365,0.385,0.400);sh=vec3(0.155,0.172,0.205);hi=vec3(0.600,0.620,0.615);}
 else if(id==BRASS){m=vec3(0.440,0.355,0.215);sh=vec3(0.190,0.145,0.125);hi=vec3(0.660,0.560,0.360);}
 else if(id==GLOVE){m=vec3(.290,.215,.165);sh=vec3(.140,.110,.120);hi=vec3(.47,.36,.26);}
 else if(id==BELT){m=vec3(.235,.175,.145);sh=vec3(.115,.092,.105);hi=vec3(.41,.31,.23);}
 else if(id==SCARF){m=vec3(.430,.275,.215);sh=vec3(.205,.140,.150);hi=vec3(.60,.42,.32);}
 else if(id==ROBE){int k=gk(p); m=k==0?vec3(.255,.235,.260):k==1?vec3(.300,.275,.245):k==2?vec3(.345,.225,.185):k==3?vec3(.350,.275,.200):k==4?vec3(.370,.275,.185):vec3(.245,.235,.255); sh=m*.44+vec3(.005,.005,.025); hi=m*1.42+.03;}
 else if(id==INNER){m=vec3(.560,.510,.410);sh=vec3(.250,.215,.200);hi=vec3(.790,.745,.620);}
 else if(id==BEARD){int k=gk(p); m=k==2?vec3(.400,.190,.140):vec3(.130,.125,.155); sh=m*.45; hi=k==2?vec3(.600,.330,.230):vec3(.290,.290,.340);}
 else if(id==HAT){float ru=fbm(p*vec3(19.,15.,19.)); m=mix(vec3(.290,.290,.295),vec3(.375,.240,.165),smoothstep(.46,.56,ru)); sh=m*.42; hi=mix(vec3(.560,.565,.560),vec3(.56,.39,.27),smoothstep(.50,.62,ru));}
 else if(id==WOOD){m=vec3(.310,.245,.190);sh=vec3(.140,.115,.120);hi=vec3(.480,.395,.300);}
 else if(id==EMBER){m=vec3(.690,.560,.260);sh=vec3(.430,.300,.150);hi=vec3(.860,.780,.480);}
 else if(id==SHAWL){m=vec3(.250,.215,.185);sh=vec3(.110,.095,.100);hi=vec3(.420,.370,.310);}
 else if(id==30.){m=vec3(.390,.355,.290);sh=vec3(.175,.155,.150);hi=vec3(.560,.520,.430);}
  else {m=vec3(.185,.140,.115);sh=vec3(.09,.075,.085);hi=vec3(.32,.24,.18);}
 return m; }
void fragment(){
 vec2 uv=(UV-.5)*vec2(res.x/res.y,-1.)*view.z+view.xy;
 float yaw=-.16+turn; mat2 R=mat2(vec2(cos(yaw),sin(yaw)),vec2(-sin(yaw),cos(yaw)));
 vec3 ro=vec3(0.,1.05,7.5),rd=normalize(vec3(uv,0.)-ro);
 ro.xz=R*ro.xz; rd.xz=R*rd.xz;
 float t=6.2; vec2 h; bool hit=false;
 for(int i=0;i<300;i++){ h=map(ro+rd*t); if(h.x<.0006){hit=true;break;} t+=h.x*.62; if(t>9.6) break; }
 vec4 o=vec4(0.);
 if(hit){
  vec3 p=ro+rd*t; float id=h.y; vec3 n=nrm(p,.0011);
  if(what==1){ vec3 vn=n; vn.xz=transpose(R)*vn.xz; o=vec4(id/32.,clamp(1.-(t-6.3)/(who==9?3.4:2.4),.02,1.),vn.y*.5+.5,1.); }
  else {
   vec3 L=vec3(-.58,.70,.52); L.xz=R*L.xz; L=normalize(L);
   float tid=id; if(id==23.||id==25.) tid=GLOVE; if(id==29.) tid=BEARD; if(id==24.||id==26.||id==27.) tid=SKIN; vec3 sh,hi; if(id==30.) tid=30.; vec3 m=tone(tid,p,sh,hi); if(id==CLOAK){ vec3 s2,h2; vec3 m2=tone(HOOD,p,s2,h2); float up=smoothstep(1.0,1.6,p.y); m=mix(m,m2,up); sh=mix(sh,s2,up); hi=mix(hi,h2,up); }
   float big=fbm(p*vec3(7.,5.,7.)),br=fbm(p*vec3(34.,13.,34.)+3.),gr=n3(p*110.);
   float sd=1.,s=.02; for(int i=0;i<38;i++){ float d=map(p+n*.004+L*s).x; sd=min(sd,9.*d/s); s+=clamp(d,.008,.06); if(d<.0006||s>.9) break; }
   sd=clamp(sd,0.,1.); if(id==21.) sd=max(sd,.75);
   float ao=0.; for(int i=1;i<=4;i++){ float e=.022*float(i*i)*.7; ao+=(e-map(p+n*e).x)/e*.25; } ao=clamp(ao,0.,1.);
   float lit=dot(n,L)*.62+.38; lit=min(lit,mix(.22,1.,sd)); lit-=ao*.34;
   vec3 lp=lean(p); if(id==21.) lit=max(lit,.42);lit+=(br-.5)*.30+(big-.5)*.16;
   // three flat washes, with brushy borders
   vec3 c=mix(sh*.72,sh,smoothstep(.02,.06,lit)); c=mix(c,mix(sh,m,.62),smoothstep(.20,.235,lit)); c=mix(c,m,smoothstep(.36,.395,lit));
   c=mix(c,mix(m,hi,.55),smoothstep(.62,.66,lit)); c=mix(c,hi,smoothstep(.80,.84,lit));
   // pigment: warm and cool drift inside each wash
   c*=mix(vec3(.90,.95,1.07),vec3(1.09,1.03,.92),smoothstep(.3,.7,big)); c*=.90+.22*br;
   // worn edges, dirty hollows
   float e=.012; float wear=clamp((map(p-n*e).x+e)/e,0.,1.); bool hard=id==LEATHER||id==BOOT||id==STEEL||id==BRASS||id==BELT||tid==GLOVE||id==PANEL||id==HAT;
   if(hard) c=mix(c,hi*1.08,smoothstep(.10,.32,wear+(br-.5)*.35)*.75*smoothstep(.12,.4,lit)); else c=mix(c,hi,smoothstep(.25,.55,wear+(br-.5)*.4)*.35*smoothstep(.2,.4,lit));
   if(hard){ float sc=n3(vec3(p.x*24.+p.y*30.,p.y*12.-p.x*9.,p.z*20.)*2.6); c=mix(c,sh*.8,smoothstep(.83,.86,sc)*.8); }
   if(id==PANEL){ vec2 q=vec2(lp.x,lp.y-1.318); float em=emblem(q); float worn=smoothstep(.25,.5,br+.12); c=mix(c,mix(vec3(.62,.58,.46),vec3(.36,.36,.36),smoothstep(.5,.2,lit)),(1.-smoothstep(.055,.085,em))*worn*.92); c=mix(c,sh*.8,(1.-smoothstep(.02,.05,abs(em-.12)))*.35);
    }
   if(tid==SKIN){ float mo=fbm(p*13.+7.); c=mix(c,sh*1.15,smoothstep(.56,.64,mo)*.38); c=mix(c,c*vec3(1.14,.93,.88),smoothstep(.52,.40,mo)*.5); c=mix(c,sh,smoothstep(.80,.84,n3(p*41.))*.45); }
   if(id==16.||id==30.){ c=mix(c,sh*1.1,smoothstep(.55,.66,fbm(p*9.+2.))*.45); }
   if(id==WOOD&&who!=9){ c*=.88+.20*n3(p*vec3(70.,9.,70.)); }
   // mud and rain from the road
   float mud=smoothstep(.42,.02,p.y+(fbm(p*14.)-.5)*.42); c=mix(c,vec3(.245,.215,.185)*(.55+lit*.75),mud*.72);
   // cool sky along the far edges
   float fr=pow(1.-clamp(dot(n,-rd),0.,1.),3.); c+=vec3(.16,.20,.25)*smoothstep(.35,.45,fr+(br-.5)*.25)*(1.-ao)*step(0.,n.y+.35)*(mode==1?.95:.45);
   if(mode==1){ c=mix(c,c*vec3(.82,.92,1.06),.75); }
   if(id==VOID) c=mix(vec3(.050,.052,.072),vec3(.088,.092,.108),smoothstep(.52,.58,big+(br-.5)*.5)*.5);
   o=vec4(clamp(c,0.,1.),1.);
  } }
 COLOR=o; }
