extends Node3D
## Placeholder monster: a colossal horned dragon. Faces local -Z.
## Built long and serpentine: arched neck, deep chest, narrow waist, a tail about half
## its length, and wings that double as front legs, planted on their knuckles.
## The skin is one continuous tube lofted along a spine curve; spine, jaw, wings and
## legs are posed by code every frame.

const Art = preload("res://scripts/core/art.gd")

const HIDE := Color(0.21, 0.24, 0.28)
const HIDE_LIGHT := Color(0.30, 0.33, 0.37)
const BELLY := Color(0.48, 0.42, 0.34)
const BONE := Color(0.86, 0.82, 0.70)
const MEMBRANE := Color(0.40, 0.19, 0.17)
const MOUTH := Color(0.30, 0.10, 0.10)
const EYE := Color(1.0, 0.62, 0.2)

## Metres per model unit. Everything below is in model units unless it says metres.
const SIZE := 2.0
const HEAD_SCALE := 0.85

## Spine from the back of the skull to the tail tip: [position, half width, half height].
## The tail comes down behind the hips and curls forward along the dragon's left side.
const SPINE := [
	[Vector3(0, 2.7, -6.3), 0.40, 0.40],
	[Vector3(0, 3.8, -5.7), 0.44, 0.48],
	[Vector3(0, 4.8, -4.4), 0.50, 0.56],
	[Vector3(0, 4.8, -3.2), 0.60, 0.68],
	[Vector3(0, 4.3, -2.1), 0.86, 0.96],
	[Vector3(0, 3.8, -1.0), 1.28, 1.40],  # chest
	[Vector3(0, 3.6, 0.2), 1.22, 1.30],
	[Vector3(0, 3.5, 1.5), 0.84, 0.90],  # waist
	[Vector3(0, 3.2, 2.7), 0.95, 0.95],  # hips
	[Vector3(-0.1, 2.6, 3.8), 0.70, 0.72],
	[Vector3(-0.7, 1.5, 4.9), 0.57, 0.58],
	[Vector3(-2.0, 0.66, 5.5), 0.48, 0.48],
	[Vector3(-3.5, 0.45, 5.0), 0.39, 0.39],
	[Vector3(-4.6, 0.34, 3.7), 0.30, 0.30],
	[Vector3(-5.1, 0.26, 2.1), 0.20, 0.20],
	[Vector3(-5.0, 0.35, 0.5), 0.05, 0.05],
]
const TAIL_START := 9  # First spine point that belongs to the tail.
const RINGS_PER_SPAN := 3
const RING_SIDES := 14
const SPIKES := 26

## Head cross-sections, nose to back: [z, center height, half width, half height].
const SKULL := [
	[-2.98, 0.02, 0.02, 0.02], [-2.9, 0.03, 0.15, 0.11], [-2.7, 0.06, 0.25, 0.18], [-2.35, 0.06, 0.29, 0.2],
	[-1.8, 0.07, 0.29, 0.21], [-1.1, 0.12, 0.37, 0.29], [-0.5, 0.18, 0.5, 0.41],
	[0.1, 0.2, 0.58, 0.49], [0.6, 0.15, 0.5, 0.46], [1.0, 0.08, 0.34, 0.34],
]
const JAW := [
	[-3.2, -0.04, 0.02, 0.02], [-3.12, -0.05, 0.12, 0.07], [-2.9, -0.07, 0.2, 0.11], [-2.0, -0.1, 0.25, 0.13],
	[-1.0, -0.1, 0.34, 0.16], [-0.3, -0.08, 0.42, 0.2], [0.2, 0.0, 0.3, 0.2],
]

# Right side; the left side mirrors x.
const SHOULDER := Vector3(0.95, 4.1, -1.4)
const ELBOW := Vector3(2.7, 4.7, -0.1)
const KNUCKLES := Vector3(3.0, 0.2, -2.5)
const HIP := Vector3(0.8, 3.1, 2.6)
const HIND_FOOT := Vector3(1.55, 0.18, 2.1)
const THIGH := 1.6
const SHIN := 1.5

