shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;
// The dirt path, with three colors of its own, and the dark floor under the grass.
#define OWN_LIGHT
#include "res://shaders/vivid.gdshaderinc"

uniform vec3 earth_a;
uniform vec3 earth_b;
uniform vec3 earth_c;
varying float bare;

void vertex() {
	world_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_at.xz;
	bare = into_grass(p) < 0.0 ? 1.0 : 0.0;
	tone = 0.0;  // Down between the blades.
	if (bare > 0.5) {
		tone = bumps(p * vec2(0.55, 0.8) + 20.0) * 0.8 + bumps(p * 2.2 + 5.0) * 0.2 > 0.56 ? 2.0 : 1.0;
		// A few clods.
		vec2 cell = p * vec2(2.2, 3.6);
		vec2 id = floor(cell);
		vec2 q = abs(fract(cell) - 0.5 + (hash(id + 2.0) - 0.5) * 0.35);
		if (q.x < 0.30 && q.y < 0.26 && hash(id) > 0.95) {
			tone = 0.0;
		}
	}
	tone_shaded = 0.0;
	ALBEDO = vec3(1.0);
	ROUGHNESS = 1.0;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float k = ATTENUATION > 0.5 ? tone : tone_shaded;
		DIFFUSE_LIGHT += bare > 0.5 ? pick(k, earth_a, earth_b, earth_c) : pick(k, tones_a, tones_b, tones_c);
	}
}
