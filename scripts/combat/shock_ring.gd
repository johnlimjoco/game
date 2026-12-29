extends MeshInstance3D
## A band that sweeps out to the edge of a wide attack as it lands, so its true reach shows:
## dust racing over the ground for a stomp, three claw marks per paw for a swipe,
## moving along with whoever swings.

const LIFE := 0.28
## The marks of a one-pawed swipe: height, and where along the arc each starts and ends.
const CLAWS := [[0.30, 0.05, 0.94], [0.0, 0.0, 1.0], [-0.30, 0.08, 0.92]]
const CLAW_WIDTH := 0.06
const SLANT := 0.38  # Starts this much above the middle and ends as much below.

var _reach := 1.0
var _arc := PI
var _color := Color.WHITE
var _time := 0.0
var _paws: Array = []  # Claw marks instead of a ring: 1 for a paw raking to the left, -1 to the right.
var _spell := LIFE  # Seconds the paw takes to cross.
var _carrier: Node3D
var _height := 0.0


## arc: radians to each side of -Z. Spreads from the middle.
static func burst(parent: Node, at: Vector3, yaw: float, reach: float, arc: float, color: Color) -> void:
	var ring := new()
	ring._reach = reach
	ring._arc = arc
	ring._color = color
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


## Claw marks. seconds: how long the blow is live. way: "left" or "right" for one paw raking across
## to that side, "both" for two that meet in the middle.
static func swipe(carrier: Node3D, height: float, reach: float, arc: float, seconds: float, way: String, color: Color) -> void:
	burst(carrier.get_parent(), carrier.global_position + Vector3(0, height, 0), carrier.rotation.y, reach, arc, color)
	var ring := carrier.get_parent().get_child(-1)
	ring._paws = {"left": [1.0], "right": [-1.0], "both": [1.0, -1.0]}[way]
	ring._spell = seconds
	ring._carrier = carrier
	ring._height = height


func _process(delta: float) -> void:
	_time += delta
	if not _paws.is_empty():
		_draw_swipe()
		return
	var u := _time / LIFE
	if u >= 1.0:
		queue_free()
		return
	var out := 1.0 - (1.0 - u) * (1.0 - u)
	var outer := _reach * lerpf(0.45, 1.0, out)
	var inner := outer * 0.78
	var fade := (1.0 - u) * _color.a
	var lines: ImmediateMesh = mesh
	lines.clear_surfaces()
	lines.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 48:
		var a := lerpf(-_arc, _arc, k / 48.0)
		var b := lerpf(-_arc, _arc, (k + 1) / 48.0)
		for p: Array in [[a, inner], [a, outer], [b, outer], [a, inner], [b, outer], [b, inner]]:
			lines.surface_set_color(Color(_color, fade if p[1] == outer else 0.0))
			lines.surface_add_vertex(Vector3(sin(p[0]), 0, -cos(p[0])) * float(p[1]))
	lines.surface_set_color(Color.TRANSPARENT)  # Never empty, which the engine rejects.
	for k in 3:
		lines.surface_add_vertex(Vector3.ZERO)
	lines.surface_end()


## Three claw marks raking round at the edge of the reach, slanting down with the paw. Each stands
## upright like a scratch in the air, thin at both ends, and they linger a moment as they fade.
func _draw_swipe() -> void:
	var fade := 1.0 - clampf((_time - _spell) / LIFE, 0.0, 1.0)
	if fade <= 0.0:
		queue_free()
		return
	if _time <= _spell and is_instance_valid(_carrier) and _carrier.is_inside_tree():
		var at := _carrier.get_global_transform_interpolated()
		global_transform = Transform3D(Basis(Vector3.UP, at.basis.get_euler().y), Vector3(at.origin.x, at.origin.y + _height, at.origin.z))
	var head := clampf(_time / _spell, 0.0, 1.0)
	var lines: ImmediateMesh = mesh
	lines.clear_surfaces()
	lines.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var end := -_arc if _paws.size() == 1 else 0.0  # Two paws stop where they meet.
	for paw: float in _paws:
		for claw: Array in CLAWS:
			var from: float = claw[1]
			var to := minf(head, claw[2])
			if to <= from:
				continue
			for k in 32:
				for p: Array in [[k, -1.0], [k, 1.0], [k + 1, 1.0], [k, -1.0], [k + 1, 1.0], [k + 1, -1.0]]:
					var along: float = p[0] / 32.0  # 0 at the tail, 1 at the claw's tip.
					var t := lerpf(from, to, along)
					var angle := lerpf(_arc, end, t) * paw
					# Widest two thirds of the way along, down to a point at both ends.
					var thick := CLAW_WIDTH * fade * pow(along, 0.8) * pow(1.0 - along, 0.4) * 1.7
					var y: float = claw[0] + lerpf(SLANT, -SLANT, t) + thick * p[1]
					lines.surface_set_color(Color(_color, _color.a * fade * lerpf(0.3, 1.0, along)))
					lines.surface_add_vertex(Vector3(sin(angle) * _reach, y, -cos(angle) * _reach))
	lines.surface_set_color(Color.TRANSPARENT)  # Never empty, which the engine rejects.
	for k in 3:
		lines.surface_add_vertex(Vector3.ZERO)
	lines.surface_end()
