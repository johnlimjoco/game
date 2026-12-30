extends RefCounted
## The two kinds of tree, each as an old giant and a young one: a broad tree whose crown gives
## most of the cover, in five twisted shapes, and a pine. Limbs of the broad trees snake
## sideways, sag and climb again, some of them mossy; the leaves are rough, flat dabs of one
## color that run together, over a dark heart.

const BARK := Color(0.29, 0.205, 0.155)
const MOSS := Color(0.27, 0.34, 0.17)
const LIMB_MOSS := Color(0.29, 0.38, 0.17)
const LEAF := Color(0.32, 0.44, 0.19)    # One color each: the light alone makes the tones.
const NEEDLE := Color(0.19, 0.34, 0.24)
const HEART := 0.5  # The alpha that tells the shader a part isn't wood.

## The broad trees, in meters for a giant.
## boughs: [thickness at the start, at the end, the points it winds through]; the first is the
## trunk, and each other one starts on a point of an earlier one.
## crown: the leaf masses, [middle, radius].
const SHAPES := [
	{  # Leans out, then doubles back over its own foot.
		boughs = [
			[1.35, 0.42, [Vector3(0, -0.6, 0), Vector3(0.6, 3, 0.2), Vector3(2.9, 6.2, 0.6), Vector3(3.4, 9.5, -0.4), Vector3(0.9, 12.4, -1.2), Vector3(-1.2, 15.5, -0.4), Vector3(0.6, 19, 0.8), Vector3(0.2, 24, 0)]],
			[0.80, 0.30, [Vector3(3.4, 9.5, -0.4), Vector3(6.3, 10.6, 0.6), Vector3(8.8, 9.4, 2.2), Vector3(11.0, 11.2, 3.0), Vector3(10.2, 14.4, 1.4), Vector3(8.6, 17, 1.6)]],
			[0.62, 0.26, [Vector3(-1.2, 15.5, -0.4), Vector3(-4.2, 14.4, 1.4), Vector3(-6.8, 16.4, 3.4), Vector3(-5.2, 19.6, 5), Vector3(-5.8, 22, 5)]]],
		crown = [[Vector3(0.5, 25.5, 0), 7.0], [Vector3(8.2, 18.5, 1.5), 5.6], [Vector3(-5.4, 22.5, 4.8), 5.6], [Vector3(-3.8, 21.5, -5.6), 5.5], [Vector3(3.6, 20.5, -6.0), 4.8]]},
	{  # Two trunks from one root, winding apart.
		boughs = [
			[1.15, 0.36, [Vector3(0, -0.6, 0), Vector3(-0.9, 2.6, 0), Vector3(-2.7, 6, 0.6), Vector3(-2.3, 9.8, 1.8), Vector3(-4.8, 13, 1.4), Vector3(-4.0, 17, -0.4), Vector3(-5.6, 21.5, -0.8)]],
			[1.00, 0.36, [Vector3(0.5, -0.6, -0.3), Vector3(1.3, 3, -0.5), Vector3(1.4, 6.5, -1.2), Vector3(4.4, 9.2, -1.0), Vector3(4.6, 13.2, 0.8), Vector3(2.0, 16.6, 1.6), Vector3(2.8, 22, 1)]],
			[0.58, 0.24, [Vector3(-2.3, 9.8, 1.8), Vector3(-1.0, 11.4, 4.6), Vector3(-2.4, 12.6, 7), Vector3(0.4, 16, 7.6), Vector3(0, 20, 6.4)]]],
		crown = [[Vector3(-5.4, 23, -1), 6.4], [Vector3(3, 25, 1), 6.6], [Vector3(0, 22, 6.4), 5.2], [Vector3(6.8, 18, -4.0), 5.0], [Vector3(-0.6, 21.5, -6.4), 4.8]]},
	{  # One heavy arm reaches out level, sags, and elbows up.
		boughs = [
			[1.40, 0.38, [Vector3(0, -0.6, 0), Vector3(-0.3, 2.8, 0.3), Vector3(0.3, 5.8, 0), Vector3(-1.9, 8.8, -0.9), Vector3(-1.5, 12.6, -2.2), Vector3(0.9, 16, -1.6), Vector3(0.2, 21, -1)]],
			[0.95, 0.34, [Vector3(0.3, 5.8, 0), Vector3(3.2, 7.9, 0.6), Vector3(6.6, 7.0, 0.3), Vector3(9.6, 8.6, -1.2), Vector3(12.2, 7.8, -2.2), Vector3(13.0, 10.6, -1.6), Vector3(11.0, 13.6, -0.6)]],
			[0.70, 0.28, [Vector3(-1.9, 8.8, -0.9), Vector3(-3.6, 11.8, 1.4), Vector3(-6.6, 13.0, 2.6), Vector3(-5.2, 16.2, 4.4), Vector3(-7.0, 19.5, 3.4)]]],
		crown = [[Vector3(0, 24.5, -2), 7.0], [Vector3(9.6, 16.5, -0.6), 5.8], [Vector3(-6.4, 21.5, 2.6), 5.8], [Vector3(1, 21, 6), 5.0], [Vector3(-3, 20.5, -7), 4.6]]},
	{  # Tall, turning like a corkscrew.
		boughs = [
			[1.25, 0.34, [Vector3(0, -0.6, 0), Vector3(1.3, 3, 0.6), Vector3(0.6, 6, 2.5), Vector3(-1.9, 8.8, 2), Vector3(-2.3, 12, -0.7), Vector3(0.5, 15, -2.1), Vector3(2.3, 18.4, -0.4), Vector3(0.8, 22, 1), Vector3(1.4, 27, 0)]],
			[0.62, 0.26, [Vector3(-1.9, 8.8, 2), Vector3(-4.6, 9.9, 4), Vector3(-7, 8.8, 4.4), Vector3(-9.6, 10.4, 3.0), Vector3(-9.0, 13.4, 1.6), Vector3(-7.0, 16.4, 2.4)]],
			[0.58, 0.24, [Vector3(0.5, 15, -2.1), Vector3(3, 14.2, -4.6), Vector3(5.8, 16.2, -5), Vector3(4.8, 19.6, -6)]]],
		crown = [[Vector3(1.4, 28, 0), 6.4], [Vector3(-7, 18.5, 2.4), 5.6], [Vector3(5.2, 22.5, -5.4), 5.6], [Vector3(4.6, 23, 5.2), 5.0], [Vector3(-4.4, 23.5, -4.6), 5.0]]},
	{  # Short and stout, breaking into three crooked arms.
		boughs = [
			[1.60, 1.00, [Vector3(0, -0.6, 0), Vector3(0.5, 2.4, -0.2), Vector3(-0.5, 5.2, 0.2), Vector3(0.2, 7.6, 0)]],
			[0.92, 0.34, [Vector3(0.2, 7.2, 0), Vector3(3.4, 8.8, -1.6), Vector3(6, 8.1, -2.8), Vector3(9.4, 9.6, -2.6), Vector3(9.2, 12.8, -1.0), Vector3(7.4, 15.6, -1.4)]],
			[0.88, 0.32, [Vector3(0.2, 7.2, 0), Vector3(-1.6, 9.8, 2.8), Vector3(-4.6, 9.9, 4.6), Vector3(-4.6, 13.6, 6), Vector3(-2.4, 16.6, 4.8), Vector3(-3.6, 21, 4.4)]],
			[0.85, 0.34, [Vector3(0.2, 7.2, 0), Vector3(-2.4, 10.4, -2), Vector3(-4.0, 13.2, -1.6), Vector3(-1.4, 16.4, -2.8), Vector3(-2, 22, -2.4)]]],
		crown = [[Vector3(-1.6, 24.5, -2), 7.0], [Vector3(7.4, 17.8, -1.4), 6.0], [Vector3(-4, 22.5, 5), 5.8], [Vector3(2.6, 21.5, 6), 5.0], [Vector3(2.6, 21, -7), 4.6]]}]
