// Breath in cold air: a soft, thin puff.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float gloom = 0.0;  // In the dark it hardly shows.

void vertex() {
	// Face the camera, keeping the particle's size.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0].xyz), INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[1].xyz), INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	ALBEDO = vec3(0.62, 0.68, 0.74) * mix(1.0, 0.16, gloom);
	ALPHA = COLOR.a * 0.22 * pow(max(1.0 - length(UV - 0.5) * 2.0, 0.0), 1.4);
}
