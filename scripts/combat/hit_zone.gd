extends RefCounted
## Draws the area an attack covers on the ground: faint while it's coming, red while it can hurt.

const COMING := Color(1.0, 0.85, 0.4, 0.16)
const LIVE := Color(0.95, 0.2, 0.15, 0.6)


## A mesh instance for `fan` to draw into.
static func surface(mesh: Mesh, color := Color.WHITE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = color
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## A fan around `center`, `arc` radians to each side of the way `yaw` faces.
static func fan(mesh: ImmediateMesh, center: Vector3, yaw: float, reach: float, arc: float, live: bool) -> void:
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	mesh.surface_set_color(LIVE if live else COMING)
	for k in 32:
		var a := lerpf(-arc, arc, k / 32.0) - yaw
		var b := lerpf(-arc, arc, (k + 1) / 32.0) - yaw
		mesh.surface_add_vertex(center)
		mesh.surface_add_vertex(center + Vector3(sin(a), 0, -cos(a)) * reach)
		mesh.surface_add_vertex(center + Vector3(sin(b), 0, -cos(b)) * reach)
	mesh.surface_end()
