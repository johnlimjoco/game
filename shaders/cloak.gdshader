// The hunter's cloak: a fine mesh laid smoothly over a coarse sheet of simulated points,
// with folds that deepen toward the hem. Lit like the rest of the character.
shader_type spatial;
render_mode cull_disabled, specular_disabled;

const int COLS = 15;
const int ROWS = 14;
uniform vec3 points[210];
uniform vec4 tint : source_color = vec4(0.0); // Flash when hurt: color, and how much of it.
uniform sampler2D paint : source_color, filter_linear_mipmap;
#include "res://shaders/painted.gdshaderinc"

vec4 spline(float t) {
	float t2 = t * t, t3 = t2 * t;
	return 0.5 * vec4(-t3 + 2.0 * t2 - t, 3.0 * t3 - 5.0 * t2 + 2.0, -3.0 * t3 + 4.0 * t2 + t, t3 - t2);
}

vec3 sheet(vec2 uv) {
	vec2 at = clamp(uv, vec2(0.0), vec2(1.0)) * vec2(float(COLS - 1), float(ROWS - 1));
	ivec2 cell = min(ivec2(at), ivec2(COLS - 2, ROWS - 2));
	vec4 wx = spline(at.x - float(cell.x));
	vec4 wy = spline(at.y - float(cell.y));
	vec3 sum = vec3(0.0);
	for (int r = 0; r < 4; r++) {
		for (int c = 0; c < 4; c++) {
			ivec2 k = clamp(cell + ivec2(c - 1, r - 1), ivec2(0), ivec2(COLS - 1, ROWS - 1));
			sum += points[k.y * COLS + k.x] * wx[c] * wy[r];
		}
	}
	return sum;
}

float fold(vec2 uv) {
	float a = (uv.x - 0.5) * 3.8;
	return (0.002 + 0.030 * smoothstep(0.18, 0.95, uv.y)) * (sin(a * 9.0 + 1.1 * sin(uv.y * 3.0 + 1.0)) + 0.45 * sin(a * 19.0 - uv.y * 4.0));
}

void vertex() {
	float e = 0.012;
	vec3 p = sheet(UV);
	vec3 across = sheet(UV + vec2(e, 0.0)) - sheet(UV - vec2(e, 0.0));
	vec3 down = sheet(UV + vec2(0.0, e)) - sheet(UV - vec2(0.0, e));
	vec3 n = normalize(cross(across, down) + vec3(0.0, 1e-6, 0.0));
	float du = fold(UV + vec2(e, 0.0)) - fold(UV - vec2(e, 0.0));
	float dv = fold(UV + vec2(0.0, e)) - fold(UV - vec2(0.0, e));
	VERTEX = p + n * fold(UV);
	NORMAL = normalize(cross(across + n * du, down + n * dv) + vec3(0.0, 1e-6, 0.0));
}

void fragment() {
	vec4 c = texture(paint, UV);
	cloth = 1.0;
	skyward = open_to_sky((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	// In the shade the broad folds carry the tones: dark in the valleys, light along the ridges.
	float ridge = sin((UV.x - 0.5) * 34.2 + 1.1 * sin(UV.y * 3.0 + 1.0)) * (FRONT_FACING ? 1.0 : -1.0);
	skyward = skyward * 0.6 + ridge * 0.42 * smoothstep(0.05, 0.55, UV.y);
	leaning = (c.a - 0.15) * 4.0 - (FRONT_FACING ? 0.0 : 0.25);
	ALBEDO = mix(FRONT_FACING ? c.rgb : c.rgb * 0.45, vec3(0.0), tint.a);
	EMISSION = tint.rgb * tint.a;
	ROUGHNESS = 1.0;
	AO = 0.30;
	if (three) {
		skyward = open_to_sky((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		ALBEDO = vec3(1.0 - tint.a);
		AO = 0.0;
	}
}
