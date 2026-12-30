shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled;
// The top of a block of grass: one flat light blanket, brushed only by the passing wind.
#include "res://shaders/vivid.gdshaderinc"

void vertex() {
	world_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (parted(world_at.xz)) {
		discard;
	}
	tone = blown(world_at.xz, TIME) ? 1.0 : 2.0;
	tone_shaded = 0.0;
	ALBEDO = vec3(1.0);
	ROUGHNESS = 1.0;
}
