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
uniform int part; const float TH=.005;
int gk(vec3 p){ return who-3; }
float cone(vec3 p,vec3 a,vec3 b,float r){ return cap(p,a,b,r,.002); }
float spikes(vec3 q,float R){ float d=length(q)-R; vec3 a=abs(q); d=min(d,min(cone(a,vec3(R*.8,0,0),vec3(R*1.7,0,0),R*.27),min(cone(a,vec3(0,R*.8,0),vec3(0,R*1.7,0),R*.27),cone(a,vec3(0,0,R*.8),vec3(0,0,R*1.7),R*.27)))); return min(d,cone(a,vec3(R*.48),vec3(R*.96),R*.25)); }
float axe(vec3 q,float s){ q/=s; float x=clamp(q.x/.17,0.,1.); float hh=.030+.095*x*x+.008*sin(q.y*70.); float d=max(abs(q.y-.012*x)-hh,max(-q.x,length(q.xy+vec2(.13,0.))-.300)); d=smax(d,abs(q.z)-mix(.020,.003,x),.006); return d*s; }
vec2 goblin(vec3 p,int K){
 vec2 r=vec2(9.,0.); float W=K==1?1.12:K==2?1.12:K==3?.88:K==5?1.06:1.;
 float wr=n3(p*vec3(11.,17.,11.)),fine=n3(p*46.); vec3 b=vec3(p.x/W,p.yz); float ang=atan(b.x,b.z);
 // ---- legs: bent, wrapped, big bare feet
 for(int i=0;i<2;i++){ if(part!=3+i) continue; float s=i==0?-1.:1.;
  vec3 hp=vec3(s*.105*W,.60,-.03),kn=vec3(s*.205*W,.345,i==0?.13:.08),an=vec3(s*.190*W,.095,i==0?.02:-.06);
  float lg=smin(cap(p,hp,kn,.092,.060),cap(p,kn,an,.058,.040),.03); lg=smin(lg,ell(p-kn-vec3(0,.005,.022),vec3(.050,.052,.045)),.02);
  vec3 f=p-vec3(an.x,0.,an.z); float ya=s*.38; f.xz=mat2(vec2(cos(ya),sin(ya)),vec2(-sin(ya),cos(ya)))*f.xz;
  float ft=smin(ell(f-vec3(0,.052,.075),vec3(.066,.046,.105)),ell(f-vec3(0,.05,-.02),vec3(.048,.052,.055)),.05);
  for(int k=0;k<3;k++){ float c=float(k)-1.; vec3 a=vec3(c*.045,.040,.145),e=vec3(c*.062,.028,.215-.018*abs(c)); ft=smin(ft,cap(f,a,e,.027,.023),.015); U(r,cap(f,e+vec3(0,.008,.008),e+vec3(c*.008,-.016,.052),.013,.003),17.); }
  ft=max(ft,-f.y+.004); U(r,smin(lg,ft,.035)+(wr-.5)*.008,SKIN);
  vec3 q=loc(p,an,kn,vec3(0,0,1)); float wl=length(q.xz)-.060-.010*smoothstep(0.,.2,q.y)-.007*abs(sin(q.y*62.+q.x*16.*s+wr*2.)); U(r,smax(wl,abs(q.y-.115)-.082-.02*wr,.010),30.);
  if(i==1) U(r,smax(length(q.xz)-.074,abs(q.y-.155+q.x*.2)-.008,.005),LEATHER);
 }
 if(part==0){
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
 }
 // ---- arms, hanging; whatever is held runs on down from the hand
 for(int i=0;i<2;i++){ if(part!=7+i&&part!=9+i&&part!=11+i) continue; float s=i==0?-1.:1.; bool hold=i==0||K==0||K==1;
  vec3 sh=vec3(s*.245*W,.960,.015),el=sh-vec3(0,.24,0),w=sh-vec3(0,.46,0),d=vec3(0,-1.,0);
  if(part==7+i) U(r,smin(cap(p,sh,el,.068,.048),length(p-sh)-.074,.03)+(wr-.5)*.009,SKIN);
  if(part==9+i){ U(r,smin(cap(p,el,w,.056,.041),length(p-el-vec3(0,0,-.012))-.050,.015)+(wr-.5)*.009,SKIN); vec3 q=loc(p,w,el,vec3(0,0,1)); float wl=length(q.xz)-.054-.05*max(q.y,0.)-.006*abs(sin(q.y*66.+q.x*18.+wr*2.)); U(r,smax(wl,abs(q.y-.085)-.055,.010),30.); }
  if(part!=11+i) continue;
  bool pole=i==0||K==0; vec3 hd=pole?vec3(0,0,-1.):vec3(0,-1.,0); vec3 f=vec3(s,0,0); vec3 m=loc(p,w,w+hd,f); if(pole?(i==0):(i==1)) m.x=-m.x; vec3 o=w+hd*.092-f*.034;
  vec2 hn=hand(m/1.08,hold?1.:.35)*vec2(1.08,1.); U(r,hn.x-.002,hn.y<.5?24.:hn.y<1.5?26.:27.); U(r,length(p-w)-.043,SKIN);
  if(!hold){ for(int k=0;k<4;k++){ float fx=.0385-.0257*float(k); U(r,cap(m,vec3(fx,.176-.01*abs(float(k)-1.2),-.042),vec3(fx,.212-.012*abs(float(k)-1.2),-.070),.0115,.004),17.); } }
  if(hold){ vec3 g=loc(p,o,o+d,vec3(0,0,1)); vec3 gw=g+vec3(.006*sin(g.y*11.),0.,.004*sin(g.y*17.)); float len=length(gw.xz);
   if(i==0){
    if(K==5) { g.y-=.30; } float gy0=g.y+(K==5?.30:0.); float y0=K==4?-.20:K==5?-.70:K==0?-.075:-.13,y1=K==0?.08:K==1?.50:K==2?.36:K==3?.36:K==4?.60:.80; if(K==4) gw.xz*=.92;
    U(r,smax(length(gw.xz)-.0195-.003*n3(gw*vec3(60.,14.,60.)),abs(g.y-(y0+y1)*.5)-(y1-y0)*.5,.008),WOOD);
    U(r,smax(len-.0235-.002*sin(g.y*190.+atan(g.x,g.z)),abs(gy0)-.085,.006),LEATHER);
    if(K==0){ float bx=g.x+.018*(abs(fract(g.y*5.2)-.5)*4.-1.)*step(.1,g.y)-.12*max(g.y-.38,0.); float bw=.050-.040*smoothstep(.42,.66,g.y)+.010*smoothstep(.35,.5,g.y)-.010*step(.80,n3(vec3(g.y*42.,3.,1.))); float bl=max(abs(bx)-bw,max(.085-g.y,g.y-.67)); bl=smax(bl,abs(g.z)-mix(.011,.003,clamp(abs(bx)/bw,0.,1.)),.004); U(r,bl*.75-TH,19.); U(r,rbox(g-vec3(0,.085,0),vec3(.085,.018,.022),.010)+.006*sin(g.x*40.),19.); }
    if(K==1){ U(r,spikes(g-vec3(0,.555,0),.098)+(fine-.5)*.006,19.); U(r,smax(len-.032,abs(g.y-.44)-.018,.006),19.); }
    if(K==2){ vec3 c0=o+d*.36; vec3 e=p-c0; U(r,smax(len-.029,abs(g.y-.345)-.022,.006),19.); }
    if(K==3){ vec3 a=g-vec3(0,.315,0); U(r,axe(a,1.15)*.7-TH,19.); U(r,rbox(a,vec3(.032,.036,.026),.010),19.); }
    if(K==4){ vec3 a=g-vec3(0,.500,0); a.x=abs(a.x); U(r,axe(a,1.45)*.7-TH,19.); U(r,rbox(a,vec3(.036,.055,.032),.010),19.); U(r,cone(g,vec3(0,.60,0),vec3(0,.74,0),.026),19.); U(r,smax(len-.026,abs(g.y-.34)-.040,.006),30.); }
    if(K==5){ vec3 a=g-vec3(0,.90,0); float hw=.062*smoothstep(.17,-.07,a.y)*smoothstep(-.125,-.065,a.y)+.004; float sp=max(abs(a.x)-hw,abs(a.y-.02)-.15); sp=smax(sp,abs(a.z)-mix(.016,.003,clamp(abs(a.x)/hw,0.,1.)),.004); U(r,sp*.7-TH,19.); U(r,smax(len-.030,abs(g.y-.765)-.030,.006),19.);
     for(int k=0;k<3;k++){ float c=float(k)-1.; U(r,smax(rbox(g-vec3(c*.028-.012,.665-.02*abs(c),.024+.012*c),vec3(.016,.090,.004),.003)-.004*sin(g.y*60.+c*2.),.0,.001),13.); } }
   } else if(K==0){ // banner: a pole and a torn cloth
    U(r,smax(length(gw.xz)-.017,abs(g.y-.16)-.78,.008),WOOD); U(r,smax(len-.022,abs(g.y)-.08,.006),LEATHER); U(r,cone(g,vec3(0,.95,0),vec3(0,1.07,0),.028),17.);
   } else { // shield: planks in an iron ring
    vec3 u=vec3(p.x-w.x,p.z-w.z,-(p.y-w.y+.105)); float rr=length(u.xy); u.z+=.35*rr*rr; float pk=abs(fract(u.x/.088+.5)-.5)*.088; float pd=smax(rr-.232+.010*n3(vec3(floor(u.x/.088+.5),1.,1.)),abs(u.z)-.016+.010*smoothstep(.008,.0,.044-pk),.005); U(r,pd+(wr-.5)*.006,WOOD);
    float ri=smax(abs(rr-.232)-.020,abs(u.z)-.024,.006); if(sin(atan(u.y,u.x)*1.+2.2)>.90) ri=.05; U(r,ri*.9,19.); U(r,ell(u-vec3(0,0,.012),vec3(.066,.066,.050)),19.); float sa=floor(atan(u.y,u.x)/1.0472+.5)*1.0472; U(r,length(u-vec3(cos(sa)*.232,sin(sa)*.232,.024))-.012,BRASS); }
  } }
 if(part==1||part==2||part==5||part==6){
 // ---- the head: wide, low, all brow, ears and teeth
 vec3 h=p-vec3(0,1.235,.195);  h.x/=mix(1.,W,.7); vec3 ax=vec3(abs(h.x),h.yz);
 float hd=ell(h-vec3(0,.035,-.025),vec3(.212,.178,.200)); hd=smin(hd,ell(h-vec3(0,-.095,.040),vec3(.178,.088,.152)),.075); hd=smin(hd,ell(ax-vec3(.125,-.030,.105),vec3(.062,.048,.055)),.04);
 hd=smin(hd,cap(ax,vec3(.018,.040,.190),vec3(.150,.086,.134),.036,.028),.026); hd=smin(hd,ell(h-vec3(0,-.160,.150),vec3(.060,.034,.045)),.04);
 hd+=.0035*sin(h.y*150.+ax.x*25.+wr*5.)*smoothstep(.08,.12,h.y)*step(0.,h.z)+(wr-.5)*.010;
 hd=smax(hd,-ell(ax-vec3(.083,.012,.196),vec3(.050,.038,.050)),.016);
 float my=h.y+.100-1.25*h.x*h.x; float gape=K==4||K==1?.030:K==3?.017:.024; float slot=max(abs(my)-gape*smoothstep(.155,.10,ax.x),max(ax.x-.150,-h.z)); float full=hd; 
 if(part==5||part==6){
 // ears
 { vec3 ea=vec3(.175,.020,-.020),eb=K==3?vec3(.520,.150,-.130):K==2?vec3(.475,-.045,-.090):K==1?vec3(.430,.060,-.110):vec3(.505,.085,-.120); vec3 e=loc(ax,ea,eb,vec3(0,.15,1.)); float L=length(eb-ea),tt=clamp(e.y/L,0.,1.); float ew=.080*pow(1.-tt,.75)*mix(.55,1.,smoothstep(0.,.28,tt))+.003; float nt=step(.0,h.x)*smoothstep(.022,.0,abs(e.y-L*.55)); float ez=e.z+3.2*e.x*e.x*(1.-tt*.5)-.05*tt*tt; float ed=smax(abs(e.x)-ew+nt*.020,abs(ez)-.011,.010); ed=max(ed,max(-e.y-.03,e.y-L)); if(sign(h.x)==(part==5?-1.:1.)) U(r,ed*.75-.002,SKIN);
  if((K==0||K==2||K==5)&&sign(h.x)==(part==5?-1.:1.)) U(r,length(vec2(length((ax-mix(ea,eb,.62)-vec3(0,-.052,.02)).xy)-.022,ax.z-mix(ea,eb,.62).z-.02))-.0055,BRASS); }
 }
 if(part==2){ U(r,smax(full-.005,max(abs(my)-(gape+.010)*smoothstep(.165,.10,ax.x),max(ax.x-.155,-h.z)),.006),VOID);
 // teeth
 { float c=clamp(floor(h.x/.031+.5),-4.,4.); float x=h.x-.031*c, cx=.031*c; float zz=.040+.150*sqrt(max(1.-cx*cx/.0325,0.))-.007; float y=-.100+1.25*cx*cx; float k1=h31(vec3(c,float(K),1.)),k2=h31(vec3(c,float(K),5.)); vec3 q=vec3(x,h.y-y,h.z-zz);
  if(k1>.12) U(r,cap(q,vec3(0,gape+.012,0),vec3(.003,gape-.026-.024*k1,.006),.0150,.005)*.8,17.); if(k2>.2) U(r,cap(q,vec3(.004,-gape-.012,.004),vec3(-.002,-gape+.020+.026*k2,.010),.0150,.005)*.8,17.);
  if(K==1||K==0) U(r,cap(ax,vec3(.092,-.115,.150),vec3(.104,-.030,.178),.017,.004),17.); }
 }
 if(part==1){
 // nose: long and hooked
 float ns=smin(cap(h,vec3(0,.030,.180),vec3(0,-.012,.268),.026,.032),cap(h,vec3(0,-.012,.268),vec3(0,-.058,.278),.030,.014),.02); ns=smin(ns,ell(ax-vec3(.030,-.026,.218),vec3(.022,.018,.026)),.014); hd=smin(hd,ns,.016);
 U(r,hd*.82,SKIN);
 U(r,length(ax-vec3(.080,.010,.138))-.044,21.); U(r,ell(ax-vec3(.076,.007,.1750),vec3(.0125,.0205,.010)),VOID);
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
 }
 }
 r.x=(r.x+(fine-.5)*.0018)*.80; return r; }
