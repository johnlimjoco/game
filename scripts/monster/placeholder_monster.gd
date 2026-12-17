extends Node3D
## Placeholder monster: a great horned, winged drake. Faces local -Z.
## The legs, neck, tail, jaw and wings are posed by code every frame (two-bone IK,
## curves and sine sway), the base for Rain World-style procedural creature animation.

const Art = preload("res://scripts/core/art.gd")

const HIDE := Color(0.21, 0.24, 0.28)
const HIDE_LIGHT := Color(0.30, 0.33, 0.37)
const BELLY := Color(0.48, 0.42, 0.34)
const BONE := Color(0.86, 0.82, 0.70)
const MEMBRANE := Color(0.40, 0.19, 0.17)
const MOUTH := Color(0.30, 0.10, 0.10)
const EYE := Color(1.0, 0.62, 0.2)

const NECK_N := 7
const TAIL_N := 12
const THIGH := 1.9
const SHIN := 2.1

# Hip positions on the body and planted foot positions (local space).
const HIPS := [Vector3(-1.8, 3.1, -2.3), Vector3(1.8, 3.1, -2.3), Vector3(-1.8, 3.0, 2.2), Vector3(1.8, 3.0, 2.2)]
const FEET := [Vector3(-2.3, 0.2, -3.4), Vector3(2.3, 0.2, -2.6), Vector3(-2.2, 0.2, 2.9), Vector3(2.2, 0.2, 2.2)]

var _t := 0.0
var _body: Node3D
var _head: Node3D
var _jaw: Node3D
var _neck: Array[MeshInstance3D] = []
var _tail: Array[MeshInstance3D] = []
var _legs: Array = []  # [thigh, shin] mesh pairs
var _joints: Array[MeshInstance3D] = []  # Rounded knee/elbow joints, one per leg.
var _wing_joints: Array = []  # per side: [elbow, wrist] spheres
var _wing_bones: Array = []  # per side: [humerus, forearm, finger0, finger1, finger2, thumb]
var _wing_mesh := ImmediateMesh.new()
var _membrane_mat: StandardMaterial3D


func _ready() -> void:
	_build_body()
	_build_neck_and_tail()
	_build_head()
	_build_legs()
	_build_wings()
	_add_foot_colliders()
	_pose()


func _build_body() -> void:
	_body = Node3D.new()
	add_child(_body)
	Art.sphere(_body, 1.0, Vector3(0, 3.2, 0), HIDE, Vector3(2.2, 1.7, 4.6), 10)
	Art.sphere(_body, 1.0, Vector3(0, 3.6, -2.2), HIDE, Vector3(2.0, 1.6, 2.0), 10)  # shoulder hump
	Art.sphere(_body, 1.0, Vector3(0, 2.7, 0), BELLY, Vector3(2.0, 1.3, 3.6), 10)
	# Bony back plates, largest over the shoulders.
	for i in 7:
		var z := -3.0 + i * 1.0
		var s := 1.0 - absf(i - 2.0) * 0.13
		Art.cylinder(_body, 0.45 * s, 0.0, 1.5 * s, Vector3(0, 5.0 - absf(z) * 0.12, z), BONE, 4, Vector3(25, 45, 0))


func _build_neck_and_tail() -> void:
	for i in NECK_N:
		var u := float(i) / (NECK_N - 1)
		var r := lerpf(1.05, 0.62, u)
		var seg := Art.sphere(self, r, Vector3.ZERO, HIDE, Vector3(1.0, 0.95, 1.1), 8)
		Art.cylinder(seg, 0.16, 0.0, 0.6, Vector3(0, r * 0.95, 0.1), BONE, 4, Vector3(35, 45, 0))
		_neck.append(seg)
	for i in TAIL_N:
		var u := float(i) / (TAIL_N - 1)
		var r := lerpf(0.9, 0.16, u)
		var seg := Art.sphere(self, r, Vector3.ZERO, HIDE, Vector3.ONE, 8)
		if i % 2 == 0 and i < TAIL_N - 1:
			Art.cylinder(seg, r * 0.35, 0.0, r * 1.1, Vector3(0, r * 0.95, 0.05), BONE, 4, Vector3(-35, 45, 0))
		_tail.append(seg)
	# Bladed tail tip.
	var tip := _tail[TAIL_N - 1]
	Art.soft(tip, Vector3(0.9, 0.08, 0.9), Vector3(0, 0, 0.45), BONE, Vector3(0, 45, 0))


