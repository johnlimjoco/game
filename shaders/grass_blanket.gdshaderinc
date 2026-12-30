// The whole field as one surface at the height of the grass tops, with two clear levels: the
// tops, and the floor where it has been trodden down. Each sheet is drawn twice. The plain
// pass is just the tops, and skips every triangle near a trail or an edge. The CUT pass draws
// only those: there each pixel looks on down through the layer until it meets the standing
// stalks (the cross section) or the floor. That's the costly part, so it covers little.
// Include with TROD(p) defined; for the CUT pass also LOOKS (most steps taken down through
// the layer), and FINE where characters come close enough for the depth to matter.

#define OWN_LIGHT
#include "res://shaders/look.gdshaderinc"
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
	vec3 hit = spot;
	lean = 0.0;

#ifdef CUT
	bool top = cut_here(spot.xz, blur) < 0.0;
#else
	const bool top = true;
#endif
	if (top) {
		// Calm grass is one plain color. Only the wind passes over it.
		lean = blown(spot.xz, TIME) ? 1.0 : 2.0;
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
			// A solid cut side, one flat tone toward the sun and one away from it, with the light
			// top draped raggedly over its upper edge.
			float clump = textureLod(strokes, hit.xz * 0.2, max(3.4, blur)).g - 0.5;
			vec2 q = hit.xz;
			const float R = 0.7;  // The way the edge runs, not every nick in it.
			vec2 out_way = vec2(cut_here(q + vec2(R, 0.0), 6.0) - cut_here(q - vec2(R, 0.0), 6.0),
					cut_here(q + vec2(0.0, R), 6.0) - cut_here(q - vec2(0.0, R), 6.0));
			float sunward = dot(out_way, normalize(to_sun.xz)) / max(length(out_way), 0.001);
			lean = level + clump * 0.45 > 0.78 ? 2.0 : (sunward + clump * 0.2 > 0.0 ? 1.0 : 0.0);
		} else {
			if (!landed) {
				discard;
			}
			hit = spot + ray * whole;
			vec3 trod = TROD(hit.xz);
			if (trod.z < 0.08 || cut_at(hit.xz, cover_at(hit.xz).a, 0.0, blur) > 0.0) {
				discard;  // Bare ground beside the field, walked on or not.
			}
			lean = 0.0;  // In the shade between the blades.
		}
	}
	LIGHT_VERTEX = (VIEW_MATRIX * vec4(hit, 1.0)).xyz;
#endif
#ifdef FINE
	// Worked out from the surface's own depth and rounded, so that it comes out the very same in the
	// depth pass and in this one. Where the last digits differ, nothing is drawn: black specks.
	float farther = 1.0 + round(distance(hit, spot) / away * 4096.0) / 4096.0;
	DEPTH = (FRAGCOORD.z + PROJECTION_MATRIX[2][2]) / farther - PROJECTION_MATRIX[2][2];
#endif
	kind = GRASS;
	shaded = 0.0;
	ALBEDO = vec3(1.0);
	EMISSION = tone_of(kind, 0.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ROUGHNESS = 1.0;
}

void light() {
	vec3 base = tone_of(kind, 0.0);
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, ATTENUATION > 0.5 ? tone_of(kind, lean) - base : vec3(0.0));
	} else if (ATTENUATION > 0.05) {
		DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, tone_of(kind, 1.0) - base);
	}
}
