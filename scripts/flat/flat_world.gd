extends "res://scripts/core/main.gd"
## The flat look: a small forest meadow drawn 240 pixels tall and seen from well above, with exactly
## three colors to each object. The hunter is the game's own. P swaps the colors between those of
## the original game and those of the user's drawing (concepts/flat_sketch.jpg).
## WASD, mouse and everything else as in the main game; the mouse wheel moves the camera in and out.
##   tools/launch.sh flat          SCENE=flat tools/capture.sh --screenshot a.png [--at x,z] [--cam-dist 12]

const Paintings = preload("res://scripts/flat/paintings.gd")
const Solids = preload("res://scripts/level/solids.gd")

const ROWS := 240
const REACH := 60.0
const LAY := 128.0  # Meters the map of the grass covers.
const LAY_CELLS := 384
const FOV := 36.0
const TO_SUN := Vector3(-0.62, 0.80, -0.30)
const LOWER := 0.45  # The two heights of the grass.
const UPPER := 0.88
const NEAREST := 6.0
const FURTHEST := 22.0

## Dark, middle and light of everything there is.
const PALETTES := [
	{  # The original game's.
		"grass": ["454f2e", "6d7a48", "8b9258"], "earth": ["55483c", "7d6a55", "988467"],
		"leaves": ["2c3d2c", "465c3b", "69794c"], "pine": ["243630", "385140", "527050"],
		"bush": ["33472e", "536a3e", "78884f"], "bark": ["3b2b23", "5d4232", "7f5e45"],
		"stone": ["58606a", "85898a", "adaca1"],
		"cloth": ["2b3d2d", "46603f", "68805a"], "body": ["2d2822", "50463a", "786a52"],
		"speck": ["d8d2a4"], "far": ["5a6a66"],
	},
	{  # The drawing's.
		"grass": ["01944d", "37ac54", "79c942"], "earth": ["7a6140", "b3935c", "d6ba7c"],
		"leaves": ["0a6a4c", "1f9a50", "6cc344"], "pine": ["0b5a52", "16805a", "46ad5c"],
		"bush": ["01754b", "1f9a50", "79c942"], "bark": ["454636", "615d44", "847b55"],
		"stone": ["6b7a7a", "8fa39d", "bccabd"],
		"cloth": ["3f7a50", "558f54", "71a65a"], "body": ["3a5849", "4f6f57", "648468"],
		"speck": ["ffe98a"], "far": ["5aa08a"],
	},
]
static var _palette := 0

var _rough := FastNoiseLite.new()
var _paints: Array[ShaderMaterial] = []
var _lay: ImageTexture
var _specks: GPUParticles3D
var _r := RandomNumberGenerator.new()
var _want := 0.0
var _full := Vector2.ZERO
var _steps := PackedVector3Array()  # Where the hunter is and just was, newest first.


func _ready() -> void:
	_inked = "--outline" in OS.get_cmdline_user_args()
	if "--drawing" in OS.get_cmdline_user_args():
		_palette = 1
	_rough.seed = 8
	_rough.frequency = 0.11
	_r.seed = 21
	super()
	_behind_cam.fov = FOV
	_want = _behind_cam.distance
	_color()
	_tell_paints()


func _start_spot() -> Vector3:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--at")
	if i >= 0:
		var at := args[i + 1].split_floats(",")
		return Vector3(at[0], 0.2, at[1])
	return Vector3(0, 0.2, 0)


func _start_facing() -> float:
	return deg_to_rad(20.0)


func _set_up_camera() -> void:
	_behind_cam.environment = _make_environment(0, 0, 0)
	_behind_cam.distance = 12.0
	_behind_cam.pitch_deg = -40.0
	_behind_cam.screen_height = 0.45


func _add_goblins() -> void:
	_band = MobBand.new()
	_band.camps = [Vector3(0, 0, -8)] as Array[Vector3]
	_band.target = _hunter
	_band.members = ["nobody"]  # Just the look for now.
	add_child(_band)


func _hint() -> String:
	return "WASD run   Shift roll   Left-click attack   Mouse look   Wheel zoom   P colors   O outline   Esc free mouse"


func _on_hunter_defeated() -> void:
	pass


func _make_environment(_a: float, _b: float, _c: float) -> Environment:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.13, 0.33, 0.50)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.13, 0.33, 0.50)
	env.fog_density = 0.85
	env.fog_depth_begin = 30.0
	env.fog_depth_end = 90.0
	env.fog_depth_curve = 1.2
	return env


