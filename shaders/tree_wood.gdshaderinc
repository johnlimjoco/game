// Trunks and limbs, and the dark heart of a crown behind its leaves: plain paint in flat tones,
// with ragged patches of moss along the tops of some limbs.
// The mesh's alpha is 1 for wood, less for the heart. UV.x says how much of the wood moss covers.
#include "res://shaders/look.gdshaderinc"

uniform sampler2D strokes : filter_linear_mipmap, repeat_enable;
varying vec3 face;
varying vec3 spot;
varying flat float needles;

void vertex() {
	face = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	needles = step(COLOR.r, COLOR.b);
}

void fragment() {
	bool casting = PROJECTION_MATRIX[3][3] > 0.5;
	if (!casting && in_the_way(spot)) {
		discard;
	}
	bool wood = COLOR.a > 0.9;
	// Never sharper than a clump: finer detail flickers as the camera moves.
	float blur = max(log2(max(length(VERTEX) * 0.0036 * 256.0 / 16.0, 1.0)), 2.5);
	vec3 a = abs(face);
	vec2 at = a.y > max(a.x, a.z) ? spot.xz : (a.x > a.z ? spot.zy : spot.xy);
	float ragged = textureLod(strokes, at / 16.0, blur).r - 0.5;
	// Moss lies along the backs of limbs; on upright wood there are only patches.
	float share = UV.x * 0.75 + 0.40 * face.y * smoothstep(0.0, 0.4, UV.x) + ragged * 0.75;
	bool moss = UV.x > 1.5 || (share > 0.5 && UV.x > 0.01);
	kind = !wood ? (needles > 0.5 ? PINE : LEAVES) : (moss ? BUSH : BARK);
	lean = wood ? ragged * 0.4 : -3.0;  // The heart is always the darkest tone.
	shaded = wood && face.y + ragged > OPEN_FROM ? 1.0 : 0.0;
	ALBEDO = vec3(1.0);
	EMISSION = tone_of(kind, FRONT_FACING ? shaded : 0.0);
	ROUGHNESS = 1.0;
}