func _build_head() -> void:
	_head = Node3D.new()
	add_child(_head)
	Art.soft(_head, Vector3(1.2, 0.85, 1.3), Vector3(0, 0.15, 0.15), HIDE)
	# Upper snout: a tapered, flattened prism pointing forward.
	var snout := _prism(_head, Vector3(0, 0.12, -0.45), 0.62, 0.3, 1.8, HIDE, 0.62)
	Art.soft(snout, Vector3(0.07, 0.07, 0.07), Vector3(0.12, 1.65, 0.16), Color(0.08, 0.08, 0.1))
	Art.soft(snout, Vector3(0.07, 0.07, 0.07), Vector3(-0.12, 1.65, 0.16), Color(0.08, 0.08, 0.1))
	# Lower jaw on a hinge, so it can open.
	_jaw = Node3D.new()
	_jaw.position = Vector3(0, -0.22, 0.25)
	_head.add_child(_jaw)
	_prism(_jaw, Vector3(0, -0.05, -0.55), 0.5, 0.24, 1.75, BELLY, 0.5)
	Art.soft(_jaw, Vector3(0.5, 0.06, 1.4), Vector3(0, 0.12, -1.0), MOUTH)
	# Teeth along both jaws.
	for side in [-1.0, 1.0]:
		for k in 5:
			var z := -0.75 - k * 0.32
			var x: float = side * lerpf(0.34, 0.16, k / 4.0)
			Art.cylinder(_head, 0.05, 0.0, 0.22, Vector3(x, -0.24, z), BONE, 4, Vector3(180, 0, 0))
			Art.cylinder(_jaw, 0.045, 0.0, 0.18, Vector3(x * 0.95, 0.2, z - 0.05), BONE, 4)
	for side in [-1.0, 1.0]:
		# Brow ridge shading a glowing eye.
		Art.soft(_head, Vector3(0.32, 0.2, 0.85), Vector3(side * 0.46, 0.56, -0.25), HIDE_LIGHT, Vector3(0, side * -10, side * 12))
		var eye := Art.soft(_head, Vector3(0.14, 0.1, 0.24), Vector3(side * 0.5, 0.38, -0.5), EYE)
		eye.material_override = Art.glow(EYE, 4.0)
		# Two-part horns sweeping back.
		var p0 := Vector3(side * 0.42, 0.55, 0.4)
		var p1 := p0 + Vector3(side * 0.35, 0.65, 0.9)
		var p2 := p1 + Vector3(side * 0.12, 0.05, 1.3)
		Art.place_between(Art.cylinder(_head, 0.2, 0.14, 1.0, Vector3.ZERO, BONE, 6), p0, p1)
		Art.place_between(Art.cylinder(_head, 0.14, 0.0, 1.0, Vector3.ZERO, BONE, 6), p1, p2)
		# Cheek spikes.
		for k in 2:
			Art.cylinder(_head, 0.08, 0.0, 0.55, Vector3(side * 0.62, 0.0 - k * 0.25, 0.35 + k * 0.15), BONE, 4, Vector3(70, 0, side * -55))


## A tapered square prism pointing along local -Z, flattened vertically.
func _prism(parent: Node3D, pos: Vector3, base: float, tip: float, length: float, color: Color, flatten: float) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = pos
	pivot.rotation_degrees = Vector3(-90, 0, 0)
	pivot.scale = Vector3(1, 1, flatten)
	parent.add_child(pivot)
	Art.cylinder(pivot, base, tip, length, Vector3(0, length / 2.0, 0), color, 4, Vector3(0, 45, 0))
	return pivot


