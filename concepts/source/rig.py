# Turns the concept goblins (goblin.txt) into rig parts that hang straight, for the game's joints.
import re
g=open('goblin.txt').read(); sh=open('gob.gdshader').read()
def cut(a,b): i=g.index(a); return g[i:g.index(b,i)]
def rep(s,a,b,n=1):
    assert s.count(a)==n,(a[:70],s.count(a)); return s.replace(a,b)
helpers=g[g.index('float cone(vec3 p'):g.index('const float GS')]
legs=cut(' // ---- legs',' // ---- trunk'); trunk=cut(' // ---- trunk',' // ---- arms'); arms=cut(' // ---- arms',' // ---- the head')
head=cut(' // ---- the head',' r.x=(r.x+(fine')
legs=rep(legs,'float s=i==0?-1.:1.;','if(part!=3+i) continue; float s=i==0?-1.:1.;')
holds=cut('  if(hold){ vec3 g=loc','  } }\n // ---- the head')
holds=rep(holds,'float y0=K==4?-.80:K==5?-.86:K==0?-.075:-.13,y1=K==0?.08:K==1?.50:K==2?.36:K==3?.36:K==4?.60:.80;','if(K==5) { g.y-=.30; } float gy0=g.y+(K==5?.30:0.); float y0=K==4?-.20:K==5?-.70:K==0?-.075:-.13,y1=K==0?.08:K==1?.50:K==2?.36:K==3?.36:K==4?.60:.80;')
holds=rep(holds,'abs(g.y)-.085,.006),LEATHER)','abs(gy0)-.085,.006),LEATHER)')
if 'U(r,bl*.75,19.)' in holds: holds=rep(holds,'U(r,bl*.75,19.)','U(r,bl*.75-TH,19.)')
holds=rep(holds,'axe(a,1.0)*.7','axe(a,1.15)*.7-TH'); holds=rep(holds,'axe(a,1.45)*.7','axe(a,1.45)*.7-TH'); holds=rep(holds,'U(r,sp*.7,19.)','U(r,sp*.7-TH,19.)')
i=holds.index('float cy=clamp(floor(-e.y/.045'); j=holds.index('}',holds.index('U(r,spikes(e+vec3(.016',i)); holds=holds[:i]+holds[j:]   # the game swings the chain itself
i=holds.index('    U(r,cap(g,vec3(-.05,.845,.0)'); j=holds.index('   } else {',i); holds=holds[:i]+holds[j:]                                # and waves the banner
holds=rep(holds,'abs(g.y-.08)-.88','abs(g.y-.16)-.78')
holds=re.sub(r'vec3 u=p-\(o\+vec3\(\.030,\.0,\.045\)\);.*?u\.xz;','vec3 u=vec3(p.x-w.x,p.z-w.z,-(p.y-w.y+.105));',holds,count=1)
arms_rig=''' // ---- arms, hanging; whatever is held runs on down from the hand
 for(int i=0;i<2;i++){ if(part!=7+i&&part!=9+i&&part!=11+i) continue; float s=i==0?-1.:1.; bool hold=i==0||K==0||K==1;
  vec3 sh=vec3(s*.245*W,.960,.015),el=sh-vec3(0,.24,0),w=sh-vec3(0,.46,0),d=vec3(0,-1.,0);
  if(part==7+i) U(r,smin(cap(p,sh,el,.068,.048),length(p-sh)-.074,.03)+(wr-.5)*.009,SKIN);
  if(part==9+i){ U(r,smin(cap(p,el,w,.056,.041),length(p-el-vec3(0,0,-.012))-.050,.015)+(wr-.5)*.009,SKIN); vec3 q=loc(p,w,el,vec3(0,0,1)); float wl=length(q.xz)-.054-.05*max(q.y,0.)-.006*abs(sin(q.y*66.+q.x*18.+wr*2.)); U(r,smax(wl,abs(q.y-.085)-.055,.010),30.); }
  if(part!=11+i) continue;
  bool pole=i==0||K==0; vec3 hd=pole?vec3(0,0,-1.):vec3(0,-1.,0); vec3 f=vec3(s,0,0); vec3 m=loc(p,w,w+hd,f); if(pole?(i==0):(i==1)) m.x=-m.x; vec3 o=w+hd*.092-f*.034;
  vec2 hn=hand(m/1.08,hold?1.:.35)*vec2(1.08,1.); U(r,hn.x-.002,hn.y<.5?24.:hn.y<1.5?26.:27.); U(r,length(p-w)-.043,SKIN);
  if(!hold){ for(int k=0;k<4;k++){ float fx=.0385-.0257*float(k); U(r,cap(m,vec3(fx,.176-.01*abs(float(k)-1.2),-.042),vec3(fx,.212-.012*abs(float(k)-1.2),-.070),.0115,.004),17.); } }
'''
head=re.sub(r'float hy=K==2.*?h\.xy=mat2\(.*?\)\*h\.xy;','',head,count=1)
i=head.index(' // ears\n'); j=head.index(' U(r,hd*.82,SKIN);'); ears=head[i:j]; head=head[:i]+head[j:]
ears=rep(ears,'hd=smin(hd,ed*.75,.022);','if(sign(h.x)==(part==5?-1.:1.)) U(r,ed*.75-.002,SKIN);').replace('if(K==0||K==2||K==5) U(','if((K==0||K==2||K==5)&&sign(h.x)==(part==5?-1.:1.)) U(')
i=ears.index('float ez='); 
head=rep(head,'hd=smax(hd,-slot,.010);','')
head=rep(head,' U(r,max(full+.026,-h.z),VOID);','')
head=rep(head,'.140','.140',head.count('.140'))
head=rep(head,'-.039,21.)','-.044,21.)'); head=rep(head,'vec3(.0080,.0150,.007)','vec3(.0125,.0205,.010)')
i=head.index(' // teeth\n'); j=head.index(' // ---- crowns'); teeth=head[i:j]; crowns=head[j:]; face=head[:i]
k=face.index(' // nose'); shared=face[:k]; nose=face[k:]
teeth=teeth.replace('.0125,.003','.0150,.005').replace('0.))-.020;','0.))-.007;')
mouth=' if(part==2){ U(r,smax(full-.005,max(abs(my)-(gape+.010)*smoothstep(.165,.10,ax.x),max(ax.x-.155,-h.z)),.006),VOID);\n'+teeth+' }\n'
out=('uniform int part; const float TH=.005;\nint gk(vec3 p){ return who-3; }\n'+helpers+'''vec2 goblin(vec3 p,int K){
 vec2 r=vec2(9.,0.); float W=K==1?1.12:K==2?1.12:K==3?.88:K==5?1.06:1.;
 float wr=n3(p*vec3(11.,17.,11.)),fine=n3(p*46.); vec3 b=vec3(p.x/W,p.yz); float ang=atan(b.x,b.z);
'''+legs+' if(part==0){\n'+trunk+' }\n'+arms_rig+holds+'  } }\n'
 +' if(part==1||part==2||part==5||part==6){\n'+shared+' if(part==5||part==6){\n'+ears+' }\n'+mouth+' if(part==1){\n'+nose+crowns+' }\n }\n r.x=(r.x+(fine-.5)*.0018)*.80; return r; }\nvec2 map(vec3 p){ return goblin(p,who-3); }\n')
