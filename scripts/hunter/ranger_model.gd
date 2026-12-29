extends Skeleton3D
## The detailed hunter: a young ranger in off-white linen, with leather boots and gloves, under
## a moss green hood and a cape of simulated cloth. One smooth mesh bent by the same joints
## the hunter's animations already move. Faces -Z, soles at y = 0.

const Sculpt = preload("res://scripts/core/sculpt.gd")
const Cape = preload("res://scripts/hunter/cape.gd")

const MOSS := Color(0.30, 0.36, 0.205)
const MOSS_DARK := Color(0.195, 0.245, 0.14)
const MOSS_LIGHT := Color(0.49, 0.52, 0.34)
const LINEN := Color(0.87, 0.82, 0.71)
const LINEN_SHADE := Color(0.72, 0.65, 0.53)
const TROUSERS := Color(0.74, 0.68, 0.56)
const LEATHER := Color(0.45, 0.30, 0.18)
const LEATHER_DARK := Color(0.28, 0.185, 0.12)
const LEATHER_LIGHT := Color(0.58, 0.41, 0.26)
const BRASS := Color(0.80, 0.63, 0.33)
const SKIN := Color(0.90, 0.70, 0.55)
const SKIN_WARM := Color(0.84, 0.55, 0.44)
const HAIR := Color(0.25, 0.15, 0.10)
const HAIR_LIGHT := Color(0.46, 0.29, 0.17)
const EYE := Color(0.24, 0.42, 0.28)
const INK := Color(0.12, 0.08, 0.07)

enum { BODY, HEAD, HIP_L, HIP_R, KNEE_L, KNEE_R, ANKLE_L, ANKLE_R, SHOULDER_L, SHOULDER_R, ELBOW_L, ELBOW_R, EYES }

const HEAD_MIDDLE := Vector3(0, 1.28, -0.02)
## Height, half width, depth in front, depth behind: from the chin to the crown.
const HEAD_SHAPE := [
	[1.092, 0.030, 0.095, 0.00], [1.112, 0.062, 0.122, 0.03], [1.150, 0.100, 0.138, 0.075], [1.195, 0.132, 0.145, 0.115],
	[1.250, 0.150, 0.146, 0.145], [1.310, 0.155, 0.146, 0.160], [1.370, 0.145, 0.132, 0.155], [1.415, 0.112, 0.098, 0.122],
	[1.442, 0.062, 0.052, 0.068],
]

static var _made: ArrayMesh

var _joints: Array[Node3D] = []  # What each bone follows; null where it is worked out here.
var _cape: MeshInstance3D
var _hunter: Node3D
var _body: Node3D
var _blink := 2.0


## joints: pivots in the order of the bones above, all somewhere under `body`.
func setup(hunter: Node3D, body: Node3D, joints: Array[Node3D]) -> void:
	_hunter = hunter
	_body = body
	_joints = joints
	for i in joints.size() + 1:
		add_bone("b%d" % i)
		var pose := Transform3D(Basis.IDENTITY, Vector3(0, 1.245, -0.16)) if i == EYES else _pose(i)
		set_bone_rest(i, pose)
		set_bone_pose(i, pose)
	var skin := MeshInstance3D.new()
	skin.mesh = _look()
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/character.gdshader")
	skin.material_override = m
	add_child(skin)
	skin.skin = create_skin_from_rest_transforms()
	skin.skeleton = NodePath("..")
	skin.extra_cull_margin = 1.0
	_cape = Cape.new()
	add_child(_cape)
	var cloth := _cape_colors()
	_cape.setup(cloth[0], cloth[1], cloth[2])


## The sculpted body, made once and shared.
func _look() -> ArrayMesh:
	if _made == null:
		_made = _sculpt()
	return _made


## The cape's color, its trim and its lining.
func _cape_colors() -> Array[Color]:
	return [MOSS, MOSS_LIGHT, MOSS_DARK.darkened(0.25)]


## A joint's place inside the body.
func _pose(i: int) -> Transform3D:
	var node := _joints[i]
	var xf := Transform3D.IDENTITY
	while node != _body:
		xf = node.transform * xf
		node = node.get_parent()
	return xf


