extends MeshInstance3D
## The hunter's cape: a small sheet of simulated cloth hung from the shoulders. It swings,
## trails and settles by itself, and rests on the back, arms and legs instead of passing through.

const COLS := 13
const ROWS := 12
const LENGTH := 0.72
const TOP := Vector2(0.235, 0.135)     # Half width and depth of the arc it hangs from.
const BOTTOM := Vector2(0.36, 0.27)    # The same at the hem, when hanging free.
const WRAP := deg_to_rad(88.0)         # How far round from the back each edge reaches.
const STEP := 1.0 / 120.0
const GRAVITY := 13.0
const DRAG := 1.45
## How strongly cloth is drawn back to where it hangs, so it never stays bunched up.
const SETTLE := 16.0

var _now := PackedVector3Array()
var _was := PackedVector3Array()
var _links := PackedInt32Array()   # Pairs of points,
var _spans := PackedFloat32Array() # and how far apart each pair stays.
var _give := PackedFloat32Array()
var _tris := PackedInt32Array()
var _uvs := PackedVector2Array()
var _tints := PackedColorArray()
var _frame := Transform3D()
var _left := 0.0
var _t := 0.0
var _started := false


func setup(color: Color, trim: Color, lining: Color) -> void:
	mesh = ArrayMesh.new()
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/character.gdshader")
	m.set_shader_parameter("cape", true)
	m.set_shader_parameter("trim", trim)
	m.set_shader_parameter("lining", lining)
	material_override = m
	extra_cull_margin = 2.0
	for r in ROWS:
		for c in COLS:
			_uvs.append(Vector2(c / float(COLS - 1), r / float(ROWS - 1)))
			_tints.append(color.srgb_to_linear())
			if r < ROWS - 1 and c < COLS - 1:
				var i := r * COLS + c
				for t in [i, i + 1, i + COLS, i + 1, i + COLS + 1, i + COLS]:
					_tris.append(t)
			for link: Array in [[0, 1, 1.0], [1, 0, 1.0], [1, 1, 0.35], [1, -1, 0.35], [0, 2, 0.12], [2, 0, 0.12]]:
				var r2: int = r + link[0]
				var c2: int = c + link[1]
				if r2 < ROWS and c2 >= 0 and c2 < COLS and not (r == 0 and r2 == 0):
					_links.append(r * COLS + c)
					_links.append(r2 * COLS + c2)
					_spans.append(rest(r, c).distance_to(rest(r2, c2)))
					_give.append(link[2])


## Where a point hangs when nothing moves, next to the body.
static func rest(r: int, c: int) -> Vector3:
	var v := r / float(ROWS - 1)
	var a := lerpf(-WRAP, WRAP, c / float(COLS - 1))
	var size := TOP.lerp(BOTTOM, v)
	var fold := 1.0 + 0.10 * v * cos(c * PI)  # Gathers, so it hangs in folds and not flat.
	return Vector3(sin(a) * size.x * fold, 1.045 - 0.035 * absf(sin(a)) * (1.0 - v) - LENGTH * v, 0.015 + cos(a) * size.y * fold)


## frame: the body in the world. bumps: [from, to, radius] in body space, that the cloth rests on.
func follow(frame: Transform3D, bumps: Array, ground: float, delta: float) -> void:
	if not _started or frame.origin.distance_to(_frame.origin) > 1.5:
		_started = true
		_now.clear()
		for r in ROWS:
			for c in COLS:
				_now.append(frame * rest(r, c))
		_was = _now.duplicate()
		_frame = frame
	_left = minf(_left + delta, STEP * 5.0)
	var steps := int(_left / STEP)
	_left -= steps * STEP
	var from := _frame
	for s in steps:
		_step(from.interpolate_with(frame, (s + 1.0) / steps), bumps, ground)
	if steps > 0:
		_frame = frame
	# The top edge is drawn exactly on the shoulders, however the steps fall between frames.
	_draw(frame)


func _step(frame: Transform3D, bumps: Array, ground: float) -> void:
	_t += STEP
	var keep := exp(-DRAG * STEP)
	var inverse := frame.affine_inverse()
	var gust := sin(_t * 1.7) * 0.6 + sin(_t * 3.1 + 1.0) * 0.4
	for r in ROWS:
		for c in COLS:
			var i := r * COLS + c
			if r == 0:
				_now[i] = frame * rest(0, c)
				_was[i] = _now[i]
				continue
			var p := _now[i]
			var move := (p - _was[i]) * keep
			_was[i] = p
			var push := Vector3(gust * 0.5, -GRAVITY, 0.35 * sin(_t * 2.3 + c * 0.6))
			push += (frame * rest(r, c) - p) * SETTLE
			_now[i] = p + move.limit_length(0.14) + push * STEP * STEP
	for pass_count in 3:
		for k in _spans.size():
			var a := _links[k * 2]
			var b := _links[k * 2 + 1]
			var gap := _now[b] - _now[a]
			var far := gap.length()
			if far < 0.0001:
				continue
			var fix := gap * ((far - _spans[k]) / far * _give[k])
			if a < COLS:
				_now[b] -= fix
			else:
				_now[a] += fix * 0.5
				_now[b] -= fix * 0.5
	for i in range(COLS, _now.size()):
		var p := inverse * _now[i]
		var moved := false
		# The cape stays behind the hunter and below the shoulders, and can't outstretch itself.
		var top := rest(0, i % COLS)
		var limit := Vector3(p.x, minf(p.y, 1.06), maxf(p.z, 0.0))
		limit = top + (limit - top).limit_length(LENGTH * 1.04 * (i / COLS) / (ROWS - 1))
		if not limit.is_equal_approx(p):
			p = limit
			moved = true
		for bump: Array in bumps:
			var a: Vector3 = bump[0]
			var span: Vector3 = bump[1] - a
			var near := a + span * clampf((p - a).dot(span) / span.length_squared(), 0.0, 1.0)
			var away := p - near
			var far := away.length()
			if far < bump[2] and far > 0.0001:
				p = near + away * (bump[2] / far)
				moved = true
		if moved:
			_now[i] = frame * p
			_was[i] = _was[i].lerp(_now[i], 0.25)  # Cloth drags a little on what it touches.
		if _now[i].y < ground + 0.02:
			_now[i].y = ground + 0.02


func _draw(frame: Transform3D) -> void:
	var inverse := frame.affine_inverse()
	var points := PackedVector3Array()
	points.resize(_now.size())
	for i in _now.size():
		points[i] = rest(0, i) if i < COLS else inverse * _now[i]
	var smooth := PackedVector3Array()
	smooth.resize(points.size())
	for r in ROWS:
		for c in COLS:
			var across := points[r * COLS + mini(c + 1, COLS - 1)] - points[r * COLS + maxi(c - 1, 0)]
			var down := points[mini(r + 1, ROWS - 1) * COLS + c] - points[maxi(r - 1, 0) * COLS + c]
			smooth[r * COLS + c] = across.cross(down).normalized()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = smooth
	arrays[Mesh.ARRAY_COLOR] = _tints
	arrays[Mesh.ARRAY_TEX_UV] = _uvs
	arrays[Mesh.ARRAY_INDEX] = _tris
	var sheet: ArrayMesh = mesh
	sheet.clear_surfaces()
	sheet.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
