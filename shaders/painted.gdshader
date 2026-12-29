// Characters painted from the concept art (see concepts/source).
shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "res://shaders/painted.gdshaderinc"

uniform sampler2D paint : source_color, filter_linear_mipmap;

void fragment() {
	vec4 c = texture(paint, UV);
	leaning = (c.a - 0.5) * 1.2;
	ALBEDO = FRONT_FACING ? c.rgb : c.rgb * 0.28;
	ROUGHNESS = 1.0;
	AO = 0.30;  // Little of the sky's light, so shadows keep their own color.
}