## Call after the hunter has been posed for the frame.
func follow(delta: float, ground: float) -> void:
	if not visible:
		return
	for i in _joints.size():
		set_bone_pose(i, _pose(i))
	# Blink now and then: the eyes flatten for a moment.
	_blink -= delta
	if _blink < -0.13:
		_blink = randf_range(1.8, 5.0)
	var shut := 0.12 if _blink < 0.0 else 1.0
	var head := get_bone_pose(HEAD)
	set_bone_pose(EYES, head * Transform3D(Basis.from_scale(Vector3(1, shut, 1)), Vector3(0, 1.245, -0.16) - get_bone_rest(HEAD).origin))
	var poses: Array[Transform3D] = []
	for i in _joints.size():
		poses.append(get_bone_pose(i))
	var bumps := [
		[Vector3(0, 0.60, 0.0), Vector3(0, 0.98, 0.0), 0.175],
		[Vector3(-0.1, 0.96, 0.0), Vector3(0.1, 0.96, 0.0), 0.155],
	]
	for i in 2:
		var knee := poses[KNEE_L + i]
		bumps.append([poses[HIP_L + i].origin, knee.origin, 0.115])
		bumps.append([knee.origin, poses[ANKLE_L + i].origin, 0.095])
	_cape.follow(_hunter.get_global_transform_interpolated() * _body.transform, bumps, ground, delta)


# --- Which joints pull on which parts ---

static func _w_body(_p: Vector3) -> Dictionary:
	return {BODY: 1.0}


static func _w_head(_p: Vector3) -> Dictionary:
	return {HEAD: 1.0}


static func _w_eyes(_p: Vector3) -> Dictionary:
	return {EYES: 1.0}


static func _w_neck(p: Vector3) -> Dictionary:
	var up := smoothstep(1.02, 1.14, p.y)
	return {HEAD: up, BODY: 1.0 - up}


static func _w_leg(p: Vector3) -> Dictionary:
	var i := 0 if p.x < 0.0 else 1
	var hip := 1.0 - smoothstep(0.55, 0.70, p.y)
	var knee := 1.0 - smoothstep(0.275, 0.365, p.y)
	var foot := 1.0 - smoothstep(0.085, 0.14, p.y)
	return {BODY: 1.0 - hip, HIP_L + i: hip * (1.0 - knee), KNEE_L + i: knee * (1.0 - foot), ANKLE_L + i: foot}


static func _w_arm(p: Vector3) -> Dictionary:
	var i := 0 if p.x < 0.0 else 1
	var out := smoothstep(0.13, 0.24, absf(p.x) + maxf(0.95 - p.y, 0.0))
	var elbow := 1.0 - smoothstep(0.735, 0.825, p.y)
	return {BODY: 1.0 - out, SHOULDER_L + i: out * (1.0 - elbow), ELBOW_L + i: out * elbow}


## The tunic's skirt rides on the thighs, so legs push it instead of poking through.
static func _w_skirt(p: Vector3) -> Dictionary:
	var down := smoothstep(0.70, 0.50, p.y) * 0.85
	var right := smoothstep(-0.09, 0.09, p.x)
	return {BODY: 1.0 - down, HIP_L: down * (1.0 - right), HIP_R: down * right}


static func _w_mantle(p: Vector3) -> Dictionary:
	var i := 0 if p.x < 0.0 else 1
	var arm := smoothstep(0.15, 0.31, absf(p.x)) * smoothstep(1.06, 0.97, p.y) * 0.72
	return {BODY: 1.0 - arm, SHOULDER_L + i: arm}


# --- The sculpture ---

static func _ring(y: float, rx: float, rz: float, x := 0.0, z := 0.0, front := 1.0) -> Array:
	return [Vector3(x, y, z), Vector3(rx, 0, 0), Vector3(0, 0, rz), front]


## The face's surface at a point seen from the front.
static func _face(x: float, y: float, lift := 0.0) -> Vector3:
	var i := 0
	while i < HEAD_SHAPE.size() - 2 and HEAD_SHAPE[i + 1][0] < y:
		i += 1
	var a: Array = HEAD_SHAPE[i]
	var b: Array = HEAD_SHAPE[i + 1]
	var u := smoothstep(a[0] - 0.02, b[0] + 0.02, y)
	u = clampf((y - a[0]) / (b[0] - a[0]), 0.0, 1.0)
	var wide := lerpf(a[1], b[1], u)
	var deep := lerpf(a[2], b[2], u)
	return Vector3(x, y, HEAD_MIDDLE.z - deep * sqrt(maxf(1.0 - pow(x / wide, 2.0), 0.0)) - lift)


static func _dot(s: Sculpt, at: Vector2, size: Vector2, color: Color, lift: float, weigh: Callable, tilt := 0.0, sides := 14) -> void:
	var edge := PackedVector3Array()
	for k in sides:
		var a := TAU * k / sides
		var q := Vector2(cos(a) * size.x, sin(a) * size.y).rotated(tilt)
		edge.append(_face(at.x + q.x, at.y + q.y, lift))
	s.patch(_face(at.x, at.y, lift), edge, Vector3(at.x * 3.0, 0.25, -1.0).normalized(), color, weigh)


