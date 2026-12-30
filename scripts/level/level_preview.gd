extends "res://scripts/core/main.gd"
## Look around the level blockout: keys 1-9, 0, - and = jump between viewpoints, WASD flies (Shift = fast),
## the mouse looks. The game itself is hunt.tscn. Esc frees the mouse, then quits.
## `-- --render <folder>` saves every viewpoint plus a labelled map, then quits.

const Level = preload("res://scripts/level/highland_level.gd")
const PlaceLight = preload("res://scripts/level/place_light.gd")
const RUN_SPEED := 6.5

var _level: Level
var _cam: Camera3D
var _day: Environment
var _light: PlaceLight
var _hunters: Array = []
var _title: Label
var _yaw := 0.0
var _pitch := 0.0
var _render := ""
var _views: Array = []  # [title, camera position, look-at point, hunter position, hunter facing]


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--render")
	if i >= 0:
		_render = args[i + 1]
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	_setup_light()
	_sun.directional_shadow_max_distance = 420.0
	_sun.rotation_degrees = Vector3(-42, 38, 0)  # Afternoon light from behind the start.
	var began := Time.get_ticks_msec()
	_level = Level.new()
	_level.solid = false
	add_child(_level)
	print("level built in %.1f s" % ((Time.get_ticks_msec() - began) / 1000.0))
	_day = _make_environment(40.0, 2600.0, 0.22)
	_cam = Camera3D.new()
	_cam.fov = 55.0
	_cam.near = 0.15
	_cam.far = 4000.0
	_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_cam)
	_cam.current = true
	_light = PlaceLight.new()
	_light.level = _level
	_light.camera = _cam
	_light.sun = _sun
	_light.day = _day
	add_child(_light)
	_light.set_process(false)
	Look.apply()
	_add_outline_pass(_cam)
	_add_grade_pass()
	for k in 4:
		var hunter: CharacterBody3D = Items.Sword.new()
		add_child(hunter)
		hunter.set_physics_process(false)
		hunter.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		_hunters.append(hunter)
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	_title = Label.new()
	_title.position = Vector2(8, 6)
	_title.add_theme_font_size_override("font_size", 10)
	_title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	layer.add_child(_title)
	_report()
	_make_views()
	_go(0)
	if _render != "":
		_render_all()
	else:
		add_child(PerfOverlay.new())
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _report() -> void:
	var shared := Level.length_of(_level.field_trail)
	for route in [["west, winding path", [_level.west_trail, _level.climb]], ["east, goblin warren", [_level.east_trail, _level.warren]]]:
		var total := shared
		var steep := Level.steepest(_level.field_trail)
		for line in route[1]:
			total += Level.length_of(line)
			steep = maxf(steep, Level.steepest(line))
		print("ROUTE %s: %d m, %s at a run, steepest %d degrees" % [route[0], total, _clock(total), steep])
	var secret := shared * 0.40 + Level.length_of(_level.secret_trail) + 26.0 + Level.length_of(_level.warren)
	print("ROUTE hidden east, rope bridge: %d m, %s" % [secret, _clock(secret)])
	var join := 0
	for i in _level.warren.size():
		if _level.warren[i].distance_to(_level.crack_way[-1]) < 0.1:
			join = i
	var crack := shared + Level.length_of(_level.west_trail) + Level.length_of(_level.climb) * 0.41 + 13.0 + Level.length_of(_level.crack_way) + Level.length_of(_level.warren.slice(join))
	print("ROUTE hidden west, crack in the rock: %d m, %s" % [crack, _clock(crack)])
	for part in ["field_trail", "west_trail", "climb", "east_trail", "warren", "secret_trail", "crack_way"]:
		var line: PackedVector3Array = _level.get(part)
		print("  %-12s %4d m  %s  rises %d m  steepest %d" % [part, Level.length_of(line), _clock(Level.length_of(line)), line[-1].y - line[0].y, Level.steepest(line)])
	# What the carved ground really does under the open-air routes.
	for part in ["field_trail", "west_trail", "climb", "east_trail", "secret_trail"]:
		var line: PackedVector3Array = _level.get(part)
		var off := 0.0
		var steep := 0.0
		for i in line.size() - 3:
			if _level.gorge_at(line[i].x, line[i].z) > 0.0 or _level.gorge_at(line[i + 3].x, line[i + 3].z) > 0.0:
				continue
			var a := _level.height_at(line[i].x, line[i].z)
			var b := _level.height_at(line[i + 3].x, line[i + 3].z)
			off = maxf(off, absf(a - line[i].y))
			steep = maxf(steep, rad_to_deg(atan2(absf(b - a), Vector2(line[i + 3].x - line[i].x, line[i + 3].z - line[i].z).length())))
		print("  ground under %-12s up to %.1f m off the plan, steepest %d" % [part, off, steep])
	for spot in [["start bluff", _level.field_trail[0]], ["mid field", _level.field_trail[int(_level.field_trail.size() * 0.45)]], ["fork clearing", _level.field_trail[-1]], ["foot of the winding path", _level.climb[0]]]:
		print("  arena from the %s: %s" % [spot[0], _level.arena_seen_from(spot[1] + Vector3(0, 1.6, 0))])
	for part in ["field_trail", "west_trail", "east_trail", "secret_trail"]:
		var line: PackedVector3Array = _level.get(part)
		var sky := PackedStringArray()
		for k in 9:
			var p := _level._along(line, (k + 0.5) / 9.0)
			if _level.old_growth_at(p.x, p.z, p.y) > 0.8:
				sky.append("%d%%" % roundi(_level.sky_seen_from(p + Vector3(0, 1.7, 0)) * 100.0))
		print("  sky showing in the forest, %s: %s" % [part, ", ".join(sky)])
	var climbed := 0.0
	var dropped := 0.0
	var worst := 0.0
	for i in _level.secret_trail.size() - 1:
		var step := _level.secret_trail[i + 1].y - _level.secret_trail[i].y
		climbed += maxf(step, 0.0)
		dropped -= minf(step, 0.0)
		worst = maxf(worst, _level.forest_depth(_level.secret_trail[i].x, _level.secret_trail[i].z) if _level.secret_trail[i].x > 340.0 and _level.secret_trail[i].z > -90.0 else 0.0)
	print("  hidden trail: climbs %d m, drops %d m, strongest forest light before the bridge %d%%" % [climbed, dropped, roundi(worst * 100.0)])
	var counts: Array = [0, 0, 0, 0, 0, 0, 0, 0]
	for t: Transform3D in _level.small_trees + _level.giants.map(func(g: Array) -> Transform3D: return g[0]):
		var near := 1e9
		var at := 0
		for i in range(0, _level.secret_trail.size(), 4):
			var d := Vector2(_level.secret_trail[i].x - t.origin.x, _level.secret_trail[i].z - t.origin.z).length()
			if d < near:
				near = d
				at = i
		var part := int(at * 2.0 / 60.0)
		if near < 45.0 and part < 8:
			counts[part] += 1
	print("  trees within 45 m of the hidden trail, per 60 m walked: ", counts)
	print("  big trees: %d" % _level.giants.size())
	# Level ground (within 8 m of the trail's height) either side of the hidden trail.
	for t in [0.4, 0.5, 0.6, 0.7, 0.8]:
		var p := _level._along(_level.secret_trail, t)
		var reach: Array = []
		for way in [-1.0, 1.0]:
			var d := 0.0
			while d < 150.0 and absf(_level.height_at(p.x + way * d, p.z) - p.y) < 8.0:
				d += 2.0
			reach.append(d)
		print("  hidden trail at %s: %d m open toward the river, %d m toward the hills" % [p.round(), reach[0], reach[1]])
	# The cavern must sit inside the rock, not poke through the mountainside.
	var least := 999.0
	var where := Vector3.ZERO
	for spot in _level._walls:
		var p: Vector3 = spot[0]
		if p.distance_to(_level.cave_mouth) < 34.0 or p.distance_to(_level.cave_exit) < 24.0 or p.distance_to(_level.crack) < 24.0:
			continue
		var cover := _level.height_at(p.x, p.z) - p.y
		if cover < least:
			least = cover
			where = p
	print("  rock above the caves: at least %.0f m, at %s" % [least, where.round()])
	var plain := 0
	while not _level.is_chamber(_level.warren[plain]):
		plain += 1
	print("  entrance corridor: %d m before the first chamber" % Level.length_of(_level.warren.slice(0, plain + 1)))
	# Anyone walking a route inside must have open air at every step.
	for part in ["warren", "crack_way"]:
		var blocked := 0
		for p: Vector3 in _level.get(part):
			for up in [1.5, 2.3, 3.1]:
				blocked += 1 if _level.cave_value(p + Vector3(0, up, 0)) > 0.0 else 0
		print("  %s: %d blocked spots" % [part, blocked])


