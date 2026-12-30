shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled;
// Clumps of leaves that always face the viewer. Each is lit as a dab on the round mass it belongs
// to: INSTANCE_CUSTOM is the way it faces there, and its own chance number.
#include "res://shaders/vivid.gdshaderinc"
uniform sampler2D paint : filter_nearest, repeat_disable;
uniform vec3 to_sun = vec3(0.0, 1.0, 0.0);
varying flat vec3 out_way;
varying flat float own;
varying flat vec3 middle;

void vertex() {
	middle = MODEL_MATRIX[3].xyz;
	out_way = normalize(INSTANCE_CUSTOM.xyz * 2.0 - 1.0);
	own = INSTANCE_CUSTOM.a;
	float size = length(MODEL_MATRIX[0].xyz);
	float turn = (own - 0.5) * 1.3;
	vec2 q = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * VERTEX.xy;
	vec3 p = middle + (INV_VIEW_MATRIX[0].xyz * q.x + INV_VIEW_MATRIX[1].xyz * q.y) * size;
	p.xz += WIND * 0.87 * sin(TIME * 1.3 + middle.x * 0.6 + middle.y * 0.8) * 0.035;
	MODELVIEW_MATRIX = VIEW_MATRIX;
	VERTEX = p;
	world_at = p;
}

void fragment() {
	bool casting = PROJECTION_MATRIX[3][3] > 0.5;  // The sun's own view, for shadows.
	vec4 c = texture(paint, UV);
	if (c.a < 0.5 || (!casting && in_the_way(world_at))) {
		discard;
	}
	float up = dot(out_way, to_sun) * 0.75 + out_way.y * 0.25 + (c.r - 0.5) * 0.34 + (own - 0.5) * 0.10;
	tone = up > 0.66 ? 2.0 : (up > 0.02 ? 1.0 : 0.0);
	tone_shaded = up > 0.62 ? 1.0 : 0.0;
	ALBEDO = vec3(1.0);
	ROUGHNESS = 1.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(out_way, 0.0)).xyz);
	LIGHT_VERTEX = (VIEW_MATRIX * vec4(world_at + to_sun * 1.1, 1.0)).xyz;
}