## A drawn line on the face, through points, thick in the middle.
static func _line(s: Sculpt, points: Array, thick: float, color: Color, lift: float, weigh: Callable) -> void:
	var rings := []
	for i in points.size():
		var fat := thick * (0.35 + 0.65 * sin(PI * (i + 0.4) / (points.size() - 0.2)))
		rings.append([_face(points[i].x, points[i].y, lift), Vector3(0, fat, 0), Vector3(0, 0, 0.004)])
	s.sweep(rings, 6, color, weigh, {"caps": true})


static func _sculpt() -> ArrayMesh:
	var s := Sculpt.new()
	_legs(s)
	_torso(s)
	_arms(s)
	_head(s)
	_hood(s)
	return s.mesh()


static func _legs(s: Sculpt, trousers := TROUSERS) -> void:
	for side: float in [-1.0, 1.0]:
		var x := side * 0.105
		var wrinkle := func(a: float, t: float) -> float:
			return 1.0 + 0.035 * sin(t * 46.0 + a * 2.0) * smoothstep(0.35, 0.8, t)
		s.sweep([
			_ring(0.70, 0.085, 0.105, side * 0.080), _ring(0.60, 0.090, 0.102, side * 0.098, 0.005),
			_ring(0.48, 0.080, 0.088, x), _ring(0.37, 0.068, 0.074, x, -0.004), _ring(0.31, 0.068, 0.074, x, -0.004), _ring(0.23, 0.055, 0.060, x, 0.004),
		], 20, func(p: Vector3, t: float, _a: float) -> Color:
			return trousers.darkened(0.14 * smoothstep(0.5, 1.0, t)) if absf(p.x - x) < 0.2 else trousers,
			_w_leg, {"bump": wrinkle, "steps": 6})
		# Boot: a fitted shaft to just below the knee, with straps and a turned-down cuff.
		s.sweep([
			_ring(0.315, 0.078, 0.083, x, 0.0), _ring(0.25, 0.071, 0.077, x, 0.006), _ring(0.18, 0.060, 0.066, x, 0.006),
			_ring(0.12, 0.053, 0.060, x, 0.004), _ring(0.07, 0.056, 0.068, x, 0.002),
		], 20, func(p: Vector3, _t: float, a: float) -> Color:
			if absf(p.y - 0.205 - 0.012 * sin(a)) < 0.011 or absf(p.y - 0.135 - 0.012 * sin(a)) < 0.011:
				return LEATHER_DARK
			return LEATHER.darkened(0.18 * smoothstep(0.2, 0.08, p.y)),
			_w_leg, {"steps": 8})
		s.sweep([
			_ring(0.330, 0.074, 0.079, x), _ring(0.338, 0.085, 0.090, x), _ring(0.305, 0.093, 0.098, x), _ring(0.268, 0.091, 0.096, x, 0.004), _ring(0.264, 0.080, 0.086, x, 0.004),
		], 20, func(p: Vector3, _t: float, _a: float) -> Color:
			return LEATHER_DARK if p.y < 0.277 else LEATHER_LIGHT, _w_leg)
		for y: float in [0.205, 0.135]:
			_stud(s, Vector3(x + side * 0.066, y, 0.0), 0.012, _w_leg)
		# Foot: heel, arch and a rounded toe, flat underneath, on a darker sole.
		var foot := [
			[Vector3(x, 0.058, 0.075), Vector3(0.030, 0, 0), Vector3(0, 0.040, 0)],
			[Vector3(x, 0.062, 0.050), Vector3(0.050, 0, 0), Vector3(0, 0.060, 0)],
			[Vector3(x, 0.066, 0.000), Vector3(0.055, 0, 0), Vector3(0, 0.066, 0)],
			[Vector3(x + side * 0.003, 0.050, -0.065), Vector3(0.057, 0, 0), Vector3(0, 0.058, 0)],
			[Vector3(x + side * 0.004, 0.038, -0.130), Vector3(0.058, 0, 0), Vector3(0, 0.044, 0)],
			[Vector3(x + side * 0.002, 0.032, -0.178), Vector3(0.040, 0, 0), Vector3(0, 0.030, 0)],
		]
		s.sweep(foot, 18, func(p: Vector3, _t: float, _a: float) -> Color:
			if p.y < 0.020:
				return INK.lightened(0.05)
			return LEATHER_DARK if p.z < -0.125 else LEATHER.darkened(0.14),
			_w_leg_foot(side), {"caps": true, "floor": 0.004, "steps": 5})