const YOUNG := 0.21  # Size of a young broad tree.

const Art = preload("res://scripts/core/art.gd")

static var _materials := {}
static var _marks_tex: ImageTexture

var _verts := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _corners := PackedVector2Array()  # Dabs only.
var _axes := PackedVector2Array()
var _moss := PackedVector2Array()  # Wood only: x = how much of it moss covers, over 1 for all.
var _mossy := 0.0  # That, for the wood being made now.
var _order := PackedInt32Array()
var _rng := RandomNumberGenerator.new()
var _teeth := 6  # Clumps of leaves sticking out around each dab.


## "tree_wood" and "tree_dabs_young" near the viewer, "tree_wood_far" farther off, and
## "tree_dabs_crown" for leaves far off or high up.
static func material(shader: String) -> ShaderMaterial:
	if not _materials.has(shader):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/%s.gdshader" % shader)
		m.set_shader_parameter("strength", 0.98)
		m.set_shader_parameter("sun_color", 1.0)
		if shader.begins_with("tree_dabs"):
			m.set_shader_parameter("marks", _marks())
			m.set_shader_parameter("mark_tile", 3.2 if shader == "tree_dabs_young" else 9.0)
		else:
			m.set_shader_parameter("strokes", Art.brush())
			m.set_shader_parameter("moss", LIMB_MOSS)
		_materials[shader] = m
	return _materials[shader]


