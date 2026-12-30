// Everything in the world that isn't a character, grass or a tree: the ground, rock, buildings
// and simple props. Big surfaces stay plain; only the borders between tones are brushed.
// Options, defined before including: GROUND (the mesh's colors say what covers it), THIN (cloth).
#include "res://shaders/look.gdshaderinc"

uniform vec4 tone : source_color = vec4(1.0);  // Times the mesh's own colors, if it has any.
uniform sampler2D strokes : filter_linear_mipmap, repeat_enable;
uniform bool still = true;       // Strokes stay put in the world; false for things that move.

varying vec3 spot;
varying vec3 face;
varying float skyward;

void vertex() {
	vec3 size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	spot = still ? (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz : VERTEX * size * 3.0;
	face = still ? normalize(MODEL_NORMAL_MATRIX * NORMAL) : NORMAL;
	skyward = normalize(MODEL_NORMAL_MATRIX * NORMAL).y;
}

// Blur is worked out from distance: the texture position jumps where a surface turns a corner.
// Never sharper than a dab: detail of a pixel or so flickers as the camera moves.
float dab(vec2 at, float tile, float pixel) {
	return textureLod(strokes, at / tile, max(log2(max(pixel * 256.0 / tile, 1.0)), 2.5)).r;
}

// Whether something covers the ground here, with a hard, ragged edge.
bool covers(float share, float ragged) {
	return share + ragged * 2.8 * share * (1.0 - share) > 0.5;
}

void fragment() {
	float away = length(VERTEX);
	vec3 a = abs(face);
	vec2 at = a.y > max(a.x, a.z) ? spot.xz : (a.x > a.z ? spot.zy : spot.xy);
	float pixel = away * 0.0036 / max(abs(dot(NORMAL, VIEW)), 0.2) * (still ? 1.0 : 3.0);
	float fine = dab(at * vec2(1.0, 0.62), 9.0, pixel) - 0.5;
	float broad = dab(at * vec2(0.8, 1.0), 46.0, pixel) - 0.5;
	float ragged = fine * 0.7 + broad * 0.7;
	lean = fine * 0.25 + broad * 0.30;
	shaded = skyward + lean > OPEN_FROM ? 1.0 : 0.0;
#ifdef GROUND
	kind = GRASS;
	kind = covers(COLOR.g, ragged) ? FLOOR : kind;
	kind = covers(COLOR.b, ragged) ? STONE : kind;
	kind = covers(UV.x, ragged) ? SNOW : kind;
	kind = covers(COLOR.a, ragged) ? EARTH : kind;
	if (kind == GRASS && !covers(COLOR.r, ragged)) {
		lean = -0.45;  // Worn short, as in the goblins' camps: a tone darker than the field around it.
	}
	if (kind == EARTH) {
		// Worn ground is light where it is dry, in broad patches.
		lean = bumps(spot.xz * vec2(0.55, 0.8) + 20.0) * 0.8 + bumps(spot.xz * 2.2 + 5.0) * 0.2 > 0.56 ? 0.0 : -0.45;
	}
	shaded = kind == EARTH && lean > -0.2 ? 1.0 : 0.0;  // Shade under trees is a tone of its own on the land.
#else
	kind = kind_like(COLOR.rgb * tone.rgb);
	lean = broad * 0.12;  // Built things have clean faces: no speckle, only a slow drift.
	shaded = skyward + lean > OPEN_FROM ? 1.0 : 0.0;
#endif
	ALBEDO = vec3(1.0);
	EMISSION = tone_of(kind, shaded);
	ROUGHNESS = 1.0;
#ifdef THIN
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
#endif
}
