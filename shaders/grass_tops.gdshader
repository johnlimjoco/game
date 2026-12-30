// The grass tops near the camera.
shader_type spatial;
render_mode world_vertex_coords, specular_disabled, ambient_light_disabled, cull_back;

#define TROD(p) trodden_at(p)
#include "res://shaders/grass_blanket.gdshaderinc"
