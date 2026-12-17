extends Node3D
## Mood-test scene: builds the arena, characters, camera, lighting, rain and post-processing.
## WASD / left stick to run, Space / A to jump, Shift / B to dodge roll,
## mouse / right stick to look around, C to switch cameras, H to toggle the white edge lines.
## Esc frees the mouse (click to recapture); Esc again quits.
## Run with `-- --screenshot <path.png>` to save a frame and quit (add `--overhead` for that view).

const ArenaScript = preload("res://scripts/arena/ruin_arena.gd")
const HunterScript = preload("res://scripts/hunter/placeholder_hunter.gd")
const MonsterScript = preload("res://scripts/monster/placeholder_monster.gd")
const PixelCamera = preload("res://scripts/core/pixel_camera.gd")
const FollowCamera = preload("res://scripts/core/follow_camera.gd")
const PerfOverlay = preload("res://scripts/core/perf_overlay.gd")

const SKY := Color(0.36, 0.42, 0.50)

var _screenshot_path := ""
var _frames := 0
var _screenshot_frame := 90
var _hunter: CharacterBody3D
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

	_setup_light()
	add_child(ArenaScript.new())

	var hunter: CharacterBody3D = HunterScript.new()
	hunter.position = Vector3(-3.0, 0.6, 4.0)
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
	hunter.rotation.y = deg_to_rad(-24.0)
	add_child(hunter)

	var monster: Node3D = MonsterScript.new()
	monster.position = Vector3(1.5, 0.0, -5.0)
	monster.rotation.y = deg_to_rad(143.0)
	add_child(monster)

	# Behind-the-hunter camera (default) and the fixed overhead camera.
	_behind_cam = FollowCamera.new()
	_behind_cam.target = hunter
	_behind_cam.environment = _make_environment(8.0, 150.0, 0.55)
	add_child(_behind_cam)
	# Test hook: orbit the camera (degrees) to see the hunter from the side or front.
	var ci := args.find("--cam-yaw")
	if ci >= 0 and ci + 1 < args.size():
		_behind_cam.yaw += deg_to_rad(float(args[ci + 1]))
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

	_add_rain()
	_add_grade_pass()
	_add_controls_hint()
	# Mouse look: capture the cursor, except in automated screenshot runs.
	if _screenshot_path == "":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _make_environment(fog_begin: float, fog_end: float, fog_curve: float) -> Environment:
	var env := Environment.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.17, 0.21, 0.29)
	sky_mat.sky_horizon_color = SKY
	sky_mat.sky_curve = 0.12
	sky_mat.ground_horizon_color = SKY
	sky_mat.ground_bottom_color = SKY
	sky_mat.sun_angle_max = 0.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.fog_sky_affect = 0.35
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.50, 0.56, 0.66)
	env.ambient_light_energy = 0.35
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = SKY
	env.fog_density = 0.92
	env.fog_depth_begin = fog_begin
	env.fog_depth_end = fog_end
	env.fog_depth_curve = fog_curve
	env.fog_height = 0.5
	env.fog_height_density = 0.04
	env.ssao_enabled = true
	env.ssao_radius = 1.5
	env.ssao_intensity = 1.6
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.05
	return env


func _setup_light() -> void:
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(0.78, 0.82, 0.95)
	sun.light_energy = 0.75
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
	label.text = "WASD run   Space jump   Shift roll   Click attack   Mouse look   C camera   F3 stats   Esc free mouse"
	label.position = Vector2(8, 6)
	label.add_theme_font_size_override("font_size", 10)
	label.add_theme_color_override("font_color", Color(0.85, 0.87, 0.9, 0.75))
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	layer.add_child(label)
	add_child(PerfOverlay.new())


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
		print("t=", _frames, " pos ", _hunter.global_position.snapped(Vector3.ONE * 0.01), " floor ", _hunter.is_on_floor(), " rolling ", _hunter.is_rolling())
	var uargs := OS.get_cmdline_user_args()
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
	if _frames == _screenshot_frame:
		print("hunter at ", _hunter.global_position, " speed ", Vector2(_hunter.velocity.x, _hunter.velocity.z).length())
		var img := get_viewport().get_texture().get_image()
		img.save_png(_screenshot_path)
		var big := img.duplicate()
		big.resize(img.get_width() * 2, img.get_height() * 2, Image.INTERPOLATE_NEAREST)
		big.save_png(_screenshot_path.get_basename() + "_2x.png")
		get_tree().quit()