static func _w_leg_foot(side: float) -> Callable:
	var bone := ANKLE_L if side < 0.0 else ANKLE_R
	return func(_p: Vector3) -> Dictionary: return {bone: 1.0}


static func _stud(s: Sculpt, at: Vector3, size: float, weigh: Callable) -> void:
	s.sweep([
		[at - Vector3(0, size * 0.7, 0), Vector3(size * 0.7, 0, 0), Vector3(0, 0, size * 0.7)],
		[at, Vector3(size, 0, 0), Vector3(0, 0, size)],
		[at + Vector3(0, size * 0.7, 0), Vector3(size * 0.7, 0, 0), Vector3(0, 0, size * 0.7)],
	], 8, BRASS, weigh, {"caps": true, "steps": 2})


static func _torso(s: Sculpt) -> void:
	# Linen tunic: soft chest, narrow waist, and an open collar laced at the throat.
	s.sweep([
		_ring(0.64, 0.150, 0.118), _ring(0.71, 0.138, 0.106), _ring(0.79, 0.146, 0.110), _ring(0.88, 0.164, 0.122, 0, 0, 1.04),
		_ring(0.96, 0.172, 0.118, 0, 0, 1.02), _ring(1.015, 0.145, 0.098), _ring(1.05, 0.090, 0.074), _ring(1.075, 0.064, 0.062),
	], 48, func(p: Vector3, _t: float, _a: float) -> Color:
		var front := p.z < 0.0
		var gap := (p.y - 0.90) * 0.34
		if front and p.y > 0.905 and absf(p.x) < gap:
			return SKIN.darkened(0.06)
		if front and p.y > 0.89 and absf(p.x) < gap + 0.014:
			return LEATHER_LIGHT if fmod(p.y * 100.0, 3.2) < 1.2 else LINEN_SHADE
		return LINEN.lerp(LINEN_SHADE, 0.55 * smoothstep(0.80, 0.70, p.y)),
		_w_body, {"steps": 7, "square": 0.86, "bump": func(a: float, t: float) -> float:
			return 1.0 + 0.012 * sin(a * 9.0 + t * 20.0) * smoothstep(0.5, 0.15, t)})
	# Skirt of the tunic: gathered under the belt, split at the sides, with a moss green hem.
	s.sweep([
		_ring(0.715, 0.142, 0.112), _ring(0.66, 0.168, 0.138), _ring(0.58, 0.192, 0.160, 0, 0.004), _ring(0.495, 0.212, 0.180, 0, 0.008),
	], 60, func(p: Vector3, t: float, a: float) -> Color:
		if p.y < 0.528 and p.y > 0.507:
			return MOSS
		return LINEN.lerp(LINEN_SHADE, 0.35 * smoothstep(0.4, 1.0, sin(a * 10.0 + 1.0)) + 0.25 * smoothstep(0.25, 0.0, t)),
		_w_skirt, {"steps": 7, "bump": func(a: float, t: float) -> float:
			var split := pow(absf(cos(a)), 14.0)
			return 1.0 + (0.045 * sin(a * 10.0) - 0.10 * split) * t})
	# Leather half-corset over the waist, the belt on top of it, and its brass buckle.
	s.sweep([
		_ring(0.685, 0.153, 0.121), _ring(0.73, 0.147, 0.115), _ring(0.79, 0.153, 0.118), _ring(0.835, 0.163, 0.126, 0, 0, 1.02), _ring(0.838, 0.150, 0.112),
	], 48, func(p: Vector3, _t: float, _a: float) -> Color:
		if p.y > 0.820:
			return LEATHER_LIGHT
		if p.z < 0.0 and absf(p.x) < 0.016:
			return LEATHER_LIGHT if fmod(p.y * 100.0, 2.8) < 1.1 else LEATHER_DARK
		return LEATHER.darkened(0.10 * smoothstep(0.78, 0.70, p.y)),
		_w_body, {"square": 0.88})
	s.sweep([_ring(0.676, 0.152, 0.122), _ring(0.680, 0.165, 0.134), _ring(0.716, 0.162, 0.131), _ring(0.721, 0.148, 0.118)],
		40, func(p: Vector3, _t: float, _a: float) -> Color: return LEATHER_DARK.lightened(0.05) if p.y < 0.709 and p.y > 0.688 else LEATHER_DARK, _w_body, {"square": 0.9})
	s.sweep([
		[Vector3(0, 0.672, -0.137), Vector3(0.026, 0, 0), Vector3(0, 0, 0.008)], [Vector3(0, 0.678, -0.140), Vector3(0.034, 0, 0), Vector3(0, 0, 0.012)],
		[Vector3(0, 0.720, -0.138), Vector3(0.034, 0, 0), Vector3(0, 0, 0.012)], [Vector3(0, 0.726, -0.135), Vector3(0.026, 0, 0), Vector3(0, 0, 0.008)],
	], 12, func(p: Vector3, _t: float, _a: float) -> Color:
		return LEATHER_DARK if absf(p.x) < 0.017 and absf(p.y - 0.699) < 0.012 else BRASS, _w_body, {"caps": true, "square": 0.4, "steps": 5})
	# The belt's loose end, a pouch on the right hip and a small one beside it.
	s.sweep([
		[Vector3(0.045, 0.695, -0.142), Vector3(0.013, 0, 0), Vector3(0, 0, 0.006)], [Vector3(0.055, 0.62, -0.168), Vector3(0.013, 0, 0), Vector3(0, 0, 0.006)],
		[Vector3(0.058, 0.56, -0.180), Vector3(0.010, 0, 0), Vector3(0, 0, 0.005)],
	], 8, LEATHER_DARK, _w_skirt, {"caps": true})
	_pouch(s, Vector3(0.150, 0.645, -0.088), 0.052, 0.60)
	_pouch(s, Vector3(0.178, 0.655, 0.015), 0.042, 1.45)
	# Strap across the chest, from the right shoulder to the left hip, following the body.
	var strap := []
	for k in 13:
		var a := TAU * k / 12.0
		var y := 0.875 + 0.150 * sin(a) + 0.01 * cos(a * 2.0)
		var wide := 0.170 if y > 0.8 else 0.158
		var turn := Vector3(cos(a + 0.0), 0, 0)
		# Front half rises to the right, back half comes down again.
		var x := sin(a) * wide * 0.86
		var z := -cos(a) * 0.131
		turn = Vector3(x, 0, z * 1.3).normalized()
		strap.append([Vector3(x, y, z), Vector3(-0.012 * signf(cos(a) + 0.001) * absf(cos(a)), 0.017, 0), turn * 0.006])
	s.sweep(strap, 8, func(_p: Vector3, _t: float, a: float) -> Color:
		return LEATHER if absf(cos(a)) < 0.75 else LEATHER_DARK, _w_body, {"steps": 5})


