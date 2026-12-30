extends RefCounted
## What grows on the forest floor: five plants, each a handful of flat pieces painted in three
## tones: a dark heart, a middle, and light tips. Nothing is thinner than a stroke, or it would
## flicker as the camera moves.

const KINDS: Array[String] = ["fern", "broadleaf", "spider", "shrub", "bracken"]
const TALL: Array[bool] = [false, false, false, true, true]  # Kept farther from paths and camps.

const FERN := Color(0.25, 0.39, 0.19)
const BROADLEAF := Color(0.21, 0.37, 0.25)
const SPIDER := Color(0.36, 0.44, 0.22)
const SHRUB := Color(0.27, 0.36, 0.17)
const BRACKEN := Color(0.37, 0.26, 0.17)

var _verts := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _tones := PackedVector2Array()  # x: from 0 for the darkest parts to 1 for the lightest. y: the same by height alone.
var _order := PackedInt32Array()
var _rng := RandomNumberGenerator.new()
var _luck := 0.0  # Of the piece being made: nudges its tone.


## `far` makes a simpler one for farther off.
static func make(kind: String, far := false) -> ArrayMesh:
	var p := new()
	p._rng.seed = 12
	p.call("_" + kind, far)
	var top := 0.0
	for v in p._verts:
		top = maxf(top, v.y)
	for i in p._verts.size():
		p._tones[i].y = clampf(p._verts[i].y / top, 0.0, 1.0)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = p._verts
	arrays[Mesh.ARRAY_NORMAL] = p._normals
	arrays[Mesh.ARRAY_COLOR] = p._colors
	arrays[Mesh.ARRAY_TEX_UV] = p._tones
	arrays[Mesh.ARRAY_INDEX] = p._order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Arching fronds with ragged edges.
func _fern(far: bool) -> void:
	var pieces := 3 if far else 7
	for k in 7:
		var way := _around(k, 7, 0.22)
		var side := Vector3(-way.z, 0, way.x)
		var long := _rng.randf_range(0.95, 1.30)
		var high := _rng.randf_range(0.50, 0.75)
		var line := PackedVector3Array()
		var wides := PackedFloat32Array()
		for i in pieces + 1:
			var u := i / float(pieces)
			var wide := 0.27 * sin(PI * pow(u, 0.75))
			if not far:
				wide *= 1.18 if i % 2 == 1 else 0.62  # Leaflets.
			line.append(way * long * u + Vector3(0, high * sin(PI * 0.72 * u) - absf(wide) * 0.25, 0))
			wides.append(maxf(wide, 0.012))
		_strip(line, wides, side, (way * 0.55 + Vector3(0, 0.8, 0)).normalized(), FERN)


## Big pointed leaves low to the ground, folded along the middle: one half lit, one in shade.
func _broadleaf(far: bool) -> void:
	var count := 5 if far else 9
	for k in count:
		var inner := k % 3 == 0
		var way := _around(k, count, 0.25)
		var side := Vector3(-way.z, 0, way.x)
		var long := _rng.randf_range(0.42, 0.55) if inner else _rng.randf_range(0.62, 0.85)
		var high := _rng.randf_range(0.48, 0.62) if inner else _rng.randf_range(0.26, 0.40)
		var spine := PackedVector3Array()
		for u: float in [0.0, 0.32, 0.55, 0.8, 1.0]:
			spine.append(way * long * u + Vector3(0, high * sin(PI * 0.70 * u) * 1.1, 0))
		for s: float in [-1.0, 1.0]:
			var face := (Vector3(0, 0.75, 0) + way * 0.25 + side * s * 0.75).normalized()
			var first := _begin()
			for i in spine.size():
				var tone := lerpf(0.10, 0.80, i / 4.0) + 0.17 * s
				_point(spine[i], face, BROADLEAF, tone)
				_point(spine[i] + side * s * [0.02, 0.15, 0.19, 0.12, 0.0][i] * (1.5 if far else 1.0) + Vector3(0, [0.0, 0.05, 0.05, 0.02, 0.0][i], 0), face, BROADLEAF, tone)
				if i > 0:
					_quad(first + i * 2)


## Long thin blades that spring from one point and bend over to the ground on all sides.
func _spider(far: bool) -> void:
	var count := 5 if far else 14
	var pieces := 3 if far else 5
	for k in count:
		var way := _around(k * 5 % count, count, 0.35)
		var side := Vector3(-way.z, 0, way.x)
		var long := _rng.randf_range(0.55, 1.15)
		var high := _rng.randf_range(0.45, 0.80) * (1.25 - long * 0.4)
		var line := PackedVector3Array()
		var wides := PackedFloat32Array()
		for i in pieces + 1:
			var u := i / float(pieces)
			line.append(way * long * pow(u, 1.25) + Vector3(0, high * sin(PI * 0.96 * pow(u, 0.8)), 0))
			wides.append((0.15 if far else 0.045) * (1.0 - pow(u, 3.0)) * smoothstep(-0.25, 0.3, u) + 0.006)
		_strip(line, wides, side, (way * _rng.randf_range(0.2, 0.9) + Vector3(0, 0.7, 0)).normalized(), SPIDER)


