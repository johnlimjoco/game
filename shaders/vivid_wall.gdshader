shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled;
// The cut side of a block of grass: a solid face, one flat color toward the sun and one away from
// it, with the light top draped unevenly over its upper edge. Nothing stands up above the top, or
// it would look like a fence from low down. A far side shows only as the soft edge of the top.
#include "res://shaders/vivid.gdshaderinc"
uniform vec3 to_sun = vec3(0.0, 1.0, 0.0);
varying vec3 bend;           // The way the side faces, following its curve.
varying flat vec3 out_way;   // The way this piece faces.
varying flat float brim;     // Height of the top.

void vertex() {
	world_at = VERTEX;
	bend = NORMAL;
	out_way = vec3(COLOR.r * 2.0 - 1.0, 0.0, COLOR.g * 2.0 - 1.0);
	brim = COLOR.b * 2.0;
}

void fragment() {
	bool casting = PROJECTION_MATRIX[3][3] > 0.5;
	bool behind = !casting && dot(look_eye - world_at, out_way) < 0.0;
	vec2 p = world_at.xz - WIND * gust(world_at.xz, TIME) * 0.14;  // The drape swings with the wind.
	vec2 bristle = floor(p / 0.11);  // As wide as a brush hair, so the edge is ragged and square-cut.
	float lumps = bumps(p * 2.1) * 0.45 + bumps(bristle * 0.45 + 7.0) * 0.25 + hash(bristle) * 0.30;
	if (world_at.y > brim + (behind ? (lumps - 0.35) * 0.18 : 0.02) || (!casting && parted(world_at.xz))) {
		discard;
	}
	bool draped = world_at.y > brim + 0.07 - lumps * 0.42;
	float sunward = dot(normalize(bend.xz), normalize(to_sun.xz));
	float turn = (bumps(world_at.xz * 2.5 + world_at.y * 2.0) - 0.5) * 0.3;  // Where the two sides meet.
	tone = behind || draped ? 2.0 : (sunward > turn ? 1.0 : 0.0);
	tone_shaded = 0.0;
	ALBEDO = vec3(1.0);
	ROUGHNESS = 1.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	LIGHT_VERTEX = (VIEW_MATRIX * vec4(world_at.x, brim, world_at.z, 1.0)).xyz;
}
