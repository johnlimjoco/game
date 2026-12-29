# The concept's own brushwork, written into a texture: middle color of each spot, with ink lines
# where materials meet, and in alpha how much darker or lighter than plain the light falls there.
BODY='''   vec3 lp=LP; float big=fbm(p*vec3(7.,5.,7.)),br=fbm(p*vec3(34.,13.,34.)+3.);
   float ao=0.,wear=0.,ink=0.; vec3 up=abs(n.y)>.9?vec3(1.,0.,0.):vec3(0.,1.,0.); vec3 ta=normalize(cross(n,up)),tb=cross(n,ta);
   if(force<=0.){ for(int i=1;i<=4;i++){ float e=.022*float(i*i)*.7; ao+=(e-map(p+n*e).x)/e*.25; } ao=clamp((ao-.22)/.78,0.,1.); if(id==CLOAK) ao*=.25; // distances read short by a fifth, far more on the cloak
    float e=.012; wear=clamp((map(p-n*e).x+e)/e,0.,1.);
    for(int i=0;i<8;i++){ float a=float(i)*.7854; vec3 q=p+(ta*cos(a)+tb*sin(a))*(.0085+.004*(br-.5)); if(map(q).y!=id) ink+=.34; } ink=clamp(ink,0.,1.); }
   float bias=-ao*.30+(br-.5)*(force>0.||id==CLOAK?.10:.20)+(big-.5)*.10; if(id==21.&&GOB) { bias=max(bias,0.)+.30; }
   vec3 c=m; bool moss=!GOB&&(id==CLOAK||id==HOOD); if(moss) c*=vec3(.93,1.03,.95); c*=mix(vec3(1.),mix(vec3(.90,.95,1.07),vec3(1.09,1.03,.92),smoothstep(.3,.7,big)),moss?.3:1.); c*=.90+.22*br;
   bool hard=id==LEATHER||id==BOOT||id==STEEL||id==BRASS||id==BELT||tid==GLOVE||id==PANEL||(GOB&&id==HAT);
   if(hard) c=mix(c,hi*1.08,smoothstep(.10,.32,wear+(br-.5)*.35)*.65); else c=mix(c,hi,smoothstep(.25,.55,wear+(br-.5)*.4)*.30);
   if(hard){ float sc=n3(vec3(p.x*24.+p.y*30.,p.y*12.-p.x*9.,p.z*20.)*2.6); c=mix(c,sh*.8,smoothstep(.83,.86,sc)*.8); }
   if(id==PANEL&&!GOB&&p.z>0.){ float em=emblem(vec2(lp.x,lp.y-1.318)); float worn=smoothstep(.25,.5,br+.12); c=mix(c,vec3(.60,.57,.46),(1.-smoothstep(.055,.085,em))*worn*.92); c=mix(c,sh*.8,(1.-smoothstep(.02,.05,abs(em-.12)))*.35); }
   EXTRA
   if(GOB){ c=mix(vec3(dot(c,vec3(.299,.587,.114))),c,id==21.?.80:.70); if(id==21.) c*=.86; }
   float mud=smoothstep(.42,.02,p.y+(fbm(p*14.)-.5)*.42)*MUD; c=mix(c,vec3(.245,.215,.185),mud*.72);
   if(id==VOID){ c=vec3(.050,.050,.064); ink=0.; }
   if(GOB&&part==2) ink=0.;
   c=mix(c,vec3(.050,.045,.055),ink*.76);
   COLOR=what==2?vec4(clamp(c,0.,1.),1.):vec4(vec3(clamp(bias/1.2+.5,0.,1.)),1.); } } }
'''
FIN='''shader_type canvas_item; uniform sampler2D color : filter_linear_mipmap; uniform sampler2D shade : filter_linear_mipmap;
void fragment(){ vec4 c=textureLod(color,UV,0.),b=textureLod(shade,UV,0.); for(int i=1;i<11&&c.a<.02;i++){ c=textureLod(color,UV,float(i)); b=textureLod(shade,UV,float(i)); }
 COLOR=vec4(c.rgb/max(c.a,.001),b.r/max(b.a,.001)); }
'''
open('fill.gdshader','w').write(FIN)
def do(src,dst,gob):
    s=open(src).read(); a=s.index('  if(what==1){ COLOR=vec4(n*.5+.5,1.); }')
    s=s[:a].replace('vec3 p=texelFetch(points,at,0).xyz; vec3 n=nrm(p,.0025);','vec4 pt=texelFetch(points,at,0); if(what>1&&abs(pt.a-float(part+1))>.3) discard; vec3 p=pt.xyz; vec3 n=FORCEN nrm(p,.0025);')
    if gob:
        s=s.replace('FORCEN','')
        tid='float id=map(p).y; const float force=0.; float tid=id; if(id==23.||id==25.) tid=GLOVE; if(id==29.) tid=BEARD; if(id==24.||id==26.||id==27.) tid=SKIN; vec3 sh,hi; vec3 m=tone(tid,p,sh,hi);\n'
        ex='''if(tid==SKIN){ float mo=fbm(p*13.+7.); c=mix(c,sh*1.15,smoothstep(.56,.64,mo)*.38); c=mix(c,c*vec3(1.14,.93,.88),smoothstep(.52,.40,mo)*.5); c=mix(c,sh,smoothstep(.80,.84,n3(p*41.))*.45); }
   if(id==16.||id==30.) c=mix(c,sh*1.1,smoothstep(.55,.66,fbm(p*9.+2.))*.45); if(id==WOOD) c*=.88+.20*n3(p*vec3(70.,9.,70.));'''
        lp='p'; mud='((part==3||part==4)?1.:0.)'
    else:
        s=s.replace('FORCEN','force>0.?vec3(0.,0.,1.):')
        tid='float id=force>0.?force:map(p).y; float tid=id; if(id==23.||id==25.) tid=GLOVE; if(id==29.) tid=BEARD; if(id==24.||id==26.||id==27.) tid=SKIN; if(id==30.) tid=HAT; vec3 sh,hi; vec3 m=tone(tid,p,sh,hi); if(id==CLOAK){ vec3 s2,h2; vec3 m2=tone(HOOD,p,s2,h2); float u=smoothstep(1.0,1.6,p.y); m=mix(m,m2,u); sh=mix(sh,s2,u); hi=mix(hi,h2,u); }\n'
        ex=''; lp='lean(p)'; mud='1.'
    s+='  if(what==1){ COLOR=vec4(n*.5+.5,1.); }\n  else { '+tid+BODY.replace('LP',lp,1).replace('EXTRA',ex).replace('MUD',mud).replace('GOB','true' if gob else 'false')
    open(dst,'w').write(s)
do('rig.gdshader','gobpaint.gdshader',True); do('rig2.gdshader','manpaint.gdshader',False)
