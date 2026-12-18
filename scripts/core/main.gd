extends Node3D
## The practice arena, used by the Attack Lab and for quick tests. It also holds everything the
## full level (scripts/level/hunt.gd) shares: characters, camera, lighting and post-processing.
## WASD / left stick to run, Space / A to jump, Shift / B to dodge roll,
## mouse / right stick to look around, C to switch cameras, H to toggle the white edge lines.
## Esc frees the mouse (click to recapture); Esc again quits.
## Run with `-- --screenshot <path.png>` to save a frame and quit (add `--overhead` for that view).

const ArenaScript = preload("res://scripts/arena/ruin_arena.gd")
const HunterScript = preload("res://scripts/hunter/placeholder_hunter.gd")
const MonsterScript = preload("res://scripts/monster/placeholder_monster.gd")
const MobBand = preload("res://scripts/enemies/mob_band.gd")
const PixelCamera = preload("res://scripts/core/pixel_camera.gd")
const FollowCamera = preload("res://scripts/core/follow_camera.gd")
const Hud = preload("res://scripts/core/hud.gd")
const DamageNumbers = preload("res://scripts/core/damage_numbers.gd")
const TestBot = preload("res://scripts/core/test_bot.gd")
const PerfOverlay = preload("res://scripts/core/perf_overlay.gd")

## The dragon is put away for now; set to true (or run with `-- --dragon`) to bring it back.
const SHOW_DRAGON := false
## Which of WEATHERS the scene uses. Try another with `-- --weather rain`.
const WEATHER := "clear"
const WEATHERS := {
	"clear": {
		"sky_top": Color(0.13, 0.36, 0.72), "horizon": Color(0.58, 0.74, 0.88), "sky_curve": 0.22,
		"ambient": Color(0.62, 0.72, 0.88), "ambient_energy": 0.38,
		"sun": Color(1.0, 0.94, 0.82), "sun_energy": 0.95,
		"fog": 0.5, "fog_curve": 3.0, "fog_height_density": 0.0, "rain": false,
		"grade": {"saturation": 1.2, "grade": 0.1, "vignette": 0.2},
	},
	"rain": {
		"sky_top": Color(0.17, 0.21, 0.29), "horizon": Color(0.36, 0.42, 0.50), "sky_curve": 0.12,
		"ambient": Color(0.50, 0.56, 0.66), "ambient_energy": 0.35,
		"sun": Color(0.78, 0.82, 0.95), "sun_energy": 0.75,
		"fog": 0.92, "fog_curve": 1.0, "fog_height_density": 0.04, "rain": true,
		"grade": {},
	},
}
const HUNTER_START := Vector3(-13.5, 0.6, 11.5)
## Open ground around the dragon where goblin bands gather.
const GOBLIN_CAMPS: Array[Vector3] = [Vector3(-5.5, 0.0, 7.0), Vector3(-9.0, 0.0, -9.0), Vector3(2.0, 0.0, 15.0)]

var _screenshot_path := ""
var _frames := 0
var _weather: Dictionary = _pick_weather()
var _screenshot_frame := 90
var _hunter: CharacterBody3D
var _band: Node3D
var _sun: DirectionalLight3D
var _hud: Control
var _behind_cam: Camera3D
var _overhead_cam: Camera3D
var _outline_materials: Array[ShaderMaterial] = []
var _highlights := false


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--screenshot")
	if i >= 0 and i + 1 < args.size():
		_screenshot_path = args[i + 1]
		# Test renders shouldn't steal focus from whatever the user is doing.
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)

	_make_world()

	var hunter: CharacterBody3D = HunterScript.new()
	hunter.position = _start_spot()
	if "--test-walk" in args:
		hunter.test_input = Vector2(0.0, 1.0)
	if "--test-path" in args:
		# Start on the grass and walk east across the tile edges toward the center.
		hunter.position = Vector3(-14.0, 1.0, 1.5)
		hunter.test_dir = Vector3.RIGHT
		hunter.rotation.y = deg_to_rad(-90.0)
	var fi := args.find("--frames")
	if fi >= 0 and fi + 1 < args.size():
		_screenshot_frame = int(args[fi + 1])
	_hunter = hunter
	hunter.rotation.y = _start_facing()
	add_child(hunter)

	if SHOW_DRAGON or "--dragon" in args:
		var monster: Node3D = MonsterScript.new()
		monster.position = Vector3(4.5, 0.0, -1.5)
		monster.rotation.y = deg_to_rad(120.0)
		add_child(monster)

	_add_goblins()
	hunter.defeated.connect(_on_hunter_defeated)

	# Behind-the-hunter camera (default) and the fixed overhead camera.
	_behind_cam = FollowCamera.new()
	_behind_cam.target = hunter
	_set_up_camera()
	add_child(_behind_cam)
	# Test hook: orbit the camera (degrees) to see the hunter from the side or front.
	var ci := args.find("--cam-yaw")
	if ci >= 0 and ci + 1 < args.size():
		_behind_cam.yaw += deg_to_rad(float(args[ci + 1]))
	var cp := args.find("--cam-pitch")
	if cp >= 0 and cp + 1 < args.size():
		_behind_cam.pitch = deg_to_rad(float(args[cp + 1]))
	var cd := args.find("--cam-dist")
	if cd >= 0 and cd + 1 < args.size():
		_behind_cam.distance = float(args[cd + 1])
	_add_outline_pass(_behind_cam)

	var focus := Marker3D.new()
	focus.position = Vector3(0, 1.2, 0)
	hunter.add_child(focus)
	_overhead_cam = PixelCamera.new()
	_overhead_cam.size = 16.0
	_overhead_cam.target = focus
	_overhead_cam.environment = _make_environment(56.0, 84.0, 1.4)
	add_child(_overhead_cam)
	_add_outline_pass(_overhead_cam, 0.0)  # Orthographic: depth doesn't grow with distance.

	if "--no-highlights" in args:
		_set_highlights(false)

	if "--overhead" in args:
		_overhead_cam.current = true
	else:
		_behind_cam.current = true

	if _weather.rain:
		_add_rain()
	_add_grade_pass()
	_add_controls_hint()
	# Test hook: --bot mash|careful plays the hunter automatically and prints the results.
	var bi := args.find("--bot")
	if bi >= 0 and bi + 1 < args.size():
		var bot := TestBot.new()
		bot.style = args[bi + 1]
		bot.hunter = hunter
		bot.band = _band
		add_child(bot)
	# Mouse look: capture the cursor, except in automated screenshot runs.
	if _screenshot_path == "":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