func _clock(meters: float) -> String:
	var s := roundi(meters / RUN_SPEED)
	return "%d:%02d" % [s / 60, s % 60]


## A viewpoint behind the hunters standing on a route, looking along it.
func _on_route(title: String, line: PackedVector3Array, t: float, back := 7.0, up := 2.6, aim_up := 1.5, ahead := 8) -> Array:
	var i := clampi(int(t * (line.size() - 1)), 0, line.size() - 2)
	var p := line[i]
	var q := line[mini(i + ahead, line.size() - 1)]
	var dir := Vector3(q.x - p.x, 0, q.z - p.z).normalized()
	var eye := p - dir * back + Vector3(0, up, 0)
	return [title, eye, p + dir * 12.0 + Vector3(0, aim_up + (q.y - p.y) * 0.6, 0), p, dir]


func _make_views() -> void:
	var l := _level
	var north := Vector3(0, 0, -1)
	var out: Vector3 = l.climb[0]
	var fork: Vector3 = l.field_trail[-1]
	var bridge := Vector3.ZERO
	for p in l.secret_trail:
		if l.gorge_at(p.x, p.z) > l.gorge_at(bridge.x, bridge.z):
			bridge = p
	_views = [
		["Start: the bluff over the grasslands", l.field_trail[4] + Vector3(5, 4.2, 12), l.field_trail[4] + Vector3(-3, 9, -60), l.field_trail[4], north],
		_on_route("The gorge bridge into the forest", l.field_trail, 0.63, 11.0, 5.0, 2.5),
		["Foot of the mountain: the arena peeks out above", fork + Vector3(5, 2.4, 16), fork + Vector3(-1, 20, -40), fork + Vector3(0, 0, 2), north],
		["The mountain from the west: the winding path", out + Vector3(-190, 150, 190), l.plateau + Vector3(-70, -60, -10), l.climb[40], north],
		_on_route("Inside the old forest", l.field_trail, 0.84, 9.0, 3.0, 4.5),
		["East side: the cave mouth", l.cave_mouth + Vector3(19, 4.6, 13), l.cave_mouth + Vector3(0, 6.0, 0), l.cave_mouth + Vector3(9, 0, 5), Vector3(-0.88, 0, -0.47)],
		["The goblin warren: out of the corridor", Vector3(258, 52.6, -202), Vector3(200, 88, -242), Vector3(246, 50, -208), Vector3(-0.9, 0, -0.43)],
		["The goblin warren: the great hall from above", Vector3(80, 160, -246), Vector3(114, 98, -276), Vector3(122, 138, -284), north],
		["The arena, looking back to the start", l.plateau + Vector3(1, 15, -24), l.plateau + Vector3(0, -8, 40), l.plateau + Vector3(0, 0, -2), Vector3(0, 0, 1)],
		["Hidden east trail: the rope bridge to the cave", bridge + Vector3(-9, 13, 52), bridge + Vector3(-5, -5, 0), bridge, Vector3(-0.97, 0, -0.2)],
		_on_route("Hidden east trail: the far bank", l.secret_trail, 0.62, 9.0, 3.4, 2.5),
		_on_route("Winding path: a crack in the rock, easy to miss", l.climb, 0.375, 9.0, 3.6, 2.0),
	]