## Small dark leaf tips in loose groups, like those on the grass: 0 on a mark, 1 between.
static func _marks() -> ImageTexture:
	if _marks_tex:
		return _marks_tex
	const SIZE := 256
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var data := PackedByteArray()
	data.resize(SIZE * SIZE)
	data.fill(255)
	for k in 46:
		var group := Vector2(rng.randf(), rng.randf()) * SIZE
		for j in rng.randi_range(2, 6):
			var at := group + Vector2(rng.randfn(0.0, 11.0), rng.randfn(0.0, 11.0))
			var way := Vector2.RIGHT.rotated(rng.randfn(0.6, 0.5))
			var length := rng.randi_range(8, 17)
			var wide := rng.randf_range(1.6, 2.9)
			for i in length:
				var half := wide * sin(PI * pow((i + 0.5) / length, 0.7))
				for n in range(-ceili(half), ceili(half) + 1):
					if absf(n) <= half:
						var p := at + way * i + way.orthogonal() * n
						data[posmod(floori(p.y), SIZE) * SIZE + posmod(floori(p.x), SIZE)] = 0
	var image := Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_R8, data)
	image.generate_mipmaps()
	_marks_tex = ImageTexture.create_from_image(image)
	return _marks_tex


## Trunk, winding boughs, crooked limbs, twigs and the dark heart of a broad tree. `far` leaves
## out the small branches, which only make scribbles in the distance.
static func broad_wood(shape: int, size: float, seed_: int, far := false) -> ArrayMesh:
	var t := new()
	t._rng.seed = seed_
	var joints: Array = []  # Where limbs can start: [point, thickness, moss].
	for bough: Array in SHAPES[shape].boughs:
		var first := joints.is_empty()
		# Some limbs are green all along their backs and others nearly bare.
		t._mossy = 0.42 if first else t._rng.randf_range(0.10, 0.66)
		var path := t._winding(bough[2], 3)
		var radii := PackedFloat32Array()
		for k in path.size():
			var up := k / float(path.size() - 1)
			var thick := lerpf(bough[0], bough[1], pow(up, 0.75))
			if path[k].y < 3.0:
				thick += 0.7 * pow(1.0 - clampf((path[k].y + 0.6) / 3.6, 0.0, 1.0), 2.0)  # Spreads into the roots.
			else:
				thick *= t._rng.randf_range(0.88, 1.18)  # Knots.
			path[k] *= size
			radii.append(thick * size)
			joints.append([path[k], thick * size, t._mossy])
		t._tube(path, radii, 9 if bough[0] > 0.9 else 7)
		for k in range(4, path.size() - 5, 2):
			if t._mossy > 0.34 and t._rng.randf() < 0.6:
				t._hang_moss(path[k], path[k + 1], radii[k], size)
	t._mossy = 0.5
	t._roots(size, seed_)
	for leaf: Array in SHAPES[shape].crown:
		var mid: Vector3 = leaf[0] * size
		var wide: float = leaf[1] * size
		# A crooked limb from the nearest bough into each leaf mass, forking on the way.
		var from: Array = joints[0]
		for j: Array in joints:
			if j[0].y < mid.y - wide * 0.55 and j[0].distance_to(mid) < from[0].distance_to(mid):
				from = j
		t._mossy = from[2] * 0.7
		var limb := t._crook(from[0], mid + Vector3(0, wide * 0.25, 0), minf(from[1] * 0.8, 0.5 * size), 0.20 * size, 0.13, 5)
		t._mossy = 0.0
		for k in 0 if far else 5:
			var fork := limb[4 + k % 4 * 2]
			var way := t._way_out(k, 5)
			var twig := t._limb(fork, mid + way * Vector3(1.0, 0.72, 1.0) * wide * 0.62, 0.19 * size, 0.07 * size, 4, 4)
			for j in 2:
				# Short of the leaves, or the tips show through them as specks.
				var tip := mid + (way + t._any() * 0.55).normalized() * Vector3(1.0, 0.70, 1.0) * wide * t._rng.randf_range(0.62, 0.74)
				t._limb(twig[1 + j], tip, 0.09 * size, 0.035 * size, 2, 3)
		t._heart(mid + Vector3(0, wide * 0.10, 0), Vector3(0.80, 0.52, 0.80) * wide, LEAF)
	if far:
		return t._wood()
	# A few bare, crooked branches below the leaves.
	var low := joints.filter(func(j: Array) -> bool: return j[0].y > 6.0 * size and j[0].y < 16.0 * size)
	for k in 4:
		var from: Array = low[(k * low.size() / 4 + t._rng.randi() % 4) % low.size()]
		var way := Vector3.RIGHT.rotated(Vector3.UP, k * 2.4 + seed_ + t._rng.randf_range(-0.5, 0.5))
		var reach := t._rng.randf_range(4.0, 6.5) * size
		t._mossy = t._rng.randf_range(0.0, 0.6)
		var snag := t._crook(from[0], from[0] + way * reach + Vector3(0, t._rng.randf_range(-0.10, 0.45) * reach, 0), minf(from[1] * 0.6, 0.38 * size), 0.12 * size, 0.13, 5)
		var turn := way.rotated(Vector3.UP, 0.9 if k % 2 == 0 else -0.9)
		t._crook(snag[6], snag[6] + (turn + Vector3(0, 0.5, 0)) * reach * 0.45, 0.19 * size, 0.09 * size, 0.12, 4)
	return t._wood()