var _hint_label: Label


func _make_world() -> void:
	_setup_light()
	add_child(ArenaScript.new())


func _start_spot() -> Vector3:
	return HUNTER_START


func _start_facing() -> float:
	return deg_to_rad(-54.0)  # Toward the dragon.


func _set_up_camera() -> void:
	_behind_cam.pitch_deg = -6.0  # Start a little level, so the dragon's head is in view.
	_behind_cam.environment = _make_environment(8.0, 150.0, 0.55)


func _add_goblins() -> void:
	_band = MobBand.new()
	_band.camps = GOBLIN_CAMPS
	_band.target = _hunter
	add_child(_band)


func _hint() -> String:
	return "WASD run   Space jump   Shift roll   Click attack   Mouse look   C camera   F2 attack lab   F4 testing ground   F3 stats   Esc free mouse"


static func _pick_weather() -> Dictionary:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--weather")
	var id: String = args[i + 1] if i >= 0 and i + 1 < args.size() else WEATHER
	return WEATHERS.get(id, WEATHERS[WEATHER])


func _make_environment(fog_begin: float, fog_end: float, fog_curve: float) -> Environment:
	var env := Environment.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = _weather.sky_top
	sky_mat.sky_horizon_color = _weather.horizon
	sky_mat.sky_curve = _weather.sky_curve
	sky_mat.ground_horizon_color = _weather.horizon
	sky_mat.ground_bottom_color = _weather.horizon
	sky_mat.sun_angle_max = 0.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.fog_sky_affect = 0.35
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = _weather.ambient
	env.ambient_light_energy = _weather.ambient_energy
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = _weather.horizon
	env.fog_density = _weather.fog
	env.fog_depth_begin = fog_begin
	env.fog_depth_end = fog_end
	env.fog_depth_curve = fog_curve * _weather.fog_curve
	env.fog_height = 0.5
	env.fog_height_density = _weather.fog_height_density
	env.ssao_enabled = true
	env.ssao_radius = 1.5
	env.ssao_intensity = 1.6
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.05
	return env


func _setup_light() -> void:
	var sun := DirectionalLight3D.new()
	_sun = sun
	sun.light_color = _weather.sun
	sun.light_energy = _weather.sun_energy
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 150.0
	sun.rotation_degrees = Vector3(-50, -130, 0)
	add_child(sun)


func _add_outline_pass(cam: Camera3D, depth_scale := 0.05) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/pixel_outline.gdshader")
	m.set_shader_parameter("depth_scale", depth_scale)
	_outline_materials.append(m)
	if depth_scale == 0.0:
		# Orthographic: every point is ~60 units from the camera, so no distance fade.
		m.set_shader_parameter("fade_start", 1000.0)
		m.set_shader_parameter("fade_end", 2000.0)
	m.render_priority = -100  # Draw before rain and other transparent effects.
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	mi.material_override = m
	mi.extra_cull_margin = 16384.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(0, 0, -1)
	cam.add_child(mi)


func _add_rain() -> void:
	var p := GPUParticles3D.new()
	p.amount = 2200
	p.lifetime = 1.0
	p.preprocess = 2.0
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(32, 0.5, 32)
	pm.direction = Vector3(0.12, -1, 0.05)
	pm.spread = 2.0
	pm.initial_velocity_min = 22.0
	pm.initial_velocity_max = 26.0
	p.process_material = pm
	var drop := BoxMesh.new()
	drop.size = Vector3(0.045, 0.6, 0.045)
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.albedo_color = Color(0.78, 0.85, 0.95, 0.2)
	drop.material = dm
	p.draw_pass_1 = drop
	p.position = Vector3(0, 22, -2)
	p.visibility_aabb = AABB(Vector3(-45, -45, -45), Vector3(90, 60, 90))
	add_child(p)