func _build_legs() -> void:
	for i in 4:
		var thigh := Art.cylinder(self, 0.68, 0.45, 1.0, Vector3.ZERO, HIDE, 8)
		var shin := Art.cylinder(self, 0.42, 0.3, 1.0, Vector3.ZERO, HIDE, 8)
		_legs.append([thigh, shin])
		_joints.append(Art.sphere(self, 0.5, Vector3.ZERO, HIDE, Vector3.ONE, 8))
		var foot: Vector3 = FEET[i]
		Art.soft(self, Vector3(0.9, 0.35, 1.1), foot + Vector3(0, -0.02, -0.15), HIDE)
		for c in 3:
			Art.cylinder(self, 0.1, 0.0, 0.5, foot + Vector3((c - 1) * 0.28, -0.05, -0.75), BONE, 4, Vector3(-80, 0, 0))


func _build_wings() -> void:
	_membrane_mat = Art.mat_double(MEMBRANE)
	var mi := MeshInstance3D.new()
	mi.mesh = _wing_mesh
	add_child(mi)
	for side in 2:
		var bones := [
			Art.cylinder(self, 0.34, 0.26, 1.0, Vector3.ZERO, HIDE, 6),
			Art.cylinder(self, 0.26, 0.17, 1.0, Vector3.ZERO, HIDE, 6),
			Art.cylinder(self, 0.13, 0.04, 1.0, Vector3.ZERO, HIDE_LIGHT, 5),
			Art.cylinder(self, 0.12, 0.04, 1.0, Vector3.ZERO, HIDE_LIGHT, 5),
			Art.cylinder(self, 0.11, 0.04, 1.0, Vector3.ZERO, HIDE_LIGHT, 5),
			Art.cylinder(self, 0.12, 0.0, 1.0, Vector3.ZERO, BONE, 4),
		]
		_wing_bones.append(bones)
		_wing_joints.append([
			Art.sphere(self, 0.3, Vector3.ZERO, HIDE, Vector3.ONE, 8),
			Art.sphere(self, 0.2, Vector3.ZERO, HIDE, Vector3.ONE, 8),
		])


## Joint positions for one wing; s is -1 (left) or 1 (right).
func _wing_points(s: float, breath: float) -> Dictionary:
	var flex := sin(_t * 0.7) * 0.18
	var root := Vector3(s * 1.2, 4.7 + breath, -1.6)
	var elbow := root + Vector3(s * 2.2, 1.9 + flex * 2.0, 1.0)
	var wrist := elbow + Vector3(s * 1.9, -0.4 + flex, 2.0)
	return {
		"root": root,
		"elbow": elbow,
		"wrist": wrist,
		"thumb": wrist + Vector3(s * 0.2, 0.5, -0.5),
		"tip0": wrist + Vector3(s * 3.0, 1.0 + flex, 0.6),
		"tip1": wrist + Vector3(s * 2.4, -1.4 + flex * 0.5, 2.6),
		"tip2": wrist + Vector3(s * 0.9, -2.6, 3.2),
		"attach": Vector3(s * 1.1, 4.1 + breath, 2.8),
	}


func _pose_wings(breath: float) -> void:
	_wing_mesh.clear_surfaces()
	_wing_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _membrane_mat)
	for side in 2:
		var s := -1.0 if side == 0 else 1.0
		var p := _wing_points(s, breath)
		var w: Vector3 = p.wrist
		var bones: Array = _wing_bones[side]
		Art.place_between(bones[0], p.root, p.elbow)
		Art.place_between(bones[1], p.elbow, w)
		Art.place_between(bones[2], w, p.tip0)
		Art.place_between(bones[3], w, p.tip1)
		Art.place_between(bones[4], w, p.tip2)
		Art.place_between(bones[5], w, p.thumb)
		_wing_joints[side][0].position = p.elbow
		_wing_joints[side][1].position = w
		# Membrane, with the trailing edge scalloped between the finger tips.
		var m01: Vector3 = p.tip0.lerp(p.tip1, 0.5).lerp(w, 0.25)
		var m12: Vector3 = p.tip1.lerp(p.tip2, 0.5).lerp(w, 0.25)
		var m2a: Vector3 = p.tip2.lerp(p.attach, 0.5).lerp(w, 0.2)
		_tri(p.root, p.elbow, w)
		_tri(p.root, w, p.attach)
		_tri(w, p.tip0, m01)
		_tri(w, m01, p.tip1)
		_tri(w, p.tip1, m12)
		_tri(w, m12, p.tip2)
		_tri(w, p.tip2, m2a)
		_tri(w, m2a, p.attach)
	_wing_mesh.surface_end()


