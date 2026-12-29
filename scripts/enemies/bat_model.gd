extends "res://scripts/enemies/mob_model.gd"
## A forest bat: mostly ears, eyes and teeth, on wings that have been through a lot.
## The weapon-arm and free-arm angles (sx, lx) raise the right and left wing.

const FUR := Color(0.32, 0.25, 0.35)
const FUR_DARK := Color(0.21, 0.165, 0.24)
const WING := Color(0.40, 0.25, 0.30)
const INNER := Color(0.66, 0.40, 0.42)
const GLARE := Color(1.0, 0.80, 0.32)

## Everything below is sculpted at full size, then shrunk to this.
const SIZE := 0.7

static var _membranes := {}

var _flap := 0.0
var _flapping := 1.0


func build(which: Dictionary) -> void:
	super(which)
	var shrink := _joint(self, Vector3.ZERO)
	shrink.scale = Vector3.ONE * SIZE
	body = _joint(shrink, Vector3.ZERO)
	Art.sphere(body, 0.17, Vector3(0, 0, 0.04), FUR, Vector3(1, 1.05, 1.05), 8)
	for k in 8:  # Scruffy fur.
		var a := TAU * k / 8.0
		Art.cylinder(body, 0.0, 0.055, 0.15, Vector3(sin(a) * 0.12, -0.13, cos(a) * 0.11 + 0.05), FUR_DARK, 4)
	for side in [-1.0, 1.0]:
		var leg := _joint(body, Vector3(side * 0.06, -0.15, 0.08))
		_horn([Vector3.ZERO, Vector3(0, -0.07, 0.01), Vector3(0, -0.12, -0.05)], 0.018, leg, FUR_DARK)
		legs.append(leg)
	_build_head()
	for side in [-1.0, 1.0]:
		var arm := _joint(body, Vector3(side * 0.12, 0.04, 0.02))
		Art.capsule(arm, Vector3.ZERO, Vector3(side * 0.32, 0.05, -0.03), 0.02, FUR_DARK)
		_membrane(arm, side, false)
		var elbow := _joint(arm, Vector3(side * 0.32, 0.05, -0.03))
		Art.capsule(elbow, Vector3.ZERO, Vector3(side * 0.42, -0.02, 0.05), 0.016, FUR_DARK)
		_horn([Vector3.ZERO, Vector3(side * 0.02, 0.09, -0.04)], 0.022, elbow)
		_membrane(elbow, side, true)
		arms.append(arm)
		elbows.append(elbow)
		wrists.append(elbow)
	_bake_joints()
	_add_glint(head, Vector3(0, 0.02, -0.3), 1.1)


func _build_head() -> void:
	head = _joint(body, Vector3(0, 0.1, -0.12))
	Art.sphere(head, 0.15, Vector3.ZERO, FUR, Vector3(1.15, 1, 1), 8)
	for side in [-1.0, 1.0]:
		var eye := Art.sphere(head, 0.056, Vector3(side * 0.075, 0.035, -0.115), GLARE, Vector3(1, 1, 0.75), 7)
		eye.set_meta("joint", true)  # Keeps its glow, so a swarm shows in the gloom.
		eye.material_override = Art.glow(GLARE, 0.7)
		Art.sphere(head, 0.02, Vector3(side * 0.07, 0.03, -0.155), DARK, Vector3(1, 1, 0.6), 6)
		Art.soft(head, Vector3(0.12, 0.035, 0.06), Vector3(side * 0.078, 0.088, -0.115), FUR_DARK, Vector3(0, 0, side * 26))
		var ear := _joint(head, Vector3(side * 0.1, 0.1, 0.0))
		ear.rotation_degrees.z = side * -24.0
		Art.cylinder(ear, 0.085, 0.0, 0.3, Vector3(0, 0.12, 0), FUR_DARK, 6).scale = Vector3(1, 1, 0.45)
		Art.cylinder(ear, 0.055, 0.0, 0.22, Vector3(0, 0.1, -0.025), INNER, 6).scale = Vector3(1, 1, 0.45)
		ears.append(ear)
	Art.soft(head, Vector3(0.07, 0.06, 0.05), Vector3(0, 0.0, -0.155), INNER)
	mouth = _joint(head, Vector3(0, -0.06, -0.115))
	Art.soft(mouth, Vector3(0.15, 0.08, 0.07), Vector3.ZERO, MOUTH)
	for side in [-1.0, 1.0]:
		Art.cylinder(mouth, 0.0, 0.017, 0.075, Vector3(side * 0.042, -0.005, -0.035), BONE, 4)