func _go(i: int) -> void:
	var v: Array = _views[i]
	_cam.look_at_from_position(v[1], v[2])
	_yaw = _cam.rotation.y
	_pitch = _cam.rotation.x
	var dir: Vector3 = v[4]
	var right := Vector3(-dir.z, 0, dir.x)
	for k in 4:
		# A party of four, for scale.
		var h: Node3D = _hunters[k]
		var p: Vector3 = v[3] + right * [0.0, 1.5, -1.5, 0.6][k] + dir * [0.0, 1.6, 2.2, 4.0][k]
		if _level.gorge_at(p.x, p.z) > 0.0:
			var deck: Vector3 = v[3]
			for line: PackedVector3Array in [_level.secret_trail, _level.field_trail]:
				for q in line:
					if Vector2(q.x - p.x, q.z - p.z).length() < Vector2(deck.x - p.x, deck.z - p.z).length():
						deck = q
			p.y = deck.y
		elif not _level.in_cave(p + Vector3(0, 1, 0)):
			p.y = maxf(_level.height_at(p.x, p.z), v[3].y - 2.0)
			if Vector2(p.x - _level.plateau.x, p.z - _level.plateau.z).length() < 20.0:
				p.y = Level.PLATEAU_Y + 0.15
		elif k > 0:
			var near: Vector3 = v[3]
			for q in _level.warren:
				if Vector2(q.x - p.x, q.z - p.z).length() < Vector2(near.x - p.x, near.z - p.z).length() and absf(q.y - v[3].y) < 5.0:
					near = q
			p.y = near.y
		h.global_position = p
		h.rotation.y = atan2(-dir.x, -dir.z)
	_title.text = "LEVEL PREVIEW   %d  %s      1-9, 0, -, = viewpoints   WASD fly   Shift fast   Q E down up   Esc quit" % [i + 1, v[0]]
	_light_for_place()


