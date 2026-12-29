// The grass tops near the camera.
shader_type spatial;
render_mode world_vertex_coords, diffuse_toon, specular_disabled, cull_back;

#define TROD(p) trodden_at(p)
#include "res://shaders/grass_blanket.gdshaderinc"
