extends Node3D
## The practice arena, used by the Attack Lab and for quick tests. It also holds everything the
## full level (scripts/level/hunt.gd) shares: characters, camera, lighting and post-processing.
## WASD / left stick to run, Space / A to jump, Shift / B to dodge roll,
## mouse / right stick to look around, F to pick up a weapon, I for the inventory, F5 to change weapon, C to switch cameras, O for outlines,
## the mouse wheel to move the camera in and out.
## Esc frees the mouse (click to recapture); Esc again quits.
## Run with `-- --screenshot <path.png>` to save a frame and quit (add `--overhead` for that view).

const Art = preload("res://scripts/core/art.gd")
const Look = preload("res://scripts/core/look.gd")
const Outline = preload("res://scripts/core/outline.gd")
const ArenaScript = preload("res://scripts/arena/ruin_arena.gd")
const Items = preload("res://scripts/items/items.gd")
const Pickup = preload("res://scripts/items/pickup.gd")
const Inventory = preload("res://scripts/core/inventory.gd")
const SpellHud = preload("res://scripts/core/spell_hud.gd")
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
const WEATHER := "overcast"
const WEATHERS := {
	# The light and colors of the concept art, on a dry day.
	"overcast": {
		"sky_top": Color(0.27, 0.33, 0.42), "horizon": Color(0.49, 0.56, 0.63), "sky_curve": 0.35, "clouds": 1.0,
		"ambient": Color(0.56, 0.64, 0.76), "ambient_energy": 0.36,
		"sun": Color(0.98, 0.95, 0.88), "sun_energy": 0.80,
		"fog": 0.88, "fog_curve": 2.6, "fog_height_density": 0.0, "rain": false,
	},
	"clear": {
		"sky_top": Color(0.13, 0.36, 0.72), "horizon": Color(0.58, 0.74, 0.88), "sky_curve": 0.22,
		"ambient": Color(0.62, 0.72, 0.88), "ambient_energy": 0.38,
		"sun": Color(1.0, 0.94, 0.82), "sun_energy": 0.95,
		"fog": 0.5, "fog_curve": 3.0, "fog_height_density": 0.0, "rain": false,
	},
	"rain": {
		"sky_top": Color(0.17, 0.21, 0.29), "horizon": Color(0.36, 0.42, 0.50), "sky_curve": 0.12,
		"ambient": Color(0.50, 0.56, 0.66), "ambient_energy": 0.35,
		"sun": Color(0.78, 0.82, 0.95), "sun_energy": 0.75,
		"fog": 0.92, "fog_curve": 1.0, "fog_height_density": 0.04, "rain": true,
	},
}
const HUNTER_START := Vector3(-13.5, 0.6, 11.5)
## Open ground around the dragon where goblin bands gather.
const GOBLIN_CAMPS: Array[Vector3] = [Vector3(-5.5, 0.0, 7.0), Vector3(-9.0, 0.0, -9.0), Vector3(2.0, 0.0, 15.0)]

## How close an item has to be to pick it up.
const PICKUP_REACH := 1.8

## How many rows of pixels the picture is made of.
## F7 goes through them: 540 is what the first look had.
const PIXEL_ROWS: Array[int] = [240, 270, 360, 540]
## How far the mouse wheel takes the camera.
const NEAREST := 6.0
const FURTHEST := 22.0