var _t := 0.0
var _rig: Node3D  # Scaled by SIZE; holds everything visible.
var _head: Node3D
var _jaw: Node3D
var _skin := ArrayMesh.new()
var _skin_arrays := []
var _skin_mat: StandardMaterial3D
var _spikes: Array[MeshInstance3D] = []
var _wing_bones: Array = []  # per side: [upper arm, forearm, finger0, finger1, finger2, elbow, shoulder]
var _legs: Array = []  # per side: [thigh, shin, ankle bone, knee joint, ankle joint, haunch]
var _wing_mesh := ImmediateMesh.new()
var _membrane_mat: StandardMaterial3D


func _ready() -> void:
	_rig = Node3D.new()
	_rig.scale = Vector3.ONE * SIZE
	add_child(_rig)
	_build_skin()
	_build_head()
	_build_legs()
	_build_wings()
	_add_colliders()
	_pose()


## Allocate the body tube: fixed triangles and colors; positions are filled in by _pose_skin.
func _build_skin() -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Skin"
	mi.mesh = _skin
	_rig.add_child(mi)
	_skin_mat = Art.mat_vertex_color()
	var rings := (SPINE.size() - 1) * RINGS_PER_SPAN + 1
	var verts := PackedVector3Array()
	verts.resize(rings * RING_SIDES)
	var colors := PackedColorArray()
	for r in rings:
		for k in RING_SIDES:
			var up := sin(TAU * k / RING_SIDES)
			var c := HIDE.lerp(Art.shade(HIDE, 0.82), clampf(up, 0.0, 1.0))
			if up < -0.6:
				# Banded belly plates.
				c = BELLY if r % 2 == 0 else Art.shade(BELLY, 0.82)
			colors.append(c.srgb_to_linear())
	_skin_arrays.resize(Mesh.ARRAY_MAX)
	_skin_arrays[Mesh.ARRAY_VERTEX] = verts
	_skin_arrays[Mesh.ARRAY_NORMAL] = verts.duplicate()
	_skin_arrays[Mesh.ARRAY_COLOR] = colors
	_skin_arrays[Mesh.ARRAY_INDEX] = _tube_indices(rings)
	# Bony ridge from the neck to the tail, tallest over the shoulders.
	for i in SPIKES:
		var u := float(i) / (SPIKES - 1)
		var s := lerpf(0.35, 1.0, smoothstep(0.0, 0.3, u)) * lerpf(1.0, 0.22, smoothstep(0.35, 1.0, u))
		_spikes.append(Art.cylinder(_rig, 0.17 * s, 0.0, 0.85 * s, Vector3.ZERO, BONE, 4))


func _build_head() -> void:
	_head = Node3D.new()
	_head.scale = Vector3.ONE * HEAD_SCALE
	_rig.add_child(_head)
	# Long wedge skull: broad at the jaw hinge, narrowing to a rounded muzzle.
	_loft(_head, SKULL, HIDE)
	for side in [-1.0, 1.0]:
		Art.soft(_head, Vector3(0.09, 0.07, 0.16), Vector3(side * 0.13, 0.2, -2.6), Color(0.08, 0.08, 0.1))
		# Cheek muscle over the jaw hinge.
		Art.soft(_head, Vector3(0.3, 0.6, 0.9), Vector3(side * 0.36, -0.1, 0.1), HIDE)
	# Lower jaw on a hinge, so it can open.
	_jaw = Node3D.new()
	_jaw.position = Vector3(0, -0.12, 0.35)
	_head.add_child(_jaw)
	_loft(_jaw, JAW, HIDE_LIGHT)
	Art.soft(_jaw, Vector3(0.42, 0.08, 2.2), Vector3(0, 0.0, -1.5), MOUTH)
	# Teeth seated along both jaw lines, longest near the front.
	for side in [-1.0, 1.0]:
		for k in 9:
			var z := -0.75 - k * 0.24
			var size := 0.7 + 0.3 * sin(k * 2.4) + k * 0.04
			var up := _profile(SKULL, z)
			Art.cylinder(_head, 0.055 * size, 0.0, 0.26 * size, Vector3(side * up.y * 0.66, up.x - up.z * 0.75 - 0.1 * size, z), BONE, 4, Vector3(180, 0, 0))
			var low := _profile(JAW, z - 0.45)
			Art.cylinder(_jaw, 0.05 * size, 0.0, 0.22 * size, Vector3(side * low.y * 0.8, low.x + low.z * 0.6 + 0.07 * size, z - 0.45), BONE, 4)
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
		for k in 3:
			Art.cylinder(_head, 0.08, 0.0, 0.55, Vector3(side * 0.62, 0.0 - k * 0.25, 0.35 + k * 0.15), BONE, 4, Vector3(70, 0, side * -55))


