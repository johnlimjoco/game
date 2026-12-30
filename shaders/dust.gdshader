// Dust thrown up from the ground: flat ragged blobs in three hard tones, like a dab of gouache.
shader_type spatial;
render_mode unshaded, depth_draw_opaque, cull_disabled, shadows_disabled;

uniform vec3 color : source_color = vec3(0.40, 0.375, 0.30);
varying flat float seed;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	seed = float(INSTANCE_ID % 97) * 7.3;
	// Face the camera, keeping the particle's size.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0].xyz), INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[1].xyz), INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float rough = noise(at * 3.0 + seed) - 0.5;
	if (length(at) + rough * 0.75 > 0.72) {
		discard;
	}
	float up = -at.y + at.x * 0.35 + rough * 1.1;
	ALBEDO = color * (up > 0.28 ? 1.16 : up > -0.22 ? 1.0 : 0.80);
}