## A rounded bush of ragged clumps of leaves.
func _shrub(far: bool) -> void:
	var lumps := [[Vector3(0, 0.55, 0), 0.52], [Vector3(0.48, 0.38, 0.18), 0.40], [Vector3(-0.36, 0.40, 0.36), 0.42], [Vector3(-0.10, 0.36, -0.46), 0.38]]
	for lump: Array in lumps:
		var count := 6 if far else 11
		for k in count:
			var up := lerpf(0.98, -0.25, (k + 0.5) / count)
			var a := k * 2.4 + _rng.randf_range(-0.4, 0.4)
			var out := Vector3(cos(a) * sqrt(1.0 - up * up), up, sin(a) * sqrt(1.0 - up * up))
			_clump(lump[0] + out * lump[1] * 0.80, out, lump[1] * _rng.randf_range(0.50, 0.72) * (1.35 if far else 1.0), 5 if far else 6, SHRUB)


## Last year's bracken: rusty stalks, with pairs of drooping side fronds that shorten to the tip.
func _bracken(far: bool) -> void:
	for k in 4:
		var way := _around(k, 4, 0.35)
		var side := Vector3(-way.z, 0, way.x)
		var high := _rng.randf_range(0.85, 1.20)
		var out := _rng.randf_range(0.55, 0.85)
		var stalk := PackedVector3Array()
		for i in 6:
			var u := i / 5.0
			stalk.append(way * out * pow(u, 1.6) + Vector3(0, high * sin(PI * 0.62 * u), 0))
		_strip(stalk, PackedFloat32Array([0.03, 0.03, 0.028, 0.025, 0.02, 0.01]), side, way, BRACKEN, 0.0, 0.5)
		var pairs := 2 if far else 5
		for i in pairs:
			var u := lerpf(0.36, 0.95, i / float(pairs - 1))
			var at := stalk[int(u * 5.0)].lerp(stalk[mini(int(u * 5.0) + 1, 5)], fmod(u * 5.0, 1.0))
			var long := lerpf(0.50, 0.14, i / float(pairs - 1)) * _rng.randf_range(0.85, 1.15)
			for s: float in [-1.0, 1.0]:
				var go := (side * s + way * 0.45).normalized()
				var line := PackedVector3Array([at, at + go * long * 0.5 + Vector3(0, 0.01, 0), at + go * long - Vector3(0, long * 0.45, 0)])
				_strip(line, PackedFloat32Array([0.03, 0.19 if far else 0.085, 0.01]), way, (Vector3(0, 0.8, 0) + go * _rng.randf_range(0.0, 0.8)).normalized(), BRACKEN, 0.15 + 0.25 * u, 0.55 + 0.45 * u)


func _around(k: int, count: int, loose: float) -> Vector3:
	return Vector3.RIGHT.rotated(Vector3.UP, TAU * (k + _rng.randf_range(-loose, loose)) / count)


## Starts a new piece, with its own bit of luck; returns the number of its first point.
func _begin() -> int:
	_luck = _rng.randf()
	return _verts.size()


func _point(at: Vector3, face: Vector3, paint: Color, tone: float) -> void:
	_tones.append(Vector2(tone, 0))
	var tint := paint.srgb_to_linear()
	tint.a = _luck
	_verts.append(at)
	_normals.append(face)
	_colors.append(tint)


## Joins the pair of points at `a` to the pair before it.
func _quad(a: int) -> void:
	_order.append_array([a - 2, a - 1, a + 1, a - 2, a + 1, a])


func _strip(line: PackedVector3Array, wides: PackedFloat32Array, side: Vector3, face: Vector3, paint: Color, dark := 0.05, light := 0.95) -> void:
	var first := _begin()
	for i in line.size():
		# One edge is lighter than the other, so the tones meet along a slant. Not on thin
		# blades, which would flicker.
		var slant := 0.18 * smoothstep(0.05, 0.12, wides[i])
		var tone := lerpf(dark, light, i / float(line.size() - 1))
		_point(line[i] - side * wides[i], face, paint, tone - slant)
		_point(line[i] + side * wides[i], face, paint, tone + slant)
		if i > 0:
			_quad(first + i * 2)


## A flat patch of leaves with blunt teeth around its edge.
func _clump(at: Vector3, face: Vector3, wide: float, teeth: int, paint: Color) -> void:
	var first := _begin()
	var tilt := (face + Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()) * 0.22).normalized()
	var across := tilt.cross(Vector3.UP if absf(tilt.y) < 0.9 else Vector3.RIGHT).normalized()
	var other := tilt.cross(across)
	# One tone for all of it: lighter toward the top of the bush and where it faces up.
	var tone := at.y * 0.62 + face.y * 0.32 + 0.05
	_point(at + tilt * wide * 0.15, face, paint, tone)
	for k in teeth * 2:
		var a := TAU * (k + _rng.randf_range(-0.35, 0.35)) / (teeth * 2)
		var r := wide * (_rng.randf_range(0.95, 1.22) if k % 2 == 0 else _rng.randf_range(0.62, 0.82))
		_point(at + (across * cos(a) + other * sin(a)) * r, face, paint, tone)
		_order.append_array([first, first + 1 + k, first + 1 + (k + 1) % (teeth * 2)])
