extends Node3D
## The tall grass of the open field, in two levels: a single blanket showing just the tops, and
## the floor of the trails trodden through it, with a wall of stalks between. A few thousand
## loose tips near the camera fray its surface. All drawn by shaders. Characters tread it down through press(), which paints a
## small map of footsteps around the hunter; the grass stands back up by itself.

const TOPS := preload("res://shaders/grass_tops.gdshader")
const CUT := preload("res://shaders/grass_cut.gdshader")
const TOPS_FAR := preload("res://shaders/grass_tops_far.gdshader")
const CUT_FAR := preload("res://shaders/grass_cut_far.gdshader")
const BLADES := preload("res://shaders/grass_blades.gdshader")

const TALL := 0.55       # Below a goblin's shoulders, so nobody attacks from out of sight.
const NEAR := 24.0       # The fine sheet covers this far each way.
const FINE_CELL := 0.5
const REACH := 232.0     # And the coarse one this far.
const SPAN := 28.0       # Square that has loose blades.
const TUFTS := 3600
const BLADES_EACH := 7
const TREAD_SPAN := 40.0  # Square that remembers footsteps.
const TREAD_SIZE := 320
## Grass is moved aside, not crushed: it hugs whoever passes and closes to a point behind them. Seconds it
## stays open after they leave, and then takes to close.
const HOLD := 0.05
const RECOVER := 1.1
## The opening is this share of the radius given to press(): the rest is grass leaning away.
const OPEN_SHARE := 0.58
## Around small monsters the grass is this much shorter, this far out, so their wind-ups show.
const DIP := 0.68
const DIP_REACH := 2.0
const MOST_DIPS := 12

var level: Node3D
var sun: DirectionalLight3D  # For the shadow of the standing grass across the trails.

var _materials: Array[ShaderMaterial] = []
var _sheets: Array[MeshInstance3D] = []
var _steps := PackedFloat32Array()
var _steps_tex: ImageTexture
var _changed := false
var _dips := {}  # By monster: [where, how much of the dip there is, seconds until it is taken as gone].
var _now := 100.0  # So that untouched ground, marked 0, is long recovered.
var _corner := Vector2i.ZERO  # Of the remembered square, in its own cells.
var _placed := false


## Lay it over `level`. `grows` tells how tall it is at a spot, 0 to 1; `color` the ground's color there.
func lay(heights: PackedFloat32Array, cols: int, rows: int, cell: float, origin: Vector2, grows: Callable, color: Callable) -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var ground := ImageTexture.create_from_image(Image.create_from_data(cols, rows, false, Image.FORMAT_RF, heights.to_byte_array()))
	var picture := Image.create_empty(cols, rows, false, Image.FORMAT_RGBA8)
	var tall := PackedFloat32Array()
	tall.resize(cols * rows)
	for r in rows:
		for c in cols:
			tall[r * cols + c] = grows.call(origin.x + c * cell, origin.y + r * cell)
	for r in range(1, rows - 1):
		for c in range(1, cols - 1):
			var i := r * cols + c
			# Neighbors of the grass need its color too, since it's blended between corners.
			if tall[i] + tall[i - 1] + tall[i + 1] + tall[i - cols] + tall[i + cols] + tall[i - cols - 1] + tall[i - cols + 1] + tall[i + cols - 1] + tall[i + cols + 1] > 0.0:
				var col: Color = color.call(origin.x + c * cell, origin.y + r * cell)
				picture.set_pixel(c, r, Color(col.r, col.g, col.b, tall[i]))
	_steps.resize(TREAD_SIZE * TREAD_SIZE * 4)
	_steps_tex = ImageTexture.create_from_image(_steps_image())
	var shared := {
		"ground_h": ground, "cover": ImageTexture.create_from_image(picture), "trodden": _steps_tex, "gusts": _gusts(), "strokes": _strokes(),
		"origin": origin, "cell": cell, "tall": TALL, "tread_span": TREAD_SPAN, "hold": HOLD, "recover": RECOVER,
	}
	for sheet: Array in [[_sheet(FINE_CELL, NEAR, 0.0), FINE_CELL, TOPS, CUT], [_sheet(cell, REACH, NEAR - cell), cell, TOPS_FAR, CUT_FAR]]:
		for shader: Shader in [sheet[2], sheet[3]]:
			var m := _material(shader, shared)
			m.set_shader_parameter("grid", sheet[1])
			m.set_shader_parameter("reach", REACH)
			var mi := MeshInstance3D.new()
			mi.mesh = sheet[0]
			_sheets.append(_show(mi, m))
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = _tuft()
	multi.instance_count = TUFTS
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in TUFTS:
		multi.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(rng.randf() * SPAN, 0, rng.randf() * SPAN)))
	var blades := MultiMeshInstance3D.new()
	blades.multimesh = multi
	var bm := _material(BLADES, shared)
	bm.set_shader_parameter("span", SPAN)
	_show(blades, bm)


