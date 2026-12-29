# The concept ranger and wizard, straightened into a rest pose for the game's hunter and cut into parts.
import re
sh=open('sdf.gdshader').read()
def rep(s,a,b,n=1):
    assert s.count(a)==n,(a[:80],s.count(a)); return s.replace(a,b)
i=sh.index('vec2 ranger(vec3 p0)'); w0=sh.index('float tri(vec3 p,vec3 a'); w1=sh.index('vec2 wizard(vec3 p0)'); m0=sh.index('vec2 map(vec3 p){'); n0=sh.index('vec3 nrm(vec3 p'); f0=sh.index('void fragment(){')
top,R,tri,W,post=sh[:i],sh[i:w0],sh[w0:w1],sh[w1:m0],sh[n0:f0]
def sect(s,a,b): x=s.index(a); return s[x:s.index(b,x)]
# --- ranger
torso=sect(R,' // ---- torso',' // ---- legs'); legs=sect(R,' // ---- legs',' // ---- arms'); arms=sect(R,' // ---- arms',' // ---- sword'); head=sect(R,' // ---- head',' // ---- cloak'); cloak=sect(R,' // ---- cloak',' // clasp'); clasp=sect(R,' // clasp',' r.x=(r.x+(fine')
legs=rep(legs,'float s=i==0?-1.:1.;','if(part!=2+i) continue; float s=i==0?-1.:1.;')
legs=re.sub(r'vec3 hip=vec3\(.*?;','vec3 hip=vec3(s*.135,.98,0.),kn=vec3(s*.135,.545,.012),an=vec3(s*.135,.10,0.);',legs,count=1)
legs=rep(legs,'float ya=s*.32;','float ya=s*.10;')
def arm(a):
    a=rep(a,'float s=i==0?-1.:1.;','if(part!=4+i) continue; float s=i==0?-1.:1.;')
    return re.sub(r'vec3 sh=vec3\(.*?(?=\n)','vec3 sh=vec3(s*.318,1.462,-.010),el=sh-vec3(0.,.29,0.),w=sh-vec3(0.,.57,0.);',a,count=1)
