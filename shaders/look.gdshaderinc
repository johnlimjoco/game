// The one way everything is colored (see ART_STYLE.md): each kind of thing has exactly three flat
// tones, and light only picks between them. A fragment() using this chooses the kind, leaves the
// tone it has out of the sun, and ends with:
//     ALBEDO = vec3(1.0); EMISSION = tone_of(kind, shaded);
// The shader needs render_mode ambient_light_disabled, specular_disabled.
#include "res://shaders/around.gdshaderinc"
global uniform sampler2D look_tones : filter_nearest;  // Across: dark, middle, light. Down: kinds.

// The first of KINDS in scripts/core/look.gd.
const float GRASS = 0.0;
const float EARTH = 1.0;
const float LEAVES = 2.0;
const float PINE = 3.0;
const float BUSH = 4.0;
const float BARK = 5.0;
const float STONE = 6.0;
const float CLOTH = 7.0;
const float BODY = 8.0;
const float FUR = 9.0;
const float FLOOR = 10.0;
const float SNOW = 11.0;

varying float kind;
varying float shaded;  // The tone out of the sun: 0, 1 or 2.
varying float lean;    // Shifts where light turns to dark, for ragged edges and hollows.

const float LIGHT_FROM = 0.55;   // How squarely a surface has to face the sun to be light,
const float MIDDLE_FROM = -0.05;  // and to be no darker than the middle.
const float OPEN_FROM = 0.35;    // Out of the sun, what faces the sky at least this much is middle.

vec3 tone_of(float which, float k) {
	return texelFetch(look_tones, ivec2(int(k + 0.5), int(which + 0.5)), 0).rgb;
}

// How much of the open sky an upright shape sees. The side toward the sun gets a little more, so
// characters in the shade still turn from light to dark.
float open_to_sky(vec3 face) {
	return face.y * 0.85 + 0.45 * dot(face.xz, vec2(0.616, 0.788));
}

// The kind whose middle tone is closest to a color, in hue above all.
float kind_like(vec3 color) {
	const vec3 L = vec3(0.299, 0.587, 0.114);
	color = pow(color, vec3(1.0 / 2.2));
	float bright = dot(color, L);
	float best = 0.0;
	float least = 9.0;
	int kinds = textureSize(look_tones, 0).y;
	for (int i = 0; i < kinds; i++) {
		if (i == int(SNOW)) {
			continue;  // Only the mountain asks for it, or every pale thing would be snow.
		}
		vec3 c = pow(texelFetch(look_tones, ivec2(1, i), 0).rgb, vec3(1.0 / 2.2));
		float b = dot(c, L);
		vec3 hue = (color - bright) - (c - b);
		float off = dot(hue, hue) * 5.0 + (bright - b) * (bright - b);
		if (off < least) {
			least = off;
			best = float(i);
		}
	}
	return best;
}

#ifndef OWN_LIGHT
void light() {
	vec3 base = tone_of(kind, shaded);
	if (LIGHT_IS_DIRECTIONAL) {
		float facing = dot(NORMAL, LIGHT) + lean;
		float k = facing > LIGHT_FROM ? 2.0 : (facing > MIDDLE_FROM ? 1.0 : 0.0);
		if (ATTENUATION > 0.5 && k > shaded) {
			DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, tone_of(kind, k) - base);  // Lights never add up past the light tone.
		}
	} else {
		// A lamp lifts what is near it by one tone, and what is right by it to the light one, tinted by its glow.
		float bright = max(LIGHT_COLOR.r, max(LIGHT_COLOR.g, LIGHT_COLOR.b));
		float lit = ATTENUATION * smoothstep(-0.05, 0.25, dot(NORMAL, LIGHT)) * (1.0 + lean * 0.7);
		float k = min(shaded + (lit > 0.16 ? 2.0 : (lit > 0.033 ? 1.0 : 0.0)), 2.0);
		DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, (tone_of(kind, k) - base) * mix(vec3(1.0), LIGHT_COLOR / max(bright, 0.001), 0.6));
	}
}
#endif
