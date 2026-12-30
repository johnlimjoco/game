// Full-screen pass: dark outlines on silhouettes (depth edges) and
// soft highlights on creases (normal edges), drawn at pixel resolution.
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D normal_tex : hint_normal_roughness_texture, filter_nearest;
uniform float depth_threshold = 0.35;
// Grows the threshold with distance, so far ground seen at a grazing angle isn't outlined.
uniform float depth_scale = 0.05;
uniform float normal_threshold = 0.6;
// Outlines fade out with distance so far-off shapes melt into the fog.
uniform float fade_start = 10.0;
uniform float fade_end = 65.0;
uniform vec4 outline_color : source_color = vec4(0.035, 0.035, 0.06, 0.58);
uniform bool highlights = false;
uniform vec4 highlight_color : source_color = vec4(1.0, 0.95, 0.85, 0.09);

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float linear_depth(vec2 uv, mat4 inv_proj) {
	uv = clamp(uv, vec2(0.0005), vec2(0.9995));  // Nothing lies past the edge of the screen, or it gets inked.
	float d = texture(depth_tex, uv).r;
	vec4 v = inv_proj * vec4(uv * 2.0 - 1.0, d, 1.0);
	return -v.z / v.w;
}

vec3 view_normal(vec2 uv) {
	return normalize(texture(normal_tex, uv).xyz * 2.0 - 1.0);
}

void fragment() {
	vec2 px = 1.0 / VIEWPORT_SIZE;
	vec2 uv = SCREEN_UV;
	float d = linear_depth(uv, INV_PROJECTION_MATRIX);
	// Loose grass is too thin to outline: it would be nothing but outline.
	bool thin = texture(normal_tex, uv).a < 0.02;
	vec3 n = view_normal(uv);
	vec2 offs[4] = { vec2(px.x, 0.0), vec2(-px.x, 0.0), vec2(0.0, px.y), vec2(0.0, -px.y) };
	float depth_edge = 0.0;
	float normal_edge = 0.0;
	for (int i = 0; i < 4; i++) {
		// Only the nearer pixel of an edge gets the outline.
		// A surface that slopes away evenly, like flat ground seen at a low angle, isn't an edge:
		// what counts is how much further the depth jumps than it did on the opposite side.
		float jump = linear_depth(uv + offs[i], INV_PROJECTION_MATRIX) - d;
		float before = d - linear_depth(uv - offs[i], INV_PROJECTION_MATRIX);
		depth_edge = max(depth_edge, jump - max(before, 0.0));
		normal_edge += 1.0 - dot(n, view_normal(uv + offs[i]));
	}
	ALBEDO = vec3(0.0);
	ALPHA = 0.0;
	if (depth_edge > depth_threshold + d * depth_scale) {
		ALBEDO = outline_color.rgb;
		ALPHA = outline_color.a;
	} else if (highlights && normal_edge > normal_threshold) {
		ALBEDO = highlight_color.rgb;
		ALPHA = highlight_color.a;
	}
	ALPHA *= thin ? 0.0 : 1.0 - smoothstep(fade_start, fade_end, d);
}