HAND=''' // the right hand closed round whatever it holds, the left loose
  { bool held=i==0; vec3 hd=vec3(0.,-1.,0.); vec3 m=loc(p,w,w+hd,vec3(s,0.,0.)); if(i==0) m.x=-m.x; HANDS }
'''
arms=arm(arms)
x=arms.index(' vec3 hd=i==0?normalize'); y=arms.index(' }\n',arms.index('U(r,smax(length(m.xz*vec2(.86,1.12))'))
glove=arms[x:y]; arms=arms[:x]+HAND.replace('HANDS','m/=1.45; vec2 ha=hand(m,held?1.:.30); U(r,ha.x*1.45,ha.y<.5?GLOVE:(ha.y<1.5?23.:25.)); U(r,length((p-w)*vec3(1.,.8,1.))-.060,LEATHER);')+arms[y:]
arms=rep(arms,'i==0?vec3(-.5,0,1):vec3(.2,.6,1)','vec3(s*.4,0.,1.)')
x=head.index(' // scarf'); y=head.index(' // ---- hood'); scarf=head[x:y]; neck=head[:x]; hood=head[y:]
hood=rep(hood,'o.xz=mat2(vec2(cos(.25),sin(.25)),vec2(-sin(.25),cos(.25)))*o.xz;','')
hood=rep(hood,'vec3(.085,.375,-.20)','vec3(.050,.365,-.215)')
cloak=rep(cloak,'d=max(d,rag-y);','d=max(d,1.600-y);')
ranger='vec2 ranger(vec3 p0){ vec3 p=lean(p0); vec2 r=vec2(9.,0.); float wr=n3(p*vec3(9.,16.,9.)),fine=n3(p*38.); float ang=atan(p.x,p.z);\n if(part==0){\n'+torso.replace(' float ang=atan(p.x,p.z);\n','')+scarf+clasp+' }\n'+legs+arms+' if(part==1){\n'+neck+hood+cloak+' }\n r.x=(r.x+(fine-.5)*.0016)*.80; return r; }\n'
# --- wizard
a=W.index(' U(r,smin(cap(p,hp[i],kn[i]'); pre=W[:a]; 
pre=rep(pre,'p0.y/=1.032; ','')
pre=re.sub(r'vec3 hp\[2\]=.*?\n','vec3 hp[2]={vec3(-.135,.98,0.),vec3(.135,.98,0.)}; vec3 kn[2]={vec3(-.135,.545,.012),vec3(.135,.545,.012)}; vec3 an[2]={vec3(-.135,.10,0.),vec3(.135,.10,0.)};\n',pre,count=1)
b=W.index('  // then the cloth:'); leg=W[a:b]; c=W.index(' body=smin(body,drape,.11);'); dr=W[b:c]
leg=rep(leg,'float ya=s*(i==0?.16:.42);','float ya=s*.10;')
x=dr.index('float dr=min('); 
robe=sect(W,' body=smin(body,drape,.11);',' // arms in wide sleeves'); wa=sect(W,' // arms in wide sleeves',' // staff:'); wh=sect(W,' // head, a little forward',' // shawl'); shawl=sect(W,' // shawl',' // cloak behind')
wa=arm(wa)
wa=re.sub(r'vec3 A=i==0\?.*?;','vec3 A=w+vec3(-s*.010,-.020,.105),B=w+vec3(s*.010,-.125,-.120);',wa,count=1)
wa=rep(wa,'i==0?.070:.104','.100')
x=wa.index('  vec3 hd=i==0?normalize'); y=wa.index(' }\n',x)
wa=wa[:x]+HAND.replace('HANDS','m/=1.38; vec2 ha=hand(m,held?1.:.30); U(r,ha.x*1.38,ha.y<.5?24.:(ha.y<1.5?26.:27.)); U(r,length((p-w)*vec3(1.,.8,1.))-.050,SKIN);')+wa[y:]
wizard=pre+'if(part==2+i){\n'+leg+' }\n'+dr+' if(part==0){\n'+robe+shawl+' }\n'+wa+' if(part==1){\n'+wh+' }\n r.x=(r.x+(fine-.5)*.0016)*.80; return r; }\n'
rig=open('rig.gdshader').read(); tail=rig[rig.index('uniform vec3 lo;'):]
a=tail.index('  else { float id=map(p).y;')
tail=tail[:a]+'''  else { float id=force>0.?force:map(p).y; float tid=id; if(id==23.||id==25.) tid=GLOVE; if(id==29.) tid=BEARD; if(id==24.||id==26.||id==27.) tid=SKIN; if(id==30.) tid=HAT; vec3 sh,hi; vec3 m=tone(tid,p,sh,hi);
   if(id==CLOAK){ vec3 s2,h2; vec3 m2=tone(HOOD,p,s2,h2); float up=smoothstep(1.0,1.6,p.y); m=mix(m,m2,up); sh=mix(sh,s2,up); hi=mix(hi,h2,up); }
   float br=fbm(p*vec3(34.,13.,34.)+3.),big=fbm(p*vec3(7.,5.,7.)); float ao=0.; if(force<=0.) for(int i=1;i<=4;i++){ float e=.022*float(i*i)*.8; ao+=(e-map(p+n*e).x)/e*.25; } ao=clamp(ao,0.,1.);
   vec3 c=mix(m,mix(m,hi,.55),smoothstep(.45,.62,br+n.y*.18)*.7); c=mix(c,sh,smoothstep(.50,.66,big)*.22); c=mix(c,mix(sh,m,.45),smoothstep(.42,.75,ao+(br-.5)*.3)*.8);
   float e=.016; float wear=force>0.?0.:clamp((map(p-n*e).x+e)/e,0.,1.); bool hard=id==LEATHER||id==STEEL||id==BRASS||id==BELT||id==BOOT; c=mix(c,hi,smoothstep(.2,.5,wear)*(hard?.6:.25));
   if(id==VOID) c=vec3(.040,.036,.042);
   if(part==2||part==3||force>0.) c=mix(c,vec3(.215,.190,.165),smoothstep(.42,.05,p.y+(br-.5)*.25)*.55);
   float gy=dot(c,vec3(.3,.59,.11)); c=mix(vec3(gy),c,.80); COLOR=vec4(clamp(c*1.10,0.,1.),1.); } } }
'''
s=top+'uniform int part; uniform float force=0.;\n'+ranger+tri+wizard+'vec2 map(vec3 p){ return who==0?ranger(p):wizard(p); }\n'+post+tail
open('rig2.gdshader','w').write(s)
