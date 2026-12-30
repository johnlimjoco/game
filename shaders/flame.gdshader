// A flame on a card that faces the camera: three flat tones in ragged, licking shapes.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

#include "res://shaders/around.gdshaderinc"

const vec3 OUTER = vec3(0.638, 0.146, 0.037);  // sRGB b56a35, dark side of the fire,
const vec3 INNER = vec3(0.847, 0.332, 0.084);  // ee9c52,
const vec3 CORE = vec3(0.956, 0.701, 0.296);   // and fada94.
varying float own;  // So that no two burn in step.

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	own = hash(floor(at.xz * 3.0)) * 50.0;
	vec3 toward = CAMERA_POSITION_WORLD - at;
	vec3 side = normalize(vec3(toward.z, 0.0, -toward.x));
	vec3 size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), 1.0);
	// Upright, leaning back a little to be seen from above.
	vec3 rise = normalize(vec3(0.0, 1.0, 0.0) + normalize(vec3(-toward.x, 0.0, -toward.z)) * 0.5);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at + side * VERTEX.x * size.x + rise * VERTEX.y * size.y, 1.0);
}

void fragment() {
	float up = 1.0 - UV.y;
	float x = (UV.x - 0.5) * 2.0;
	float t = floor(TIME * 10.0) / 10.0 + own;  // A few drawings a second, like the rest of the brushwork.
	x += (bumps(vec2(own, up * 2.2 - t * 1.5)) - 0.5) * 1.1 * up;
	float ragged = (bumps(vec2(UV.x * 5.0 + own, up * 3.0 - t * 2.4)) - 0.5) * 0.5;
	float wide = 0.85 * sqrt(max(up + 0.04, 0.0)) * pow(max(1.0 - up, 0.0), 0.8) * 1.9;  // A drop shape.
	float inside = wide - abs(x) + ragged * (0.3 + up);
	if (inside < 0.08) {
		discard;
	}
	ALBEDO = inside > 0.62 - up * 0.1 ? CORE : (inside > 0.34 ? INNER : OUTER);
}
