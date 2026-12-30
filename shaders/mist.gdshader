// Mist between here and whatever is farther off, so that flat shapes still sit clearly in front of
// or behind each other. It starts well past the hunter, not at the camera: everything around them stays
// clean however far the camera is. Then it thickens quickly over a stretch, to part one hill's edge
// from the next, and slowly after that, so that the mountains still show.
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

#include "res://shaders/around.gdshaderinc"

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec3 color : source_color = vec3(0.7, 0.75, 0.75);
uniform float near_share = 0.34;  // How much the first stretch hides,
uniform float near_reach = 38.0;  // and about how many meters that is.
uniform float far_share = 0.42;   // How much more the far distance does.
uniform float far_reach = 420.0;
uniform float clear = 25.0;       // Meters past the hunter without any.

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	float depth = texture(depth_tex, SCREEN_UV).r;
	if (depth <= 0.0) {
		discard;  // The sky has its own haze.
	}
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float past = max(length(v.xyz / v.w) - min(distance(look_hunter, CAMERA_POSITION_WORLD), 22.0) - clear, 0.0);
	ALBEDO = color;
	ALPHA = near_share * (1.0 - exp(-past / near_reach)) + far_share * (1.0 - exp(-past / far_reach));
}
