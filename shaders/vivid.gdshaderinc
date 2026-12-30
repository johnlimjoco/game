// The flat look (scenes/flat.tscn): every object has exactly three colors, dark, middle and light,
// and the light only picks between them. Nothing is blended or tinted.
#include "res://shaders/around.gdshaderinc"
uniform vec3 tones_a;
uniform vec3 tones_b;
uniform vec3 tones_c;
varying float tone;  // 0, 1 or 2 where the sun reaches.
varying float tone_shaded;  // And where it doesn't.
uniform sampler2D lay : repeat_disable, filter_linear;  // r: meters into the tall grass, + 0.5 of 8.
uniform float lay_size = 128.0;
varying vec3 world_at;

vec3 pick(float k, vec3 dark, vec3 middle, vec3 light_one) {
	return k > 1.5 ? light_one : (k > 0.5 ? middle : dark);
}

float into_grass(vec2 p) {
	return (texture(lay, p / lay_size + 0.5).r - 0.5) * 8.0;
}

uniform vec3 steps_taken[10];  // Where the hunter is and just was, newest first.

// Grass closes up tight against the hunter, and leaves a short wake behind that tapers to a point.
bool parted(vec2 p) {
	for (int i = 0; i < 9; i++) {
		vec2 a = steps_taken[i].xz;
		vec2 b = steps_taken[i + 1].xz;
		vec2 along = b - a;
		float t = clamp(dot(p - a, along) / max(dot(along, along), 0.0001), 0.0, 1.0);
		if (distance(p, a + along * t) < 0.34 * (1.0 - (float(i) + t) / 9.0)) {
			return true;
		}
	}
	return false;
}

#ifndef OWN_LIGHT
void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += pick(ATTENUATION > 0.5 ? tone : tone_shaded, tones_a, tones_b, tones_c);
	}
}
#endif