## What stops a hunter: the parts of a giant's trunks near the ground, as [from, to, radius].
static func trunks(shape: int) -> Array:
	var out: Array = []
	for bough: Array in SHAPES[shape].boughs:
		var path: Array = bough[2]
		for k in path.size() - 1:
			if path[0].y < 0.0 and path[k].y < 6.0:
				out.append([path[k], path[k + 1], bough[0] * (1.18 if k == 0 else 0.92)])
	return out


## The leaves of a broad tree. `far` makes fewer, bigger dabs.
static func broad_leaves(shape: int, size: float, seed_: int, far := false) -> ArrayMesh:
	var t := new()
	t._rng.seed = seed_ + 40
	var count := 14 if far else 34
	t._teeth = 5 if far else 7
	for leaf: Array in SHAPES[shape].crown:
		var mid: Vector3 = leaf[0] * size
		var wide: float = leaf[1] * size
		for k in count:
			var way := t._way_out(k, count, -0.62)
			var length := wide * t._rng.randf_range(0.38, 0.54) * (1.35 if far else 1.0)
			var at := mid + way * Vector3(1.10, 0.76, 1.10) * wide * t._rng.randf_range(0.84, 0.98)
			t._dab(at, (way + Vector3(0, 0.15, 0)).normalized(), t._any(), length, length * t._rng.randf_range(0.62, 0.84), LEAF)
		# Those that stand up out of the crown.
		var standing := 12 if far else 26
		for k in standing:
			var way := t._way_out(k, standing, -0.5)
			var length := wide * t._rng.randf_range(0.34, 0.48) * (1.25 if far else 1.0)
			var at := mid + way * Vector3(1.10, 0.76, 1.10) * wide * t._rng.randf_range(0.80, 0.94)
			t._dab(at, (way + Vector3(0, 0.15, 0)).normalized(), t._any(), length, length * t._rng.randf_range(0.70, 0.92), LEAF, true)
	return t._leaves()


