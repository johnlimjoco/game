// Plants on the forest floor, each in three flat tones with brushed edges: UV.x says how light
// a spot is, from the dark heart of the plant to its tips. Farther off, where single leaves would shimmer,
// the same three tones lie in plain bands by height (UV.y). They shrink away close to the camera, like
// the grass, instead of filling the view. COLOR's alpha is a bit of luck for each frond.
shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled;
#define OWN_LIGHT
#include "res://shaders/look.gdshaderinc"

uniform sampler2D strokes : filter_linear_mipmap, repeat_enable;
varying vec3 spot;
varying flat float luck;
varying flat float far;
varying flat vec3 face;
varying flat vec3 hub;
varying flat float sort;

void vertex() {
	vec3 stands = MODEL_MATRIX[3].xyz;
	VERTEX *= smoothstep(1.6, 4.2, distance(stands, CAMERA_POSITION_WORLD));
	face = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	hub = stands + vec3(0.0, 0.5, 0.0);  // The whole plant is in the sun, or none of it.
	sort = kind_like(COLOR.rgb);
	luck = COLOR.a - 0.5;
	far = smoothstep(6.0, 13.0, distance(stands, CAMERA_POSITION_WORLD));
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float up = mix(UV.x + luck * 0.30, UV.y * 1.05, far);
	up += (textureLod(strokes, (spot.xz + spot.y) / 3.0, 2.5 + far * 2.0).r - 0.5) * 0.45;
	kind = sort;
	lean = up > 0.70 ? 2.0 : (up > 0.35 ? 1.0 : 0.0);  // Each has all three wherever it stands in the sun,
	shaded = up > 0.55 ? 1.0 : 0.0;  // and two in the shade.
	ALBEDO = vec3(1.0);
	EMISSION = tone_of(kind, shaded);
	NORMAL = normalize((VIEW_MATRIX * vec4(face, 0.0)).xyz);
	LIGHT_VERTEX = (VIEW_MATRIX * vec4(hub, 1.0)).xyz;
	ROUGHNESS = 1.0;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL && ATTENUATION > 0.5 && lean > shaded) {
		DIFFUSE_LIGHT += tone_of(kind, lean) - tone_of(kind, shaded);
	}
}