func _material(shader: Shader, values: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	for key: String in values:
		m.set_shader_parameter(key, values[key])
	_materials.append(m)
	return m


func _show(what: GeometryInstance3D, material: Material) -> GeometryInstance3D:
	what.material_override = material
	what.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The shader decides where it really is.
	what.custom_aabb = AABB(Vector3(-2000, -500, -2000), Vector3(4000, 1500, 4000))
	add_child(what)
	return what


## A flat square of small cells with an optional hole, split the same way as the terrain so it
## lies on it exactly. Only correct while moved in steps of two terrain cells.
func _sheet(step: float, half: float, hole: float) -> ArrayMesh:
	var n := roundi(half * 2.0 / step)
	var verts := PackedVector3Array()
	var order := PackedInt32Array()
	for r in n + 1:
		for c in n + 1:
			verts.append(Vector3(c * step - half, 0, r * step - half))
	for r in n:
		for c in n:
			var mid := Vector2((c + 0.5) * step - half, (r + 0.5) * step - half)
			if maxf(absf(mid.x), absf(mid.y)) < hole:
				continue
			var a := r * (n + 1) + c
			var d := a + n + 1
			if posmod(floori(mid.x / 4.0) + floori(mid.y / 4.0), 2) == 0:
				order.append_array([a, a + 1, d, a + 1, d + 1, d])
			else:
				order.append_array([a, a + 1, d + 1, a, d + 1, d])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## A handful of blades: a sliver each, leaned and placed by the shader.
func _tuft() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var order := PackedInt32Array()
	for k in BLADES_EACH:
		var a := rng.randf() * TAU
		var root := Vector2(cos(a), sin(a)) * sqrt(rng.randf()) * 0.34
		var luck := rng.randf()
		var first := verts.size()
		for p: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, 1)]:
			verts.append(Vector3(root.x, p.y, root.y))
			uvs.append(Vector2(p.x, luck))
		for i: int in [0, 1, 2]:
			order.append(first + i)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Brush strokes for the blanket. Red is the tops: flat, with faint blades and a few dark slits
## between clumps. Green is dense overlapping clumps, for ragged edges, stalks and the floor.
func _strokes() -> ImageTexture:
	const SIZE := 512
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var tops := PackedByteArray()
	tops.resize(SIZE * SIZE)
	tops.fill(205)
	var clumps := PackedByteArray()
	clumps.resize(SIZE * SIZE)
	clumps.fill(128)
	for k in 2600:
		_stroke(tops, SIZE, Vector2(rng.randf(), rng.randf()) * SIZE, rng.randfn(0.0, 0.35), rng.randi_range(14, 34), rng.randf_range(1.0, 2.6), rng.randi_range(178, 240))
	for k in 80:  # Slits come in groups.
		var at := Vector2(rng.randf(), rng.randf()) * SIZE
		for j in rng.randi_range(2, 7):
			_stroke(tops, SIZE, at + Vector2(rng.randfn(0.0, 16.0), rng.randfn(0.0, 16.0)), rng.randfn(0.0, 0.3), rng.randi_range(10, 30), rng.randf_range(1.5, 4.0), rng.randi_range(0, 30))
	for k in 3600:
		_stroke(clumps, SIZE, Vector2(rng.randf(), rng.randf()) * SIZE, rng.randfn(0.0, 0.5), rng.randi_range(12, 36), rng.randf_range(1.5, 4.5), rng.randi_range(0, 255))
	var data := PackedByteArray()
	data.resize(SIZE * SIZE * 2)
	for i in SIZE * SIZE:
		data[i * 2] = tops[i]
		data[i * 2 + 1] = clumps[i]
	var image := Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RG8, data)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


## Paint one leaf shape, pointed at both ends, lying along the wind give or take `turn`.
func _stroke(data: PackedByteArray, size: int, at: Vector2, turn: float, length: int, wide: float, tone: int) -> void:
	var way := Vector2(0.8, 0.6).rotated(turn)
	var side := way.orthogonal()
	for i in length:
		var half := wide * sin(PI * pow((i + 0.5) / length, 0.7))
		for j in range(-ceili(half), ceili(half) + 1):
			if absf(j) <= half:
				var p := at + way * i + side * j
				data[posmod(floori(p.y), size) * size + posmod(floori(p.x), size)] = tone


func _gusts() -> ImageTexture:
	var noise := FastNoiseLite.new()
	noise.seed = 12
	noise.frequency = 0.035
	noise.fractal_octaves = 3
	return ImageTexture.create_from_image(noise.get_seamless_image(128, 128))


func _steps_image() -> Image:
	return Image.create_from_data(TREAD_SIZE, TREAD_SIZE, false, Image.FORMAT_RGBAF, _steps.to_byte_array())


