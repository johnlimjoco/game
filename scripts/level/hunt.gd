extends "res://scripts/core/main.gd"
## The game: one hunt across the highlands, from the bluff through the forest and up the
## mountain, with goblin bands along the way.
## Number keys 1-9 travel between places while we're developing; 0 goes to the bear's part of the forest.
## Test runs: `-- --walk west|east|hidden|crack` runs that route by itself and reports snags;
## `-- --camps` fights every goblin band and tries falling and dying;
## `-- --tour <folder>` runs a little way from each travel spot and saves a picture.

const Level = preload("res://scripts/level/highland_level.gd")
const Haunt = preload("res://scripts/enemies/haunt.gd")
const PlaceLight = preload("res://scripts/level/place_light.gd")
const CampTest = preload("res://scripts/level/camp_test.gd")
const RouteWalker = preload("res://scripts/level/route_walker.gd")

## Bands farther than this from the hunter sleep, so they cost nothing.
const WAKE_RANGE := 150.0
## Bats live under the trees, where nobody can see them from far away.
const BAT_WAKE_RANGE := 55.0
const BATS := 4  # In each colony.
## Health lost to a fall into the river or the depths of the caves.
const FALL_COST := 20
## How wide the hunter is to the tall grass, from the middle. A little under the cloak, so the
## grass touches it.
const HUNTER_TREAD := 0.26

var _level: Level
var _light: PlaceLight
var _bands: Array[Node3D] = []
var _bear: Node3D  # The bear's band of one.
var _ready_to_play := false
## Where the hunter comes back to after being slain: the last of `_rests` they reached.
var _rests: Array[Vector3] = []
var _rest := 0
var _footing: Array[Vector3] = []  # Recent safe spots, oldest first.
var _footing_wait := 0.0
var _loading: Label


func _ready() -> void:
	set_process(false)
	set_physics_process(false)
	set_process_unhandled_input(false)
	var args := OS.get_cmdline_user_args()
	if "--screenshot" in args or "--tour" in args:
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	var screen := _loading_screen()
	_level = Level.new()
	_level.in_steps = true
	add_child(_level)
	var began := Time.get_ticks_msec()
	for step: Array in _level.steps():
		_loading.text = "%s..." % step[0]
		await get_tree().process_frame
		await get_tree().process_frame
		step[1].call()
	print("level built in %.1f s" % ((Time.get_ticks_msec() - began) / 1000.0))
	_rests = [_before_bridge(), _level.field_trail[-1], _level.climb[0], _level.cave_mouth + (_level.east_trail[-8] - _level.cave_mouth), _level.plateau]
	super()
	_level.grass.sun = _sun
	_light = PlaceLight.new()
	_light.level = _level
	_light.camera = _behind_cam
	_light.sun = _sun
	_light.day = _behind_cam.environment
	add_child(_light)
	screen.queue_free()
	_ready_to_play = true
	set_process(true)
	set_physics_process(true)
	set_process_unhandled_input(true)
	var w := args.find("--walk")
	if w >= 0:
		var walker := RouteWalker.new()
		walker.level = _level
		walker.hunter = _hunter
		walker.route = args[w + 1]
		add_child(walker)
	if "--camps" in args:
		var test := CampTest.new()
		test.hunt = self
		add_child(test)
	var tour := args.find("--tour")
	if tour >= 0:
		_tour(args[tour + 1])
	var go := args.find("--at")
	if go >= 0:
		if args[go + 1] == "bear":
			_visit_bear()
		elif args[go + 1] == "bats":  # Test hook: a few steps from a colony.
			var roost: Vector3 = _level.roosts()[12]
			_hunter.global_position = Vector3(roost.x, _level.height_at(roost.x, roost.z + 9.0) + 0.5, roost.z + 9.0)
			_behind_cam.yaw = 0.0
			_behind_cam.snap()
		elif "," in args[go + 1]:  # Test hook: anywhere, by x,z, facing the dark forest.
			var spot := Vector3(float(args[go + 1].get_slice(",", 0)), 0, float(args[go + 1].get_slice(",", 1)))
			spot.y = _level.height_at(spot.x, spot.z)
			_stand_at(spot, _level.den - spot)
		else:
			_travel(int(args[go + 1]))


func _loading_screen() -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	var back := ColorRect.new()
	back.color = Color(0.07, 0.09, 0.10)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(back)
	_loading = Label.new()
	_loading.set_anchors_preset(Control.PRESET_FULL_RECT)
	_loading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_loading.add_theme_font_size_override("font_size", 18)
	_loading.add_theme_color_override("font_color", Color(0.80, 0.78, 0.66))
	layer.add_child(_loading)
	return layer


func _make_world() -> void:
	_setup_light()
	_sun.rotation_degrees = Vector3(-42, 38, 0)  # Afternoon light from behind the start.


func _start_spot() -> Vector3:
	return _rests[_rest] + Vector3(0, 0.4, 0)