func _light_for_place(delta := -1.0) -> void:
	_light.update(delta)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode >= KEY_1 and event.keycode <= KEY_9:
			_go(event.keycode - KEY_1)
		elif event.keycode == KEY_0:
			_go(9)
		elif event.keycode == KEY_EQUAL:
			_go(11)
		elif event.keycode == KEY_MINUS:
			_go(10)
		elif event.keycode == KEY_ESCAPE:
			if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			else:
				get_tree().quit()
	if event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_yaw -= event.relative.x * 0.0025
		_pitch = clampf(_pitch - event.relative.y * 0.0025, -1.5, 1.5)
		_cam.rotation = Vector3(_pitch, _yaw, 0)


func _process(delta: float) -> void:
	if _render != "":
		return
	var move := Vector3.ZERO
	for pair in [[KEY_W, Vector3.FORWARD], [KEY_S, Vector3.BACK], [KEY_A, Vector3.LEFT], [KEY_D, Vector3.RIGHT], [KEY_E, Vector3.UP], [KEY_Q, Vector3.DOWN]]:
		if Input.is_physical_key_pressed(pair[0]):
			move += pair[1]
	if move != Vector3.ZERO:
		_cam.position += _cam.basis * move.normalized() * delta * (110.0 if Input.is_key_pressed(KEY_SHIFT) else 25.0)
	_light_for_place(delta)


# --- Rendering ---------------------------------------------------------------

