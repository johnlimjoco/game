// Icy mist. Used twice: as a faint haze lying on the ground (UV is the place in meters), and for
// the wisps drifting through it (`wisp`: billboards, each with its own seed, angle, size and
// strength in INSTANCE_CUSTOM). Nothing in it has an edge: it thins out to nothing all round.
shader_type spatial;
render_mode specular_disabled, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
uniform bool wisp = false;
uniform vec2 ahead = vec2(0.0, -1.0);
uniform float reach = 6.5;
uniform float swept = -9.0; // How far round the swing has come: radians right of straight ahead.
uniform float strength = 1.0; // Falls to 0 as it clears.
uniform float age = 0.0;
varying vec4 own;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float cloud(vec2 p) {
	return noise(p) * 0.55 + noise(p * 2.1 + 5.0) * 0.30 + noise(p * 4.3 + 11.0) * 0.15;
}

void vertex() {
	if (wisp) {
		own = INSTANCE_CUSTOM;
		float turn = own.x * 6.283;
		vec2 right = vec2(-ahead.y, ahead.x);
		vec2 along = right * cos(own.y) - ahead * sin(own.y); // The way the staff was going as it passed.
		vec2 pushed = along * 0.9 * (1.0 - exp(-age * 2.2)) + vec2(cos(turn), sin(turn)) * 0.16 * age;
		vec3 drift = vec3(pushed.x, 0.0, pushed.y);
		drift.y = 0.05 * age + 0.05 * sin(age * 1.1 + turn);
		float size = own.z * (0.75 + 0.25 * smoothstep(0.0, 1.5, age));
		VERTEX *= vec3(size, size * 0.42, 1.0);
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3] + vec4(drift, 0.0));
	}
}

void fragment() {
	float a;
	if (wisp) {
		vec2 p = UV * 2.0 - 1.0;
		float body = smoothstep(1.0, 0.0, length(p));
		float n = cloud(UV * vec2(2.6, 1.5) + own.x * 40.0 + vec2(age * 0.22, -age * 0.08));
		a = body * smoothstep(0.22, 0.75, n) * own.w * smoothstep(own.y - 0.3, own.y + 0.35, swept);
	} else {
		float n = cloud(UV * 0.75 + vec2(age * 0.25, age * 0.11));
		float far = length(UV) + (n - 0.5) * 2.4; // Ragged, so not even the fading follows a circle.
		float before = dot(UV, ahead) + (n - 0.5) * 1.2;
		a = 0.26 * smoothstep(reach, reach * 0.35, far) * smoothstep(-0.2, 2.2, before) * smoothstep(0.15, 0.8, n);
		float angle = atan(dot(UV, vec2(-ahead.y, ahead.x)), dot(UV, ahead)) + (n - 0.5) * 0.4;
		a *= smoothstep(angle - 0.3, angle + 0.35, swept);
		// Gone before the sheet it is drawn on ends.
		a *= smoothstep(reach, reach * 0.65, length(UV)) * smoothstep(0.0, 1.6, dot(UV, ahead));
	}
	// Melt into whatever stands in it instead of cutting across.
	float depth = textureLod(depth_texture, SCREEN_UV, 0.0).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float room = VERTEX.z - behind.z / behind.w;
	a *= wisp ? clamp(room / 0.45, 0.0, 1.0) : 1.0;
	a *= smoothstep(0.6, 2.0, -VERTEX.z);
	ALBEDO = vec3(0.64, 0.86, 1.0);
	EMISSION = vec3(0.03, 0.07, 0.11);
	ROUGHNESS = 1.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ALPHA = a * strength;
}