static func _pouch(s: Sculpt, at: Vector3, size: float, yaw: float) -> void:
	var turn := Basis(Vector3.UP, -yaw)
	var u := turn * Vector3(size, 0, 0)
	var v := turn * Vector3(0, 0, size * 0.62)
	s.sweep([
		[at + Vector3(0, -size * 0.95, 0), u * 0.80, v * 0.8], [at + Vector3(0, -size * 0.75, 0), u * 1.0, v * 1.0], [at, u, v * 1.05], [at + Vector3(0, size * 0.65, 0), u * 0.92, v * 0.8],
	], 16, LEATHER, _w_skirt, {"caps": true, "square": 0.6})
	s.sweep([
		[at + Vector3(0, -size * 0.12, 0), u * 0.95, v * 1.22], [at + Vector3(0, size * 0.1, 0), u * 1.07, v * 1.2], [at + Vector3(0, size * 0.72, 0), u * 0.98, v * 0.9],
	], 16, LEATHER_LIGHT.darkened(0.1), _w_skirt, {"caps": true, "square": 0.6})
	_stud(s, at + turn * Vector3(0, -size * 0.08, -size * 0.78), size * 0.2, _w_skirt)


static func _arms(s: Sculpt) -> void:
	for side: float in [-1.0, 1.0]:
		var x := side
		# Full linen sleeve, gathered where it goes into the glove.
		s.sweep([
			[Vector3(x * 0.130, 0.970, 0), Vector3(x * 0.030, 0.045, 0), Vector3(0, 0, 0.060)],
			[Vector3(x * 0.190, 0.965, 0), Vector3(x * 0.046, 0.034, 0), Vector3(0, 0, 0.066)],
			[Vector3(x * 0.240, 0.920, 0), Vector3(x * 0.056, 0.016, 0), Vector3(0, 0, 0.066)],
			[Vector3(x * 0.260, 0.850, 0), Vector3(x * 0.060, 0, 0), Vector3(0, 0, 0.066)],
			[Vector3(x * 0.269, 0.780, 0), Vector3(x * 0.061, 0, 0), Vector3(0, 0, 0.066)],
			[Vector3(x * 0.272, 0.725, 0), Vector3(x * 0.061, 0, 0), Vector3(0, 0, 0.064)],
			[Vector3(x * 0.273, 0.690, 0), Vector3(x * 0.044, 0, 0), Vector3(0, 0, 0.046)],
		], 24, func(p: Vector3, t: float, a: float) -> Color:
			if t < 0.36:
				return MOSS.darkened(0.12)  # Under the mantle, so a raised arm shows no white there.
			return LINEN.lerp(LINEN_SHADE, 0.6 * smoothstep(0.80, 1.0, t) + 0.25 * smoothstep(0.6, 1.0, sin(a * 5.0 + p.y * 30.0))),
			_w_arm, {"steps": 6, "bump": func(a: float, t: float) -> float: return 1.0 + 0.04 * sin(a * 5.0 + t * 9.0) * smoothstep(0.3, 0.8, t)})
		# Long leather glove: flared cuff, two straps, and a hand closed around the grip.
		s.sweep([
			_ring(0.728, 0.052, 0.054, x * 0.272), _ring(0.734, 0.066, 0.069, x * 0.272), _ring(0.700, 0.060, 0.063, x * 0.273),
			_ring(0.650, 0.047, 0.050, x * 0.276), _ring(0.600, 0.040, 0.043, x * 0.279), _ring(0.575, 0.041, 0.044, x * 0.280),
		], 20, func(p: Vector3, _t: float, _a: float) -> Color:
			if p.y > 0.718:
				return LEATHER_LIGHT
			return LEATHER_DARK if absf(p.y - 0.668) < 0.009 or absf(p.y - 0.612) < 0.008 else LEATHER,
			_w_arm, {"steps": 7})
		var hand := _w_hand(side)
		s.sweep([
			_ring(0.592, 0.034, 0.038, x * 0.280), _ring(0.565, 0.042, 0.047, x * 0.280, -0.004), _ring(0.540, 0.042, 0.048, x * 0.279, -0.008), _ring(0.516, 0.030, 0.034, x * 0.276, -0.010),
		], 14, LEATHER_DARK.lightened(0.04), hand, {"caps": true})
		for k in 4:  # Fingers curled forward and in.
			var y := 0.574 - k * 0.0165
			var out := x * 0.280
			s.sweep([
				[Vector3(out + x * 0.036, y, -0.026), Vector3(0, 0.0095, 0), Vector3(x * 0.010, 0, 0)],
				[Vector3(out + x * 0.026, y - 0.002, -0.054), Vector3(0, 0.0100, 0), Vector3(x * 0.007, 0, 0.007)],
				[Vector3(out - x * 0.006, y - 0.003, -0.060), Vector3(0, 0.0095, 0), Vector3(0, 0, 0.010)],
				[Vector3(out - x * 0.030, y - 0.002, -0.044), Vector3(0, 0.0080, 0), Vector3(x * 0.007, 0, 0.006)],
			], 8, LEATHER_DARK.lightened(0.10), hand, {"caps": true, "steps": 3})
		s.sweep([
			[Vector3(x * 0.250, 0.585, -0.018), Vector3(0.011, 0, 0), Vector3(0, 0.005, 0.011)], [Vector3(x * 0.240, 0.572, -0.046), Vector3(0.012, 0, 0), Vector3(0, 0.008, 0.008)],
			[Vector3(x * 0.252, 0.566, -0.070), Vector3(0.009, 0, 0), Vector3(0, 0.009, 0.004)],
		], 8, LEATHER_DARK.lightened(0.10), hand, {"caps": true})


