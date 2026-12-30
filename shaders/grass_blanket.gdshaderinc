// The whole field as one surface at the height of the grass tops, with two clear levels: the
// tops, and the floor where it has been trodden down. Each sheet is drawn twice. The plain
// pass is just the tops, and skips every triangle near a trail or an edge. The CUT pass draws
// only those: there each pixel looks on down through the layer until it meets the standing
// stalks (the cross section) or the floor. That's the costly part, so it covers little.
// Include with TROD(p) defined; for the CUT pass also LOOKS (most steps taken down through
// the layer), and FINE where characters come close enough for the depth to matter.

#include "res://shaders/grass.gdshaderinc"

uniform float grid = 0.5;  // Size of this sheet's cells.
uniform float reach = 232.0;
uniform vec3 to_sun = vec3(0.4, 0.7, 0.6);

varying vec3 spot;
varying float height;
varying vec3 up;

void vertex() {
	vec2 p = VERTEX.xz;
	float far = distance(p, CAMERA_POSITION_WORLD.xz);
	height = tall * stands(p, far) * (1.0 - smoothstep(reach * 0.75, reach * 0.97, far)) + 0.02;
	up = ground_normal(p);
	VERTEX.y = ground_at(p) + height;
#ifdef CUT
	// Needed if any corner of the triangles around here is open, and any has grass.
	float open = 0.0;
	float grass = 0.0;
	for (int k = 0; k < 9; k++) {
		vec2 q = p + vec2(float(k % 3 - 1), float(k / 3 - 1)) * grid;
		float grows = cover_at(q).a;
		grass = max(grass, grows);
		open = max(open, max(1.0 - grows, TROD(q).z));
	}
	bool drawn = open > 0.01 && grass > 0.0;
#else
	bool drawn = max(1.0 - cover_at(p).a, TROD(p).z) <= 0.01;
#endif
	if (!drawn) {
		// Far underground, out of sight. Where only part of a triangle goes, what's left hangs
		// straight down behind the standing grass. (Not a number isn't safe: it can become 0.)
		VERTEX.y -= 500.0;
	}
	NORMAL = up;
	spot = VERTEX;
}

#ifdef CUT
float cut_here(vec2 p, float blur) {
	float grows = cover_at(p).a;
	// Footsteps make no difference where hardly anything grows.
	return cut_at(p, grows, grows > 0.06 ? TROD(p).z : 0.0, blur);
}
#endif

void fragment() {
	vec3 ray = normalize(spot - CAMERA_POSITION_WORLD);
	float away = distance(spot, CAMERA_POSITION_WORLD);
	float blur = max(0.0, log2(away * 0.12));
	vec3 n = normalize(up);
	vec4 c = cover_at(spot.xz);
	vec3 hit = spot;
	float shade;
	vec3 hue = vec3(1.0);

#ifdef CUT
	bool top = cut_here(spot.xz, blur) < 0.0;
#else
	const bool top = true;
#endif
	if (top) {
		// The tops: flat and bright, with small dark tips.
		// Pushed outward beside anyone passing, and sliding back as it closes.
		vec2 pushed = spot.xz;
#ifdef CUT
		pushed -= TROD(spot.xz).xy * 0.25;
#endif
		float s = texture(strokes, pushed / STROKE_TILE).r;
		float broad = texture(gusts, spot.xz / 31.0).r;
		shade = mix(0.16, 1.24, s) * mix(0.90, 1.10, broad) * mix(0.96, 1.12, gust_at(spot.xz));
		hue = mix(vec3(1.0, 0.90, 0.78), vec3(1.0), s);
	}
#ifdef CUT
	else {
		// How fast the ray sinks toward the ground, which slopes.
		float sink = -dot(ray, n) / n.y;
		float whole = height / max(sink, 0.02);
		// Then correct for the creases in the ground.
		for (int k = 0; k < 3; k++) {
			vec3 p = spot + ray * min(whole, 6.0);
			whole += (p.y - ground_at(p.xz) - 0.06) / max(sink, 0.02);
		}
		whole = max(whole, 0.001);
		// Long strides out in the open, short ones near an edge. Farther off, less care.
		float stride = 1.0 + away / 25.0;
		float before = 0.0;
		float t = 0.0;
		float cut = 0.0;
		bool wall = false;
		bool landed = false;
		for (int k = 0; k < LOOKS; k++) {
			before = t;
			t += (cut > 0.43 ? 0.6 : mix(0.05, 0.24, cut / 0.43)) * stride;
			landed = t >= whole;
			t = min(t, whole);
			cut = cut_here(spot.xz + ray.xz * t, blur);
			wall = cut < 0.0;
			if (wall || landed) {
				break;
			}
		}
		if (wall) {
			for (int k = 0; k < 3; k++) {
				float mid = (before + t) * 0.5;
				if (cut_here(spot.xz + ray.xz * mid, blur) < 0.0) { t = mid; } else { before = mid; }
			}
			hit = spot + ray * t;
			float level = 1.0 - t / whole;  // 1 at the tops, 0 at the roots.
			// Stalks: streaks that run straight up and down, because they ignore the height.
			float stalk = textureLod(strokes, hit.xz * 0.2, max(3.4, blur)).g;
			// Two flat tones and a bright lip, with hard, ragged edges, like the cloak.
			float lit = level + (stalk - 0.5) * 0.5;
			shade = lit > 0.86 ? 0.62 : (lit > 0.38 ? 0.44 : 0.30);
			hue = vec3(1.04, 0.90, 0.72);
		} else {
			if (!landed) {
				discard;
			}
			hit = spot + ray * whole;
			vec3 trod = TROD(hit.xz);
			if (trod.z < 0.08 || cut_at(hit.xz, cover_at(hit.xz).a, 0.0, blur) > 0.0) {
				discard;  // Bare ground beside the field, walked on or not.
			}
			float lying = textureLod(strokes, hit.xz / STROKE_TILE * 1.3 + 0.37, blur).g;
			shade = mix(0.26, 0.50, lying);  // In the shade between the stalks.
			hue = vec3(1.04, 0.92, 0.78);
			// The standing grass throws its shadow across the floor.
			vec2 slant = to_sun.xz / max(to_sun.y, 0.2) * height;
			float lit = 1.0;
			for (int k = 1; k <= 2; k++) {
				lit = min(lit, step(0.0, cut_here(hit.xz + slant * float(k) / 2.4, blur)));
			}
			shade *= mix(0.62, 1.0, lit);
		}
		c = cover_at(hit.xz);
		vec4 view = VIEW_MATRIX * vec4(hit, 1.0);
		LIGHT_VERTEX = view.xyz;
	}
#endif
#ifdef FINE
	vec4 clip = PROJECTION_MATRIX * VIEW_MATRIX * vec4(hit, 1.0);
	DEPTH = clip.z / clip.w;
#endif
	ALBEDO = c.rgb * hue * shade;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
#ifdef CUT
	ROUGHNESS = 0.0;  // No ink along the cut: it would be a mess of specks.
#else
	ROUGHNESS = 1.0;
#endif
}