static var _rows := 360  # Each one exactly 3 x 3 screen pixels at 1080p.
static var _sized := false
static var _inked := "--outline" in OS.get_cmdline_user_args()  # Hairlines around things.
static var _been_here := false  # Some scene has been played already.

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
var _outline: Outline
var _grade: ShaderMaterial
var _full := Vector2.ZERO
var _zoom_to := 0.0  # Where the camera is moving in or out to.
var _skill_ready := {}  # Physics frame at which each skill can be used again.
var inventory: Control
var _prompt: Label


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--screenshot")
	if i >= 0 and i + 1 < args.size():
		_screenshot_path = args[i + 1]
		# Test renders shouldn't steal focus from whatever the user is doing.
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)

	AudioServer.set_bus_mute(0, not DisplayServer.window_is_focused())
	_size_window()
	Look.apply()
	var ri := OS.get_cmdline_user_args().find("--rows")
	if ri >= 0 and not _been_here:
		_rows = int(OS.get_cmdline_user_args()[ri + 1])
	_make_world()

	# Test hook: --weapon sword|whirl_sword|staff|frost_staff|none
	var wi := args.find("--weapon")
	if wi >= 0 and wi + 1 < args.size():
		Items.worn.main_hand = args[wi + 1] if args[wi + 1] in Items.ITEMS else ""
	_been_here = true
	var hunter: CharacterBody3D = Items.make_hunter()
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
	_zoom_to = _behind_cam.distance
	_add_outline_pass(_behind_cam)

	var focus := Marker3D.new()
	focus.position = Vector3(0, 1.2, 0)
	hunter.add_child(focus)
	_overhead_cam = PixelCamera.new()
	_overhead_cam.size = 16.0
	_overhead_cam.target = focus
	_overhead_cam.environment = _make_environment(56.0, 84.0, 1.4)
	add_child(_overhead_cam)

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
		_take_mouse()


## Only once the game is in front: started in the background, it leaves the mouse to whatever
## the player is doing in the meantime.
func _take_mouse() -> void:
	_wants_mouse = not DisplayServer.window_is_focused()
	if not _wants_mouse:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _notification(what: int) -> void:
	# Silent while another window is in front.
	if what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		AudioServer.set_bus_mute(0, what == NOTIFICATION_APPLICATION_FOCUS_OUT)
	if what == NOTIFICATION_APPLICATION_FOCUS_IN and _wants_mouse:
		_wants_mouse = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


var _wants_mouse := false
var _hint_label: Label


func _make_world() -> void:
	_setup_light()
	add_child(ArenaScript.new())


func _start_spot() -> Vector3:
	return HUNTER_START


func _start_facing() -> float:
	return deg_to_rad(-54.0)  # Toward the dragon.


func _set_up_camera() -> void:
	_behind_cam.environment = _make_environment(8.0, 150.0, 0.55)


func _add_goblins() -> void:
	_band = MobBand.new()
	_band.camps = GOBLIN_CAMPS
	_band.target = _hunter
	add_child(_band)


func _hint() -> String:
	return "WASD run   Space jump   Shift roll   " + _fighting_hint() + "   Mouse look   Wheel zoom   O outline   F2 attack lab   F4 testing ground   F3 stats   Esc free mouse"


static func _pick_weather() -> Dictionary:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--weather")
	var id: String = args[i + 1] if i >= 0 and i + 1 < args.size() else WEATHER
	return WEATHERS.get(id, WEATHERS[WEATHER])


func _make_environment(fog_begin: float, fog_end: float, fog_curve: float) -> Environment:
	var env := Environment.new()
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/sky.gdshader")
	sky_mat.set_shader_parameter("top", _weather.sky_top)
	sky_mat.set_shader_parameter("horizon", _weather.horizon)
	sky_mat.set_shader_parameter("curve", _weather.sky_curve)
	sky_mat.set_shader_parameter("clouds", _weather.get("clouds", 0.0))
	sky_mat.set_shader_parameter("strokes", Art.brush())
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.fog_sky_affect = 0.35
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = _weather.ambient
	env.ambient_light_energy = _weather.ambient_energy
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = _weather.horizon
	env.fog_density = _weather.fog
	env.fog_depth_begin = fog_begin
	env.fog_depth_end = fog_end
	env.fog_depth_curve = fog_curve * _weather.fog_curve
	env.fog_height = 0.5
	env.fog_height_density = _weather.fog_height_density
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


## A window of 1920 x 1080 real pixels. On a Mac with a sharper screen beside it, a plain monitor would
## otherwise show it at half that: sizes are counted in the sharpest screen's pixels.
func _size_window() -> void:
	if _sized or OS.get_name() != "macOS" or DisplayServer.get_name() == "headless":
		return
	_sized = true
	var window := get_window()
	if window.mode != Window.MODE_WINDOWED:
		return
	var share := DisplayServer.screen_get_max_scale() / DisplayServer.screen_get_scale(window.current_screen)
	var size := Vector2i(Vector2(1920, 1080) * share)
	if window.size != size:
		window.size = size
		window.move_to_center()


