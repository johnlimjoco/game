// Characters with painted vertex colors.
shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled;
#include "res://shaders/look.gdshaderinc"

uniform vec3 lining : source_color = vec3(0.10, 0.13, 0.08);
uniform bool cape = false;

void fragment() {
	kind = kind_like(FRONT_FACING || !cape ? COLOR.rgb : lining);
	lean = 0.0;
	shaded = FRONT_FACING && (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y > OPEN_FROM ? 1.0 : 0.0;
	ALBEDO = vec3(1.0);
	EMISSION = tone_of(kind, shaded);
	ROUGHNESS = 1.0;
}