## A pine: straight stem, drooping branches, and the dark skirts behind its needles.
static func pine_wood(from: float, to: float, wide: float, size: float, tiers: int, seed_: int) -> ArrayMesh:
	var t := new()
	t._rng.seed = seed_
	t._tube(PackedVector3Array([Vector3(0, -0.6 * size, 0), Vector3(0, 2.0 * size, 0), Vector3(0, from, 0), Vector3(0, to * 0.96, 0)]),
		PackedFloat32Array([1.7 * size, 1.15 * size, 0.95 * size, 0.08 * size]), 8)
	t._mossy = 0.35
	t._roots(size * 0.9, seed_)
	t._mossy = 0.0
	var rise := (to - from) / tiers
	for k in tiers:
		var out := t._tier_width(wide, k, tiers)
		var low := from + rise * k
		for b in 4:
			var way := Vector3.RIGHT.rotated(Vector3.UP, b * TAU / 4.0 + k * 1.1)
			t._limb(Vector3(0, low + rise * 0.55, 0), way * out * 0.62 + Vector3(0, low + rise * 0.05, 0), 0.17 * size, 0.03 * size, 3, 3)
		t._skirt(low + rise * 0.10, low + rise * 1.5, out * 0.74, NEEDLE)
	return t._wood()


static func pine_leaves(from: float, to: float, wide: float, tiers: int, seed_: int, far := false) -> ArrayMesh:
	var t := new()
	t._rng.seed = seed_ + 40
	var rise := (to - from) / tiers
	for k in tiers:
		var out := t._tier_width(wide, k, tiers)
		var low := from + rise * k
		var around := maxi((8 if far else 14) - k / 2, 6)
		for b in around:
			for row in 1 if far else 2:
				# Long strokes that run down each bough and hang off its end.
				var way := Vector3.RIGHT.rotated(Vector3.UP, (b + row * 0.5 + t._rng.randf_range(-0.2, 0.2)) * TAU / around + k * 0.7)
				var length := out * t._rng.randf_range(0.34, 0.44) * (1.25 if far else 1.0) + 0.12 * rise
				var at := way * out * (0.42 if row == 1 else 0.70) + Vector3(0, low + rise * (0.62 if row == 1 else 0.10) + t._rng.randf_range(-0.1, 0.1) * rise, 0)
				var droop := (way * 0.82 + Vector3(0, -0.57, 0)).normalized()
				# The inner row faces down, so each layer hangs over a darker one.
				t._dab(at, (way * 0.8 + Vector3(0, -0.9 if row == 1 else 0.6, 0)).normalized(), droop, length, length * t._rng.randf_range(0.34, 0.46) * (1.5 if far else 1.0) * (1.0 if b % 2 == 1 else 1.35), NEEDLE, b % 2 == 1)
	t._dab(Vector3(0, to, 0), Vector3.BACK, Vector3.UP, rise * 0.75, rise * 0.22, NEEDLE)
	t._dab(Vector3(0, to, 0), Vector3.RIGHT, Vector3.UP, rise * 0.75, rise * 0.22, NEEDLE)
	return t._leaves()


func _tier_width(wide: float, k: int, tiers: int) -> float:
	return wide * lerpf(1.0, 0.17, pow(k / float(tiers - 1), 0.9)) * (1.0 + 0.07 * sin(k * 2.7))


func _any() -> Vector3:
	return Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()).normalized()


## Direction `k` of `count` spread evenly over a leaf mass, but none lower than `lowest`.
func _way_out(k: int, count: int, lowest := -0.35) -> Vector3:
	var up := lerpf(1.0, lowest, (k + 0.5) / count)
	var a := k * 2.4 + _rng.randf_range(-0.3, 0.3)
	return Vector3(cos(a) * sqrt(1.0 - up * up), up, sin(a) * sqrt(1.0 - up * up))


## A flat blob with a ragged edge of whole clumps: each a blunt tooth, with a notch beside it.
## It lies across `face`, or `stands` along it.
func _dab(at: Vector3, face: Vector3, axis: Vector3, length: float, wide: float, shade: Color, stands := false) -> void:
	var first := _verts.size()
	var tint := shade.srgb_to_linear()
	tint.a = _rng.randf_range(0.01, 0.48) + (0.505 if stands else 0.0)
	var lean := Vector2(atan2(axis.z, axis.x), asin(clampf(axis.y, -1.0, 1.0)))
	var rim := _teeth * 2
	for k in rim + 1:
		var corner := Vector2.ZERO  # The middle comes first.
		if k > 0:
			var tooth := k % 2 == 1
			var a := TAU * (k + _rng.randf_range(-0.42, 0.42)) / rim
			corner = Vector2(cos(a) * length, sin(a) * wide) * (_rng.randf_range(0.98, 1.24) if tooth else _rng.randf_range(0.70, 0.93))
			_order.append_array([first, first + k, first + k % rim + 1])
		_verts.append(at)
		_normals.append(face)
		_colors.append(tint)
		_corners.append(corner)
		_axes.append(lean)