func _add_outline_pass(cam: Camera3D) -> void:
	_outline = Outline.new()
	_outline.enabled = _inked
	_outline.near = cam.near
	_outline.far = cam.far
	cam.compositor = Compositor.new()
	cam.compositor.compositor_effects = [_outline] as Array[CompositorEffect]


func _toggle_outline() -> void:
	_inked = not _inked
	_outline.enabled = _inked
	_show_outline()


func _show_outline() -> void:
	var ready := _outline.found.texture_rd_rid.is_valid()
	if ready:
		_grade.set_shader_parameter("found", _outline.found)
	elif _inked:
		get_tree().process_frame.connect(_show_outline, CONNECT_ONE_SHOT)  # Not found yet.
	_grade.set_shader_parameter("inked", _inked and ready and _behind_cam.current)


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
	m.shader = load("res://shaders/finish.gdshader")
	m.set_shader_parameter("inked", false)  # Until the first are found.
	rect.material = m
	layer.add_child(rect)
	_grade = m
	get_viewport().size_changed.connect(_set_pixels)
	_set_pixels()
	_show_outline()


## Draw the world at a low resolution, whatever the window's size. Text and bars are drawn over it
## at full sharpness.
func _set_pixels() -> void:
	var view := get_viewport()
	var full := Vector2(DisplayServer.window_get_size())  # The texture reports double on some screens.
	if full.y < 1.0:
		return
	_full = full
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_NEAREST
	view.scaling_3d_scale = minf((_rows + 0.05) / full.y, 1.0)  # A hair over, or it rounds down a row.
	_grade.set_shader_parameter("rows", Vector2(floorf(full.x * view.scaling_3d_scale), minf(_rows, full.y)))


## Put something in a slot, or "" to empty it. What was there is returned, for the caller to place.
func equip(slot: String, id: String) -> String:
	var before: String = Items.worn[slot]
	Items.worn[slot] = id
	if slot == "main_hand" and before != id:
		_change_fighting()
	return before


## Each weapon fights with its own script, so the hunter is rebuilt around the new one on the spot.
## Whoever was watching the old one (cameras, monsters, bars) watches the new one instead.
func _change_fighting() -> void:
	var old := _hunter
	var new: CharacterBody3D = Items.make_hunter()
	new.transform = old.transform
	add_child(new)
	new.velocity = old.velocity
	new.cannot_die = old.cannot_die
	new.health = maxi(ceili(float(old.health) / old.max_health * new.max_health), 1)
	new.stamina = old.stamina
	new.poise = old.poise / old.max_poise * new.max_poise
	# Putting a weapon down and taking it up again doesn't bring its skill back any sooner.
	_skill_ready[old.skill] = Engine.get_physics_frames() + roundi(old.skill_wait * Engine.physics_ticks_per_second)
	new.skill_wait = maxf(float(_skill_ready.get(new.skill, 0) - Engine.get_physics_frames()) / Engine.physics_ticks_per_second, 0.0)
	new.defeated.connect(_on_hunter_defeated)
	for node: Node in [self] + find_children("*", "", true, false):
		for link: String in ["target", "hunter", "_hunter"]:
			if link in node and node.get(link) == old:
				node.set(link, new)
	_overhead_cam.target.reparent(new, false)
	old.queue_free()
	# Find the ground and settle into the stance at once, even with the game standing still.
	new.move_and_slide()
	for i in 20:
		new._process(1.0 / 30.0)
	new.reset_physics_interpolation()
	_hint_label.text = _hint()


## Not in the middle of something.
func can_change_gear() -> bool:
	return not (_hunter.is_dead() or _hunter.is_attacking() or _hunter.is_rolling())


## Lay an item on the ground.
func drop(id: String, at: Vector3, yaw := 0.0) -> Node3D:
	var item := Pickup.new()
	item.id = id
	var below := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 1.0, 0), at - Vector3(0, 6.0, 0), 1))
	item.position = below.position if below else at
	item.rotation.y = yaw
	add_child(item)
	return item


