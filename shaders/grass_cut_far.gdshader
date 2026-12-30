// Edges of the grass beyond.
shader_type spatial;
render_mode world_vertex_coords, specular_disabled, ambient_light_disabled, cull_back;

#define CUT
#define LOOKS 8
#define TROD(p) vec3(0.0)
#include "res://shaders/grass_blanket.gdshaderinc"