## A bent limb from one point to another, thinning on the way; returns the points along it.
func _limb(from: Vector3, to: Vector3, thick: float, thin: float, pieces: int, sides: int) -> PackedVector3Array:
	var way := to - from
	var long := way.length()
	# Sets off outward, then turns up.
	var pull := Vector3(way.x, 0, way.z) * 0.28 - Vector3(0, long * 0.10, 0)
	var kink := _any() * long * 0.05
	var points := PackedVector3Array()
	var radii := PackedFloat32Array()
	for k in pieces + 1:
		var t := k / float(pieces)
		points.append(from + way * t + pull * sin(t * PI) * 0.7 + kink * sin(t * TAU))
		radii.append(lerpf(thick, thin, pow(t, 0.7)))
	_tube(points, radii, sides)
	return points


## A smooth line winding through `points`, with `pieces` steps from each to the next.
func _winding(points: Array, pieces: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	for k in points.size() - 1:
		for i in pieces:
			out.append((points[k] as Vector3).cubic_interpolate(points[k + 1], points[maxi(k - 1, 0)], points[mini(k + 2, points.size() - 1)], i / float(pieces)))
	out.append(points[-1])
	return out


## A limb that wanders off its line at three elbows; returns the points along it.
func _crook(from: Vector3, to: Vector3, thick: float, thin: float, bent: float, sides: int) -> PackedVector3Array:
	var way := to - from
	var ahead := way.normalized()
	var aside := _any()
	aside = (aside - ahead * aside.dot(ahead)).normalized()
	var elbows: Array = [from]
	for k in 3:
		elbows.append(from + way * (k + 1) / 4.0 + aside * way.length() * bent * _rng.randf_range(0.6, 1.2))
		aside = -aside.rotated(ahead, _rng.randf_range(-1.1, 1.1))  # Back across, more or less.
	elbows.append(to)
	var path := _winding(elbows, 3)
	var radii := PackedFloat32Array()
	for k in path.size():
		radii.append(lerpf(thick, thin, pow(k / float(path.size() - 1), 0.7)))
	_tube(path, radii, sides)
	return path


## Moss on a limb: a cushion along its back, or a ragged beard hanging under it.
func _hang_moss(from: Vector3, to: Vector3, thick: float, size: float) -> void:
	var along := (to - from).normalized()
	if absf(along.y) > 0.75:
		return  # It slides off what stands upright.
	var was := _mossy
	_mossy = 2.0
	if _rng.randf() < 0.5:
		var up := (Vector3.UP - along * along.y).normalized()
		var mid := from.lerp(to, 0.5) + up * thick * 0.62
		var long := size * _rng.randf_range(0.7, 1.2)
		_tube(PackedVector3Array([mid - along * long, mid - along * long * 0.4 + up * 0.1 * size, mid + along * long * 0.5 + up * 0.06 * size, mid + along * long]),
			PackedFloat32Array([0.04 * size, thick * 0.66, thick * 0.58, 0.04 * size]), 6)
	else:
		for k in 3:
			var top := from.lerp(to, k / 2.0) - Vector3(0, thick * 0.6, 0)
			var drop := size * _rng.randf_range(0.5, 1.3)
			_tube(PackedVector3Array([top, top + Vector3(0, -drop * 0.55, 0) + along * 0.06 * size, top + Vector3(0, -drop, 0)]),
				PackedFloat32Array([thick * 0.42, 0.17 * size, 0.03 * size]), 4)
	_mossy = was


func _roots(size: float, turn: int) -> void:
	for k in 6:
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 6.0 + turn + _rng.randf_range(-0.25, 0.25))
		var long := size * _rng.randf_range(3.0, 4.6)
		_tube(PackedVector3Array([Vector3(0, 2.5 * size, 0) + way * 0.5 * size, way * 1.5 * size + Vector3(0, 0.75 * size, 0), way * long - Vector3(0, 0.6 * size, 0)]),
			PackedFloat32Array([0.55 * size, 0.48 * size, 0.14 * size]), 5)