## Hand everything its three colors.
func _color() -> void:
	var p: Dictionary = PALETTES[_palette]
	var three := func(m: ShaderMaterial, name_: String, kind: String) -> void:
		for i in 3:
			var c := Color(p[kind][i]).srgb_to_linear()
			m.set_shader_parameter("%s_%s" % [name_, "abc"[i]], Vector3(c.r, c.g, c.b))
	for m in _paints:
		three.call(m, "tones", m.get_meta("kind"))
		three.call(m, "earth", "earth")
	for mi: MeshInstance3D in _hunter.find_children("*", "MeshInstance3D", true, false):
		if mi.material_override is ShaderMaterial:
			mi.material_override.set_shader_parameter("three", true)
			three.call(mi.material_override, "cloth", "cloth")
			three.call(mi.material_override, "body", "body")
	_specks.draw_pass_1.material.albedo_color = Color(p.speck[0])
	var shades := PackedVector3Array()  # For the outline.
	for kind in ["grass", "earth", "leaves", "pine", "bush", "bark", "stone", "cloth", "body", "speck"]:
		for i in 3:
			var c := Color(p[kind][mini(i, p[kind].size() - 1)])
			shades.append(Vector3(c.r, c.g, c.b))
	_grade.set_shader_parameter("shades", shades)
	_behind_cam.environment.background_color = Color(p.far[0])
	_behind_cam.environment.fog_light_color = Color(p.far[0])


func _setup_light() -> void:
	_sun = DirectionalLight3D.new()
	_sun.light_color = Color.WHITE
	_sun.light_energy = 1.12
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 60.0
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_sun.shadow_blur = 0.6
	add_child(_sun)
	_sun.look_at_from_position(TO_SUN, Vector3.ZERO)


## The outline is only found here, and drawn by the last pass, where it can be thinner than a big pixel.
func _add_outline_pass(cam: Camera3D, depth_scale := 0.05) -> void:
	super(cam, depth_scale)
	_outline_materials[-1].shader = preload("res://shaders/vivid_edges.gdshader")


func _toggle_outline() -> void:
	super()
	_grade.set_shader_parameter("inked", _inked)


## 240 rows whatever the window's size, evened out by the last pass.
func _set_pixels() -> void:
	var view := get_viewport()
	var full := Vector2(DisplayServer.window_get_size())  # The texture reports double on some screens.
	_full = full
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_NEAREST
	view.scaling_3d_scale = minf((ROWS + 0.05) / full.y, 1.0)
	_grade.shader = preload("res://shaders/vivid_finish.gdshader")
	_grade.set_shader_parameter("rows", Vector2(floorf(full.x * view.scaling_3d_scale), ROWS))
	_grade.set_shader_parameter("inked", _inked)


static func path_x(z: float) -> float:
	return (sin(z * 0.075) * 6.0 + sin(z * 0.031 + 1.0) * 5.0 - sin(1.0) * 5.0) * smoothstep(0.0, 16.0, absf(z))


## Meters into the grass; below zero is bare ground.
func _into(x: float, z: float) -> float:
	var n := _rough.get_noise_2d(x, z)
	var open := absf(x - path_x(z)) - 1.5 - n * 1.5
	# A second path, off to the west.
	if x < 0.0:
		open = minf(open, absf(z + 4.0 - sin(x * 0.12) * 5.0) - 1.1 - n * 1.3)
	return open


func _make_world() -> void:
	_setup_light()
	var image := Image.create(LAY_CELLS, LAY_CELLS, false, Image.FORMAT_RF)
	for j in LAY_CELLS:
		for i in LAY_CELLS:
			var p := (Vector2(i + 0.5, j + 0.5) / LAY_CELLS - Vector2.ONE * 0.5) * LAY
			image.set_pixel(i, j, Color(_into(p.x, p.y) / 8.0 + 0.5, 0, 0))
	_lay = ImageTexture.create_from_image(image)
	var body := StaticBody3D.new()
	body.collision_layer = 1 | 8
	for plane: Plane in [Plane(Vector3.UP, 0), Plane(Vector3.RIGHT, -46), Plane(Vector3.LEFT, -46), Plane(Vector3.BACK, -46), Plane(Vector3.FORWARD, -46)]:
		var shape := CollisionShape3D.new()
		var flat := WorldBoundaryShape3D.new()
		flat.plane = plane
		shape.shape = flat
		body.add_child(shape)
	add_child(body)
	var ground := MeshInstance3D.new()
	var sheet := PlaneMesh.new()
	sheet.size = Vector2.ONE * 320.0
	ground.mesh = sheet
	ground.material_override = _paint("vivid_ground", "grass")
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground)
	_add_grass()
	_add_trees(body)
	_add_bushes()
	_add_rocks(body)
	_add_specks()