vec2 map(vec3 p){ return goblin(p,who-3); }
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

uniform vec3 lo; uniform float vox; uniform ivec3 dims; uniform int cols; uniform sampler2D points : filter_nearest;
// Separate strokes of a flat brush, each laid on a little lighter or darker than its neighbors.
float dabs(vec3 p){ p+=(vec3(n3(p*vec3(38.,12.,38.)),0.,n3(p*vec3(38.,12.,38.)+9.))-.5)*.035; vec3 q=p*vec3(20.,4.2,20.); q.y+=q.x*.35; vec3 c=floor(q); float near=9.,tone=0.;
 for(int i=0;i<27;i++){ vec3 g=c+vec3(float(i%3),float((i/3)%3),float(i/9))-1.; vec3 d=g+vec3(h31(g),h31(g+17.),h31(g+31.))-q; float r=dot(d,d); if(r<near){ near=r; tone=h31(g+53.); } }
 return tone; }
void fragment(){
 ivec2 at=ivec2(UV*res);
 if(what==0){ ivec2 tile=at/dims.xy; int z=tile.y*cols+tile.x; ivec3 c=ivec3(at-tile*dims.xy,z); float d=z<dims.z?map(lo+vec3(c)*vox).x:1.; COLOR=vec4(max(d,0.),max(-d,0.),0.,1.); }
 else { vec4 pt=texelFetch(points,at,0); if(what>1&&abs(pt.a-float(part+1))>.3) discard; vec3 p=pt.xyz; vec3 n= nrm(p,.0025);
  if(what==1){ COLOR=vec4(n*.5+.5,1.); }
  else { float id=map(p).y; const float force=0.; float tid=id; if(id==23.||id==25.) tid=GLOVE; if(id==29.) tid=BEARD; if(id==24.||id==26.||id==27.) tid=SKIN; vec3 sh,hi; vec3 m=tone(tid,p,sh,hi);
   vec3 lp=p; float big=fbm(p*vec3(7.,5.,7.)),br=fbm(p*vec3(34.,13.,34.)+3.);
   float ao=0.,wear=0.,ink=0.; vec3 up=abs(n.y)>.9?vec3(1.,0.,0.):vec3(0.,1.,0.); vec3 ta=normalize(cross(n,up)),tb=cross(n,ta);
   if(force<=0.){ for(int i=1;i<=4;i++){ float e=.022*float(i*i)*.7; ao+=(e-map(p+n*e).x)/e*.25; } ao=clamp((ao-.22)/.78,0.,1.); if(id==CLOAK) ao*=.25; // distances read short by a fifth, far more on the cloak
    float e=.012; wear=clamp((map(p-n*e).x+e)/e,0.,1.);
    for(int i=0;i<8;i++){ float a=float(i)*.7854; vec3 q=p+(ta*cos(a)+tb*sin(a))*(.0085+.004*(br-.5)); if(map(q).y!=id) ink+=.34; } ink=clamp(ink,0.,1.); }
   // Like the rest of the world: one flat color for each material, a sparse second shade with a
   // clean edge, a darker one in deep hollows, and pale worn edges on what is hard.
   float bias=-smoothstep(.25,.75,ao)*.22+(big-.5)*.16; if(id==21.&&true) bias=.25;
   vec3 c=m; bool hard=id==LEATHER||id==BOOT||id==STEEL||id==BRASS||id==BELT||tid==GLOVE||id==PANEL||(true&&id==HAT);
   if(id==HAT){ float ru=smoothstep(.60,.615,fbm(p*8.+4.)); c=mix(vec3(.330,.340,.355),vec3(.400,.255,.180),ru); hi=c*1.4; }
   if(tid==SKIN) { c=mix(vec3(dot(c,vec3(.299,.587,.114))),c,1.0)*1.32; } else if(id==21.) c*=.95; else c*=1.18;
   if(id!=21.) c*=1.-.16*smoothstep(.565,.58,fbm(p*vec3(9.,6.,9.)+7.));
   if(hard) c=mix(c,hi,smoothstep(.30,.34,wear+(br-.5)*.25)*.5);
   if(id!=21.&&id!=17.) c*=1.-.26*smoothstep(.60,.63,ao+(br-.5)*.2);
   if(id==PANEL&&!true&&p.z>0.){ float em=emblem(vec2(lp.x,lp.y-1.318)); c=mix(c,vec3(.60,.57,.46),(1.-smoothstep(.065,.085,em))*.92); }
   float mud=smoothstep(.45,.48,smoothstep(.36,.02,p.y+(fbm(p*9.)-.5)*.30))*((part==3||part==4)?1.:0.); c=mix(c,vec3(.245,.215,.185),mud*.60);
   // Cloaks, hoods and hats: one color, with only the raggedness of a stiff brush for the edges of the light.
   bool cloth=!true&&(id==CLOAK||id==HOOD||id==HAT||id==30.);
   if(cloth){ c=tid==HAT?m:vec3(.250,.290,.220); bias=-ao*.22+(dabs(p)-.5)*.25+(n3(p*vec3(120.,14.,120.))-.5)*.05; }
   if(id==VOID){ c=vec3(.050,.050,.064); ink=0.; }
   if(true&&part==2) ink=0.;
   c=mix(c,vec3(.050,.045,.055),smoothstep(.30,.36,ink)*(true?.38:.50));
   float shown=bias/1.2+.5; if(!true){ shown=.4+.6*clamp(shown,0.,1.); if(cloth) shown=.15+.25*clamp(bias,-.55,.55); }
   COLOR=what==2?vec4(clamp(c,0.,1.),1.):vec4(vec3(clamp(shown,0.,1.)),1.); } } }
