// Darkness that belongs to a place and not to the eye: whatever stands in it is dark, and the deeper
// into it you look the blacker it gets, from outside as much as from within.
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D map : filter_linear, repeat_disable;  // r: how dark it is there, g: height of the ground.
uniform vec2 corner;  // World x and z at the map's first pixel.
uniform vec2 extent;
uniform vec4 pools[12];  // Where light gets in: x, z, radius.
uniform float remains = 0.13;  // Share of the light left in the darkest spot,
uniform float murk = 0.085;  // and what each meter of darkness looked through takes.
uniform vec3 tint : source_color = vec3(0.010, 0.015, 0.017);

const int STEPS = 16;
const float REACH = 140.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float dark_at(vec3 p, float lid) {
	vec2 at = (p.xz - corner) / extent;
	if (any(lessThan(at, vec2(0.0))) || any(greaterThan(at, vec2(1.0)))) {
		return 0.0;
	}
	vec2 m = texture(map, at).rg;
	float up = p.y - m.g;
	return m.r * (1.0 - smoothstep(12.0, 26.0, up - lid)) * smoothstep(-6.0, -3.0, up);  // Only under the leaves.
}

void fragment() {
	vec2 uv = clamp(SCREEN_UV, vec2(0.0005), vec2(0.9995));
	vec4 v = INV_PROJECTION_MATRIX * vec4(uv * 2.0 - 1.0, texture(depth_tex, uv).r, 1.0);
	vec3 there = v.xyz / max(v.w, 1e-6);
	vec3 way = (INV_VIEW_MATRIX * vec4(normalize(there), 0.0)).xyz;
	float far = min(length(there), 5000.0);
	vec3 seen = CAMERA_POSITION_WORLD + way * far;

	float lit = 0.0;
	for (int i = 0; i < 12; i++) {
		if (pools[i].z > 0.0) {
			lit = max(lit, 1.0 - smoothstep(pools[i].z * 0.75, pools[i].z * 1.35, distance(seen.xz, pools[i].xy)));
		}
	}
	// Only what is near the ground: the leaves round the gap stay dark.
	lit *= 1.0 - smoothstep(3.0, 7.0, seen.y - texture(map, clamp((seen.xz - corner) / extent, vec2(0.0), vec2(1.0))).g);
	// From below, the leaves overhead are dark as well. From above they catch the daylight.
	vec2 here = clamp((CAMERA_POSITION_WORLD.xz - corner) / extent, vec2(0.0), vec2(1.0));
	float lid = 24.0 * (1.0 - smoothstep(10.0, 24.0, CAMERA_POSITION_WORLD.y - texture(map, here).g));
	float through = 0.0;
	float stride = min(far, REACH) / float(STEPS);
	for (int i = 0; i < STEPS; i++) {
		through += dark_at(CAMERA_POSITION_WORLD + way * stride * (float(i) + 0.5), lid) * stride;
	}
	float left = mix(1.0, remains, dark_at(seen, lid) * (1.0 - lit * 0.7));
	left *= exp(-through * murk * (1.0 - lit * 0.6));  // Pools of light carry further.
	ALBEDO = tint;
	ALPHA = 1.0 - left;
}
