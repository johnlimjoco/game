extends Node3D
## Everything in the level that can be bumped into or stood on, gathered into static bodies
## by area. The shapes are simpler than what's drawn: smooth strips over planks, plain
## cylinders for trunks.

## Physics layers: what stops hunters and goblins, and what also stops the camera.
const WORLD := 1
const CAMERA := 8
## Marks fallen logs, which the biggest beasts climb over (their bodies are in the group "logs").
const LOG := 32
const BLOCK := 60.0

var _bodies := {}
var _shapes := {}  # Shared shapes by size. Also keeps them alive: the bodies only hold their ids.
var _loose: Array[Shape3D] = []


func _body(at: Vector3, layers: int) -> RID:
	var key := Vector3i(floori(at.x / BLOCK), floori(at.z / BLOCK), layers)
	if not _bodies.has(key):
		var body := StaticBody3D.new()
		body.collision_layer = layers
		body.collision_mask = 0
		if layers & LOG:
			body.add_to_group("logs")
		add_child(body)
		_bodies[key] = body.get_rid()
	return _bodies[key]


func _place(shape: Shape3D, at: Transform3D, layers: int) -> void:
	PhysicsServer3D.body_add_shape(_body(at.origin, layers), shape.get_rid(), at)


func box(at: Transform3D, size: Vector3, layers := WORLD | CAMERA) -> void:
	var shape := BoxShape3D.new()
	shape.size = (size * at.basis.get_scale().abs()).max(Vector3.ONE * 0.08)
	_loose.append(shape)
	_place(shape, at.orthonormalized(), layers)


## An upright (in `at`'s own space) cylinder, centered. Sizes are rounded so shapes can be shared.
func cylinder(at: Transform3D, radius: float, height: float, layers := WORLD | CAMERA) -> void:
	var key := Vector2(snappedf(maxf(radius, 0.1), 0.1), snappedf(maxf(height, 0.5), 0.5))
	if not _shapes.has(key):
		var shape := CylinderShape3D.new()
		shape.radius = key.x
		shape.height = key.y
		_shapes[key] = shape
	_place(_shapes[key], at.orthonormalized(), layers)


func hull(at: Transform3D, points: PackedVector3Array, layers := WORLD | CAMERA) -> void:
	var shape := ConvexPolygonShape3D.new()
	shape.points = Transform3D(at.basis, Vector3.ZERO) * points
	_loose.append(shape)
	_place(shape, Transform3D(Basis.IDENTITY, at.origin), layers)


## Triangles in level space; solid from the side they're drawn on.
func faces(verts: PackedVector3Array, layers := WORLD | CAMERA) -> void:
	if verts.is_empty():
		return
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(verts)
	_loose.append(shape)
	var body := StaticBody3D.new()
	body.collision_layer = layers
	body.collision_mask = 0
	add_child(body)
	PhysicsServer3D.body_add_shape(body.get_rid(), shape.get_rid(), Transform3D.IDENTITY)


## A smooth walkway along a line, instead of the edges of every plank. With `banks`, the sides
## slope down to whatever is below, so there's no lip to catch on when stepping back on.
## `from` and `to` pick a stretch of the line; neighboring stretches meet without a gap.
func strip(line: PackedVector3Array, half_width: float, lift := 0.0, banks := false, from := 0, to := -1) -> void:
	var verts := PackedVector3Array()
	for i in range(from, to if to >= 0 else line.size() - 1):
		var corners: Array[Vector3] = []
		for k: int in [i, i + 1]:
			var ahead := line[mini(k + 1, line.size() - 1)] - line[maxi(k - 1, 0)]
			var side := Vector3(-ahead.z, 0, ahead.x).normalized() * half_width
			# On a sharp bend the inner side is kept short of the turning point, or it would fold over.
			var room: Array[float] = [1.0, 1.0]
			if k > 0 and k < line.size() - 1:
				var before := Vector2(line[k].x - line[k - 1].x, line[k].z - line[k - 1].z)
				var after := Vector2(line[k + 1].x - line[k].x, line[k + 1].z - line[k].z)
				var bend := before.angle_to(after)
				if absf(bend) > 0.01:
					room[1 if bend > 0.0 else 0] = minf(1.0, 0.8 * after.length() / absf(bend) / half_width)
			corners.append(line[k] - side * room[0] + Vector3(0, lift, 0))
			corners.append(line[k] + side * room[1] + Vector3(0, lift, 0))
		verts.append_array([corners[0], corners[2], corners[1], corners[2], corners[3], corners[1]])
		if banks:
			var out: Array[Vector3] = []
			for k in 4:
				var away := (corners[k] - corners[k ^ 1]).normalized()
				out.append(corners[k] + away * 1.4 - Vector3(0, 1.2, 0))
			verts.append_array([out[0], out[2], corners[0], out[2], corners[2], corners[0]])
			verts.append_array([corners[1], corners[3], out[1], corners[3], out[3], out[1]])
	faces(verts, WORLD)


## Make the parts of a model solid, before it's baked into one mesh. Ropes, rails and other
## thin sticks are skipped, and so is anything tagged "soft".
func parts(root: Node3D, layers := WORLD | CAMERA) -> void:
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mi.has_meta("soft"):
			continue
		var at := mi.transform
		var up := mi.get_parent() as Node3D
		while up != self and up != get_parent() and up != null:
			at = up.transform * at
			up = up.get_parent() as Node3D
		if mi.mesh is BoxMesh:
			box(at, mi.mesh.size, layers)
		elif mi.mesh is CylinderMesh and maxf(mi.mesh.bottom_radius, mi.mesh.top_radius) < 0.15:
			continue
		elif mi.mesh is PrimitiveMesh:
			hull(at, mi.mesh.get_mesh_arrays()[Mesh.ARRAY_VERTEX], layers)


## Invisible walls around the level.
func walls(area: Rect2) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = WORLD
	add_child(body)
	for side: Array in [[Vector3.RIGHT, area.position.x], [Vector3.LEFT, -area.end.x], [Vector3.BACK, area.position.y], [Vector3.FORWARD, -area.end.y]]:
		var shape := WorldBoundaryShape3D.new()
		shape.plane = Plane(side[0], side[1])
		_loose.append(shape)
		PhysicsServer3D.body_add_shape(body.get_rid(), shape.get_rid(), Transform3D.IDENTITY)
