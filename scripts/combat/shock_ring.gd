extends MeshInstance3D
## A band that sweeps out to the edge of a wide attack as it lands, so its true reach shows:
## dust racing over the ground for a stomp, a pale streak at chest height for a swing.

const LIFE := 0.28

var _reach := 1.0
var _arc := PI
var _color := Color.WHITE
var _swing := false
var _time := 0.0


## arc: radians to each side of -Z. A swing closes in from both sides; a stomp spreads from the middle.
static func burst(parent: Node, at: Vector3, yaw: float, reach: float, arc: float, color: Color, swing := false) -> void:
	var ring := new()
	ring._reach = reach
	ring._arc = arc
	ring._color = color
	ring._swing = swing
	ring.top_level = true
	ring.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	ring.mesh = ImmediateMesh.new()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	ring.material_override = m
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(ring)
	ring.global_transform = Transform3D(Basis(Vector3.UP, yaw), at)


func _process(delta: float) -> void:
	_time += delta
	var u := _time / LIFE
	if u >= 1.0:
		queue_free()
		return
	var out := 1.0 - (1.0 - u) * (1.0 - u)
	var outer := _reach if _swing else _reach * lerpf(0.45, 1.0, out)
	var inner := outer * (0.72 if _swing else 0.78)
	var fade := (1.0 - u) * _color.a
	var lines: ImmediateMesh = mesh
	lines.clear_surfaces()
	lines.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 48:
		var a := lerpf(-_arc, _arc, k / 48.0)
		var b := lerpf(-_arc, _arc, (k + 1) / 48.0)
		if _swing and absf(a + b) * 0.5 < _arc * (1.0 - out * 1.1):
			continue  # The paws haven't come round this far yet.
		for p: Array in [[a, inner], [a, outer], [b, outer], [a, inner], [b, outer], [b, inner]]:
			lines.surface_set_color(Color(_color, fade if p[1] == outer else 0.0))
			lines.surface_add_vertex(Vector3(sin(p[0]), 0, -cos(p[0])) * float(p[1]))
	lines.surface_set_color(Color.TRANSPARENT)  # Never empty, which the engine rejects.
	for k in 3:
		lines.surface_add_vertex(Vector3.ZERO)
	lines.surface_end()
