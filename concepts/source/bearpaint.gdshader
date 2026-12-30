shader_type canvas_item;
render_mode blend_disabled, unshaded;
#include "noise.gdshaderinc"
// The bear, standing on all fours, facing +Z, in meters. Protocol as in gobpaint.gdshader:
// what 0 = distances, 1 = normals, 2 = color, 3 = how light or dark the brushwork is.
uniform vec2 res; uniform int what; uniform int who; uniform int part;
uniform vec3 lo; uniform float vox; uniform ivec3 dims; uniform int cols; uniform sampler2D points : filter_nearest;
const float FUR=1.,MUZZLE=2.,NOSE=3.,CLAW=4.,TOOTH=5.,GUM=6.,TONGUE=7.,PAD=8.,SCAR=9.,SOCKET=10.;
float smin(float a,float b,float k){ float h=max(k-abs(a-b),0.)/k; return min(a,b)-h*h*k*.25; }
float smax(float a,float b,float k){ return -smin(-a,-b,k); }
float ell(vec3 p,vec3 r){ float a=length(p/r),b=length(p/(r*r)); return a*(a-1.)/max(b,1e-4); }
float cap(vec3 p,vec3 a,vec3 b,float ra,float rb){ vec3 q=p-a,d=b-a; float h=clamp(dot(q,d)/dot(d,d),0.,1.); return length(q-d*h)-mix(ra,rb,h); }
void U(inout vec2 r,float d,float id){ if(d<r.x) r=vec2(d,id); }
// Fur in overlapping layers that lie along `flow`: 0 at the roots of a layer, 1 at its ragged tips.
float layers(vec3 p,vec3 flow,float len,float fine){
 float a=dot(p,flow); vec3 q=p-flow*a; vec3 s=q*fine+flow*a*1.4;
 float jag=n3(vec3(p.x*5.5,p.y*2.,p.z*1.2))*1.3+n3(s)*1.0+n3(s*2.1+5.)*.28+n3(p*2.2+9.)*1.1;
 float u=fract(a/len+jag); return u<.86?u/.86:(1.-u)/.14; }
float coat(vec3 p){
 float back=layers(p,normalize(vec3(0.,-.42,-.9)),.50,6.0), down=layers(p,normalize(vec3(p.x*.12,-1.,-.18)),.44,6.5);
 return mix(down,back,smoothstep(.85,1.12,p.y)); }
