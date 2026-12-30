# The concept's own brushwork, written into a texture: middle color of each spot, with ink lines
# where materials meet, and in alpha how much darker or lighter than plain the light falls there.
BODY='''   vec3 lp=LP; float big=fbm(p*vec3(7.,5.,7.)),br=fbm(p*vec3(34.,13.,34.)+3.);
   float ao=0.,wear=0.,ink=0.; vec3 up=abs(n.y)>.9?vec3(1.,0.,0.):vec3(0.,1.,0.); vec3 ta=normalize(cross(n,up)),tb=cross(n,ta);
   if(force<=0.){ for(int i=1;i<=4;i++){ float e=.022*float(i*i)*.7; ao+=(e-map(p+n*e).x)/e*.25; } ao=clamp((ao-.22)/.78,0.,1.); if(id==CLOAK) ao*=.25; // distances read short by a fifth, far more on the cloak
    float e=.012; wear=clamp((map(p-n*e).x+e)/e,0.,1.);
    for(int i=0;i<8;i++){ float a=float(i)*.7854; vec3 q=p+(ta*cos(a)+tb*sin(a))*(.0085+.004*(br-.5)); if(map(q).y!=id) ink+=.34; } ink=clamp(ink,0.,1.); }
   // Like the rest of the world: one flat color for each material, a sparse second shade with a
   // clean edge, a darker one in deep hollows, and pale worn edges on what is hard.
   float bias=-smoothstep(.25,.75,ao)*.22+(big-.5)*.16; if(id==21.&&GOB) bias=.25;
   vec3 c=m; bool hard=id==LEATHER||id==BOOT||id==STEEL||id==BRASS||id==BELT||tid==GLOVE||id==PANEL||(GOB&&id==HAT);
   EXTRA
   if(id!=21.) c*=1.-.16*smoothstep(.565,.58,fbm(p*vec3(9.,6.,9.)+7.));
   if(hard) c=mix(c,hi,smoothstep(.30,.34,wear+(br-.5)*.25)*.5);
   if(id!=21.&&id!=17.) c*=1.-.26*smoothstep(.60,.63,ao+(br-.5)*.2);
   if(id==PANEL&&!GOB&&p.z>0.){ float em=emblem(vec2(lp.x,lp.y-1.318)); c=mix(c,vec3(.60,.57,.46),(1.-smoothstep(.065,.085,em))*.92); }
   float mud=smoothstep(.45,.48,smoothstep(.36,.02,p.y+(fbm(p*9.)-.5)*.30))*MUD; c=mix(c,vec3(.245,.215,.185),mud*.60);
   // Cloaks, hoods and hats: one color, with only the raggedness of a stiff brush for the edges of the light.
   bool cloth=!GOB&&(id==CLOAK||id==HOOD||id==HAT||id==30.);
   if(cloth){ c=tid==HAT?m:vec3(.250,.290,.220); bias=-ao*.22+(dabs(p)-.5)*.25+(n3(p*vec3(120.,14.,120.))-.5)*.05; }
   if(id==VOID){ c=vec3(.050,.050,.064); ink=0.; }
   if(GOB&&part==2) ink=0.;
   c=mix(c,vec3(.050,.045,.055),smoothstep(.30,.36,ink)*(GOB?.38:.50));
   float shown=bias/1.2+.5; if(!GOB){ shown=.4+.6*clamp(shown,0.,1.); if(cloth) shown=.15+.25*clamp(bias,-.55,.55); }
   COLOR=what==2?vec4(clamp(c,0.,1.),1.):vec4(vec3(clamp(shown,0.,1.)),1.); } } }
'''
FIN='''shader_type canvas_item; render_mode blend_disabled; uniform int who=9; uniform sampler2D color : filter_linear_mipmap; uniform sampler2D shade : filter_linear_mipmap;
void fragment(){ vec4 c=textureLod(color,UV,0.),b=textureLod(shade,UV,0.); for(int i=1;i<11&&c.a<.02;i++){ c=textureLod(color,UV,float(i)); b=textureLod(shade,UV,float(i)); }
 float a=b.r/max(b.a,.001); // The paint is stored at half strength, as the game's shaders expect.
 COLOR=vec4(c.rgb/max(c.a,.001)*.5,a); }
'''
open('fill.gdshader','w').write(FIN)
def do(src,dst,gob):
    s=open(src).read(); a=s.index('  if(what==1){ COLOR=vec4(n*.5+.5,1.); }')
    s=s.replace('void fragment()','''// Separate strokes of a flat brush, each laid on a little lighter or darker than its neighbors.
float dabs(vec3 p){ p+=(vec3(n3(p*vec3(38.,12.,38.)),0.,n3(p*vec3(38.,12.,38.)+9.))-.5)*.035; vec3 q=p*vec3(20.,4.2,20.); q.y+=q.x*.35; vec3 c=floor(q); float near=9.,tone=0.;
 for(int i=0;i<27;i++){ vec3 g=c+vec3(float(i%3),float((i/3)%3),float(i/9))-1.; vec3 d=g+vec3(h31(g),h31(g+17.),h31(g+31.))-q; float r=dot(d,d); if(r<near){ near=r; tone=h31(g+53.); } }
 return tone; }
void fragment()''',1); a=s.index('  if(what==1){ COLOR=vec4(n*.5+.5,1.); }')
    s=s[:a].replace('vec3 p=texelFetch(points,at,0).xyz; vec3 n=nrm(p,.0025);','vec4 pt=texelFetch(points,at,0); if(what>1&&abs(pt.a-float(part+1))>.3) discard; vec3 p=pt.xyz; vec3 n=FORCEN nrm(p,.0025);')
    if gob:
        s=s.replace('FORCEN','')
        tid='float id=map(p).y; const float force=0.; float tid=id; if(id==23.||id==25.) tid=GLOVE; if(id==29.) tid=BEARD; if(id==24.||id==26.||id==27.) tid=SKIN; vec3 sh,hi; vec3 m=tone(tid,p,sh,hi);\n'
        ex='''if(id==HAT){ float ru=smoothstep(.60,.615,fbm(p*8.+4.)); c=mix(vec3(.330,.340,.355),vec3(.400,.255,.180),ru); hi=c*1.4; }
   if(tid==SKIN) { c=mix(vec3(dot(c,vec3(.299,.587,.114))),c,1.0)*1.32; } else if(id==21.) c*=.95; else c*=1.18;'''
        lp='p'; mud='((part==3||part==4)?1.:0.)'
    else:
        s=s.replace('FORCEN','force>0.?vec3(0.,0.,1.):')
        tid='float id=force>0.?force:map(p).y; float tid=id; if(id==23.||id==25.) tid=GLOVE; if(id==29.) tid=BEARD; if(id==24.||id==26.||id==27.) tid=SKIN; if(id==30.) tid=HAT; vec3 sh,hi; vec3 m=tone(tid,p,sh,hi); if(id==CLOAK){ vec3 s2,h2; vec3 m2=tone(HOOD,p,s2,h2); float u=smoothstep(1.0,1.6,p.y); m=mix(m,m2,u); sh=mix(sh,s2,u); hi=mix(hi,h2,u); }\n'
        ex='if(id!=EMBER) c*=1.20;'; lp='lean(p)'; mud='1.'
    s+='  if(what==1){ COLOR=vec4(n*.5+.5,1.); }\n  else { '+tid+BODY.replace('LP',lp,1).replace('EXTRA',ex).replace('MUD',mud).replace('GOB','true' if gob else 'false')
    open(dst,'w').write(s)
do('rig.gdshader','gobpaint.gdshader',True); do('rig2.gdshader','manpaint.gdshader',False)