func _paint(shader: String, kind: String, dab: Texture2D = null) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % shader)
	m.set_shader_parameter("lay", _lay)
	m.set_shader_parameter("lay_size", LAY)
	m.set_shader_parameter("to_sun", TO_SUN.normalized())
	m.set_meta("kind", kind)
	if dab:
		m.set_shader_parameter("paint", dab)
	_paints.append(m)
	return m


func _tell_paints() -> void:
	var at := _hunter.get_global_transform_interpolated().origin
	if _steps.is_empty() or _steps[0].distance_to(at) > 3.0:
		_steps.resize(10)
		_steps.fill(at)
	_steps[0] = at
	if at.distance_to(_steps[1]) > 0.17:
		_steps.insert(1, at)
		_steps.resize(10)
	for m in _paints:
		m.set_shader_parameter("hunter", at)
		m.set_shader_parameter("steps_taken", _steps)
		m.set_shader_parameter("eye", _behind_cam.global_position)


## Many copies of one mesh. each: [Transform3D, custom Color].
func _many(mesh: Mesh, m: Material, each: Array, shadow := true) -> void:
	if each.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = each.size()
	for i in each.size():
		mm.set_instance_transform(i, each[i][0])
		mm.set_instance_color(i, each[i][1])
		mm.set_instance_custom_data(i, each[i][1])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = m
	node.extra_cull_margin = 1.0
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


## Above zero where the grass stands a step higher.
func _into_upper(x: float, z: float) -> float:
	return minf(_into(x, z) - 1.3, (_rough.get_noise_2d(x * 0.75 + 90.0, z * 0.75) - 0.06) * 9.0)


func _height(x: float, z: float) -> float:
	return UPPER if _into_upper(x, z) > 0.0 else (LOWER if _into(x, z) > 0.0 else 0.0)


## Dense grass as solid blocks on two levels, each with a flat top and cut sides.
func _add_grass() -> void:
	var tops := SurfaceTool.new()
	var walls := SurfaceTool.new()
	tops.begin(Mesh.PRIMITIVE_TRIANGLES)
	walls.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_level(tops, walls, _into, 0.0, LOWER)
	_add_level(tops, walls, _into_upper, LOWER, UPPER)
	for part: Array in [[tops, "vivid_tops"], [walls, "vivid_wall"]]:
		var node := MeshInstance3D.new()
		node.mesh = part[0].commit()
		node.material_override = _paint(part[1], "grass")
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)


## The outline of wherever `field` is above zero, raised from one height to another (marching squares).
func _add_level(tops: SurfaceTool, walls: SurfaceTool, field: Callable, low: float, high: float) -> void:
	const CELL := 0.5
	var n := int(REACH * 2.0 / CELL)
	var deep := PackedFloat32Array()
	for j in n + 1:
		for i in n + 1:
			deep.append(field.call(i * CELL - REACH, j * CELL - REACH))
	for j in n:
		for i in n:
			var at := j * (n + 1) + i
			var values := [deep[at], deep[at + 1], deep[at + n + 2], deep[at + n + 1]]
			if values.max() <= 0.0:
				continue
			var corners := [Vector2(i, j), Vector2(i + 1, j), Vector2(i + 1, j + 1), Vector2(i, j + 1)]
			var inside: Array[Vector2] = []
			var cut: Array[Vector2] = []
			for k in 4:
				var a: float = values[k]
				var b: float = values[(k + 1) % 4]
				if a > 0.0:
					inside.append(corners[k] * CELL - Vector2.ONE * REACH)
				if (a > 0.0) != (b > 0.0):
					var p: Vector2 = corners[k].lerp(corners[(k + 1) % 4], a / (a - b)) * CELL - Vector2.ONE * REACH
					inside.append(p)
					cut.append(p)
			for k in range(1, inside.size() - 1):
				for p: Vector2 in [inside[0], inside[k], inside[k + 1]]:
					tops.set_normal(Vector3.UP)
					tops.add_vertex(Vector3(p.x, high, p.y))
			for k in range(0, cut.size() - 1, 2):
				var a := cut[k]
				var b := cut[k + 1]
				if a.distance_to(b) < 0.001:
					continue
				var out := (b - a).normalized().orthogonal()
				var mid := (a + b) * 0.5
				if field.call(mid.x + out.x * 0.2, mid.y + out.y * 0.2) > field.call(mid.x - out.x * 0.2, mid.y - out.y * 0.2):
					out = -out
				walls.set_color(Color(out.x * 0.5 + 0.5, out.y * 0.5 + 0.5, high * 0.5))
				for p: Vector3 in [Vector3(a.x, low, a.y), Vector3(b.x, low, b.y), Vector3(b.x, high + 0.32, b.y), Vector3(a.x, low, a.y), Vector3(b.x, high + 0.32, b.y), Vector3(a.x, high + 0.32, a.y)]:
					var bend := Vector3(field.call(p.x - 0.8, p.z) - field.call(p.x + 0.8, p.z), 0.0001, field.call(p.x, p.z - 0.8) - field.call(p.x, p.z + 0.8))
					walls.set_normal(bend.normalized())
					walls.add_vertex(p)


