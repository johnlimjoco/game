// Trails and edges in the grass near the camera.
shader_type spatial;
render_mode world_vertex_coords, diffuse_toon, specular_disabled, cull_back;

#define CUT
#define FINE
#define LOOKS 16
#define TROD(p) trodden_at(p)
#include "res://shaders/grass_blanket.gdshaderinc"
