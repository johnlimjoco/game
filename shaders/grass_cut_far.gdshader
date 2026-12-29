// Edges of the grass beyond.
shader_type spatial;
render_mode world_vertex_coords, diffuse_toon, specular_disabled, cull_back;

#define CUT
#define LOOKS 8
#define TROD(p) vec3(0.0)
#include "res://shaders/grass_blanket.gdshaderinc"