func _tri(a: Vector3, b: Vector3, c: Vector3) -> void:
	var n := (b - a).cross(c - a).normalized()
	for v in [a, b, c]:
		_wing_mesh.surface_set_normal(n)
		_wing_mesh.surface_add_vertex(v)


## Only the feet are solid for now, so the hunter can walk right under the belly.
func _add_foot_colliders() -> void:
	var body := StaticBody3D.new()
	add_child(body)
	for foot in FEET:
		var shape := CylinderShape3D.new()
		shape.radius = 0.7
		shape.height = 3.0
		var cs := CollisionShape3D.new()
		cs.shape = shape
		cs.position = foot + Vector3(0, 1.3, 0)
		body.add_child(cs)


func _process(delta: float) -> void:
	_t += delta
	_pose()


func _pose() -> void:
	var breath := sin(_t * 1.3) * 0.08
	_body.position.y = breath

	# Neck: curve from shoulders up and forward, with a slow side-to-side sway.
	var n0 := Vector3(0, 4.1 + breath, -3.3)
	var n1 := Vector3(0, 5.4 + breath, -4.8)
	var n2 := Vector3(0, 4.3 + breath, -6.7)
	for i in NECK_N:
		var u := float(i) / (NECK_N - 1)
		var p := _bezier(n0, n1, n2, u)
		p.x += sin(_t * 0.9 - u * 1.5) * 0.35 * u
		_neck[i].position = p
	_head.position = _neck[NECK_N - 1].position + Vector3(0, 0.15, -0.8)
	_head.rotation = Vector3(deg_to_rad(-20.0) + sin(_t * 1.3) * 0.03, sin(_t * 0.9 - 1.5) * 0.12, 0)
	# Jaw hangs slightly open and works with each breath.
	_jaw.rotation.x = -0.22 - sin(_t * 1.3) * 0.06

	# Tail: long, low and sweeping.
	var t0 := Vector3(0, 3.4 + breath, 3.8)
	var t1 := Vector3(0, 2.6, 7.5)
	var t2 := Vector3(0, 0.9, 12.0)
	for i in TAIL_N:
		var u := float(i) / (TAIL_N - 1)
		var p := _bezier(t0, t1, t2, u)
		p.x += sin(_t * 1.1 - u * 3.0) * 1.1 * u
		_tail[i].position = p
	# Point the tail blade along the tail.
	var tip := _tail[TAIL_N - 1]
	var before := _tail[TAIL_N - 2]
	tip.rotation.y = atan2(tip.position.x - before.position.x, tip.position.z - before.position.z)

	# Legs: two-bone IK from hip to planted foot.
	for i in 4:
		var hip: Vector3 = HIPS[i] + Vector3(0, breath, 0)
		var foot: Vector3 = FEET[i]
		var side := signf(hip.x)
		# Front elbows point back, hind knees point forward, like a big quadruped.
		var front := 1.0 if i < 2 else -1.0
		var knee := _ik(hip, foot, THIGH, SHIN, Vector3(side * 0.45, 0.0, front))
		Art.place_between(_legs[i][0], hip, knee)
		Art.place_between(_legs[i][1], knee, foot)
		_joints[i].position = knee

	_pose_wings(breath)


func _bezier(a: Vector3, b: Vector3, c: Vector3, u: float) -> Vector3:
	return a.lerp(b, u).lerp(b.lerp(c, u), u)


func _ik(hip: Vector3, foot: Vector3, a: float, b: float, bend: Vector3) -> Vector3:
	var to := foot - hip
	var d := clampf(to.length(), 0.01, a + b - 0.001)
	var dir := to.normalized()
	var along := (a * a - b * b + d * d) / (2.0 * d)
	var h := sqrt(maxf(a * a - along * along, 0.0))
	var perp := (bend - dir * bend.dot(dir)).normalized()
	return hip + dir * along + perp * h