func _tube(points: PackedVector3Array, radii: PackedFloat32Array, sides: int) -> void:
	var first := _verts.size()
	var tint := BARK.srgb_to_linear()
	var side := Vector3.RIGHT
	for i in points.size():
		var way := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		side = (side - way * side.dot(way)).normalized() if absf(side.dot(way)) < 0.98 else way.cross(Vector3.FORWARD).normalized()
		for k in sides:
			var out := side.rotated(way, TAU * k / sides)
			_verts.append(points[i] + out * radii[i])
			_moss.append(Vector2(_mossy, 0))
			_normals.append(out)
			_colors.append(tint)
			if i > 0:
				var a := first + (i - 1) * sides + k
				var b := first + (i - 1) * sides + (k + 1) % sides
				_order.append_array([a, b, b + sides, a, b + sides, a + sides])


## The dark behind the leaves, so no sky shows through a crown.
func _heart(mid: Vector3, size: Vector3, shade: Color) -> void:
	const AROUND := 8
	const RINGS := 5
	var first := _verts.size()
	var tint := shade.srgb_to_linear()
	tint.a = HEART
	for r in RINGS + 1:
		for c in AROUND:
			var tilt := PI * r / RINGS
			var turn := TAU * c / AROUND
			var way := Vector3(sin(tilt) * cos(turn), cos(tilt), sin(tilt) * sin(turn))
			_verts.append(mid + way * size * _rng.randf_range(0.9, 1.1))
			_moss.append(Vector2.ZERO)
			_normals.append(way)
			_colors.append(tint)
			if r < RINGS:
				var a := first + r * AROUND + c
				var b := first + r * AROUND + (c + 1) % AROUND
				_order.append_array([a, b, b + AROUND, a, b + AROUND, a + AROUND])


## The same for a pine: a cone, closed below.
func _skirt(low: float, high: float, wide: float, shade: Color) -> void:
	const AROUND := 9
	var first := _verts.size()
	var tint := shade.srgb_to_linear()
	tint.a = HEART
	for ring in 3:
		for c in AROUND:
			var way := Vector3.RIGHT.rotated(Vector3.UP, -TAU * c / AROUND)
			_verts.append(way * [wide * 0.06, wide, 0.02][ring] + Vector3(0, [high, low, low + 0.3 * (high - low)][ring], 0))
			_normals.append((way + Vector3(0, 0.6, 0)).normalized() if ring < 2 else Vector3.DOWN)
			_moss.append(Vector2.ZERO)
			_colors.append(tint)
			if ring < 2:
				var a := first + ring * AROUND + c
				var b := first + ring * AROUND + (c + 1) % AROUND
				_order.append_array([a, b, b + AROUND, a, b + AROUND, a + AROUND])


func _arrays() -> Array:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _verts
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_INDEX] = _order
	return arrays


## Turns every triangle to face the way its normals do. One that faces inward shows the inside
## of the far wall instead, and then whole trunks seem to turn as you walk around them.
func _face_out() -> void:
	for i in range(0, _order.size(), 3):
		var a := _order[i]
		var b := _order[i + 1]
		var c := _order[i + 2]
		if (_verts[b] - _verts[a]).cross(_verts[c] - _verts[a]).dot(_normals[a] + _normals[b] + _normals[c]) > 0.0:
			_order[i + 1] = c
			_order[i + 2] = b


## With simpler versions for farther off.
func _wood() -> ArrayMesh:
	_face_out()
	var maker := ImporterMesh.new()
	var arrays := _arrays()
	arrays[Mesh.ARRAY_TEX_UV] = _moss
	maker.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
	maker.generate_lods(60.0, 25.0, [])
	return maker.get_mesh()


func _leaves() -> ArrayMesh:
	var arrays := _arrays()
	arrays[Mesh.ARRAY_TEX_UV] = _corners
	arrays[Mesh.ARRAY_TEX_UV2] = _axes
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.custom_aabb = mesh.get_aabb().grow(3.5)  # The shader spreads the dabs out.
	return mesh