i=sh.index('vec2 ranger(vec3 p0)'); j=sh.index('// Goblins. K:'); k=sh.index('vec3 nrm(vec3 p'); f=sh.index('void fragment(){')
s=sh[:i]+out+sh[k:f]+'''
uniform vec3 lo; uniform float vox; uniform ivec3 dims; uniform int cols; uniform sampler2D points : filter_nearest;
void fragment(){
 ivec2 at=ivec2(UV*res);
 if(what==0){ ivec2 tile=at/dims.xy; int z=tile.y*cols+tile.x; ivec3 c=ivec3(at-tile*dims.xy,z); float d=z<dims.z?map(lo+vec3(c)*vox).x:1.; COLOR=vec4(max(d,0.),max(-d,0.),0.,1.); }
 else { vec3 p=texelFetch(points,at,0).xyz; vec3 n=nrm(p,.0025);
  if(what==1){ COLOR=vec4(n*.5+.5,1.); }
  else { float id=map(p).y; float tid=id; if(id==29.) tid=BEARD; if(id==24.||id==26.||id==27.) tid=SKIN; vec3 sh,hi; vec3 m=tone(tid,p,sh,hi);
   float br=fbm(p*vec3(26.,11.,26.)+3.),big=fbm(p*7.); float ao=0.; for(int i=1;i<=4;i++){ float e=.022*float(i*i)*.7; ao+=(e-map(p+n*e).x)/e*.25; } ao=clamp(ao,0.,1.);
   vec3 c=mix(m,mix(m,hi,.55),smoothstep(.45,.60,br+n.y*.18)*.8); c=mix(c,mix(sh,m,.45),smoothstep(.40,.72,ao+(br-.5)*.3)*.8);
   float e=.016; float wear=clamp((map(p-n*e).x+e)/e,0.,1.); bool hard=id==LEATHER||id==STEEL||id==BRASS||id==BELT||id==HAT||id==17.; c=mix(c,hi,smoothstep(.2,.5,wear)*(hard?.65:.25));
   if(tid==SKIN){ float mo=fbm(p*13.+7.); c=mix(c,sh*1.4,smoothstep(.55,.63,mo)*.32); c=mix(c,c*vec3(1.14,.93,.88),smoothstep(.52,.40,mo)*.5); }
   if(id==16.||id==30.) c=mix(c,sh*1.2,smoothstep(.53,.64,fbm(p*9.+2.))*.45);
   if(id==26.) c*=.93; if(id==27.) c*=1.05;
   if(id==VOID) c=vec3(.055,.040,.045);
   if(id==21.) c=vec3(.88,.70,.24);
   c=mix(c,vec3(.245,.215,.185),smoothstep(.30,.0,p.y+(br-.5)*.2)*.45*((part==3||part==4)?1.:0.));
   float gy=dot(c,vec3(.3,.59,.11)); c=mix(vec3(gy),c,.92); COLOR=vec4(clamp(c*1.10,0.,1.),1.); } } }
'''
s=re.sub(r'const vec3 GP\[6\].*?\n|const float GA\[6\].*?\n','',s)
open('rig.gdshader','w').write(s)