## Lay an item down in front of the hunter.
func drop_ahead(id: String) -> void:
	var ahead: Vector3 = -_hunter.global_basis.z
	var from := _hunter.global_position + Vector3(0, 0.8, 0)
	var wall := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + ahead * 1.5, 1))
	drop(id, _hunter.global_position + ahead * (0.0 if wall else 1.1), _hunter.rotation.y + 0.6)


## The closest item within reach, or null.
func pickup_near() -> Node3D:
	var best: Node3D = null
	for item: Node3D in get_tree().get_nodes_in_group("pickups"):
		var gap := item.global_position.distance_to(_hunter.global_position)
		if gap < PICKUP_REACH and not item.is_queued_for_deletion() and (best == null or gap < best.global_position.distance_to(_hunter.global_position)):
			best = item
	return best


## Wear an item off the ground. What it replaces goes in the bag, or on the ground if that is full.
func pick_up(item: Node3D) -> void:
	if item == null or not can_change_gear():
		return
	var before := equip(Items.ITEMS[item.id].slot, item.id)
	if before != "" and not Items.stow(before):
		drop(before, item.global_position, item.rotation.y)
	item.remove_from_group("pickups")
	item.queue_free()


## A quick change without looking for one, for testing.
func next_weapon() -> void:
	if not can_change_gear():
		return
	var all := Items.in_slot("main_hand")
	var id: String = all[(all.find(Items.worn.main_hand) + 1) % all.size()]
	for item: Node3D in get_tree().get_nodes_in_group("pickups"):
		if item.id == id:
			pick_up(item)
			return
	Items.bag.assign(Items.bag.filter(func(e: Dictionary) -> bool: return e.id != id))
	var before := equip("main_hand", id)
	if before != "" and not Items.stow(before):
		drop_ahead(before)


## The part of the controls hint that depends on the weapon in hand.
func _fighting_hint() -> String:
	var id: String = Items.worn.main_hand
	var text := "Unarmed"
	if id != "":
		var item: Dictionary = Items.ITEMS[id]
		text = Items.TYPES[item.type].hint
		if item.skill != "":
			text += "   Right-click " + Items.SKILLS[item.skill].name.to_lower()
	return text + "   F pick up   I inventory"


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
	var spells := SpellHud.new()
	spells.hunter = _hunter
	layer.add_child(spells)
	_prompt = Label.new()
	_prompt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_prompt.offset_top = 450.0  # Under the hunter's feet.
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt.add_theme_font_size_override("font_size", 13)
	_prompt.add_theme_color_override("font_color", Color(1, 0.95, 0.75))
	_prompt.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.07, 0.85))
	_prompt.add_theme_constant_override("outline_size", 5)
	layer.add_child(_prompt)
	var over := CanvasLayer.new()
	over.layer = 4
	over.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(over)
	inventory = Inventory.new()
	inventory.game = self
	inventory.hunter = _hunter
	over.add_child(inventory)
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
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_to = maxf(_zoom_to / 1.08, NEAREST)
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_to = minf(_zoom_to * 1.08, FURTHEST)
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F7:
		_rows = PIXEL_ROWS[(PIXEL_ROWS.find(_rows) + 1) % PIXEL_ROWS.size()]
		_set_pixels()
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_O:
		_toggle_outline()
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F5:
		next_weapon()
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F:
		pick_up(pickup_near())
	if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_DPAD_UP:
		pick_up(pickup_near())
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
		_show_outline()  # They are only found for the first.


func _process(delta: float) -> void:
	if Vector2(DisplayServer.window_get_size()) != _full:
		_set_pixels()  # It can change a moment after the window opens.
	_behind_cam.distance = lerpf(_behind_cam.distance, _zoom_to, 1.0 - exp(-9.0 * delta))
	Look.watch(_hunter.get_global_transform_interpolated().origin, _behind_cam.global_position)
	var item := pickup_near() if not _hunter.is_dead() else null
	_prompt.text = ""
	if item:
		_prompt.text = "F   pick up %s" % Items.ITEMS[item.id].name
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
	if "--test-skill" in uargs and _frames == 40:
		_hunter.request_skill()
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