static func _w_hand(side: float) -> Callable:
	var bone := ELBOW_L if side < 0.0 else ELBOW_R
	return func(_p: Vector3) -> Dictionary: return {bone: 1.0}


static func _head(s: Sculpt, hair := HAIR, hair_light := HAIR_LIGHT, eye := EYE, brow := HAIR) -> void:
	s.sweep([_ring(1.03, 0.056, 0.054, 0, 0.0), _ring(1.09, 0.048, 0.050, 0, -0.005), _ring(1.16, 0.055, 0.058, 0, -0.01)], 16, SKIN.darkened(0.14), _w_neck)
	var rings := []
	for row: Array in HEAD_SHAPE:
		rings.append(_ring(row[0], row[1], maxf(row[3], 0.02), 0, HEAD_MIDDLE.z, row[2] / maxf(row[3], 0.02)))
	s.sweep(rings, 36, func(p: Vector3, _t: float, _a: float) -> Color:
		if p.z > 0.02 or p.y > 1.385:
			return hair
		# Warm cheeks, and shade under the jaw.
		var cheek := smoothstep(0.045, 0.0, Vector2(absf(p.x) - 0.085, (p.y - 1.200) * 1.5).length())
		return SKIN.lerp(SKIN_WARM, cheek * 0.45).darkened(0.16 * smoothstep(1.125, 1.095, p.y)),
		_w_head, {"caps": true, "steps": 5})
	# Small nose.
	s.sweep([
		[_face(0, 1.246, -0.004), Vector3(0.008, 0, 0), Vector3(0, 0, 0.006)], [_face(0, 1.218, 0.006), Vector3(0.011, 0, 0), Vector3(0, 0, 0.011)],
		[_face(0, 1.203, 0.008), Vector3(0.014, 0, 0), Vector3(0, 0, 0.012)], [_face(0, 1.194, -0.002), Vector3(0.009, 0, 0), Vector3(0, 0, 0.006)],
	], 10, SKIN.lightened(0.04), _w_head, {"caps": true})
	for side: float in [-1.0, 1.0]:
		var e := Vector2(side * 0.062, 1.245)
		_dot(s, e, Vector2(0.027, 0.027), Color(0.96, 0.95, 0.90), 0.0025, _w_eyes)
		_dot(s, e + Vector2(-side * 0.002, -0.001), Vector2(0.0175, 0.0245), eye.darkened(0.35), 0.0040, _w_eyes)
		_dot(s, e + Vector2(-side * 0.002, -0.007), Vector2(0.0135, 0.0155), eye.lightened(0.18), 0.0050, _w_eyes)
		_dot(s, e + Vector2(-side * 0.002, 0.001), Vector2(0.0075, 0.0120), INK, 0.0060, _w_eyes)
		_dot(s, e + Vector2(0.007, 0.011), Vector2(0.0055, 0.0065), Color.WHITE, 0.0072, _w_eyes)
		# Upper lid, sweeping out to a point, then a level, determined brow.
		_line(s, [e + Vector2(-side * 0.029, 0.014), e + Vector2(-side * 0.012, 0.027), e + Vector2(side * 0.012, 0.027), e + Vector2(side * 0.030, 0.014), e + Vector2(side * 0.037, 0.005)], 0.0052, INK, 0.006, _w_eyes)
		_line(s, [e + Vector2(-side * 0.032, 0.043), e + Vector2(-side * 0.005, 0.054), e + Vector2(side * 0.034, 0.051)], 0.0062, brow, 0.005, _w_head)
	_line(s, [Vector2(-0.020, 1.157), Vector2(-0.004, 1.1535), Vector2(0.012, 1.155), Vector2(0.024, 1.160)], 0.0034, SKIN_WARM.darkened(0.45), 0.003, _w_head)
	# Hair escaping the hood: a fringe swept to the left, and longer locks by the cheeks.
	for f: Array in [
		[0.105, 1.415, 0.140, 1.285, 0.026], [0.070, 1.430, 0.104, 1.292, 0.028], [0.035, 1.437, 0.062, 1.288, 0.029], [0.015, 1.440, 0.012, 1.276, 0.027],
		[-0.005, 1.440, -0.040, 1.296, 0.028], [-0.035, 1.436, -0.082, 1.287, 0.029], [-0.070, 1.428, -0.118, 1.290, 0.027], [-0.100, 1.412, -0.145, 1.268, 0.025],
	]:
		var a := _face(f[0], f[1], 0.012)
		var d := _face(f[2], f[3], 0.016)
		var b := _face(lerpf(f[0], f[2], 0.15), lerpf(f[1], f[3], 0.33), 0.030)
		var c := _face(lerpf(f[0], f[2], 0.55), lerpf(f[1], f[3], 0.70), 0.028)
		s.lock([a, b, c, d], f[4], 0.011, HEAD_MIDDLE, hair, hair_light, _w_head)
	for side: float in [-1.0, 1.0]:
		for lock: Array in [[0.148, 1.36, -0.060, 1.150, -0.105, 0.026], [0.156, 1.35, -0.025, 1.175, -0.065, 0.028], [0.140, 1.37, -0.090, 1.205, -0.128, 0.020]]:
			var a := Vector3(side * (lock[0] - 0.012), lock[1], lock[2])
			var d := Vector3(side * (lock[0] - 0.020), lock[3], lock[4])
			s.lock([a, a.lerp(d, 0.35) + Vector3(side * 0.020, 0, -0.004), a.lerp(d, 0.70) + Vector3(side * 0.016, 0, -0.002), d], lock[5], 0.011, HEAD_MIDDLE, hair, hair_light, _w_head)