func _add_grade_pass() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/pixel_grade.gdshader")
	for k in _weather.grade:
		m.set_shader_parameter(k, _weather.grade[k])
	rect.material = m
	layer.add_child(rect)


func _set_highlights(on: bool) -> void:
	_highlights = on
	for m in _outline_materials:
		m.set_shader_parameter("highlights", on)


func _add_controls_hint() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 2  # Above the color grade, so the text stays readable.
	add_child(layer)
	var label := Label.new()
	label.text = _hint()
	_hint_label = label
	label.position = Vector2(8, 6)
	label.add_theme_font_size_override("font_size", 10)
	label.add_theme_color_override("font_color", Color(0.85, 0.87, 0.9, 0.75))
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	layer.add_child(label)
	_hud = Hud.new()
	_hud.hunter = _hunter
	layer.add_child(DamageNumbers.new())
	layer.add_child(_hud)
	add_child(PerfOverlay.new())


## Slain: let it sink in, then everyone goes back to where they started.
func _on_hunter_defeated() -> void:
	_hud.show_death()
	await get_tree().create_timer(3.2).timeout
	_hunter.revive(HUNTER_START)
	_band.gather(GOBLIN_CAMPS[0])
	_hud.hide_death()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			get_tree().quit()
	if event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_H:
		_set_highlights(not _highlights)
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F2:
		get_tree().change_scene_to_file("res://scenes/attack_lab.tscn")
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F4:
		get_tree().change_scene_to_file("res://scenes/testing_ground.tscn")
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_C:
		if _behind_cam.current:
			_overhead_cam.current = true
		else:
			_behind_cam.current = true


func _process(_delta: float) -> void:
	if _screenshot_path == "":
		return
	_frames += 1
	if _frames % 6 == 0 and ("--trace" in OS.get_cmdline_user_args()):
		print("t=", _frames, " pos ", _hunter.global_position.snapped(Vector3.ONE * 0.01), " floor ", _hunter.is_on_floor(), " rolling ", _hunter.is_rolling(), " health ", _hunter.health, " goblins ", [] if _band == null else _band.mobs.map(func(g): return "%d:%d" % [g.state, g.health]))
	var uargs := OS.get_cmdline_user_args()
	if "--test-knockback" in uargs and _frames == 15:
		_hunter.revive(Vector3(9.0, 0.6, -4.0))  # Open ground, clear of the camera.
	if "--test-knockback" in uargs and _frames == 80:
		_hunter.take_hit(_hunter.global_position - _hunter.global_basis.z, 20, 10.0, 50.0)
	if "--test-death" in uargs and _frames == 40:
		_hunter.take_hit(_hunter.global_position - _hunter.global_basis.z, 999)
	if "--test-jump" in uargs and _frames == 40:
		_hunter.request_jump()
	if "--test-roll" in uargs and _frames == 40:
		_hunter.request_roll()
	# Press attack every 12 frames from frame 40: walks through the whole combo.
	if "--test-combo" in uargs and _frames >= 40 and _frames <= 76 and (_frames - 40) % 12 == 0:
		_hunter.request_attack()
	if "--test-runattack" in uargs and _frames == 60:
		_hunter.request_attack()
	if "--test-shift" in uargs and _frames == 40:
		# Simulate a real Shift key press through the input system.
		var key := InputEventKey.new()
		key.physical_keycode = KEY_SHIFT
		key.keycode = KEY_SHIFT
		key.pressed = true
		Input.parse_input_event(key)
	# Test hook: --shots "60,66,72" also saves name_f60.png and so on along the way.
	var si := uargs.find("--shots")
	if si >= 0 and si + 1 < uargs.size() and str(_frames) in uargs[si + 1].split(","):
		get_viewport().get_texture().get_image().save_png("%s_f%d.png" % [_screenshot_path.get_basename(), _frames])
	if _frames == _screenshot_frame:
		print("hunter at ", _hunter.global_position, " speed ", Vector2(_hunter.velocity.x, _hunter.velocity.z).length())
		_save_shot(_screenshot_path)
		# Test hook: --views "x,y,z,tx,ty,tz;..." also saves a shot from each free
		# camera position (looking at tx,ty,tz) as name_1.png, name_2.png, ...
		var vi := uargs.find("--views")
		if vi >= 0 and vi + 1 < uargs.size():
			_behind_cam.set_process(false)
			var shot := 1
			for view in uargs[vi + 1].split(";"):
				var v := view.split_floats(",")
				_behind_cam.look_at_from_position(Vector3(v[0], v[1], v[2]), Vector3(v[3], v[4], v[5]))
				for i in 3:
					await RenderingServer.frame_post_draw
				_save_shot("%s_%d.png" % [_screenshot_path.get_basename(), shot])
				shot += 1
		get_tree().quit()


## Save the current frame, plus a nearest-neighbor 2x copy.
func _save_shot(path: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(path)
	img.resize(img.get_width() * 2, img.get_height() * 2, Image.INTERPOLATE_NEAREST)
	img.save_png(path.get_basename() + "_2x.png")
