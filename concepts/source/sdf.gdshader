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
float tri(vec3 p,vec3 a,vec3 b,vec3 c){ vec3 ba=b-a,pa=p-a,cb=c-b,pb=p-b,ac=a-c,pc=p-c,n=cross(ba,ac);
 float q=sign(dot(cross(ba,n),pa))+sign(dot(cross(cb,n),pb))+sign(dot(cross(ac,n),pc));
 if(q<2.){ vec3 u=ba*clamp(dot(ba,pa)/dot(ba,ba),0.,1.)-pa,v=cb*clamp(dot(cb,pb)/dot(cb,cb),0.,1.)-pb,w=ac*clamp(dot(ac,pc)/dot(ac,ac),0.,1.)-pc; return sqrt(min(dot(u,u),min(dot(v,v),dot(w,w)))); }
 return abs(dot(n,pa))/length(n); }
vec2 wizard(vec3 p0){ p0.y/=1.032; vec3 p=lean(p0);
 vec2 r=vec2(9.,0.); float wr=n3(p*vec3(9.,14.,9.)),fine=n3(p*38.); float ang=atan(p.x,p.z);
 float rx=lerp5(p.y,vec3(1.62,1.48,1.32),vec3(.16,.300,.300),vec2(1.04,.05),vec2(.225,.345));
 float rz=lerp5(p.y,vec3(1.62,1.48,1.32),vec3(.13,.190,.215),vec2(1.04,.05),vec2(.180,.235)); float dn=smoothstep(1.02,.2,p.y);
 float f=(.007+.024*dn)*(sin(ang*11.+wr*2.+1.2*sin(p.y*3.))+.4*sin(ang*23.+p.y*4.));
 float k=length(p.xz/vec2(rx,rz)); float body=(k-1.)*min(rx,rz);
 // the legs come first: weight on one, the other a step ahead
 vec3 hp[2]={vec3(-.105,.98,.0),vec3(.105,.98,-.01)}; vec3 kn[2]={vec3(-.165,.545,.165),vec3(.165,.55,.02)}; vec3 an[2]={vec3(-.185,.10,.115),vec3(.215,.10,-.045)};
 float drape=9.;
 for(int i=0;i<2;i++){ float s=i==0?-1.:1.;
  U(r,smin(cap(p,hp[i],kn[i],.115,.085),cap(p,kn[i],an[i],.085,.066),.03),TROUSER);
  vec3 q=loc(p,an[i],mix(an[i],kn[i],.80),vec3(0,0,1)); float bl=length(kn[i]-an[i])*.80; float br=mix(.080,.098,smoothstep(0.,bl,q.y))+.005*sin(q.y*55.+wr*6.);
  U(r,smax(length(q.xz)-br+(wr-.5)*.012,abs(q.y-bl*.45)-bl*.55,.02),BOOT);
  for(int c=0;c<2;c++){ float yy=.045+float(c)*.075; U(r,smax(length(q.xz)-br-.011,abs(q.y-yy-q.x*.15*s)-.012,.008),BELT); }
  vec3 f=p-vec3(an[i].x,0.,an[i].z); float ya=s*(i==0?.16:.42); f.xz=mat2(vec2(cos(ya),sin(ya)),vec2(-sin(ya),cos(ya)))*f.xz;
  float ft=smin(ell(f-vec3(0.,.056,.125),vec3(.084,.066,.150)),ell(f-vec3(0.,.075,-.01),vec3(.083,.085,.100)),.07); ft=smin(ft,ell(f-vec3(0.,.075,.235),vec3(.045,.040,.050)),.06); ft+=(wr-.5)*.010; ft=smax(ft,-(f.y-.018),.01); U(r,ft,BOOT); U(r,smax(max(ft-.012,f.y-.034),-f.y,.006),BELT);
  // then the cloth: it rests on the thigh and falls straight from the knee
  float dr=min(cap(p,hp[i],kn[i]+vec3(0.,.02,0.),.150,.128),cap(p,kn[i]+vec3(0.,.02,0.),vec3(kn[i].x*1.12,.05,kn[i].z-.035),.128,.150)); drape=smin(drape,dr,.09); }
 body=smin(body,drape,.11);
 // under-robe, then the outer robe open down the front
 float in_=smax(body+.024-f*.5-(wr-.5)*.012,.150+.035*n3(vec3(ang*13.,1.,1.))+.03*n3(vec3(ang*37.,1.,1.))-p.y,.012); in_=max(in_,p.y-1.6); U(r,in_*.8,INNER);
 float ou=body-f-(wr-.5)*.014; float rag=.165+.07*n3(vec3(ang*6.,4.,1.))+.06*n3(vec3(ang*22.,2.,1.))+.03*n3(vec3(ang*50.,2.,1.));
 float gap=.030+.105*dn+.03*smoothstep(1.1,1.5,p.y); ou=smax(ou,-smax(abs(p.x+.01)-gap,-p.z,.02),.016); ou=max(ou,max(rag-p.y,p.y-1.6)); U(r,ou*.72,ROBE);
 // belts, pouches, scroll cases
 float b=smax(body-.030,abs(p.y-1.04)-.034,.012); U(r,b,BELT); float y2=p.y-.965-p.x*.25; U(r,smax(body-.040-.02*dn,max(abs(y2)-.016,-.215-p.x),.01),LEATHER);
 vec3 bq=p-vec3(.0,1.04,.222); U(r,max(rbox(bq,vec3(.048,.045,.012),.012),-rbox(bq,vec3(.028,.025,.05),.006)),BRASS);
 U(r,rbox(p-vec3(.055+.012*sin(p.y*16.),.865,.232+.06*dn),vec3(.018,.145,.008),.007),LEATHER);
 vec3 sq=p-vec3(.265,.86,.16); sq.xz=mat2(vec2(.80,-.6),vec2(.6,.80))*sq.xz; U(r,rbox(sq,vec3(.100,.095,.048),.03)+(wr-.5)*.01,LEATHER); U(r,rbox(sq-vec3(0.,.035,.012),vec3(.106,.064,.050),.025)+(fine-.5)*.004,BOOT); U(r,length(sq-vec3(0.,-.022,.064))-.013,BRASS);
 U(r,cap(p,vec3(-.245,1.00,.17),vec3(-.215,.77,.20),.030,.030),LEATHER); U(r,cap(p,vec3(-.245,1.00,.17),vec3(-.248,1.025,.168),.035,.035),BRASS); U(r,cap(p,vec3(-.175,.99,.215),vec3(-.155,.80,.25),.024,.024),SHAWL);
 { float sd=smax(body-.036,abs((p.x-.03)*.78+(p.y-1.28)*.62)-.024,.01); sd=max(sd,max(p.y-1.56,1.03-p.y)); U(r,sd,LEATHER); }
 // arms in wide sleeves
 for(int i=0;i<2;i++){ float s=i==0?-1.:1.;
  vec3 sh=vec3(s*.330,1.465,-.01),el=i==0?vec3(-.475,1.190,-.04):vec3(.500,1.185,-.01),w=i==0?vec3(-.640,1.315,.085):vec3(.500,.930,.13);
  float up=cap(p,sh,el,.110,.105)-.010*sin(length(p-sh)*58.+wr*6.)-(wr-.5)*.02;
  vec3 fd=normalize(w-el); vec3 A=i==0?w+vec3(.004,.050,.010):w+vec3(-.062,-.115,.050), B=i==0?w+vec3(.120,-.450,-.060):w+vec3(.055,-.215,-.045);
  float h=clamp(dot(p-el,fd)/length(w-el),0.,1.3); float th=mix(.092,i==0?.070:.104,min(h,1.));
  vec3 side=normalize(cross(A-el,B-el)); vec3 mn=normalize(cross(side,B-A)); if(dot(mn,A-el)<0.) mn=-mn;
  float fan=dot(p-el,normalize(B-A)); float cl=tri(p,el,A,B)-th-.009*sin(fan*62.+wr*5.)*smoothstep(.15,.7,h)-(wr-.5)*.016;
  float edge=dot(p-A,mn)-.022*n3(p*22.)-.012; float so=smax(cl,edge,.012); so=smax(so,-max(cl+.018,-edge-.16),.008);
  U(r,smin(up,so,.05)*.72,ROBE);
  U(r,smax(smax(cl-.006,abs(edge+.028)-.020,.006),-(cl+.012),.006)*.72,SHAWL);
  U(r,cap(p,el,w,.060,.052),SLEEVE);
  vec3 hd=i==0?normalize(vec3(-.45,.0,.89)):normalize(vec3(.02,-1.,.14)); vec3 m=loc(p,w,w+hd,i==0?vec3(-.89,0.,-.45):vec3(.70,0,.72)); if(i==0) m.x=-m.x;
  m/=1.42; vec2 ha=hand(m,i==0?1.:.10); U(r,ha.x*1.42,ha.y<.5?24.:(ha.y<1.5?26.:27.)); if(i==0) U(r,smax(length(m.xz*vec2(.86,1.12))-.052,abs(m.y+.010)-.026,.010)*1.3,GLOVE);
 }
 // staff: a twisted root gripping an ember
 { vec3 ps=p0+vec3(-.145,0.,.032); vec3 q=ps; q.x+=.014*sin(ps.y*7.)+.006*sin(ps.y*17.); q.z+=.012*sin(ps.y*6.+1.); float tw=atan(q.x+.665,q.z-.23)*3.+ps.y*24.; float st=cap(q,vec3(-.665,.01,.23),vec3(-.665,1.75,.23),.021,.031)-.0045*sin(tw)-(wr-.5)*.012;
  st=smin(st,length(q-vec3(-.65,1.56,.24))-.034,.03); st=smin(st,length(q-vec3(-.68,.78,.23))-.030,.03);
  for(int i=0;i<4;i++){ float a=float(i)*1.571+.5; vec3 d=vec3(cos(a),0.,sin(a)); vec3 a0=vec3(-.665,1.72,.23),a1=EMB+d*.095+vec3(0.,-.05,0.),a2=EMB+d*.082+vec3(0.,.085,0.),a3=EMB+d*.030+vec3(.02,.15+.03*float(i),0.); st=smin(st,min(cap(ps,a0,a1,.026,.021),min(cap(ps,a1,a2,.021,.016),cap(ps,a2,a3,.016,.005))),.018); }
  U(r,st*.85,WOOD); for(int i=0;i<5;i++) U(r,length(vec2(length((q-vec3(-.665,1.30+float(i)*.028-.11,.23)).xz)-.028,q.y-1.30-float(i)*.028+.11))-.011,BELT);
  vec3 e=ps-EMB; float cr=max(max(abs(e.x)*.87+abs(e.y)*.5,abs(e.z)*.87+abs(e.y)*.5),abs(e.x)*.6+abs(e.z)*.6)-.046; U(r,cr,EMBER); }
 // head, a little forward
 vec3 h=p-vec3(.0,1.735,.085); 
 float hd=ell(h,vec3(.083,.115,.098)); hd=smin(hd,cap(h,vec3(0.,.030,.092),vec3(.003,-.020,.142),.013,.023),.018); hd=smin(hd,rbox(h-vec3(0.,.040,.085),vec3(.056,.012,.016),.010),.018);
 hd=smax(hd,-ell(vec3(abs(h.x)-.033,h.y-.015,h.z-.103),vec3(.021,.014,.018)),.012); hd=smin(hd,ell(vec3(abs(h.x)-.047,h.y+.018,h.z-.075),vec3(.024,.020,.022)),.02); U(r,hd,VOID);
 vec3 ax=vec3(abs(h.x),h.yz); float hr=.004*sin(h.y*30.+ax.x*170.+wr*9.);
 float mo=min(cap(ax,vec3(.016,-.042,.135),vec3(.082,-.070,.150),.032,.043),min(cap(ax,vec3(.082,-.070,.150),vec3(.158,-.175,.150),.043,.033),cap(ax,vec3(.158,-.175,.150),vec3(.225,-.275,.150),.033,.003)));
 mo-=.007*sin((h.y*.8+ax.x*.75)*140.+wr*8.)*smoothstep(.01,.06,ax.x); U(r,mo*.65,29.);
 vec3 bp=h; bp.x+=.006*sin(h.y*9.+.6)*smoothstep(-.1,-.5,h.y); float bt=clamp((-.080-h.y)/.56,0.,1.); vec3 bc=vec3(0.,-.080-.56*bt,mix(.055,.165,smoothstep(0.,.5,bt))-.03*bt);
 float bw=mix(.100,.014,pow(bt,1.35))+.076*sin(min(bt*3.6,3.14)); float be=length((bp-bc)*vec3(1.,.9,1.45))-bw; be-=.0065*sin(bp.x*150.+sin(h.y*16.)*2.6+wr*6.)+(wr-.5)*.014; be=smax(be,h.y+.045+.35*max(.05-abs(h.x),0.)-.25*max(abs(h.x)-.05,0.),.015); U(r,be*.62,BEARD);
 U(r,smax(length((bp-vec3(0.,-.475,.140)).xz)-.040,abs(h.y+.475)-.016,.008),BRASS);
 float lh=min(cap(ax,vec3(.088,.035,.030),vec3(.138,-.110,.050),.040,.050),min(cap(ax,vec3(.138,-.110,.050),vec3(.182,-.300,.100),.050,.030),cap(ax,vec3(.182,-.300,.100),vec3(.176,-.440,.135),.030,.004)));
 lh=min(lh,min(cap(ax,vec3(.080,.030,.070),vec3(.104,-.030,.092),.022,.026),cap(ax,vec3(.098,-.030,.092),vec3(.150,-.200,.125),.026,.005))); lh-=.007*sin(ax.x*95.+h.y*22.+wr*9.); U(r,lh*.7,BEARD);
 { float bt2=clamp((.06-h.y)/.44,0.,1.); vec3 bc2=vec3(0.,.06-.44*bt2,-.070-.075*smoothstep(0.,.6,bt2)); float bk=length((h-bc2)*vec3(.80,1.,1.35))-mix(.098,.030,bt2*bt2)-.007*sin(h.x*120.+sin(h.y*15.)*2.5+wr*6.); U(r,bk*.6,BEARD); }
 // the hat: wide and tired
 vec3 t=p-vec3(.0,1.800,.060); t.yz=mat2(vec2(cos(-.13),sin(-.13)),vec2(-sin(-.13),cos(-.13)))*t.yz; t.xy=mat2(vec2(cos(.025),sin(.025)),vec2(-sin(.025),cos(.025)))*t.xy; float ta=atan(t.x,t.z),tr=length(t.xz);
 float by=t.y-.050*sin(ta*2.+.5)*smoothstep(.10,.42,tr)-.020*sin(ta*5.+1.)*smoothstep(.15,.42,tr)+.18*tr*tr; float be2=.435+.022*sin(ta*3.)+.016*n3(vec3(ta*9.,1.,1.));
 float br=smax(abs(by)-.013,tr-be2,.012); 
 vec3 u=t; vec3 c0=vec3(0.,0.,-.02),c1=vec3(.006,.125,-.040),c2=vec3(.030,.212,-.125),c3=vec3(.070,.222,-.290),c4=vec3(.120,.150,-.440),c5=vec3(.170,.142,-.550),c6=vec3(.265,.045,-.800);
 float cr=smin(cap(u,c0,c1,.146,.122),cap(u,c1,c2,.120,.094),.05); cr=smin(cr,cap(u,c2,c3,.094,.078),.035); cr=smin(cr,cap(u,c3,c4,.078,.052),.025); cr=smin(cr,cap(u,c4,c5,.056,.047),.015); cr=smin(cr,cap(u,c5,c6,.047,.009),.015);
 cr-=(.011*sin(u.z*44.-u.y*26.+2.5*sin(ta*2.)+wr*5.)*smoothstep(.10,.24,u.y-u.z*.6)+(wr-.5)*.016)*smoothstep(-.79,-.56,u.z); cr=max(cr,-u.y-.01+min(u.z+.16,0.)*2.);
 U(r,smin(br,cr,.05)*.5,HAT);
 U(r,smax(length((u-vec3(.003,0.,-.022)).xz)-.158,abs(u.y-.055)-.022,.01),BELT); U(r,max(rbox(u-vec3(0.,.055,.135),vec3(.026,.030,.012),.006),-rbox(u-vec3(0.,.055,.135),vec3(.014,.017,.04),.004)),BRASS);
 // shawl
 float sm=ell(p-vec3(0.,1.475,.0),vec3(.465,.180,.250)); sm-=.013*sin(ang*9.+wr*5.)*smoothstep(1.62,1.44,p.y); sm=smax(sm,-ell(p-vec3(0.,1.36,.27),vec3(.155,.27,.21)),.03); sm=smax(sm,1.355+.045*n3(vec3(ang*8.,1.,1.))+.02*n3(vec3(ang*33.,1.,1.))-p.y,.012); sm=smax(sm,-ell(p-vec3(0.,1.40,-.01),vec3(.41,.17,.22)),.01);
 U(r,sm*.75,SHAWL);
 // cloak behind
 { float y=p.y; float cx=lerp5(y,vec3(1.58,1.48,1.32),vec3(.24,.46,.58),vec2(1.0,.10),vec2(.64,.71)); float cz=lerp5(y,vec3(1.58,1.48,1.32),vec3(.14,.225,.275),vec2(1.,.10),vec2(.31,.40)); vec3 c=p-vec3(0.,0.,-.04); float a=atan(abs(c.x)/cx,c.z/cz),sa=atan(c.x/cx,-c.z/cz),dd=smoothstep(1.5,.3,y);
   vec2 e=vec2(cx,cz)+(.010+.045*dd)*(sin(sa*9.+sin(y*2.4)+wr*.8)+.4*sin(sa*21.+y*3.)); float k0=length(c.xz/e),k1=length(c.xz/(e*e)); float d=abs(k0*(k0-1.)/max(k1,.01))-.011; d=smax(d,(mix(1.75,1.2,smoothstep(1.2,1.5,y))-a)*min(cx,cz),.012);
   d=max(d,.11+.09*n3(vec3(sa*6.,2.,3.))+.09*n3(vec3(sa*21.,5.,1.))-y); d=max(d,y-1.57); U(r,d*.52,30.); }
 r.x=(r.x+(fine-.5)*.0016)*.80; return r; }
