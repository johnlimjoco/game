extends Control
## A picture of an item standing upright, or a faint outline of what belongs in an empty slot.

const Items = preload("res://scripts/items/items.gd")
const FAINT := Color(0.27, 0.25, 0.24)

# Outlines on a 64 by 64 square.
const SHAPES := {
	"helmet": [[18, 44, 18, 30, 22, 21, 32, 16, 42, 21, 46, 30, 46, 44, 38, 44, 38, 34, 26, 34, 26, 44, 18, 44]],
	"body": [[24, 16, 14, 22, 18, 32, 22, 30, 22, 48, 42, 48, 42, 30, 46, 32, 50, 22, 40, 16, 32, 21, 24, 16]],
	"legs": [[22, 15, 42, 15, 45, 49, 35, 49, 32, 27, 29, 49, 19, 49, 22, 15]],
	"main_hand": [[29, 38, 29, 10, 32, 4, 35, 10, 35, 38], [22, 39, 42, 39], [32, 39, 32, 54]],
	"off_hand": [[32, 14, 46, 19, 45, 33, 40, 43, 32, 50, 24, 43, 19, 33, 18, 19, 32, 14]],
}

var id := ""
var slot := ""


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	if id == "":
		return
	# The item itself, in a little world of its own.
	var frame := SubViewportContainer.new()
	frame.stretch = true
	frame.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(frame)
	frame.size = size
	var view := SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	frame.add_child(view)
	var turn := Node3D.new()
	turn.rotation.z = PI  # They run downward from the hand.
	view.add_child(turn)
	var look := Items.model(id)
	turn.add_child(look)
	var box := AABB()
	for mi: MeshInstance3D in look.find_children("*", "MeshInstance3D", true, false):
		var part := look.transform * _within(look, mi) * mi.get_aabb()
		box = part if box.size == Vector3.ZERO else box.merge(part)
	look.position -= box.get_center()
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = maxf(box.size.y, box.size.x * size.y / size.x) * 1.12
	cam.position.z = 3.0
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.7
	cam.environment = env
	view.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 30, 0)
	view.add_child(sun)


static func _within(root: Node3D, node: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	while node != root:
		t = node.transform * t
		node = node.get_parent()
	return t


func _draw() -> void:
	if id != "" or slot == "":
		return
	var scaled := minf(size.x, size.y) / 64.0
	for line: Array in SHAPES[slot]:
		var points := PackedVector2Array()
		for i in line.size() / 2:
			points.append((Vector2(line[i * 2], line[i * 2 + 1]) - Vector2(32, 32)) * scaled + size * 0.5)
		draw_polyline(points, FAINT, 2.0)
