shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled;
// Wood and rock: brushed along their length (UV.y).
#include "res://shaders/vivid.gdshaderinc"
uniform vec3 to_sun = vec3(0.0, 1.0, 0.0);
varying vec3 facing;

void vertex() {
	world_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	bool casting = PROJECTION_MATRIX[3][3] > 0.5;
	if (!casting && in_the_way(world_at)) {
		discard;
	}
	float up = dot(facing, to_sun) + (bumps(UV * vec2(9.0, 1.6)) - 0.5) * 0.7;
	tone = up > 0.55 ? 2.0 : (up > -0.05 ? 1.0 : 0.0);
	tone_shaded = up > 0.35 ? 1.0 : 0.0;
	ALBEDO = vec3(1.0);
	ROUGHNESS = 1.0;
}