## Interpolated [center height, half width, half height] of a head profile at depth z.
func _profile(profile: Array, z: float) -> Vector3:
	for i in profile.size() - 1:
		var a: Array = profile[i]
		var b: Array = profile[i + 1]
		if z <= b[0]:
			return Vector3(a[1], a[2], a[3]).lerp(Vector3(b[1], b[2], b[3]), clampf(inverse_lerp(a[0], b[0], z), 0.0, 1.0))
	return Vector3.ZERO


## A smooth static shape from elliptical cross-sections, listed front to back.
func _loft(parent: Node3D, profile: Array, color: Color) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring in profile:
		for k in RING_SIDES:
			var a := TAU * k / RING_SIDES
			st.add_vertex(Vector3(cos(a) * ring[2], ring[1] + sin(a) * ring[3], ring[0]))
	for i in _tube_indices(profile.size()):
		st.add_index(i)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Art.mat(color)
	parent.add_child(mi)


## Triangles joining consecutive rings of RING_SIDES vertices into a tube.
func _tube_indices(rings: int) -> PackedInt32Array:
	var indices := PackedInt32Array()
	for r in rings - 1:
		for k in RING_SIDES:
			var a := r * RING_SIDES + k
			var b := r * RING_SIDES + (k + 1) % RING_SIDES
			# Clockwise from outside, which Godot treats as the front face.
			indices.append_array([a, a + RING_SIDES, b, b, a + RING_SIDES, b + RING_SIDES])
	return indices


func _mirror(v: Vector3, s: float) -> Vector3:
	return Vector3(v.x * s, v.y, v.z)


func _build_legs() -> void:
	for side in [-1.0, 1.0]:
		_legs.append([
			Art.cylinder(_rig, 0.72, 0.36, 1.0, Vector3.ZERO, HIDE, 8),
			Art.cylinder(_rig, 0.36, 0.2, 1.0, Vector3.ZERO, HIDE, 8),
			Art.cylinder(_rig, 0.2, 0.2, 1.0, Vector3.ZERO, HIDE, 8),
			Art.sphere(_rig, 0.37, Vector3.ZERO, HIDE),
			Art.sphere(_rig, 0.22, Vector3.ZERO, HIDE),
			Art.sphere(_rig, 0.8, Vector3.ZERO, HIDE, Vector3(0.85, 1.0, 1.1)),
		])
		_claws(_mirror(HIND_FOOT, side), 0.34, 1.0)


## A clawed foot: pad plus three spread talons pointing forward.
func _claws(at: Vector3, spread: float, length: float) -> void:
	Art.soft(_rig, Vector3(0.7, 0.34, 0.95), at + Vector3(0, 0, -0.15), HIDE)
	for c in 3:
		var root := at + Vector3((c - 1) * spread * 0.7, 0.03, -0.45)
		var tip := at + Vector3((c - 1) * spread * 1.3, -0.14, -0.45 - 0.6 * length)
		Art.place_between(Art.cylinder(_rig, 0.1, 0.0, 1.0, Vector3.ZERO, BONE, 5), root, tip)


func _build_wings() -> void:
	_membrane_mat = Art.mat_double(MEMBRANE)
	var mi := MeshInstance3D.new()
	mi.mesh = _wing_mesh
	_rig.add_child(mi)
	for side in [-1.0, 1.0]:
		_wing_bones.append([
			Art.cylinder(_rig, 0.46, 0.28, 1.0, Vector3.ZERO, HIDE, 8),
			Art.cylinder(_rig, 0.28, 0.2, 1.0, Vector3.ZERO, HIDE, 8),
			Art.cylinder(_rig, 0.13, 0.03, 1.0, Vector3.ZERO, HIDE_LIGHT, 5),
			Art.cylinder(_rig, 0.12, 0.03, 1.0, Vector3.ZERO, HIDE_LIGHT, 5),
			Art.cylinder(_rig, 0.11, 0.03, 1.0, Vector3.ZERO, HIDE_LIGHT, 5),
			Art.sphere(_rig, 0.31, Vector3.ZERO, HIDE),
			Art.sphere(_rig, 0.56, Vector3.ZERO, HIDE, Vector3(0.9, 1.1, 1.2)),  # shoulder muscle
		])
		_claws(_mirror(KNUCKLES, side), 0.3, 0.8)