const float SHORT=.36; // Distances read short, so that no step between layers of fur leaves a hole in the mesh.
vec2 map(vec3 p){
 const float BIG=.84; if(part==1||part==2) p=(p-vec3(0,1.34,1.02))/BIG+vec3(0,1.34,1.02);
 vec2 r=vec2(9.,FUR); vec3 ax=vec3(abs(p.x),p.yz); float sd=p.x<0.?-1.:1.;
 if(part==0){
  // The trunk: heavy rump, deep belly, a great hump over the shoulders.
  float b=ell(p-vec3(0,1.10,-.98),vec3(.53,.52,.56));
  b=smin(b,ell(p-vec3(0,1.12,-.38),vec3(.58,.50,.78)),.25);
  b=smin(b,ell(p-vec3(0,1.16,.24),vec3(.80,.64,.66)),.25);
  b=smin(b,ell(p-vec3(0,1.56,.18),vec3(.60,.42,.56)),.24);
  b=smin(b,cap(p,vec3(0,1.32,.42),vec3(0,1.33,.90),.68,.33),.24);
  // Legs like tree trunks.
  float h=ell(ax-vec3(.40,.84,-.86),vec3(.29,.48,.42)); h=smin(h,cap(ax,vec3(.41,.66,-.76),vec3(.42,.19,-.98),.235,.165),.16);
  float f=ell(ax-vec3(.57,1.06,.28),vec3(.37,.52,.43)); f=smin(f,cap(ax,vec3(.60,.74,.18),vec3(.60,.20,.34),.310,.235),.18);
  b=smin(b,min(h,f),.12); b=smin(b,ell(p-vec3(0,1.20,-1.52),vec3(.11,.13,.13)),.08);
  float low=smoothstep(.95,.55,p.y)*smoothstep(.62,.3,abs(p.z+.30)); // fringe under the belly
  float mane=smoothstep(.35,.75,p.z);
  float c=coat(p); b-=c*(.070+.035*low+.035*mane)-.030; b+=(n3(p*3.1)-.5)*.05;
  b=smax(b,.10+.05*n3(p*14.)-p.y,.02); U(r,b,FUR);
 }
 if(part==1){
  // The head: very broad and low, small ears, heavy brow, square muzzle.
  vec3 h=p-vec3(0,1.40,1.16); vec3 a=vec3(abs(h.x),h.yz);
  float s=ell(h,vec3(.40,.345,.40)); s=smin(s,ell(a-vec3(.27,-.13,-.06),vec3(.23,.27,.26)),.14); s=smin(s,cap(p,vec3(0,1.36,.80),vec3(0,1.38,1.08),.43,.38),.18);
  float ruff=layers(p,normalize(vec3(h.x*1.6,-.55,-1.)),.32,8.); s-=ruff*.050*smoothstep(.36,.02,h.z)-.012;
  // Brow, hooding the eyes.
  s=smin(s,cap(a,vec3(.05,.125,.335),vec3(.23,.165,.23),.070,.062),.07);
  float mz=cap(h,vec3(0,-.095,.28),vec3(0,-.115,.585),.200,.150); mz=smax(mz,abs(h.x)-.175,.07); mz=smax(mz,h.y-.075+.12*(h.z-.3),.06);
  float mouthline=-.185-.02*smoothstep(.2,.6,h.z); mz=smax(mz,mouthline-h.y,.02);
  mz=smin(mz,ell(a-vec3(.080,-.150,.560),vec3(.095,.075,.115)),.04); // lips
  s=smax(s,-(h.y+.30-.5*max(.1-h.z,0.)),.05); float all=smin(s,mz,.09);
  all=smax(all,-ell(a-vec3(.158,.055,.395),vec3(.075,.050,.075)),.03);
  // Ears, one of them torn.
  vec3 e=a-vec3(.315,.335,-.10); float ear=ell(e,vec3(.135,.150,.075)); ear=smax(ear,-ell(e-vec3(-.01,.005,.075),vec3(.085,.100,.060)),.025);
  if(h.x<0.) ear=smax(ear,-(length((e-vec3(.075,.12,0.)).xy)-.062),.012); ear-=(ruff-.5)*.018;
  float isMz=step(mz-.012,s); float id=mix(FUR,MUZZLE,step(.26+.05*n3(p*17.),h.z)*step(h.y,.085)*isMz);
  U(r,smin(all,ear,.05),id);
  if(length(a-vec3(.158,.055,.40))<.085) r.y=SOCKET;
  // An old wound over the muzzle and through one brow.
  { vec3 q=h; float d=abs(q.x-.12+.55*(q.y-.02)+.02*sin(q.y*40.))-.016; if(d<0.&&q.y>-.10&&q.y<.24&&q.z>.2&&r.y!=SOCKET) r.y=SCAR; }
  U(r,smin(ell(h-vec3(0,-.045,.715),vec3(.092,.066,.055)),ell(h-vec3(0,-.10,.715),vec3(.035,.06,.04)),.03),NOSE);
  { vec3 q=a-vec3(.045,-.055,.765); if(length(q*vec3(1.,1.2,1.))<.026) r.y=GUM; }
  // Upper teeth and the roof of the mouth.
  U(r,ell(h-vec3(0,-.175,.40),vec3(.125,.035,.28)),GUM);
  U(r,cap(a,vec3(.092,-.175,.625),vec3(.098,-.325,.650),.034,.006),TOOTH);
  for(int k=0;k<4;k++){ float c=float(k); U(r,cap(a,vec3(.112+.005*c,-.180,.53-.085*c),vec3(.112+.005*c,-.238,.53-.085*c),.030,.012),TOOTH); }
  U(r,smax(ell(a-vec3(.036,-.195,.682),vec3(.030,.038,.022)),-9.,.01),TOOTH);
 }
 if(part==2){
  vec3 h=p-vec3(0,1.40,1.16); vec3 a=vec3(abs(h.x),h.yz);
  float j=cap(h,vec3(0,-.285,.02),vec3(0,-.285,.53),.150,.112); j=smax(j,h.y+.225,.02); j=smax(j,-(h.y+.40),.05);
  float ruff=layers(p,normalize(vec3(0.,-1.,-.7)),.20,12.); j-=ruff*.035*smoothstep(.45,.1,h.z); U(r,j,h.z<.36+.06*n3(p*17.)?FUR:MUZZLE);
  U(r,smax(ell(h-vec3(0,-.222,.30),vec3(.105,.030,.30)),-9.,.01),GUM);
  U(r,ell(h-vec3(0,-.205,.34),vec3(.062,.030,.215)),TONGUE);
  U(r,cap(a,vec3(.074,-.230,.565),vec3(.082,-.110,.590),.030,.006),TOOTH);
  for(int k=0;k<4;k++){ float c=float(k); U(r,cap(a,vec3(.098,-.230,.48-.085*c),vec3(.098,-.182,.48-.085*c),.026,.011),TOOTH); }
 }
 if(part>=3){
  // Paws. 3,4 hind (long, flat), 5,6 fore (broad, with long claws). Odd: concept -X.
  bool hind=part<5; float s=(part==3||part==5)?-1.:1.; vec3 q=p-vec3(s*(hind?.42:.60),0.,hind?-.98:.34); q.x*=s; float grow=hind?1.:1.22; q/=grow;
  float w=hind?.92:1.08; float len=hind?.34:.25;
  float b=ell(q-vec3(0,.135,.10),vec3(.185*w,.135,.25)); b=smin(b,ell(q-vec3(0,.115,-.06),vec3(.145*w,.12,.16)),.08); b=smin(b,cap(q,vec3(0,.16,0.),vec3(0,.34,hind?.06:-.05),.150,.150),.10);
  float cl=9.;
  for(int k=0;k<5;k++){ float c=float(k)-2.; float z=len-.022*c*c; vec3 t0=vec3(c*.070*w,.105,z-.06),t1=vec3(c*.083*w,.078,z+.050); b=smin(b,cap(q,t0,t1,.066,.056),.022);
   float L=hind?.10:.185; vec3 c0=t1+vec3(0,.018,.035),c1=c0+vec3(c*.006,.012,L*.5),c2=c0+vec3(c*.010,-.058,L); cl=min(cl,min(cap(q,c0,c1,.027,.021),cap(q,c1,c2,.021,.005))); }
  b*=grow; cl*=grow; q*=grow; float tuft=layers(p,normalize(vec3(0.,-.8,.6)),.20,12.); b-=tuft*.034*smoothstep(.10,.18,q.y); b=smax(b,-q.y+.004,.012);
  U(r,b,q.y<.022?PAD:FUR); U(r,cl,CLAW);
 }
 r.x*=part==1||part==2?SHORT*BIG:SHORT; return r; }