## On the trail, a few steps short of the stone bridge into the forest.
func _before_bridge() -> Vector3:
	const SHORT := 9.0
	var rim: Vector3 = _level._over_gorge(_level.field_trail)[0]
	var spot := _level.field_trail[0]
	for p in _level.field_trail:
		if p.distance_to(rim) < SHORT:
			break
		spot = p
	return spot


func _start_facing() -> float:
	var over: PackedVector3Array = _level._over_gorge(_level.field_trail)
	var ahead := over[over.size() - 1] - _rests[0]  # Across the bridge, into the forest.
	return atan2(-ahead.x, -ahead.z)


func _set_up_camera() -> void:
	_behind_cam.environment = _make_environment(40.0, 2600.0, 0.22)
	_behind_cam.far = 4000.0
	_behind_cam.collides = true


func _add_goblins() -> void:
	if "--no-goblins" in OS.get_cmdline_user_args() or "--walk" in OS.get_cmdline_user_args():
		return
	for camp: Array in _level.camps:
		var band := MobBand.new()
		band.name = camp[1]
		band.members = camp[2]
		band.target = _hunter
		band.camps = [camp[0]] as Array[Vector3]
		band.posts = _level.camp_posts(camp)
		band.returns = false
		band.leash = 45.0
		band.wake_range = WAKE_RANGE
		band.lost = _level.is_lost
		add_child(band)
		_bands.append(band)
	_band = _bands[0]
	_add_bear()
	for at in _level.roosts():
		var colony := MobBand.new()
		colony.name = "Bats"
		for k in BATS:
			colony.members.append("bat")
		colony.target = _hunter
		colony.camps = [at] as Array[Vector3]
		colony.wake_range = BAT_WAKE_RANGE
		colony.lazy = true
		colony.set_awake(false)
		# They chase a good way through the trees, and more come if the hunter lingers.
		colony.leash = 40.0
		colony.respawn_delay = 25.0
		add_child(colony)
		_bands.append(colony)


## One bear, alone deep in the dark, far from any trail. It lets the hunter pass, watching, unless they come close.
func _add_bear() -> void:
	var den: Vector3 = _level.den
	var lair := MobBand.new()
	lair.name = "Bear"
	lair.members = ["bear"]
	lair.target = _hunter
	lair.camps = [den] as Array[Vector3]
	lair.returns = false
	lair.wake_range = 130.0
	lair.lost = _level.is_lost
	add_child(lair)
	_bands.append(lair)
	_bear = lair
	lair.mobs[0].haunt = Haunt.new(_level)


func _hint() -> String:
	return "WASD run   Space jump   Shift roll   " + _fighting_hint() + "   Wheel zoom   O outline   F7 resolution   1-9 travel   0 bear   F2 attack lab   F3 stats   Esc free mouse"


func _physics_process(delta: float) -> void:
	var at := _hunter.global_position
	for band in _bands:
		band.set_awake(band.distance_to(at) < band.wake_range)
	_tread_grass(at)
	if _bear and _bear.visible and not _bear.mobs.is_empty():
		var bear: CharacterBody3D = _bear.mobs[0]
		bear._model.gloom = _level.darkness_at(bear.global_position.x, bear.global_position.z)
	for i in range(_rest + 1, _rests.size()):
		if _rests[i].distance_to(at) < 14.0:
			_rest = i
	if _hunter.is_dead():
		return
	if _level.is_lost(at) or at.y < -80.0:
		_climb_back()
		return
	_footing_wait -= delta
	if _footing_wait <= 0.0 and _hunter.is_on_floor() and not _hunter.is_rolling() and _hunter.get_floor_normal().y > 0.8:
		_footing_wait = 0.4
		_footing.append(at)
		if _footing.size() > 5:
			_footing.pop_front()


## Everyone on foot near the hunter parts the tall grass, which closes again behind them.
func _tread_grass(at: Vector3) -> void:
	if Engine.get_physics_frames() % 2 != 0:
		return
	_level.grass.remember_around(at)
	_level.grass.press(at, HUNTER_TREAD, _hunter.velocity)
	for band in _bands:
		if not band.visible:
			continue
		for mob: CharacterBody3D in band.mobs:
			if mob.is_alive() and not mob.kind.flies and mob.global_position.distance_to(at) < 20.0:
				_level.grass.press(mob.global_position, maxf(mob.kind.radius, mob.kind.girth), mob.velocity)
				if mob.kind.height < 1.5:
					_level.grass.dip_around(mob)


## Fell somewhere with no way out: back to safe ground a couple of seconds ago, a bit battered.
func _climb_back() -> void:
	var spot: Vector3 = _footing[0] if not _footing.is_empty() else _start_spot()
	_footing = [spot]
	_hunter.return_to(spot + Vector3(0, 0.2, 0), FALL_COST)
	_behind_cam.snap()


