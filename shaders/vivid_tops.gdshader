shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled;
// The top of a block of grass: one flat light blanket, brushed only by the passing wind.
#include "res://shaders/vivid.gdshaderinc"

void vertex() {
	world_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Fine brush strokes lying in the grass, all leaning downwind, each a little sooner or later to
// catch the wind. They stay where they are; only the band moves over them.
float strokes(vec2 p) {
	const vec2 LEAN = vec2(0.743, 0.669);
	vec2 q = vec2(dot(p, LEAN), dot(p, vec2(-LEAN.y, LEAN.x)));
	return bumps(q * vec2(3.0, 8.5)) * 0.65 + bumps(q * vec2(4.5, 12.0) + 4.0) * 0.35;
}

void fragment() {
	if (parted(world_at.xz)) {
		discard;
	}
	// Calm grass is one plain color; a passing band turns the strokes under it.
	tone = wind_band(world_at.xz, TIME) + (strokes(world_at.xz) - 0.5) * 0.42 > 0.04 ? 1.0 : 2.0;
	tone_shaded = 0.0;
	ALBEDO = vec3(1.0);
	ROUGHNESS = 1.0;
}