vec3 nrm(vec3 p,float e){ vec2 k=vec2(1.,-1.); return normalize(k.xyy*map(p+k.xyy*e).x+k.yyx*map(p+k.yyx*e).x+k.yxy*map(p+k.yxy*e).x+k.xxx*map(p+k.xxx*e).x); }
void fragment(){
 ivec2 at=ivec2(UV*res);
 if(what==0){ ivec2 tile=at/dims.xy; int z=tile.y*cols+tile.x; ivec3 c=ivec3(at-tile*dims.xy,z); float d=z<dims.z?map(lo+vec3(c)*vox).x:1.; COLOR=vec4(max(d,0.),max(-d,0.),0.,1.); }
 else { vec4 pt=texelFetch(points,at,0); if(what>1&&abs(pt.a-float(part+1))>.3) discard; vec3 p=pt.xyz; vec3 n=nrm(p,part==0?.012:.006);
  if(what==1&&(map(p).y==FUR||map(p).y==MUZZLE)) n=normalize(nrm(p,part==0?.075:.035)*2.+nrm(p,part==0?.15:.06)+n*.35); // Broad and soft: lit ridges would look wet.
  if(what==1) COLOR=vec4(n*.5+.5,1.);
  else { float id=map(p).y; vec3 c=vec3(.150,.118,.102); // almost black: the game's light turns only its brightest parts brown
   if(id==MUZZLE) c=vec3(.165,.128,.108); if(id==NOSE) c=vec3(.085,.078,.085); if(id==CLAW) c=vec3(.250,.228,.200); if(id==TOOTH) c=vec3(.640,.590,.460);
   if(id==GUM) c=vec3(.235,.085,.090); if(id==TONGUE) c=vec3(.440,.190,.185); if(id==PAD) c=vec3(.130,.110,.110); if(id==SCAR) c=vec3(.230,.165,.145); if(id==SOCKET) c=vec3(.050,.042,.050);
   float ao=0.; for(int i=1;i<=4;i++){ float e=.030*float(i*i); ao+=(e-map(p+n*e).x*.82/SHORT)/e*.25; } ao=clamp((ao-.22)/.78,0.,1.);
   bool fur=id==FUR||id==MUZZLE; // The muzzle is as black as the rest.
   float bias;
   // Broad strokes that follow the coat: a layer's tips catch the light, its roots are lost in shadow.
   if(fur){ vec3 q=part==1?(p-vec3(0,1.34,1.02))/.84+vec3(0,1.34,1.02):p; float tip=part==0?coat(p):part==1?layers(q,normalize(vec3(q.x*1.6,-.55,-1.)),.32,8.):.5; vec3 fl=p.y>.95?normalize(vec3(0.,-.42,-.9)):vec3(0.,-1.,0.); float al=dot(p,fl); vec3 br=(p-fl*al)*30.+fl*al*4.; float hair=n3(br)*.65+n3(br*2.1+3.)*.35;
    bias=(tip-.52)*.40+(hair-.5)*.62-smoothstep(.2,.7,ao)*.40+(n3(p*vec3(3.6,3.,3.6)+7.)-.5)*.62; }
   else { bias=-smoothstep(.25,.75,ao)*.3+(fbm(p*vec3(9.,7.,9.))-.5)*.3; if(id==CLAW) c=mix(c,vec3(.150,.130,.125),smoothstep(.02,.0,.5*(fbm(p*30.)-.5))*.35); }
   float shown=clamp(bias/1.2+.5,0.,1.);
   // Fur keeps below a half, so the game can tell it from bare skin, horn and teeth.
   COLOR=what==2?vec4(c,1.):vec4(vec3(fur?.04+.38*shown:.58+.42*shown),1.); } } }