func _on_hunter_defeated() -> void:
	_hud.show_death()
	await get_tree().create_timer(3.2).timeout
	_footing.clear()
	_hunter.revive(_start_spot())
	_behind_cam.snap()
	_light.update()
	for band in _bands:
		band.go_home()
	_hud.hide_death()


## Onto the west trail, where the first light in the dark shows off to one side.
func _visit_bear() -> void:
	# On the west trail, looking off it at the first pool of light.
	var lit: Vector3 = _level.pools[0][0]
	var near := _level.west_trail[0]
	for p in _level.west_trail:
		if p.distance_to(lit) < near.distance_to(lit):
			near = p
	_stand_at(near, lit - near)


## Places to jump to: keys 1 to 9.
func _travel(k: int) -> void:
	var l := _level
	var spots: Array = [
		[l.field_trail, 0.01], [l.field_trail, 0.60], [l.field_trail, 0.97], [l.climb, 0.01], [l.climb, 0.36],
		[l.east_trail, 0.94], [l.warren, 0.27], [l.secret_trail, 0.74], [l.climb, 0.98]]
	var line: PackedVector3Array = spots[k - 1][0]
	var i := int(spots[k - 1][1] * (line.size() - 1))
	var ahead := line[mini(i + 4, line.size() - 1)] - line[i]
	_stand_at(line[i], ahead)


func _stand_at(spot: Vector3, ahead: Vector3) -> void:
	_footing.clear()
	_hunter.velocity = Vector3.ZERO
	_hunter.global_position = spot + Vector3(0, 0.5, 0)
	_hunter.rotation.y = atan2(-ahead.x, -ahead.z)
	_hunter.reset_physics_interpolation()
	_behind_cam.yaw = _hunter.rotation.y
	_behind_cam.snap()
	_light.update()


func _tour(folder: String) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	DirAccess.make_dir_recursive_absolute(folder)
	var view := get_viewport().get_viewport_rid()
	# Only some of them: --places "1,4,7". Fights are 10, 11, 14 and 16, the opening view 0, the dark forest 20 and 21.
	var args := OS.get_cmdline_user_args()
	var only := args.find("--places")
	var places := range(0, 22) if only < 0 else Array(args[only + 1].split(",")).map(func(t: String) -> int: return int(t))
	for k in range(1, 10):
		if k not in places:
			continue
		_travel(k)
		_hunter.health = 100
		_hunter.test_input = Vector2(0.0, 1.0)
		for i in 70:
			await get_tree().physics_frame
		_hunter.test_input = Vector2.ZERO
		_light.update()
		var gpu := 0.0
		var cpu := 0.0
		for i in 40:
			await RenderingServer.frame_post_draw
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(view) / 40.0
			cpu += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0 / 40.0
		get_viewport().get_texture().get_image().save_png("%s/%d.png" % [folder, k])
		print("place %d: gpu %.1f ms, physics %.1f ms, %d fps, at %s" % [k, gpu, cpu, Engine.get_frames_per_second(), _hunter.global_position.round()])
	# Then the opening view, and a few bands closing in.
	_rest = 0
	_hunter.revive(_start_spot())
	_behind_cam.yaw = _start_facing()
	_behind_cam.snap()
	_light.update()
	for i in 40:
		await get_tree().physics_frame
	if 0 in places:
		get_viewport().get_texture().get_image().save_png(folder + "/start.png")
	if 20 in places:
		_visit_bear()
		for i in 60:
			await get_tree().physics_frame
		get_viewport().get_texture().get_image().save_png(folder + "/bear.png")
	if 21 in places:  # In the light the bear watches from the dark.
		_stand_at(_level.den_view, _level.den - _level.den_view)
		for i in 60:
			await get_tree().physics_frame
		get_viewport().get_texture().get_image().save_png(folder + "/den.png")
	for k: int in [0, 1, 4, 6]:
		if k + 10 not in places:
			continue
		var camp: Vector3 = _bands[k].camps[0]
		var from: Vector3 = _bands[k].posts[0]
		for line: PackedVector3Array in [_level.field_trail, _level.climb, _level.warren]:
			for p in line:
				if p.distance_to(camp) < 11.0 and p.distance_to(camp) > 7.0:
					from = p
		_hunter.revive(from + Vector3(0, 0.4, 0))
		_bands[k].alert_all()
		_behind_cam.yaw = atan2(from.x - camp.x, from.z - camp.z)
		_behind_cam.snap()
		_light.update()
		for i in 130:
			await get_tree().physics_frame
		get_viewport().get_texture().get_image().save_png("%s/fight%d.png" % [folder, k])
	get_tree().quit()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode >= KEY_1 and event.keycode <= KEY_9:
			if not _hunter.is_dead():
				_travel(event.keycode - KEY_0)
			return
		if event.keycode == KEY_0:
			if _bear and not _hunter.is_dead():
				_visit_bear()
			return
		if event.keycode == KEY_C:
			return  # The overhead view only shows treetops here.
	super(event)
