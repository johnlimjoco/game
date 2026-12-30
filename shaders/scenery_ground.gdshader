// The land itself. COLOR: green over gold, forest floor, rock, worn path; UV.x: snow.
shader_type spatial;
render_mode cull_back, specular_disabled, ambient_light_disabled;
#define GROUND
#include "res://shaders/scenery.gdshaderinc"