static func _hood(s: Sculpt) -> void:
	# Mantle: a short collar of cloth over both shoulders, open at the throat, wavy at the edge.
	var sway := func(a: float, t: float) -> float: return 1.0 + 0.035 * sin(a * 8.0 + 0.6) * t
	s.sweep([
		_ring(1.105, 0.112, 0.112, 0, 0.015), _ring(1.075, 0.150, 0.130, 0, 0.012, 0.95), _ring(1.045, 0.218, 0.152, 0, 0.012, 0.92),
		_ring(1.000, 0.290, 0.168, 0, 0.010, 0.94), _ring(0.940, 0.330, 0.182, 0, 0.010, 0.94), _ring(0.895, 0.342, 0.190, 0, 0.012, 0.94), _ring(0.890, 0.325, 0.178, 0, 0.012, 0.94),
	], 64, func(p: Vector3, t: float, a: float) -> Color:
		if p.y < 0.918 and p.y > 0.905:
			return MOSS_LIGHT.darkened(0.2)
		return MOSS.darkened(0.16 * smoothstep(0.3, 1.0, sin(a * 8.0 - 1.0)) * t + 0.14 * smoothstep(0.3, 0.0, t)),
		_w_mantle, {"steps": 5, "bump": sway})
	# Folds where the hood gathers around the neck.
	for fold: Array in [[1.098, 0.142, 0.128, 0.030, MOSS], [1.066, 0.172, 0.146, 0.026, MOSS_DARK.lightened(0.08)]]:
		var loop := []
		for k in 25:
			var a := TAU * k / 24.0
			var out := Vector3(cos(a), 0, sin(a))
			var dip := 0.026 * maxf(-out.z, 0.0) + 0.006 * sin(a * 3.0 + fold[1] * 40.0)
			loop.append([Vector3(out.x * fold[1], fold[0] - dip, 0.008 + out.z * fold[2]), out * fold[3] * 0.9, Vector3(0, fold[3], 0)])
		s.sweep(loop, 10, fold[4], _w_neck, {"steps": 2})
	# The hood, from the opening back over the skull to a soft drooping point.
	var rings := []
	for r: Array in [
		[-0.112, 1.262, 0.158, 0.186, -0.030], [-0.142, 1.266, 0.174, 0.205, -0.034], [-0.095, 1.272, 0.196, 0.220, -0.022], [-0.02, 1.276, 0.204, 0.226, -0.008],
		[0.06, 1.276, 0.200, 0.222, 0.0], [0.13, 1.276, 0.172, 0.194, 0.012], [0.19, 1.278, 0.122, 0.146, 0.022], [0.245, 1.266, 0.070, 0.088, 0.022],
		[0.300, 1.232, 0.038, 0.044, 0.012], [0.335, 1.192, 0.012, 0.014, 0.0], [0.341, 1.185, 0.0005, 0.0005, 0.0],
	]:
		rings.append([Vector3(0, r[1], r[0]), Vector3(r[2], 0, 0), Vector3(0, r[3], r[4])])
	s.sweep(rings, 44, func(p: Vector3, t: float, a: float) -> Color:
		if t < 0.17:
			return MOSS_LIGHT.darkened(0.12)
		var seam := 0.22 if absf(p.x) < 0.007 and p.y > 1.2 else 0.0
		return MOSS.darkened(seam + 0.18 * smoothstep(1.22, 1.08, p.y) + 0.10 * smoothstep(0.5, 1.0, sin(a * 6.0 + p.z * 26.0)) * smoothstep(0.0, 0.12, p.z)),
		_w_neck_hood, {"steps": 5, "caps": false, "bump": func(a: float, t: float) -> float:
			# A slight peak over the brow, and creases that run back toward the point.
			var up := maxf(sin(a), 0.0)
			return 1.0 + 0.045 * pow(up, 10.0) * smoothstep(0.35, 0.05, t) + 0.018 * sin(a * 6.0 + t * 8.0) * smoothstep(0.35, 0.7, t)})
	# Leaf-shaped brooch that holds it all closed.
	s.sweep([
		[Vector3(0, 0.985, -0.158), Vector3(0.004, 0, 0), Vector3(0, 0, 0.005)], [Vector3(0, 1.005, -0.160), Vector3(0.020, 0, 0), Vector3(0, 0, 0.011)],
		[Vector3(0, 1.027, -0.157), Vector3(0.022, 0, 0), Vector3(0, 0, 0.012)], [Vector3(0, 1.056, -0.150), Vector3(0.003, 0, 0), Vector3(0, 0, 0.005)],
	], 10, func(p: Vector3, _t: float, _a: float) -> Color: return BRASS.darkened(0.35) if absf(p.x) < 0.003 else BRASS, _w_body, {"caps": true})


static func _w_neck_hood(p: Vector3) -> Dictionary:
	var up := smoothstep(1.04, 1.18, p.y)
	return {HEAD: up, BODY: 1.0 - up}
