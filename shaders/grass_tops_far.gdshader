// The grass tops beyond, where no footsteps show.
shader_type spatial;
render_mode world_vertex_coords, diffuse_toon, specular_disabled, cull_back;

#define TROD(p) vec3(0.0)
#include "res://shaders/grass_blanket.gdshaderinc"