func _process(delta: float) -> void:
	_now += delta
	if _changed:
		_changed = false
		_steps_tex.update(_steps_image())
	var camera := get_viewport().get_camera_3d()
	if camera == null or _materials.is_empty():
		return
	# Mostly ahead of the camera: what's behind it isn't seen.
	var ahead := -camera.global_basis.z
	var center := Vector2(camera.global_position.x, camera.global_position.z) + Vector2(ahead.x, ahead.z).limit_length() * NEAR * 0.66
	var snapped := (center / 8.0).round() * 8.0
	for sheet in _sheets:
		sheet.position = Vector3(snapped.x, 0, snapped.y)
	var dips := PackedVector4Array()
	for id: int in _dips.keys():
		var dip: Array = _dips[id]
		dip[2] -= delta
		dip[1] = move_toward(dip[1], 1.0 if dip[2] > 0.0 else 0.0, delta * 3.0)
		if dip[1] <= 0.0:
			_dips.erase(id)
		elif dips.size() < MOST_DIPS:
			dips.append(Vector4(dip[0].x, dip[0].z, DIP_REACH, dip[1] * DIP))
	var dip_count := dips.size()
	dips.resize(MOST_DIPS)
	for m in _materials:
		m.set_shader_parameter("dips", dips)
		m.set_shader_parameter("dip_count", dip_count)
		m.set_shader_parameter("now", _now)
		m.set_shader_parameter("center", center)
		if sun:
			m.set_shader_parameter("to_sun", sun.global_basis.z)


## Remember footsteps around this spot: call as the hunter moves. Forgets what falls outside.
func remember_around(at: Vector3) -> void:
	var cell := TREAD_SPAN / TREAD_SIZE
	var corner := Vector2i(floori(at.x / cell), floori(at.z / cell)) - Vector2i.ONE * (TREAD_SIZE / 2)
	var moved := corner - _corner
	if moved == Vector2i.ZERO and _placed:
		return
	if not _placed or absi(moved.x) >= TREAD_SIZE or absi(moved.y) >= TREAD_SIZE:
		_steps.fill(0.0)
	else:
		# The map wraps around, so only the strips that just came into it need wiping.
		for k in absi(moved.x):
			var x := posmod((_corner.x + TREAD_SIZE + k) if moved.x > 0 else (_corner.x - 1 - k), TREAD_SIZE)
			for y in TREAD_SIZE:
				_steps[(y * TREAD_SIZE + x) * 4 + 2] = 0.0
		for k in absi(moved.y):
			var y := posmod((_corner.y + TREAD_SIZE + k) if moved.y > 0 else (_corner.y - 1 - k), TREAD_SIZE)
			for x in TREAD_SIZE:
				_steps[(y * TREAD_SIZE + x) * 4 + 2] = 0.0
	_placed = true
	_changed = true
	_corner = corner
	for m in _materials:
		m.set_shader_parameter("tread_center", (Vector2(corner) + Vector2.ONE * TREAD_SIZE * 0.5) * cell)


## Keep the grass low around a small monster: call for as long as it's there.
func dip_around(who: Node3D) -> void:
	var id := who.get_instance_id()
	if not _dips.has(id):
		_dips[id] = [who.global_position, 0.01, 0.0]
	_dips[id][0] = who.global_position
	_dips[id][2] = 0.15


## Part the grass around a pair of feet: call for as long as they stand there. `heading` is
## their velocity, `body` how wide they are from the middle: the grass stands right up to that.
func press(at: Vector3, body: float, heading := Vector3.ZERO) -> void:
	var radius := body / OPEN_SHARE
	if at.y > level.height_at(at.x, at.z) + 0.5:
		return  # Jumping over it.
	var cell := TREAD_SPAN / TREAD_SIZE
	var middle := Vector2(at.x, at.z)
	var along := Vector2(heading.x, heading.z).limit_length(1.0) * 0.6
	var low := Vector2i(((middle - Vector2.ONE * radius) / cell).floor()).max(_corner)
	var high := Vector2i(((middle + Vector2.ONE * radius) / cell).ceil()).min(_corner + Vector2i.ONE * (TREAD_SIZE - 1))
	for y in range(low.y, high.y + 1):
		for x in range(low.x, high.x + 1):
			var out := (Vector2(x + 0.5, y + 0.5) * cell - middle) / radius
			var far := out.length()
			if far >= 1.0:
				continue
			# A cone, so that the opening narrows steadily as it fades.
			var strength := minf(1.2 * (1.0 - far), 1.0)
			var i := (posmod(y, TREAD_SIZE) * TREAD_SIZE + posmod(x, TREAD_SIZE)) * 4
			var before := _steps[i + 2] * (1.0 - clampf((_now - _steps[i + 3] - HOLD) / RECOVER, 0.0, 1.0))
			if strength < before:
				continue  # Already flatter than this.
			var way := (out + along).limit_length(1.0)
			_steps[i] = way.x
			_steps[i + 1] = way.y
			_steps[i + 2] = strength
			_steps[i + 3] = _now
	_changed = true