## Leathery skin between the finger bones, with a torn trailing edge and a hole or two.
func _membrane(joint: Node3D, side: float, outer: bool) -> void:
	var key := "%s%s" % [side, outer]
	if not _membranes.has(key):
		var front: Array = [Vector3(0, 0.0, 0), Vector3(0.16, 0.03, -0.02), Vector3(0.32, 0.05, -0.03)]
		var back: Array = [Vector3(0, -0.06, 0.2), Vector3(0.09, -0.03, 0.15), Vector3(0.17, -0.02, 0.27), Vector3(0.25, 0.0, 0.18), Vector3(0.32, 0.02, 0.3)]
		if outer:
			front = [Vector3(0, 0, 0), Vector3(0.22, -0.01, 0.02), Vector3(0.42, -0.02, 0.05)]
			back = [Vector3(0, -0.03, 0.33), Vector3(0.1, -0.03, 0.17), Vector3(0.2, -0.03, 0.29), Vector3(0.27, -0.03, 0.13), Vector3(0.42, -0.03, 0.16)]
		var verts := PackedVector3Array()
		var normals := PackedVector3Array()
		var tris: Array = [[front[0], back[0], back[1]], [front[0], back[1], front[1]], [front[1], back[1], back[2]], [front[1], back[2], back[3]], [front[1], back[3], front[2]], [front[2], back[3], back[4]]]
		for tri: Array in tris:
			for v: Vector3 in tri:
				verts.append(v * Vector3(side, 1, 1))
				normals.append(Vector3.UP)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = normals
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		_membranes[key] = [mesh, Art.mat_double(WING if not outer else Art.shade(WING, 0.85))]
	var mi := MeshInstance3D.new()
	mi.mesh = _membranes[key][0]
	mi.material_override = _membranes[key][1]
	mi.set_meta("joint", true)
	joint.add_child(mi)


func apply_pose(p: Dictionary, weight: float, lift := 0.0, tilt := 0.0) -> void:
	_twist = lerp_angle(_twist, deg_to_rad(p.twist), weight)
	var pitch := lerp_angle(body.rotation.x, deg_to_rad(p.lean), weight)
	var tall := lerpf(body.scale.y, p.squash, weight)
	body.transform = Transform3D(Basis.from_euler(Vector3(pitch, _twist, tilt)) * Basis.from_scale(Vector3(1, tall, 1)), Vector3(0, lift, 0))
	_flapping = lerpf(_flapping, p.run, weight)
	var beat := sin(_flap) * 48.0 * _flapping
	var late := sin(_flap - 0.9) * 34.0 * _flapping
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var raise: float = p.lx if i == 0 else p.sx
		var fold: float = p.lel if i == 0 else p.el
		arms[i].rotation.z = side * deg_to_rad(raise + beat)
		arms[i].rotation.y = side * deg_to_rad(p.sy if i == 1 else -p.ly)
		elbows[i].rotation.z = side * deg_to_rad(late - fold)
		legs[i].rotation.x = deg_to_rad(p.legl)
	mouth.scale = Vector3(1.0, lerpf(mouth.scale.y, p.gape, weight), 1.0)
	head.rotation = Vector3(-pitch * 0.6, 0, 0)


func sway(delta: float, speed: float) -> void:
	_flap += delta * (19.0 + speed * 1.6)


func fidget(t: float, _hop: float, _run: float) -> void:
	for i in 2:
		ears[i].rotation.x = sin(t * 11.0 + i * 1.7) * 0.18