func _pose_wings(breath: float) -> void:
	var flex := sin(_t * 0.7) * 0.15
	_wing_mesh.clear_surfaces()
	_wing_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _membrane_mat)
	for side in 2:
		var s := -1.0 if side == 0 else 1.0
		var root := _mirror(SHOULDER, s) + Vector3(0, breath, 0)
		var elbow := _mirror(ELBOW, s) + Vector3(0, breath * 0.6, 0)
		var w := _mirror(KNUCKLES, s) + Vector3(0, 0.12, 0)
		# Half-folded: the fingers sweep up and back from the planted knuckles.
		var tips: Array[Vector3] = [
			_mirror(Vector3(5.9 + flex, 5.9 + flex, 1.6), s),
			_mirror(Vector3(5.3 + flex, 3.5 + flex, 3.6), s),
			_mirror(Vector3(3.3 + flex, 2.0, 4.4), s),
		]
		var attach := _mirror(Vector3(0.75, 3.5, 1.9), s) + Vector3(0, breath, 0)
		var bones: Array = _wing_bones[side]
		Art.place_between(bones[0], root, elbow)
		Art.place_between(bones[1], elbow, w)
		for f in 3:
			Art.place_between(bones[2 + f], w, tips[f])
		bones[5].position = elbow
		bones[6].position = root
		# Membrane, with the trailing edge scalloped between the finger tips.
		_tri(w, elbow, tips[0])
		_web(w, tips[0], tips[1])
		_web(w, tips[1], tips[2])
		_web(elbow, tips[2], attach)
		_tri(w, tips[2], elbow)
		_tri(elbow, attach, root)
	_wing_mesh.surface_end()


## A membrane panel between two edges from o, its free edge curving inward.
func _web(o: Vector3, a: Vector3, b: Vector3) -> void:
	var mid := a.lerp(b, 0.5).lerp(o, 0.4)
	var prev := a
	for i in range(1, 7):
		var p := _bezier(a, mid, b, i / 6.0)
		_tri(o, prev, p)
		prev = p


func _tri(a: Vector3, b: Vector3, c: Vector3) -> void:
	var n := (b - a).cross(c - a).normalized()
	for v in [a, b, c]:
		_wing_mesh.surface_set_normal(n)
		_wing_mesh.surface_add_vertex(v)


## Solid where it touches the ground (metres): knuckles, hind feet and the resting
## tail. The hunter can walk right under the chest and belly.
func _add_colliders() -> void:
	var body := StaticBody3D.new()
	add_child(body)
	for side in [-1.0, 1.0]:
		for foot in [KNUCKLES, HIND_FOOT]:
			var shape := CylinderShape3D.new()
			shape.radius = 0.8
			shape.height = 4.0
			var cs := CollisionShape3D.new()
			cs.shape = shape
			cs.position = _mirror(foot, side) * SIZE + Vector3(0, 1.6, 0)
			body.add_child(cs)
	# The last span is the moving tail tip, which stays non-solid.
	for i in range(TAIL_START + 1, SPINE.size() - 2):
		var a: Vector3 = SPINE[i][0] * SIZE
		var b: Vector3 = SPINE[i + 1][0] * SIZE
		var capsule := CapsuleShape3D.new()
		capsule.radius = (SPINE[i][1] + SPINE[i + 1][1]) * 0.5 * SIZE
		capsule.height = a.distance_to(b) + capsule.radius * 2.0
		var cs := CollisionShape3D.new()
		cs.shape = capsule
		Art.place_between(cs, a, b)
		cs.basis = cs.basis.orthonormalized()
		body.add_child(cs)


func _process(delta: float) -> void:
	_t += delta
	_pose()


