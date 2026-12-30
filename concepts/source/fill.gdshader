shader_type canvas_item; render_mode blend_disabled; uniform int who=9; uniform sampler2D color : filter_linear_mipmap; uniform sampler2D shade : filter_linear_mipmap;
void fragment(){ vec4 c=textureLod(color,UV,0.),b=textureLod(shade,UV,0.); for(int i=1;i<11&&c.a<.02;i++){ c=textureLod(color,UV,float(i)); b=textureLod(shade,UV,float(i)); }
 float a=b.r/max(b.a,.001); // The paint is stored at half strength, as the game's shaders expect.
 COLOR=vec4(c.rgb/max(c.a,.001)*.5,a); }
