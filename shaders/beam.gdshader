// Faint beams of sun between the trees, in two flat steps. COLOR's alpha is how bright.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

void fragment() {
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a > 0.045 ? 0.07 : (COLOR.a > 0.018 ? 0.035 : 0.0);
}
