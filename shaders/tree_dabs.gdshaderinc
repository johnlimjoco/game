// Leaves as dabs of a brush: rough-edged blobs that stay put on the crown, each in one tone all
// over. (They once turned to face the viewer, and whole trees seemed to turn as you walked by.)
// Most lie on the crown like shingles, each a shallow dish; the rest stand up out of it, and
// give the crown its ragged outline from any side. The mesh: VERTEX is the middle of a dab, NORMAL the way it faces on the crown,
// UV the way from its middle to this corner, UV2 its long axis (turn, tilt), COLOR its shade,
// with luck in the alpha: from 0.5 up for those that stand.
// Define MELTS before including to fade away right in front of the camera. High crowns do
// without: it costs, since hidden parts can't be skipped.
#include "res://shaders/painted.gdshaderinc"
#include "res://shaders/melt.gdshaderinc"

uniform float mute = 0.72;
uniform sampler2D marks : filter_linear_mipmap, repeat_enable;  // 0 on small dark leaf tips.
uniform float mark_tile = 9.0;

varying flat vec3 face;
varying flat vec3 hub;    // Where the dab asks whether the sun reaches it: once, for all of it.
varying flat vec3 shade;
varying flat float luck;
varying vec2 spot;        // Place on the dab, for the marks: they stay put whatever the view.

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
	spot = UV / mark_tile + vec2(luck * 7.3, luck * 3.1);
	shade = tree_green(COLOR.rgb, MODEL_MATRIX[3].xyz, mute);
}

void fragment() {
#ifdef MELTS
	if (melts(length(VERTEX), FRAGCOORD.xy)) {
		discard;
	}
#endif
	cloth = 2.0;
	skyward = open_to_sky(face);
	leaning = (luck - 0.5) * 0.1;
	// Dark tips on most dabs that face up, like the tops of the grass. The rest stay plain.
	float tip = smoothstep(0.35, 0.65, 1.0 - texture(marks, spot).r) * step(0.62, face.y + (luck - 0.5) * 0.5);
	ALBEDO = shade * (1.0 - 0.86 * tip);
	NORMAL = normalize((VIEW_MATRIX * vec4(face, 0.0)).xyz);
	LIGHT_VERTEX = (VIEW_MATRIX * vec4(hub, 1.0)).xyz;
	SPECULAR = 0.0;
	ROUGHNESS = 0.0;  // No ink around leaves.
}
