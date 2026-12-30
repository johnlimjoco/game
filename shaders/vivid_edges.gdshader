// Finds where one thing stands in front of another, for the last pass to draw as a hairline. A line
// drawn here could be no thinner than one of the big pixels, so nothing is drawn: the finding is
// hidden in the picture, in the last bits of red (an edge on this pixel's left) and of green (one
// along its top), which no eye can see: odd means an edge, and the next bit that this pixel is the
// nearer of the two. vivid_finish reads it back.
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform float depth_threshold = 0.35;
uniform float depth_scale = 0.05;  // Far ground seen at a low angle isn't an edge.
uniform float furthest = 45.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float away(vec2 uv, mat4 inv_proj) {
	uv = clamp(uv, vec2(0.0005), vec2(0.9995));
	vec4 v = inv_proj * vec4(uv * 2.0 - 1.0, texture(depth_tex, uv).r, 1.0);
	return -v.z / v.w;
}

// Whether the depth jumps between this pixel and the one a step before it, by more than it was
// already changing on the nearer side. 0 if not, 1 if the one before is nearer, 3 if this one is.
float edge(vec2 uv, vec2 step_, mat4 inv_proj) {
	float here = away(uv, inv_proj);
	float before = away(uv - step_, inv_proj);
	float near = min(here, before);
	float beyond = here < before ? away(uv + step_, inv_proj) : away(uv - 2.0 * step_, inv_proj);
	float jump = abs(here - before) - max(near - beyond, 0.0);
	return jump > depth_threshold + near * depth_scale && near < furthest ? (here < before ? 3.0 : 1.0) : 0.0;
}

float hide(float linear, float bits) {
	float c = linear <= 0.0031308 ? linear * 12.92 : 1.055 * pow(linear, 1.0 / 2.4) - 0.055;
	float whole = floor(clamp(c, 0.0, 1.0) * 255.0 + 0.5);
	float every = bits > 0.5 ? 4.0 : 2.0;
	c = clamp(bits + every * round((whole - bits) / every), 0.0, 255.0) / 255.0;
	return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4);
}

void fragment() {
	vec2 px = 1.0 / VIEWPORT_SIZE;
	vec3 c = textureLod(screen_tex, SCREEN_UV, 0.0).rgb;
	c.r = hide(c.r, edge(SCREEN_UV, vec2(px.x, 0.0), INV_PROJECTION_MATRIX));
	c.g = hide(c.g, edge(SCREEN_UV, vec2(0.0, px.y), INV_PROJECTION_MATRIX));
	ALBEDO = c;
}
