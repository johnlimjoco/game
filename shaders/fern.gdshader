// Plants on the forest floor, each in three flat tones with brushed edges: UV.x says how light
// a spot is, from the dark heart of the plant to its tips. Farther off, where single leaves would shimmer,
// the same three tones lie in plain bands by height (UV.y). They shrink away close to the camera, like
// the grass, instead of filling the view. COLOR's alpha is a bit of luck for each frond.
shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "res://shaders/painted.gdshaderinc"
#include "res://shaders/melt.gdshaderinc"

uniform float mute = 0.72;
uniform sampler2D strokes : filter_linear_mipmap, repeat_enable;
varying vec3 spot;
varying flat float luck;
varying flat float far;
varying flat vec3 face;
varying flat vec3 hub;
varying flat vec3 shade;

void vertex() {
	vec3 stands = MODEL_MATRIX[3].xyz;
	VERTEX *= smoothstep(1.6, 4.2, distance(stands, CAMERA_POSITION_WORLD));
	face = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	hub = stands + vec3(0.0, 0.5, 0.0);  // The whole plant is in the sun, or none of it.
	shade = tree_green(COLOR.rgb, stands, mute);
	luck = COLOR.a - 0.5;
	far = smoothstep(6.0, 13.0, distance(stands, CAMERA_POSITION_WORLD));
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	cloth = 4.0;
	leaning = mix(UV.x + luck * 0.30, UV.y * 1.05, far);
	leaning += (textureLod(strokes, (spot.xz + spot.y) / 3.0, 2.5 + far * 2.0).r - 0.5) * 0.45;
	skyward = face.y;
	ALBEDO = shade;
	NORMAL = normalize((VIEW_MATRIX * vec4(face, 0.0)).xyz);
	LIGHT_VERTEX = (VIEW_MATRIX * vec4(hub, 1.0)).xyz;
	SPECULAR = 0.0;
	ROUGHNESS = 0.0;  // No ink: fronds are too small for outlines.
}
