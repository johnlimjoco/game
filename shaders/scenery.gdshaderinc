// Everything in the world that isn't a character, grass or a tree: the ground, rock, buildings
// and simple props. Each thing has one flat color, lit in three flat tones with brushed edges,
// and a sparse darker and lighter shade in broad dabs so big surfaces don't look empty.
// Options, defined before including: GROUND (the mesh's colors say what covers it), THIN (cloth).

#include "res://shaders/painted.gdshaderinc"

uniform vec4 tone : source_color = vec4(1.0);  // Times the mesh's own colors, if it has any.
uniform sampler2D strokes : filter_linear_mipmap, repeat_enable;
uniform float mute = 0.72;       // How much of the color's strength stays.
uniform bool still = true;       // Strokes stay put in the world; false for things that move.
#ifdef GROUND
uniform vec3 gold : source_color;
uniform vec3 green : source_color;
uniform vec3 woods : source_color;
uniform vec3 rock : source_color;
uniform vec3 snow : source_color;
uniform vec3 dirt : source_color;
#endif

varying vec3 spot;
varying vec3 face;

void vertex() {
	vec3 size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	spot = still ? (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz : VERTEX * size * 3.0;
	face = still ? normalize(MODEL_NORMAL_MATRIX * NORMAL) : NORMAL;
	skyward = open_to_sky(normalize(MODEL_NORMAL_MATRIX * NORMAL));
}

// Blur is worked out from distance: the texture position jumps where a surface turns a corner.
// Never sharper than a dab: detail of a pixel or so flickers as the camera moves.
float dab(vec2 at, float tile, float pixel) {
	return textureLod(strokes, at / tile, max(log2(max(pixel * 256.0 / tile, 1.0)), 2.5)).r;
}

#ifdef GROUND
// Whether something covers the ground here, with a hard, ragged edge.
float covers(float share, float ragged) {
	return smoothstep(0.485, 0.515, share + ragged * 2.8 * share * (1.0 - share));
}
#endif

void fragment() {
	float away = length(VERTEX);
	vec3 a = abs(face);
	vec2 at = a.y > max(a.x, a.z) ? spot.xz : (a.x > a.z ? spot.zy : spot.xy);
	float pixel = away * 0.0026 / max(abs(dot(NORMAL, VIEW)), 0.2) * (still ? 1.0 : 3.0);
	float fine = dab(at * vec2(1.0, 0.62), 9.0, pixel) - 0.5;
	float broad = dab(at * vec2(0.8, 1.0), 46.0, pixel) - 0.5;
	float ragged = fine * 0.7 + broad * 0.7;

	vec3 c = COLOR.rgb * tone.rgb;
#ifdef GROUND
	c = mix(gold, green, covers(COLOR.r, ragged));
	c = mix(c, woods, covers(COLOR.g, ragged));
	c = mix(c, rock, covers(COLOR.b, ragged));
	c = mix(c, snow, covers(UV.x, ragged));
	c = mix(c, dirt, covers(COLOR.a, ragged));
#endif
	c = mix(vec3(dot(c, vec3(0.299, 0.587, 0.114))), c, mute);
	// A darker shade and a lighter one, each in a few broad dabs over the plain color.
	float dabs = fine * 0.7 + broad * 0.6;
	c *= 1.0 - 0.13 * smoothstep(0.13, 0.145, dabs) + 0.12 * smoothstep(0.13, 0.145, -dabs);
	cloth = 3.0;
	leaning = fine * 0.18 + broad * 0.22;
	ALBEDO = c;
	ROUGHNESS = 1.0;
#ifdef THIN
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
#endif
}