func _render_all() -> void:
	DirAccess.make_dir_recursive_absolute(_render)
	var rid := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	for i in _views.size():
		_go(i)
		_title.text = _views[i][0]
		for k in 20:
			await RenderingServer.frame_post_draw
		print("  view %d: gpu %.1f ms, %d k triangles" % [i + 1, RenderingServer.viewport_get_measured_render_time_gpu(rid), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
		get_viewport().get_texture().get_image().save_png("%s/%d.png" % [_render, i + 1])
	await _render_walk("walk_forest", _level.field_trail, 0.50, 0.97)
	await _render_walk("walk_hidden", _level.secret_trail, 0.02, 0.62)
	_sun.visible = true
	await _render_chart("map", Vector2i(1120, 1300), true)
	await _render_chart("overview", Vector2i(1600, 900), false)
	get_tree().quit()


## Nine moments of walking a stretch of trail, on one sheet, to judge how gradual it is.
func _render_walk(file: String, line: PackedVector3Array, from: float, to: float) -> void:
	var sheet := Image.create(960 * 3 / 2, 540 * 3 / 2, false, Image.FORMAT_RGB8)
	for k in 9:
		var v := _on_route("", line, lerpf(from, to, k / 8.0), 9.0, 3.2, 3.5)
		_views.append(v)
		_go(_views.size() - 1)
		_views.pop_back()
		_title.text = "%d m along the trail: forest light %d%%" % [lerpf(from, to, k / 8.0) * Level.length_of(line), roundi(_light._woods * 100.0)]
		print("  ", _title.text)
		for n in 10:
			await RenderingServer.frame_post_draw
		var shot := get_viewport().get_texture().get_image()
		shot.convert(Image.FORMAT_RGB8)
		shot.resize(480, 270, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(shot, Rect2i(0, 0, 480, 270), Vector2i(k % 3 * 480, k / 3 * 270))
	sheet.save_png("%s/%s.png" % [_render, file])


## The whole level with its routes drawn on: straight down, or from the air.
func _render_chart(file: String, size: Vector2i, flat: bool) -> void:
	var view := SubViewport.new()
	view.size = size
	view.world_3d = get_viewport().world_3d
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var cam := Camera3D.new()
	cam.far = 5000.0
	cam.environment = _make_environment(200.0, 5000.0, 1.0)
	if flat:
		cam.environment.fog_enabled = false
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = 1330.0
		cam.position = Vector3(0, 1500, -5)
		cam.rotation_degrees = Vector3(-90, 0, 0)
	else:
		cam.fov = 42.0
		cam.look_at_from_position(Vector3(-480, 470, 800), Vector3(30, 60, -80))
	view.add_child(cam)
	cam.current = true
	await RenderingServer.frame_post_draw
	var ink := Control.new()
	view.add_child(ink)
	var l := _level
	for route in [[l.field_trail, Color(1, 0.95, 0.75)], [l.west_trail, Color(0.45, 0.85, 1)], [l.climb, Color(0.45, 0.85, 1)], [l.east_trail, Color(1, 0.6, 0.25)], [l.warren, Color(1, 0.6, 0.25)], [l.secret_trail, Color(0.95, 0.35, 0.75)], [l.crack_way, Color(0.95, 0.35, 0.75)]]:
		var pts := PackedVector2Array()
		for p: Vector3 in route[0]:
			pts.append(cam.unproject_position(p))
		for pass_ in 2:
			var line := Line2D.new()
			line.points = pts
			line.width = 9.0 if pass_ == 0 else 5.0
			line.default_color = Color(0.05, 0.05, 0.08) if pass_ == 0 else route[1]
			line.joint_mode = Line2D.LINE_JOINT_ROUND
			ink.add_child(line)
	var fights := 0
	for camp in l.camps:
		fights += 1
		_badge(ink, cam.unproject_position(camp[0]), str(fights), Color(0.75, 0.16, 0.13), 20 if flat else 17)
	_badge(ink, cam.unproject_position(l.plateau), "B", Color(0.45, 0.15, 0.55), 26 if flat else 20)
	var shared := Level.length_of(l.field_trail)
	var notes := [
		[l.field_trail[0], "START", Vector2(26, -14)],
		[l._along(l.field_trail, 0.4), "Grasslands", Vector2(-230, -10)],
		[Vector3(-260, 0, 240), "River gorge", Vector2(0, -14)],
		[l._along(l.secret_trail, 0.55), "Hidden trail", Vector2(18, -10)],
		[l.crack, "Hidden crack", Vector2(-170, -44)],
		[l._along(l.field_trail, 0.82), "Forest", Vector2(-190, -10)],
		[l.climb[0], "Winding path\n%s from start to top" % _clock(shared + Level.length_of(l.west_trail) + Level.length_of(l.climb)), Vector2(-300, -20)],
		[l.cave_mouth, "Cave mouth: goblin warren\n%s from start to top" % _clock(shared + Level.length_of(l.east_trail) + Level.length_of(l.warren)), Vector2(-70, -96) if flat else Vector2(34, -20)],
		[l.plateau, "Arena, %d m up" % Level.PLATEAU_Y, Vector2(-80, -74) if flat else Vector2(-60, -78)],
		[Vector3(0, 560, -340), "The range above, out of reach", Vector2(-90, -50)],
	]
	for note in notes:
		_note(ink, cam.unproject_position(note[0]) + note[2], note[1], 23 if flat else 21)
	if flat:
		# Scale bar: 200 m.
		var px := size.y / cam.size * 200.0
		var bar := ColorRect.new()
		bar.position = Vector2(40, size.y - 50)
		bar.size = Vector2(px, 8)
		ink.add_child(bar)
		_note(ink, Vector2(40, size.y - 92), "200 m  (0:31 at a run)", 20)
		_note(ink, Vector2(size.x - 250, size.y - 92), "1-8 goblin fights\nB  boss arena", 20)
	for k in 12:
		await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png("%s/%s.png" % [_render, file])
	view.queue_free()


func _note(parent: Node, at: Vector2, text: String, font_size: int) -> void:
	var label := Label.new()
	label.text = text
	label.position = at
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08))
	label.add_theme_constant_override("outline_size", 9)
	parent.add_child(label)


func _badge(parent: Node, at: Vector2, text: String, color: Color, font_size: int) -> void:
	var back := Panel.new()
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(40)
	style.set_border_width_all(2)
	style.border_color = Color(1, 0.95, 0.85)
	back.add_theme_stylebox_override("panel", style)
	var side := font_size * 1.55
	back.size = Vector2(side, side)
	back.position = at - back.size * 0.5
	parent.add_child(back)
	var label := Label.new()
	label.text = text
	label.size = back.size
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	back.add_child(label)
