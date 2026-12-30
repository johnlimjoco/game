// Trunks and limbs, and the dark heart of a crown behind its leaves: plain paint in flat tones,
// with ragged patches of moss along the tops of some limbs.
// The mesh's alpha is 1 for wood, less for the heart. UV.x says how much of the wood moss covers.
// Define MELTS before including to fade away right in front of the camera.
#include "res://shaders/painted.gdshaderinc"
#include "res://shaders/melt.gdshaderinc"

uniform float mute = 0.72;  // How much of the color's strength stays.
uniform vec3 moss : source_color;
uniform sampler2D strokes : filter_linear_mipmap, repeat_enable;
varying vec3 face;
varying vec3 spot;
varying flat vec3 paint;
varying flat vec3 green;

void vertex() {
	face = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	paint = COLOR.a > 0.9 ? mix(vec3(dot(COLOR.rgb, vec3(0.299, 0.587, 0.114))), COLOR.rgb, mute) : tree_green(COLOR.rgb, MODEL_MATRIX[3].xyz, mute);
	green = tree_green(moss, MODEL_MATRIX[3].xyz, mute);
}

void fragment() {
#ifdef MELTS
	if (melts(length(VERTEX), FRAGCOORD.xy)) {
		discard;
	}
#endif
	cloth = 2.0;
	skyward = open_to_sky(face);
	leaning = COLOR.a > 0.9 ? 0.0 : -0.7;  // The heart is always the deepest tone.
	// Never sharper than a clump: finer detail flickers as the camera moves.
	float away = length(VERTEX);
	float blur = max(log2(max(away * 0.0026 * 256.0 / 16.0, 1.0)), 2.5);
	vec3 a = abs(face);
	vec2 at = a.y > max(a.x, a.z) ? spot.xz : (a.x > a.z ? spot.zy : spot.xy);
	float ragged = textureLod(strokes, at / 16.0, blur).r - 0.5;
	// It lies along the backs of limbs; on upright wood there are only patches.
	float share = UV.x * 0.75 + 0.40 * face.y * smoothstep(0.0, 0.4, UV.x) + ragged * 0.75;
	float covered = UV.x > 1.5 ? 1.0 : smoothstep(0.49, 0.51, share) * step(0.01, UV.x);
	ALBEDO = mix(paint, green, covered);
	SPECULAR = 0.0;  // Or smooth surfaces mirror the sky along their rims.
	ROUGHNESS = COLOR.a > 0.9 ? 1.0 : 0.0;  // Ink around the wood only.
}