vec2 map(vec3 p){
 if(who==0) return ranger(p); if(who==1) return wizard(p);
 vec3 a=p-vec3(.55,0.,.12),b=p-vec3(-.50,0.,-.10); a.xz=mat2(vec2(cos(-.12),sin(-.12)),vec2(-sin(-.12),cos(-.12)))*a.xz; b.xz=mat2(vec2(cos(.14),sin(.14)),vec2(-sin(.14),cos(.14)))*b.xz;
 float da=length(a.xz)-.92,db=length(b.xz)-.92; vec2 r=vec2(9.,0.);
 if(da<.12) r=ranger(a); else r.x=da;
 if(db<.12){ vec2 w=wizard(b); if(w.x<r.x) r=w; } else if(db<r.x) r=vec2(db,0.); return r; }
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
 else if(id==SKIN){m=vec3(0.600,0.450,0.360);sh=vec3(0.235,0.180,0.195);hi=vec3(0.775,0.625,0.500);}
 else if(id==STEEL){m=vec3(0.365,0.385,0.400);sh=vec3(0.155,0.172,0.205);hi=vec3(0.600,0.620,0.615);}
 else if(id==BRASS){m=vec3(0.440,0.355,0.215);sh=vec3(0.190,0.145,0.125);hi=vec3(0.660,0.560,0.360);}
 else if(id==GLOVE){m=vec3(.290,.215,.165);sh=vec3(.140,.110,.120);hi=vec3(.47,.36,.26);}
 else if(id==BELT){m=vec3(.235,.175,.145);sh=vec3(.115,.092,.105);hi=vec3(.41,.31,.23);}
 else if(id==SCARF){m=vec3(.430,.275,.215);sh=vec3(.205,.140,.150);hi=vec3(.60,.42,.32);}
 else if(id==ROBE){m=vec3(.335,.345,.360);sh=vec3(.155,.165,.195);hi=vec3(.500,.505,.495);}
 else if(id==INNER){m=vec3(.420,.405,.370);sh=vec3(.190,.190,.210);hi=vec3(.580,.560,.500);}
 else if(id==BEARD){m=vec3(.560,.550,.520);sh=vec3(.255,.260,.290);hi=vec3(.785,.770,.715);}
 else if(id==HAT){m=vec3(.285,.305,.335);sh=vec3(.125,.138,.172);hi=vec3(.440,.455,.465);}
 else if(id==WOOD){m=vec3(.310,.245,.190);sh=vec3(.140,.115,.120);hi=vec3(.480,.395,.300);}
 else if(id==EMBER){m=vec3(.95,.55,.22);sh=vec3(.80,.34,.14);hi=vec3(1.,.84,.50);}
 else if(id==SHAWL){m=vec3(.245,.275,.300);sh=vec3(.115,.130,.160);hi=vec3(.395,.420,.425);}
 else {m=vec3(.185,.140,.115);sh=vec3(.09,.075,.085);hi=vec3(.32,.24,.18);}
 return m; }
