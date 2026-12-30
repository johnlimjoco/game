extends MeshInstance3D
## The hunter's cloak: heavy, simulated cloth that carries on from the sculpted shoulders in one piece,
## open down the front. It trails a little and settles at once, and rests on the body, arms and legs.

const Cut = preload("res://scripts/hunter/cloak_cut.gd")
const COLS := Cut.COLS
const ROWS := Cut.ROWS
const HELD := Cut.HELD
const STEP := 1.0 / 120.0
const GRAVITY := 13.0
const DRAG := 1.6
## How strongly cloth is drawn back to where it hangs, so it never stays bunched up.
const SETTLE := 70.0
## How strongly it keeps pace with the body. Higher is stiffer and heavier; at 0 it streams and ripples.
const KEEP_PACE := 11.0

var _rest := PackedVector3Array()
var _pull := PackedFloat32Array()  # Share of the arm's motion, for the rows that are held.
var _now := PackedVector3Array()
var _was := PackedVector3Array()
var _hung := PackedVector3Array()  # Where each point would have hung a step ago.
var _links := PackedInt32Array()   # Pairs of points,
var _spans := PackedFloat32Array() # and how far apart each pair stays.
var _give := PackedFloat32Array()
var _far := PackedFloat32Array()   # The furthest each point can hang from the shoulder above it.
var _frame := Transform3D()
var _left := 0.0
var _t := 0.0
var _started := false
var pressed: Array = []  # [from, to] of a blade lying on it, in body space, that holds it down.
var _paint: ShaderMaterial


func setup(outfit: String, cloth: Mesh, paint: Texture2D) -> void:
	mesh = cloth
	_paint = ShaderMaterial.new()
	_paint.shader = preload("res://shaders/cloak.gdshader")
	_paint.set_shader_parameter("paint", paint)
	material_override = _paint
	custom_aabb = AABB(Vector3(-2, -1, -2), Vector3(4, 4, 4))
	for r in ROWS:
		for c in COLS:
			var p := Cut.at(outfit, c / float(COLS - 1), r / float(ROWS - 1))
			_rest.append(p)
			if r < HELD:
				_pull.append(Cut.arm_pull(p))
	for r in ROWS:
		for c in COLS:
			var i := r * COLS + c
			_far.append(0.0 if r < HELD else _far[i - COLS] + _rest[i].distance_to(_rest[i - COLS]) * 1.03)
			for link: Array in [[0, 1, 1.0], [1, 0, 1.0], [1, 1, 0.35], [1, -1, 0.35], [0, 2, 0.12], [2, 0, 0.12]]:
				var r2: int = r + link[0]
				var c2: int = c + link[1]
				if r2 >= HELD and r2 < ROWS and c2 >= 0 and c2 < COLS:
					_links.append(i)
					_links.append(r2 * COLS + c2)
					_spans.append(_rest[i].distance_to(_rest[r2 * COLS + c2]))
					_give.append(link[2])


## Flash one color, or none if transparent. An overlay wouldn't bend with the cloth.
func tint(color: Color) -> void:
	_paint.set_shader_parameter("tint", color)


## frame: the body in the world. arms: how each shoulder (left, right) has moved from rest, in
## body space. bumps: [from, to, radius] in body space, that the cloth rests on.
func follow(frame: Transform3D, arms: Array[Transform3D], bumps: Array, ground: float, delta: float) -> void:
	var held := PackedVector3Array()
	for i in HELD * COLS:
		var p := _rest[i]
		held.append(p.lerp(arms[1 if p.x > 0.0 else 0] * p, _pull[i]))
	if not _started or frame.origin.distance_to(_frame.origin) > 1.5:
		_started = true
		_now.clear()
		for p in _rest:
			_now.append(frame * p)
		_was = _now.duplicate()
		_hung = _now.duplicate()
		_frame = frame
	_left = minf(_left + delta, STEP * 5.0)
	var steps := int(_left / STEP)
	_left -= steps * STEP
	var from := _frame
	for s in steps:
		_step(from.interpolate_with(frame, (s + 1.0) / steps), held, bumps, ground)
	if steps > 0:
		_frame = frame
	var inverse := frame.affine_inverse()
	var drawn := inverse * _now
	# The held rows are drawn exactly on the shoulders, however the steps fall between frames.
	for i in held.size():
		drawn[i] = held[i]
	_paint.set_shader_parameter("points", drawn)


func _step(frame: Transform3D, held: PackedVector3Array, bumps: Array, ground: float) -> void:
	_t += STEP
	var keep := exp(-DRAG * STEP)
	var loose := exp(-KEEP_PACE * STEP)
	var inverse := frame.affine_inverse()
	var gust := sin(_t * 1.7) * 0.6 + sin(_t * 3.1 + 1.0) * 0.4
	var hang := frame * _rest
	var fixed := HELD * COLS
	for i in fixed:
		_now[i] = frame * held[i]
		_was[i] = _now[i]
	for i in range(fixed, _now.size()):
		var p := _now[i]
		var pace := hang[i] - _hung[i]
		var move := pace + ((p - _was[i]) * keep - pace) * loose
		_was[i] = p
		var push := Vector3(gust * 0.5, -GRAVITY, 0.0) + (hang[i] - p) * SETTLE
		_now[i] = p + move.limit_length(0.14) + push * STEP * STEP
	_hung = hang
	for pass_count in 3:
		for k in _spans.size():
			var a := _links[k * 2]
			var b := _links[k * 2 + 1]
			var gap := _now[b] - _now[a]
			var far := gap.length()
			if far < 0.0001:
				continue
			var fix := gap * ((far - _spans[k]) / far * _give[k])
			if a < fixed:
				_now[b] -= fix
			else:
				_now[a] += fix * 0.5
				_now[b] -= fix * 0.5
	for i in range(fixed, _now.size()):
		var p := inverse * _now[i]
		var moved := false
		# It can't fly up over the shoulders or outstretch itself.
		var top := held[fixed - COLS + i % COLS]
		var limit := top + (Vector3(p.x, minf(p.y, top.y + 0.03), p.z) - top).limit_length(_far[i])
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
		if not pressed.is_empty():
			var along: Vector3 = pressed[1] - pressed[0]
			var u: float = clampf((p.y - pressed[0].y) / along.y, 0.0, 1.0)
			var under: Vector3 = pressed[0] + along * u
			var off := maxf(absf(p.x - under.x), absf(p.y - under.y)) - 0.11
			var most := under.z - 0.035 + maxf(off, 0.0) * 0.8
			if off < 0.25 and p.z > most:
				p.z = most
				moved = true
		if moved:
			_now[i] = frame * p
			_was[i] = _was[i].lerp(_now[i], 0.25)  # Cloth drags a little on what it touches.
		if _now[i].y < ground + 0.02:
			_now[i].y = ground + 0.02
