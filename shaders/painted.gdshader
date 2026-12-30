// Characters painted from the concept art (see concepts/source).
shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "res://shaders/painted.gdshaderinc"

uniform sampler2D paint : source_color, filter_linear_mipmap;
uniform bool has_fur = false;    // The paint marks fur: its alpha stays below 0.5 there.
uniform float hidden = 0.0;      // Fur only: 1 deep in the shade, where not even its edges catch the light.
uniform bool has_cloth = false;  // The paint marks cloth: its alpha stays below 0.35 there.

void vertex() {
	skyward = open_to_sky(normalize(MODEL_NORMAL_MATRIX * NORMAL));
}

void fragment() {
	vec4 c = texture(paint, UV);
	cloth = has_cloth && c.a < 0.35 ? 1.0 : 3.0;
	leaning = cloth < 2.0 ? (c.a - 0.15) * 4.0 : (has_cloth ? (c.a - 0.7) / 0.6 : c.a - 0.5) * 1.2;
	if (has_fur) {
		bool fur = c.a < 0.5;
		cloth = fur ? 5.0 : 3.0;
		unseen = hidden;
		c.rgb *= fur ? 1.0 : mix(1.0, 0.30, hidden);
		leaning = (fur ? (c.a - 0.04) / 0.38 - 0.5 : (c.a - 0.58) / 0.42 - 0.5) * 1.2;
	}
	ALBEDO = FRONT_FACING ? c.rgb : c.rgb * 0.28;
	ROUGHNESS = 1.0;
	AO = 0.30;  // Little of the sky's light, so shadows keep their own color.
	if (three) {
		leaning = clamp((dot(c.rgb, vec3(0.299, 0.587, 0.114)) - 0.10) * 1.6, -0.2, 0.35);
		ALBEDO = vec3(1.0);
		AO = 0.0;
	}
}