void fragment(){
 vec2 uv=(UV-.5)*vec2(res.x/res.y,-1.)*view.z+view.xy;
 float yaw=-.16+turn; mat2 R=mat2(vec2(cos(yaw),sin(yaw)),vec2(-sin(yaw),cos(yaw)));
 vec3 ro=vec3(0.,1.05,7.5),rd=normalize(vec3(uv,0.)-ro);
 ro.xz=R*ro.xz; rd.xz=R*rd.xz;
 float t=6.2; vec2 h; bool hit=false;
 for(int i=0;i<300;i++){ h=map(ro+rd*t); if(h.x<.0006){hit=true;break;} t+=h.x*.62; if(t>8.9) break; }
 vec4 o=vec4(0.);
 if(hit){
  vec3 p=ro+rd*t; float id=h.y; vec3 n=nrm(p,.0011);
  if(what==1){ vec3 vn=n; vn.xz=transpose(R)*vn.xz; o=vec4(id/32.,clamp(1.-(t-6.3)/2.4,.02,1.),vn.y*.5+.5,1.); }
  else {
   vec3 L=vec3(-.58,.70,.52); L.xz=R*L.xz; L=normalize(L);
   float tid=id; if(id==23.||id==25.) tid=GLOVE; if(id==29.) tid=BEARD; if(id==24.||id==26.||id==27.) tid=SKIN; vec3 sh,hi; if(id==30.) tid=HAT; vec3 m=tone(tid,p,sh,hi); if(id==CLOAK){ vec3 s2,h2; vec3 m2=tone(HOOD,p,s2,h2); float up=smoothstep(1.0,1.6,p.y); m=mix(m,m2,up); sh=mix(sh,s2,up); hi=mix(hi,h2,up); }
   float big=fbm(p*vec3(7.,5.,7.)),br=fbm(p*vec3(34.,13.,34.)+3.),gr=n3(p*110.);
   float sd=1.,s=.02; for(int i=0;i<38;i++){ float d=map(p+n*.004+L*s).x; sd=min(sd,9.*d/s); s+=clamp(d,.008,.06); if(d<.0006||s>.9) break; }
   sd=clamp(sd,0.,1.); if(who>0&&(id==29.||id==BEARD)&&p.y>1.35) sd=max(sd,.62);
   float ao=0.; for(int i=1;i<=4;i++){ float e=.022*float(i*i)*.7; ao+=(e-map(p+n*e).x)/e*.25; } ao=clamp(ao,0.,1.);
   float lit=dot(n,L)*.62+.38; lit=min(lit,mix(.22,1.,sd)); lit-=ao*.34;
   vec3 lp=p; if(who==2){ if(p.x>.02){ lp=p-vec3(.55,0.,.12); lp.xz=mat2(vec2(cos(-.12),sin(-.12)),vec2(-sin(-.12),cos(-.12)))*lp.xz; } else { lp=p-vec3(-.50,0.,-.10); lp.xz=mat2(vec2(cos(.14),sin(.14)),vec2(-sin(.14),cos(.14)))*lp.xz; } }
   lp=lean(lp); bool wz=who==1||(who==2&&p.x<=.02); if(id==SKIN||id==HAIR) lit-=wz?.04*smoothstep(1.76,1.82,lp.y):.42*smoothstep(1.735,1.83,lp.y+(big-.5)*.03); lit+=(br-.5)*.30+(big-.5)*.16;
   // three flat washes, with brushy borders
   vec3 c=mix(sh*.72,sh,smoothstep(.02,.06,lit)); c=mix(c,mix(sh,m,.62),smoothstep(.20,.235,lit)); c=mix(c,m,smoothstep(.36,.395,lit));
   c=mix(c,mix(m,hi,.55),smoothstep(.62,.66,lit)); c=mix(c,hi,smoothstep(.80,.84,lit));
   // pigment: warm and cool drift inside each wash
   c*=mix(vec3(.90,.95,1.07),vec3(1.09,1.03,.92),smoothstep(.3,.7,big)); c*=.90+.22*br;
   // worn edges, dirty hollows
   float e=.012; float wear=clamp((map(p-n*e).x+e)/e,0.,1.); bool hard=id==LEATHER||id==BOOT||id==STEEL||id==BRASS||id==BELT||tid==GLOVE||id==PANEL;
   if(hard) c=mix(c,hi*1.08,smoothstep(.10,.32,wear+(br-.5)*.35)*.75*smoothstep(.12,.4,lit)); else c=mix(c,hi,smoothstep(.25,.55,wear+(br-.5)*.4)*.35*smoothstep(.2,.4,lit));
   if(hard){ float sc=n3(vec3(p.x*24.+p.y*30.,p.y*12.-p.x*9.,p.z*20.)*2.6); c=mix(c,sh*.8,smoothstep(.83,.86,sc)*.8); }
   if(id==PANEL){ vec2 q=vec2(lp.x,lp.y-1.318); float em=emblem(q); float worn=smoothstep(.25,.5,br+.12); c=mix(c,mix(vec3(.62,.58,.46),vec3(.36,.36,.36),smoothstep(.5,.2,lit)),(1.-smoothstep(.055,.085,em))*worn*.92); c=mix(c,sh*.8,(1.-smoothstep(.02,.05,abs(em-.12)))*.35);
    }
   if(id==SKIN){ vec3 q=lp-(wz?vec3(0.,1.735,.085):vec3(.012,1.79,.035)); float qa=wz?0.:.42; q.xz=mat2(vec2(cos(qa),sin(qa)),vec2(-sin(qa),cos(qa)))*q.xz; if(abs(q.x)<.14){
     float be=smoothstep(-.030,-.052,q.y+.010*(br-.5)-.25*max(abs(q.x)-.03,0.)*-1.); be*=smoothstep(-.02,.02,q.z); c=mix(c,vec3(.20,.155,.135)*(.7+lit*.8),be*(wz?0.:.82));
     c=mix(c,vec3(.30,.20,.17),(1.-smoothstep(.0035,.006,abs(q.y+.052)))*step(abs(q.x),.022)*step(0.,q.z));
     vec2 ey=vec2(abs(q.x)-.030,q.y-.012); if(q.z>.04){ c=mix(c,vec3(.12,.09,.10),1.-smoothstep(.8,1.,length(ey/vec2(.019,.0095)))); c=mix(c,vec3(.66,.66,.60),1.-smoothstep(.8,1.,length((ey+vec2(0.,.0005))/vec2(.0135,.0055)))); c=mix(c,vec3(.13,.17,.18),1.-smoothstep(.8,1.,length(ey/vec2(.0055,.0062))));
       c=mix(c,vec3(.13,.10,.09),(1.-smoothstep(.75,1.,length((ey-vec2(.003,.020-abs(ey.x)*.12))/vec2(.024,.0055))))*.9); } } }
   // mud and rain from the road
   if(id==EMBER) c=mix(m,hi,smoothstep(.45,.6,br+lit*.3-.1));
   if(who>0){ vec3 Eb=EMBL; if(who==2){ Eb.xz=transpose(mat2(vec2(cos(.14),sin(.14)),vec2(-sin(.14),cos(.14))))*Eb.xz; Eb+=vec3(-.50,0.,-.10); } vec3 ev=Eb-p; float g=max(dot(n,normalize(ev)),0.)/(1.+30.*dot(ev,ev)); if(id!=EMBER) c+=vec3(1.0,.52,.20)*floor(clamp(g*1.5+(br-.5)*.08,0.,1.)*5.+.5)/5.*.62; }
   float mud=smoothstep(.42,.02,p.y+(fbm(p*14.)-.5)*.42); c=mix(c,vec3(.245,.215,.185)*(.55+lit*.75),mud*.72);
   // cool sky along the far edges
   float fr=pow(1.-clamp(dot(n,-rd),0.,1.),3.); c+=vec3(.16,.20,.25)*smoothstep(.35,.45,fr+(br-.5)*.25)*(1.-ao)*step(0.,n.y+.35)*(mode==1?.95:.45);
   if(mode==1){ c=mix(c,c*vec3(.82,.92,1.06),.75); }
   if(id==VOID) c=mix(vec3(.050,.052,.072),vec3(.088,.092,.108),smoothstep(.52,.58,big+(br-.5)*.5)*.5);
   o=vec4(clamp(c,0.,1.),1.);
  } }
 COLOR=o; }
