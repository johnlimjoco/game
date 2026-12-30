// Leaves as dabs of a brush: rough-edged blobs that stay put on the crown, each in one tone all
// over. (They once turned to face the viewer, and whole trees seemed to turn as you walked by.)
// Most lie on the crown like shingles, each a shallow dish; the rest stand up out of it, and
// give the crown its ragged outline from any side. The mesh: VERTEX is the middle of a dab, NORMAL the way it faces on the crown,
// UV the way from its middle to this corner, UV2 its long axis (turn, tilt), COLOR its shade,
// with luck in the alpha: from 0.5 up for those that stand.
#include "res://shaders/look.gdshaderinc"

varying flat vec3 face;
varying flat vec3 hub;    // Where the dab asks whether the sun reaches it: once, for all of it.
varying flat float needles;
varying flat float luck;
varying vec3 spot;

void vertex() {
	vec3 mid = VERTEX;
	mat3 turned = mat3(MODEL_MATRIX);
	float size = length(turned[0]);
	face = normalize(NORMAL);
	vec3 axis = turned * vec3(cos(UV2.x) * cos(UV2.y), sin(UV2.y), sin(UV2.x) * cos(UV2.y));
	bool stands = COLOR.a > 0.5;
	luck = fract(COLOR.a * 2.0);
	vec3 tilt = fract(luck * vec3(17.3, 41.7, 89.1)) - 0.5;
	vec3 flat_way = stands ? normalize(cross(face, axis) + vec3(1e-4, 0.0, 0.0)) : normalize(face + tilt * 0.4);
	vec3 along = normalize(axis - flat_way * dot(axis, flat_way) + vec3(1e-4, 0.0, 0.0));
	VERTEX = mid + (along * UV.x + cross(flat_way, along) * UV.y - (stands ? vec3(0.0) : flat_way * length(UV) * 0.35)) * size;
	hub = mid + face * 1.6 * size;
	spot = VERTEX;
	needles = step(COLOR.r, COLOR.b);
}

void fragment() {
	bool casting = PROJECTION_MATRIX[3][3] > 0.5;  // The sun's own view, for shadows.
	if (!casting && in_the_way(spot)) {
		discard;
	}
	kind = needles > 0.5 ? PINE : LEAVES;
	lean = (luck - 0.5) * 0.24;  // One tone all over each dab.
	shaded = face.y + (luck - 0.5) * 0.5 > 0.62 ? 1.0 : 0.0;
	ALBEDO = vec3(1.0);
	EMISSION = tone_of(kind, shaded);
	NORMAL = normalize((VIEW_MATRIX * vec4(face, 0.0)).xyz);
	LIGHT_VERTEX = (VIEW_MATRIX * vec4(hub, 1.0)).xyz;
	ROUGHNESS = 1.0;
}
