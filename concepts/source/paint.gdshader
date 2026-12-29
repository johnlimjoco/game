shader_type canvas_item;
render_mode blend_disabled, unshaded;
#include "noise.gdshaderinc"
uniform sampler2D src : filter_linear; uniform sampler2D geo : filter_nearest; uniform vec2 res;
void fragment(){ // each dab takes the calmest of eight wedges around it: flat paint with crisp borders
 vec2 px=1./res; float R=res.y/360.; vec4 best=vec4(0.); float sw=0.;
 vec2 w=vec2(fbm(vec3(UV*res*.03,1.)),fbm(vec3(UV*res*.03,9.)))-.5; vec2 at=UV+w*px*R*1.5;
 for(int s=0;s<8;s++){ vec4 m=vec4(0.); vec3 v=vec3(0.); float n=0.;
  for(int i=1;i<=5;i++) for(int j=-2;j<=2;j++){ float a=(float(s)+float(j)*.22)*.7853982; vec4 c=texture(src,at+vec2(cos(a),sin(a))*px*R*float(i)/5.); m+=c; v+=c.rgb*c.rgb; n+=1.; }
  m/=n; v=abs(v/n-m.rgb*m.rgb); float q=1./(1e-5+pow((v.r+v.g+v.b)*900.,4.)+.0001); best+=m*q; sw+=q; }
 COLOR=best/sw; }
