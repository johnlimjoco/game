// Loose tips standing out of the blanket near the camera, to fray its edges. The same few
// thousand are reused wherever the camera goes: each jumps to the far side as it falls behind.
shader_type spatial;
render_mode world_vertex_coords, diffuse_toon, specular_disabled, cull_disabled;

#include "res://shaders/grass.gdshaderinc"

uniform float span = 44.0;

varying vec3 tint;

void vertex() {
	// Mesh: xz is the root, y how far up the blade, UV.x which edge, UV.y a random number.
	float up = VERTEX.y;
	vec2 root = VERTEX.xz;
	root += span * round((center - root) / span);
	float luck = fract(UV.y + dot(floor(root * 0.7), vec2(0.37, 0.73)));
	vec4 c = cover_at(root);
	vec3 t = trodden_at(root);
	float gust = gust_at(root);
	float far = distance(root, CAMERA_POSITION_WORLD.xz);
	// Only along the edges of the standing grass, where its outline shows.
	float cut = cut_at(root, c.a, t.z, 0.0);
	float grown = step(cut, -0.01) * smoothstep(0.02, 0.12, max(t.z, 1.0 - c.a)) * smoothstep(-0.42, -0.25, cut);
	grown *= (1.0 - smoothstep(span * 0.34, span * 0.48, distance(root, center))) * smoothstep(2.0, 4.5, far);
	float turn = UV.y * 39.0;
	vec2 facing = vec2(cos(turn), sin(turn));
	// Leans a little with the wind, and well away from anyone brushing past.
	vec2 lean = wind * (0.35 + 0.45 * gust + 0.06 * sin(now * 3.1 + UV.y * 50.0)) + facing * 0.3 + t.xy * 1.6;
	float h = mix(0.20, 0.42, luck) * grown;
	float width = 0.036 * max(1.0, far / 10.0) * (1.0 - up * up) * step(0.01, grown);
	vec2 p = root + lean * h * up * up + vec2(-facing.y, facing.x) * UV.x * width;
	VERTEX = vec3(p.x, ground_at(root) + tall * stands(root, far) - 0.08 + h * up, p.y);
	if (grown < 0.01) {
		VERTEX.y -= 3.0;
	}
	NORMAL = ground_normal(root);
	tint = c.rgb * mix(0.86, 1.28, up) * mix(0.90, 1.08, luck) * mix(0.96, 1.12, gust);
}

void fragment() {
	ALBEDO = tint;
	NORMAL = normalize(FRONT_FACING ? NORMAL : -NORMAL);  // Lit like the field, seen from either side.
	ROUGHNESS = 0.0;  // Tells the outline pass to leave these thin things alone.
}
