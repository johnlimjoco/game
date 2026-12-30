// Shared by the passes of the grass blanket, so they always agree on
// how tall the grass is, where it has been trodden down and how the wind is blowing.

uniform sampler2D ground_h : filter_nearest, repeat_disable;    // Ground height at each terrain corner.
uniform sampler2D cover : source_color, filter_linear, repeat_disable;  // Ground color; alpha is how tall grass grows.
uniform sampler2D trodden : filter_nearest, repeat_enable;      // Push direction, strength, moment.
uniform sampler2D gusts : filter_linear, repeat_enable;
uniform vec2 origin;
uniform float cell = 4.0;
uniform float tall = 0.55;
uniform float now = 0.0;
uniform vec2 center;         // Middle of the detailed area.
uniform vec2 tread_center;   // Middle of the area that remembers footsteps.
uniform float tread_span = 40.0;
uniform float hold = 0.05;   // Seconds parted grass stays open, then takes to close again.
uniform float recover = 1.1;
uniform vec2 wind = vec2(0.8, 0.6);

// Exactly the terrain's triangles, including which way each square is split.
float ground_at(vec2 p) {
	vec2 f = (p - origin) / cell;
	ivec2 i = clamp(ivec2(floor(f)), ivec2(0), textureSize(ground_h, 0) - 2);
	f = clamp(f - vec2(i), 0.0, 1.0);
	float a = texelFetch(ground_h, i, 0).r;
	float b = texelFetch(ground_h, i + ivec2(1, 0), 0).r;
	float d = texelFetch(ground_h, i + ivec2(0, 1), 0).r;
	float e = texelFetch(ground_h, i + ivec2(1, 1), 0).r;
	if ((i.x + i.y) % 2 == 0) {
		return f.x + f.y < 1.0 ? a + (b - a) * f.x + (d - a) * f.y : e + (d - e) * (1.0 - f.x) + (b - e) * (1.0 - f.y);
	}
	return f.x > f.y ? a + (b - a) * f.x + (e - b) * f.y : a + (d - a) * f.y + (e - d) * f.x;
}

vec3 ground_normal(vec2 p) {
	const float R = 2.0;
	return normalize(vec3(ground_at(p - vec2(R, 0.0)) - ground_at(p + vec2(R, 0.0)), R * 2.0,
		ground_at(p - vec2(0.0, R)) - ground_at(p + vec2(0.0, R))));
}

vec4 cover_at(vec2 p) {
	vec4 c = textureLod(cover, ((p - origin) / cell + 0.5) / vec2(textureSize(cover, 0)), 0.0);
	// The map is coarse: tighten the edge of the field to a meter or so, for a clean cut.
	c.a = smoothstep(0.32, 0.68, c.a);
	return c;
}

vec3 _step_at(ivec2 i) {
	int n = textureSize(trodden, 0).x;
	vec4 s = texelFetch(trodden, ((i % n) + n) % n, 0);
	float age = now - s.a;
	float up = clamp((age - hold) / recover, 0.0, 1.0);
	return vec3(s.xy, 1.0) * s.b * (1.0 - up);
}

// xy: which way the grass is pushed, z: how flat it is, 0 to 1.
// Blended by hand, because moments in time can't be averaged.
vec3 trodden_at(vec2 p) {
	vec2 off = abs(p - tread_center);
	float inside = 1.0 - smoothstep(tread_span * 0.42, tread_span * 0.48, max(off.x, off.y));
	if (inside <= 0.0) {
		return vec3(0.0);
	}
	vec2 f = p / tread_span * float(textureSize(trodden, 0).x) - 0.5;
	ivec2 i = ivec2(floor(f));
	f -= vec2(i);
	return inside * mix(mix(_step_at(i), _step_at(i + ivec2(1, 0)), f.x),
		mix(_step_at(i + ivec2(0, 1)), _step_at(i + ivec2(1, 1)), f.x), f.y);
}

// Broad waves rolling over the field, 0 to 1.
float gust_at(vec2 p) {
	return smoothstep(0.35, 0.75, textureLod(gusts, p / 72.0 - wind * now * 0.055, 0.0).r);
}

uniform sampler2D strokes : filter_linear_mipmap_anisotropic, repeat_enable;  // r: the tops, g: ragged clumps.
const float STROKE_TILE = 8.0;

// Above 0 where the grass is cut away, below 0 where it stands. The edge
// goes around whole clumps, not blades: detail of a pixel or so flickers as the camera moves.
float cut_at(vec2 p, float grows, float trod, float blur) {
	float open = max(trod, 1.0 - grows);
	if (open < 0.06) {
		return -0.44;  // Deep in the field: no need to work out the edge.
	}
	if (open > 0.94) {
		return 0.44;  // Nor in the middle of a trail.
	}
	float clump = textureLod(strokes, p / STROKE_TILE, max(blur, 4.0)).g;
	float bite = textureLod(gusts, p / 4.5, 1.5).r;  // Bigger bites out of the edge.
	return open + clamp((clump - 0.5) * 0.55 + (bite - 0.5) * 0.55, -0.42, 0.42) - 0.5;
}

uniform vec4 dips[12];  // Small monsters, who'd vanish in full-height grass: x, z, how far around, how much.
uniform int dip_count = 0;

// Share of its full height the grass stands at: shorter toward the camera, so grass on a rise
// never hides the hunter, and in a soft bowl around small monsters.
float stands(vec2 p, float far) {
	float share = smoothstep(0.5, 6.5, far);
	for (int k = 0; k < dip_count; k++) {
		share = min(share, 1.0 - dips[k].w * (1.0 - smoothstep(0.35, 1.0, distance(p, dips[k].xy) / dips[k].z)));
	}
	return share;
}
