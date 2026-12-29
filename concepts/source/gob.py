import re
s=open('sdf.gdshader').read(); g=open('goblin.txt').read()
def r(a,b):
    global s
    assert s.count(a)==1,(a[:60],s.count(a)); s=s.replace(a,b)
i=s.index('float tri(vec3 p'); j=s.index('vec3 nrm(vec3 p'); s=s[:i]+g+s[j:]          # goblins take the wizard's place
r('else if(id==SKIN){m=vec3(0.600,0.450,0.360);sh=vec3(0.235,0.180,0.195);hi=vec3(0.775,0.625,0.500);}',
 '''else if(id==SKIN){ int k=gk(p); m=k==0?vec3(.325,.350,.255):k==1?vec3(.420,.330,.320):k==2?vec3(.430,.340,.250):k==3?vec3(.395,.395,.265):k==4?vec3(.300,.340,.325):vec3(.405,.250,.230); sh=m*vec3(.42,.41,.45)+vec3(.01,.01,.02); hi=m*1.38+vec3(.06,.06,.045);}''')
def tone(id,txt):
    global s
    s,n=re.subn(r'else if\(id==%s\)\{[^}]*\}'%id,lambda m:'else if(id==%s){%s}'%(id,txt),s,count=1); assert n==1,id
tone('ROBE','int k=gk(p); m=k==0?vec3(.255,.235,.260):k==1?vec3(.300,.275,.245):k==2?vec3(.345,.225,.185):k==3?vec3(.350,.275,.200):k==4?vec3(.370,.275,.185):vec3(.245,.235,.255); sh=m*.44+vec3(.005,.005,.025); hi=m*1.42+.03;')
tone('INNER','m=vec3(.560,.510,.410);sh=vec3(.250,.215,.200);hi=vec3(.790,.745,.620);')
tone('BEARD','int k=gk(p); m=k==2?vec3(.400,.190,.140):vec3(.130,.125,.155); sh=m*.45; hi=k==2?vec3(.600,.330,.230):vec3(.290,.290,.340);')
tone('HAT','float ru=fbm(p*vec3(19.,15.,19.)); m=mix(vec3(.290,.290,.295),vec3(.375,.240,.165),smoothstep(.46,.56,ru)); sh=m*.42; hi=mix(vec3(.560,.565,.560),vec3(.56,.39,.27),smoothstep(.50,.62,ru));')
tone('EMBER','m=vec3(.690,.560,.260);sh=vec3(.430,.300,.150);hi=vec3(.860,.780,.480);')
tone('SHAWL','m=vec3(.250,.215,.185);sh=vec3(.110,.095,.100);hi=vec3(.420,.370,.310);')
r('if(id==30.) tid=HAT;','if(id==30.) tid=30.;')
r('else {m=vec3(.185,.140,.115)','else if(id==30.){m=vec3(.390,.355,.290);sh=vec3(.175,.155,.150);hi=vec3(.560,.520,.430);}\n  else {m=vec3(.185,.140,.115)')
r('if(who>0&&(id==29.||id==BEARD)&&p.y>1.35) sd=max(sd,.62);','if(id==21.) sd=max(sd,.75);')
i=s.index('   vec3 lp=p; if(who==2){'); j=s.index('lit+=(br-.5)*.30'); s=s[:i]+'   vec3 lp=lean(p); if(id==21.) lit=max(lit,.42);'+s[j:]
r('||id==PANEL;','||id==PANEL||id==HAT;')
i=s.index('   if(id==SKIN){ vec3 q=lp-(wz'); j=s.index('   // mud and rain',i)
s=s[:i]+'''   if(tid==SKIN){ float mo=fbm(p*13.+7.); c=mix(c,sh*1.15,smoothstep(.56,.64,mo)*.38); c=mix(c,c*vec3(1.14,.93,.88),smoothstep(.52,.40,mo)*.5); c=mix(c,sh,smoothstep(.80,.84,n3(p*41.))*.45); }
   if(id==16.||id==30.){ c=mix(c,sh*1.1,smoothstep(.55,.66,fbm(p*9.+2.))*.45); }
   if(id==WOOD&&who!=9){ c*=.88+.20*n3(p*vec3(70.,9.,70.)); }
'''+s[j:]
r('   if(id==EMBER) c=mix(m,hi,smoothstep(.45,.6,br+lit*.3-.1));\n','')
i=s.index('   if(who>0){ vec3 Eb'); j=s.index('   float mud=',i); s=s[:i]+s[j:]
r('if(t>8.9) break;','if(t>9.6) break;'); r('(t-6.3)/2.4','(t-6.3)/(who==9?3.4:2.4)')
open('gob.gdshader','w').write(s)
m=open('main.gd').read()
if 'gob.gdshader' not in m:
    m=m.replace('	var base := {','	var figure := "gob.gdshader" if int(a[7]) > 2 else "sdf.gdshader"\n	var base := {').replace('_render(size, "sdf.gdshader"','_render(size, figure'); open('main.gd','w').write(m)
f=open('finish.gdshader').read()
if 'who==9' not in f:
    f=f.replace('who==2?1.5:.80','who==9?2.7:who==2?1.5:.80').replace('float x=mix(-.72,.80,h31(vec3(s,1.,2.)));','float x=mix(-.72,.80,h31(vec3(s,1.,2.)))*(who==9?3.3:1.);'); open('finish.gdshader','w').write(f)
