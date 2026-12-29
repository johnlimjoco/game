shader_type canvas_item;
render_mode blend_disabled, unshaded;
#include "noise.gdshaderinc"
uniform sampler2D src : filter_linear; uniform sampler2D geo : filter_nearest; uniform vec2 res; uniform vec3 view; uniform int mode; uniform int who;
float ridge(float x,float s){ return n3(vec3(x*1.3,s,0.))*.55+n3(vec3(x*3.1,s,1.))*.26+n3(vec3(x*7.7,s,2.))*.12+n3(vec3(x*19.,s,3.))*.05; }
vec3 back(vec2 w,vec2 q,out float grd){
 float g=fbm(vec3(q*vec2(.008,.02),4.)), f=fbm(vec3(q*.05,2.)); grd=0.;
 if(mode==0){ vec3 c=vec3(.865,.850,.810)+(f-.5)*.035;
  float wash=smoothstep(1.05,.25,length((w-vec2(.05,1.05)+vec2(g-.5,f-.5)*.35)/vec2(.95,1.15))); c=mix(c,vec3(.60,.635,.650)*(.90+.25*g),wash*.62*smoothstep(.25,.6,g+.25*wash));
  return c; }
 vec3 sky=mix(vec3(.60,.635,.665),vec3(.285,.330,.395),smoothstep(.9,2.3,w.y+(g-.5)*.9)); vec3 c=sky*(.90+.22*g);
 for(int i=0;i<4;i++){ float k=float(i); float hgt=mix(1.85,.55,k/3.)+(ridge(w.x*(.6+k*.25)+k*7.3,k)-.5)*mix(1.5,.35,k/3.);
  if(i==0) hgt+=.55*exp(-pow((w.x-.55)*2.2,2.));
  float e=smoothstep(-.004,.004,hgt-w.y+(f-.5)*.02); vec3 mc=mix(vec3(.475,.520,.560),vec3(.205,.235,.240),k/3.);
  float face=ridge(w.x*5.+w.y*3.,k+20.); mc*=.90+.22*smoothstep(.48,.54,face+(f-.5)*.2); mc=mix(mc,vec3(.57,.61,.64),smoothstep(.05,.75,hgt-w.y)*.72*(1.-k*.12)); c=mix(c,mc,e); }
 float gy=.13+(ridge(w.x*2.,40.)-.5)*.10; float e=smoothstep(-.004,.004,gy-w.y); vec3 gc=mix(vec3(.300,.315,.265),vec3(.165,.170,.165),smoothstep(.1,-.25,w.y))*(.80+.45*fbm(vec3(q*vec2(.012,.05),6.))); c=mix(c,gc,e); grd=e;
 return c; }
void fragment(){
 vec2 px=1./res; float S=res.y/1600.; vec2 q=UV*res/S; vec2 w=(UV-.5)*vec2(res.x/res.y,-1.)*view.z+view.xy;
 float grd; vec3 c=back(w,q,grd);
 // shadow on the ground
 vec2 gs=(w-vec2(.22,.03))/vec2(who==9?2.7:who==2?1.5:.80,.085); float gsd=1.-smoothstep(.55,1.05,length(gs)+(fbm(vec3(q*.03,8.))-.5)*.5);
 c=mix(c,mode==0?vec3(.42,.43,.44):vec3(.10,.115,.125),gsd*.72);
 // the figure
 vec4 f=texture(src,UV); float A=smoothstep(.35,.65,f.a); vec3 fc=f.rgb/max(f.a,.01);
 // ink: thicker outside, broken inside, drawn by a hand that wobbles
 vec2 wob=(vec2(fbm(vec3(q*.02,11.)),fbm(vec3(q*.02,17.)))-.5)*5.*S; vec2 u=UV+wob*px;
 vec4 g0=texture(geo,u); float out_=0.,in_=0.; float press=.5+1.1*fbm(vec3(q*.012,21.));
 for(int i=0;i<12;i++){ float a=float(i)*.5236; vec2 d=vec2(cos(a),sin(a));
  vec4 g1=texture(geo,u+d*px*S*2.4*press); out_=max(out_,abs(step(.5,g0.a)-step(.5,g1.a)));
  vec4 g2=texture(geo,u+d*px*S*1.5*press); if(g0.a>.5&&g2.a>.5){ in_=max(in_,max(step(.015,abs(g0.r-g2.r)),smoothstep(.022,.038,abs(g0.g-g2.g)))); } }
 float dry=smoothstep(.22,.42,fbm(vec3(q*vec2(.10,.10),31.)));
 c=mix(c,fc,A);
 c=mix(c,c*.30+vec3(.02,.018,.025),in_*A*dry*.78);
 c=mix(c,vec3(.085,.075,.085),out_*(.55+.45*dry));
 // grass brushed over the feet
 for(int k=0;k<46;k++){ float s=float(k); float x=mix(-.72,.80,h31(vec3(s,1.,2.)))*(who==9?3.3:1.); float y0=-.045+.07*h31(vec3(s,5.,2.)); if(mode==0&&abs(x)>.62) continue; float len=.035+.075*h31(vec3(s,3.,7.)); float bend=(h31(vec3(s,8.,4.))-.5)*.07;
  float v=(w.y-y0)/len; if(v>0.&&v<1.){ float d=abs(w.x-x-bend*v*v)-.0055*(1.-v); c=mix(c,mix(vec3(.20,.22,.175),vec3(.40,.42,.31),h31(vec3(s,2.,9.))*v),(1.-smoothstep(-.001,.0015,d))*.9); } }
 if(mode==1){ // rain: long, thin, slanted
  for(int l=0;l<3;l++){ float k=float(l); vec2 r=vec2(w.x+w.y*.16,w.y)*vec2(34.+k*16.,1.5+k*.5); r.y+=h31(vec3(floor(r.x),k,1.))*9.; float on=step(.80,h31(vec3(floor(r),k+3.))); float fx=abs(fract(r.x)-.5), fy=fract(r.y); c=mix(c,vec3(.74,.79,.83),on*(1.-smoothstep(.02,.07+.02*k,fx))*smoothstep(0.,.2,fy)*smoothstep(.75,.4,fy)*(.34-.07*k)); }
  c=mix(c,vec3(.52,.56,.59),smoothstep(.45,-.1,w.y)*.16);
 }
 { float gy=dot(c,vec3(.3,.59,.11)); c=mix(vec3(gy)*vec3(.98,1.,1.03),c,mode==1?.80:.86); }
 // thick paint and paper tooth
 float st=fbm(vec3(q*vec2(.05,.16)+fbm(vec3(q*.01,3.))*6.,5.)); float tooth=n3(vec3(q*.42,3.))*.6+n3(vec3(q*.9,5.))*.4;
 c*=.955+.09*st; c+=(tooth-.5)*.035;
 if(mode==1) c*=1.-.28*smoothstep(.55,1.05,length((UV-vec2(.5,.45))*vec2(1.1,1.15)));
 COLOR=vec4(clamp(c,0.,1.),1.); }