## A clump facing `out` from the middle of the mass it belongs to.
func _clump(at: Vector3, out: Vector3, size: float) -> Array:
	var o := out.normalized() * 0.5 + Vector3.ONE * 0.5
	return [Transform3D(Basis.from_scale(Vector3.ONE * size), at), Color(o.x, o.y, o.z, _r.randf())]


func _mass(into: Array, middle: Vector3, size: Vector3, count: int, dab: float) -> void:
	for i in count:
		# Evenly over the ball, few underneath.
		var y := 1.0 - 1.72 * (i + 0.5) / count
		var a := i * 2.39996 + middle.x
		var out := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
		into.append(_clump(middle + out * size * _r.randf_range(0.78, 1.0), out + Vector3(0, 0.15, 0), dab * _r.randf_range(0.8, 1.2)))


static func _tube(st: SurfaceTool, points: Array, radii: Array) -> void:
	const SIDES := 7
	var rings := []
	for i in points.size():
		var along: Vector3 = (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var x := along.cross(Vector3(0.3, 0.1, 1.0)).normalized()
		var z := x.cross(along)
		var ring := []
		for k in SIDES + 1:
			var a := TAU * k / SIDES
			ring.append(x * cos(a) + z * sin(a))
		rings.append(ring)
	for i in points.size() - 1:
		for k in SIDES:
			for c: Array in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
				var row: int = i + c[0]
				var n: Vector3 = rings[row][k + c[1]]
				st.set_normal(n)
				st.set_uv(Vector2(float(k + c[1]) / SIDES, row * 0.7))
				st.add_vertex(points[row] + n * float(radii[row]))


func _add_trees(body: StaticBody3D) -> void:
	var spots: Array[Vector3] = []  # x, z, and 1 for a pine.
	var tries := 0
	while spots.size() < 210 and tries < 9000:
		tries += 1
		var x := _r.randf_range(-REACH, REACH)
		var z := _r.randf_range(-REACH, REACH)
		var woods := _rough.get_noise_2d(x * 0.3 + 400.0, z * 0.3)
		if _into(x, z) < 1.6 or woods < -0.12 or Vector2(x, z).length() < 7.0:
			continue
		var room := true
		for s in spots:
			if Vector2(s.x - x, s.y - z).length() < 4.6:
				room = false
				break
		if room:
			spots.append(Vector3(x, z, 1.0 if _rough.get_noise_2d(x * 0.35 + 50.0, z * 0.35) > 0.06 else 0.0))
	var bark := _paint("vivid_solid", "bark")
	var broad := [[], [], [], [], []]
	var broad_leaves := []
	var pine_wood := []
	var pine_leaves := []
	var shapes := []
	for k in 5:
		shapes.append(_broad_shape(k))
	var pole := SurfaceTool.new()
	pole.begin(Mesh.PRIMITIVE_TRIANGLES)
	_tube(pole, [Vector3.ZERO, Vector3(0.05, 0.5, 0), Vector3(0, 4, 0.05), Vector3(0, 9.5, 0)], [0.42, 0.26, 0.19, 0.03])
	for s in spots:
		var size := _r.randf_range(0.85, 1.15)
		var xf := Transform3D(Basis(Vector3.UP, _r.randf() * TAU).scaled(Vector3.ONE * size), Vector3(s.x, -0.05, s.y))
		var shape := CollisionShape3D.new()
		var post := CylinderShape3D.new()
		post.radius = 0.36
		post.height = 4.0
		shape.shape = post
		shape.position = Vector3(s.x, 2.0, s.y)
		body.add_child(shape)
		if s.z > 0.5:
			pine_wood.append([xf, Color.WHITE])
			for tier in 9:
				var y := (1.7 + tier * 0.92) * size
				var wide := (2.15 - tier * 0.225) * size
				var count := 15 - tier
				for i in count:
					var a := TAU * (i + _r.randf() * 0.5) / count + tier
					var out := Vector3(cos(a), 0.55, sin(a))
					for ring: float in [0.62, 1.0]:
						pine_leaves.append(_clump(Vector3(s.x + out.x * wide * ring * 0.8, y + (1.0 - ring) * 0.9, s.y + out.z * wide * ring * 0.8), out, (1.15 - tier * 0.06) * size))
		else:
			var k := _r.randi() % 5
			broad[k].append([xf, Color.WHITE])
			for ball: Array in shapes[k][1]:
				_mass(broad_leaves, xf * ball[0], ball[1] * size, 42, 0.92 * size)
	for k in 5:
		_many(shapes[k][0], bark, broad[k])
	_many(pole.commit(), bark, pine_wood)
	var card := QuadMesh.new()
	_many(card, _paint("vivid_leaves", "leaves", Paintings.leaves(4)), broad_leaves)
	_many(card, _paint("vivid_leaves", "pine", Paintings.needles(4)), pine_leaves)


## One of the broad trees: [wood, [[middle, size] of each mass of leaves]]. Trunks snake and lean.
func _broad_shape(k: int) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = 40 + k * 3
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var p := Vector3.ZERO
	var way := Vector3(r.randf_range(-0.4, 0.4), 1.0, r.randf_range(-0.4, 0.4))
	var spine := [p]
	var girth := [0.60]
	for i in 6:
		p += way.normalized() * (0.45 if i == 0 else 0.85)
		way += Vector3(r.randf_range(-0.55, 0.55), 0, r.randf_range(-0.55, 0.55))
		way.y = 0.9
		spine.append(p)
		girth.append(0.36 - i * 0.045)
	_tube(st, spine, girth)
	var masses := [[p + Vector3(0, 0.7, 0), Vector3(1.7, 1.15, 1.7)]]
	var turn := r.randf() * TAU
	for b in 4:
		var from: Vector3 = spine[3 + b % 3]
		var out := Vector3(cos(turn), r.randf_range(0.15, 0.5), sin(turn))
		turn += TAU / 4.0 + r.randf_range(-0.4, 0.4)
		var line := [from]
		var q := from
		for i in 3:
			q += out.normalized() * r.randf_range(0.65, 0.95)
			out += Vector3(r.randf_range(-0.5, 0.5), r.randf_range(-0.25, 0.45), r.randf_range(-0.5, 0.5))
			line.append(q)
		_tube(st, line, [0.19, 0.14, 0.09, 0.04])
		masses.append([q + Vector3(0, 0.35, 0), Vector3(1.0, 0.72, 1.0) * r.randf_range(1.15, 1.5)])
	return [st.commit(), masses]


func _add_bushes() -> void:
	var clumps := []
	var count := 0
	for i in 4000:
		var x := _r.randf_range(-REACH, REACH) * 0.85
		var z := _r.randf_range(-REACH, REACH) * 0.85
		var deep := _into(x, z)
		if deep < 0.9 or deep > 6.0 or Vector2(x, z).length() < 3.5 or _r.randf() > 0.13 or _rough.get_noise_2d(x * 1.2 - 60.0, z * 1.2) < 0.08:
			continue
		count += 1
		var size := _r.randf_range(0.55, 0.95)
		_mass(clumps, Vector3(x, size * 0.45 + _height(x, z) * 0.8, z), Vector3(size, size * 0.72, size), int(26 * size) + 8, 0.62)
	_many(QuadMesh.new(), _paint("vivid_leaves", "bush", Paintings.leaves(9)), clumps)


func _add_rocks(body: StaticBody3D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_tube(st, [Vector3(0, -0.2, 0), Vector3(0.02, 0.25, 0), Vector3(-0.05, 0.55, 0.05), Vector3(-0.08, 0.72, 0.05), Vector3(-0.08, 0.73, 0.05)], [0.62, 0.60, 0.44, 0.24, 0.0])
	var rocks := []
	for i in 3000:
		var x := _r.randf_range(-REACH, REACH) * 0.85
		var z := _r.randf_range(-REACH, REACH) * 0.85
		var deep := _into(x, z)
		if deep < -0.5 or deep > 0.4 or _r.randf() > 0.13 or Vector2(x, z).length() < 2.5:
			continue
		var size := _r.randf_range(0.35, 1.25)
		var xf := Transform3D(Basis(Vector3.UP, _r.randf() * TAU).scaled(Vector3(size * 1.2, size, size)), Vector3(x, 0, z))
		rocks.append([xf, Color.WHITE])
		if size > 0.75:
			var shape := CollisionShape3D.new()
			var ball := SphereShape3D.new()
			ball.radius = size * 0.6
			shape.shape = ball
			shape.position = xf.origin
			body.add_child(shape)
	var stone := _paint("vivid_solid", "stone")
	_many(st.commit(), stone, rocks)


## Pollen and seeds, drifting.
func _add_specks() -> void:
	_specks = GPUParticles3D.new()
	_specks.amount = 90
	_specks.lifetime = 9.0
	_specks.preprocess = 9.0
	_specks.local_coords = false
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(15, 1.8, 13)
	pm.direction = Vector3(1, 0.25, 0.4)
	pm.spread = 40.0
	pm.initial_velocity_min = 0.15
	pm.initial_velocity_max = 0.55
	pm.gravity = Vector3.ZERO
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.35
	pm.turbulence_noise_scale = 3.0
	_specks.process_material = pm
	var dot := QuadMesh.new()
	dot.size = Vector2.ONE * 0.05
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	dot.material = dm
	_specks.draw_pass_1 = dot
	_specks.visibility_aabb = AABB(Vector3(-25, -5, -25), Vector3(50, 12, 50))
	_specks.position.y = 1.6
	add_child(_specks)


func _change_fighting() -> void:
	super()
	_color()


func _process(delta: float) -> void:
	super(delta)
	if Vector2(DisplayServer.window_get_size()) != _full:
		_set_pixels()  # It can change a moment after the window opens.
	_behind_cam.distance = lerpf(_behind_cam.distance, _want, 1.0 - exp(-9.0 * delta))
	var at := _hunter.get_global_transform_interpolated().origin
	_specks.position = Vector3(at.x, 1.6, at.z - 2.0)
	if "--flicker" in OS.get_cmdline_user_args():
		_watch_flicker()
	_tell_paints()


func _unhandled_input(event: InputEvent) -> void:
	super(event)
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_P:
		_palette = (_palette + 1) % PALETTES.size()
		_color()
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_want = maxf(_want / 1.08, NEAREST)
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_want = minf(_want * 1.08, FURTHEST)


var _seen: Array[Image] = []


## Test hook (--flicker, without walking): the camera creeps an eighth of a pixel a frame, so nothing
## should jump to another color for one frame and straight back. Counts what does.
func _watch_flicker() -> void:
	_specks.visible = false
	if _frames < 60 or _frames > 110:
		return
	var camera := get_viewport().get_camera_3d()
	camera.h_offset += 0.004
	camera.v_offset += 0.0025
	var image := get_viewport().get_texture().get_image()
	image.resize(427, 240, Image.INTERPOLATE_NEAREST)
	_seen.append(image)
	if _frames < 110:
		return
	var greens: Array = PALETTES[_palette]["grass"]
	var flips := {"grass": 0, "everything else": 0}
	var where: Image = image.duplicate()
	for y in range(40, 240):
		for x in 427:
			for k in range(1, _seen.size() - 1):
				var was := _seen[k - 1].get_pixel(x, y)
				var now := _seen[k].get_pixel(x, y)
				if was.is_equal_approx(now) or not was.is_equal_approx(_seen[k + 1].get_pixel(x, y)):
					continue
				var grass := _is_one_of(was, greens) and _is_one_of(now, greens)
				flips["grass" if grass else "everything else"] += 1
				where.set_pixel(x, y, Color.RED if grass else Color.BLUE)
	where.save_png(_screenshot_path.get_basename() + "_where.png")
	for kind: String in flips:
		print("flicker, %s: %.3f%% of the picture each frame" % [kind, 100.0 * flips[kind] / (_seen.size() - 2) / (200 * 427)])


func _is_one_of(color: Color, colors: Array) -> bool:
	return colors.any(func(c): return absf(Color(c).r - color.r) + absf(Color(c).g - color.g) + absf(Color(c).b - color.b) < 0.03)