func _pose() -> void:
	var breath := sin(_t * 1.1) * 0.07
	_pose_skin(breath)
	# Jaw hangs slightly open and works with each breath.
	_jaw.rotation.x = -0.2 - sin(_t * 1.1) * 0.06

	# Hind legs: thigh and shin by IK, then the raised ankle down to the foot.
	for side in 2:
		var s := -1.0 if side == 0 else 1.0
		var hip := _mirror(HIP, s) + Vector3(0, breath, 0)
		var foot := _mirror(HIND_FOOT, s)
		var ankle := foot + Vector3(0, 0.75, 0.75)
		var knee := _ik(hip, ankle, THIGH, SHIN, Vector3(s * 0.35, 0.0, -1.0))
		var leg: Array = _legs[side]
		Art.place_between(leg[0], hip, knee)
		Art.place_between(leg[1], knee, ankle)
		Art.place_between(leg[2], ankle, foot)
		leg[3].position = knee
		leg[4].position = ankle
		leg[5].position = hip

	_pose_wings(breath)


## The spine at rest plus idle motion: breathing, a slow neck sway, a twitching tail tip.
func _spine_points(breath: float) -> PackedVector3Array:
	var pts := PackedVector3Array()
	var last := SPINE.size() - 1
	for i in SPINE.size():
		var p: Vector3 = SPINE[i][0]
		if i < TAIL_START:
			var neck := clampf((5.0 - i) / 5.0, 0.0, 1.0)
			p.x += sin(_t * 0.8 - neck * 1.5) * 0.55 * neck * neck
			p.y += breath * (1.0 + neck)
		elif i >= last - 1:
			var tip := 1.0 if i == last else 0.15
			p.x += sin(_t * 1.1) * 0.7 * tip
			p.y += (sin(_t * 1.7) * 0.5 + 0.5) * 0.5 * tip
		pts.append(p)
	return pts


func _pose_skin(breath: float) -> void:
	var pts := _spine_points(breath)
	var n := pts.size()
	var rings := (n - 1) * RINGS_PER_SPAN + 1
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	verts.resize(rings * RING_SIDES)
	normals.resize(rings * RING_SIDES)
	var centers := PackedVector3Array()
	var radii := PackedVector2Array()
	for r in rings:
		var i := mini(r / RINGS_PER_SPAN, n - 2)
		var u := float(r - i * RINGS_PER_SPAN) / RINGS_PER_SPAN
		centers.append(pts[i].cubic_interpolate(pts[i + 1], pts[maxi(i - 1, 0)], pts[mini(i + 2, n - 1)], u))
		var e := smoothstep(0.0, 1.0, u)
		radii.append(Vector2(lerpf(SPINE[i][1], SPINE[i + 1][1], e), lerpf(SPINE[i][2], SPINE[i + 1][2], e)))
	var tops := PackedVector3Array()
	var ups := PackedVector3Array()
	for r in rings:
		var along := (centers[mini(r + 1, rings - 1)] - centers[maxi(r - 1, 0)]).normalized()
		var right := Vector3.UP.cross(along).normalized()
		var up := along.cross(right)
		for k in RING_SIDES:
			var a := TAU * k / RING_SIDES
			var x := right * cos(a)
			var y := up * sin(a)
			var v := r * RING_SIDES + k
			verts[v] = centers[r] + x * radii[r].x + y * radii[r].y
			normals[v] = (x / radii[r].x + y / radii[r].y).normalized()
		tops.append(centers[r] + up * radii[r].y)
		ups.append((up + along * 0.7).normalized())  # Spikes rake backward.
	_skin_arrays[Mesh.ARRAY_VERTEX] = verts
	_skin_arrays[Mesh.ARRAY_NORMAL] = normals
	_skin.clear_surfaces()
	_skin.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _skin_arrays)
	_skin.surface_set_material(0, _skin_mat)

	for i in SPIKES:
		var f := lerpf(1.0, rings - 3.0, float(i) / (SPIKES - 1))
		var r := int(f)
		var up := ups[r].lerp(ups[r + 1], f - r).normalized()
		var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
		var h: float = _spikes[i].mesh.height
		_spikes[i].transform = Transform3D(Basis(side, up, side.cross(up)), tops[r].lerp(tops[r + 1], f - r) + up * h * 0.35)

	# The head rides the end of the neck, looking a little down at its prey.
	_head.position = centers[0] + Vector3(0, 0.05, -0.2)
	_head.rotation = Vector3(deg_to_rad(-14.0) + sin(_t * 1.1) * 0.03, sin(_t * 0.8 - 1.5) * 0.15, 0)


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
