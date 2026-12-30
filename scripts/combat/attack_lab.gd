extends "res://scripts/core/main.gd"
## Attack Lab: watch, scrub and adjust one monster attack at a time, then jump into the
## testing ground to fight exactly that attack. Open with F2 in the game, or directly with
##   godot --path . res://scenes/attack_lab.tscn
## Edits to data/mob_attacks.json made elsewhere show up here immediately.
## Shares the game's lighting and pixel look by extending the main scene's script.

const Species = preload("res://scripts/enemies/species.gd")
const TestingGround = preload("res://scripts/core/testing_ground.gd")
const HitZone = preload("res://scripts/combat/hit_zone.gd")
const Troll = preload("res://scripts/enemies/troll_model.gd")
const Library = preload("res://scripts/combat/attack_library.gd")
const Timeline = preload("res://scripts/combat/timeline.gd")

const SPEEDS := [1.0, 0.5, 0.25, 0.1]
## Frames to hold on the last pose before looping.
const LOOP_PAUSE := 25.0
const POSE_RANGES := {
	"sx": [-90, 230, "weapon arm lift"], "sy": [-120, 120, "weapon arm swing"], "sz": [-20, 120, "weapon arm out"],
	"el": [0, 140, "weapon elbow"], "wx": [-90, 120, "weapon wrist"],
	"lx": [-90, 230, "free arm lift"], "ly": [-120, 120, "free arm swing"], "lz": [-120, 20, "free arm out"],
	"lel": [0, 140, "free elbow"],
	"lean": [-80, 60, "body lean (- forward)"], "twist": [-180, 180, "body turn (+ left)"], "squash": [0.6, 1.3, "crouch / stretch"],
	"legl": [-70, 70, "left leg"], "legr": [-70, 70, "right leg"], "gape": [0.1, 2.0, "mouth open"], "stand": [0, 1.15, "bear: all fours / upright"], "run": [0, 1, "running legs"],
}

# Remembered when hopping to the game and back.
static var monster_id := "bear"
static var attack_id := "stomp"

var _move := {}
var _frame := 0.0
var _playing := true
var _speed := 1.0
var _key := 1
var _dirty := false
var _modified := 0
var _check := 0.0
var _distance := 1.4  # Where the target stands.

var _model: Node3D
var _target: Node3D
var _rock: Node3D  # A thrown rock in flight.
var _zone: ImmediateMesh
var _yaw := deg_to_rad(68.0)  # On the weapon side.
var _pitch := deg_to_rad(-12.0)
var _zoom := 4.2
var _timeline: Control
var _kind := {}
var _buttons := {}
var _sliders := {}
var _title: Label
var _status: Label
var _key_title: Label
var _refreshing := false
var _sheet := ""
var _post_hidden := false


func _ready() -> void:
	_size_window()
	Look.apply()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var args := OS.get_cmdline_user_args()
	var i := args.find("--attack")
	if i >= 0:
		monster_id = args[i + 1].get_slice("/", 0)
		attack_id = args[i + 1].get_slice("/", 1)
	i = args.find("--sheet")
	if i >= 0:
		_sheet = args[i + 1]
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	i = args.find("--view")
	if i >= 0:
		# From above, 12:00 is the way the monster faces; from the front, it faces us.
		_yaw = 0.0 if args[i + 1] == "top" else PI
		_pitch = deg_to_rad(-89.0 if args[i + 1] == "top" else -6.0)
		_post_hidden = args[i + 1] == "front"  # It would stand between us and the monster.
	_setup_light()
	_build_stage()
	_behind_cam = Camera3D.new()
	_behind_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_behind_cam.fov = 45.0
	_behind_cam.environment = _make_environment(14.0, 60.0, 0.8)
	add_child(_behind_cam)
	_add_outline_pass(_behind_cam)
	_behind_cam.current = true
	_add_grade_pass()
	_build_panels()
	Library.reload()
	_modified = FileAccess.get_modified_time(Library.PATH)
	_show(monster_id, attack_id)
	if _sheet != "":
		_make_sheets()


func _build_stage() -> void:
	Art.box(self, Vector3(60, 0.2, 60), Vector3(0, -0.1, 0), Color(0.40, 0.44, 0.42))
	# Distance rings, one per meter.
	var rings := ImmediateMesh.new()
	rings.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in range(1, 16):
		for k in 64:
			var a := Vector3(sin(TAU * k / 64.0), 0, cos(TAU * k / 64.0))
			var b := Vector3(sin(TAU * (k + 1) / 64.0), 0, cos(TAU * (k + 1) / 64.0))
			for p in [a * r, b * r, b * (r + 0.02), a * r, b * (r + 0.02), a * (r + 0.02)]:
				rings.surface_add_vertex(p + Vector3(0, 0.006, 0))
	rings.surface_end()
	add_child(HitZone.surface(rings, Color(0.75, 0.8, 0.8, 0.35)))
	_zone = ImmediateMesh.new()
	add_child(HitZone.surface(_zone))
	_rock = Node3D.new()
	add_child(_rock)
	Troll.boulder(_rock, 0.52)
	# A hunter-sized training post.
	_target = Node3D.new()
	add_child(_target)
	Art.cylinder(_target, 0.05, 0.05, 1.3, Vector3(0, 0.65, 0), Color(0.45, 0.31, 0.19))
	Art.capsule(_target, Vector3(0, 0.75, 0), Vector3(0, 1.0, 0), 0.11, Color(0.36, 0.44, 0.28))
	Art.sphere(_target, 0.14, Vector3(0, 1.42, 0), Color(0.36, 0.44, 0.28))
	Art.cylinder(_target, 0.3, 0.26, 0.05, Vector3(0, 0.025, 0), Color(0.30, 0.24, 0.18))


# --- Interface ---------------------------------------------------------------

func _label(parent: Node, text: String, font_size := 10, color := Color(0.85, 0.87, 0.9)) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l


func _panel(layer: Node, rect: Rect2) -> VBoxContainer:
	var back := ColorRect.new()
	back.color = Color(0.07, 0.08, 0.11, 0.85)
	back.position = rect.position
	back.size = rect.size
	layer.add_child(back)
	var box := VBoxContainer.new()
	box.position = Vector2(8, 5)
	box.size = rect.size - Vector2(16, 10)
	box.add_theme_constant_override("separation", 0)
	back.add_child(box)
	return box


func _build_panels() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	var list := _panel(layer, Rect2(0, 0, 168, 455))
	_label(list, "ATTACK LAB", 13, Color(1, 0.95, 0.6))
	for m in Library.data():
		# Click a monster to see its attacks.
		var title := Button.new()
		title.flat = true
		title.text = m
		title.alignment = HORIZONTAL_ALIGNMENT_LEFT
		title.focus_mode = Control.FOCUS_NONE
		title.add_theme_font_size_override("font_size", 11)
		title.add_theme_color_override("font_color", Color(0.6, 0.72, 0.8))
		title.pressed.connect(_show.bind(m, Library.data()[m].attacks.keys()[0]))
		for style in ["normal", "hover", "pressed"]:
			title.add_theme_stylebox_override(style, StyleBoxEmpty.new())
		list.add_child(title)
		for a in Library.data()[m].attacks:
			var b := Button.new()
			b.flat = true
			b.text = "  " + a
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.focus_mode = Control.FOCUS_NONE
			b.add_theme_font_size_override("font_size", 10)
			b.pressed.connect(_show.bind(m, a))
			for style in ["normal", "hover", "pressed"]:
				b.add_theme_stylebox_override(style, StyleBoxEmpty.new())
			list.add_child(b)
			_buttons[m + "/" + a] = b
	_label(list, "\nSpace  play / pause\nLeft Right  step a frame\nUp Down  change attack\n1 2 3 4  full, 1/2, 1/4, 1/10 speed\nDrag  turn,  wheel  zoom\nS  save     U  undo all\nEnter  FIGHT this attack\nT  testing ground\nG  full game", 9, Color(0.7, 0.72, 0.76))

	var side := _panel(layer, Rect2(734, 0, 226, 455))
	_label(side, "TIMING AND HIT", 10, Color(1, 0.95, 0.6))
	_slider(side, "windup", "wind-up frames", 10, 120, 1)
	_slider(side, "recovery", "recovery frames", 10, 120, 1)
	_slider(side, "damage", "damage", 1, 100, 1)
	_slider(side, "weight", "weapon weight", 5, 60, 1)
	_slider(side, "stagger", "stagger multiplier", 0.2, 3.0, 0.05)
	_slider(side, "reach", "reach (m)", 0.5, 6.0, 0.05)
	_slider(side, "arc", "arc (deg each side)", 5, 180, 5)
	_slider(side, "distance", "target distance", 0.5, 16.0, 0.1)
	_key_title = _label(side, "", 10, Color(1, 0.95, 0.6))
	for k in POSE_RANGES:
		var r: Array = POSE_RANGES[k]
		_slider(side, k, r[2], r[0], r[1], 0.02 if r[1] < 3 else 1.0)

	var bottom := ColorRect.new()
	bottom.color = Color(0.07, 0.08, 0.11, 0.92)
	bottom.position = Vector2(0, 455)
	bottom.size = Vector2(960, 85)
	layer.add_child(bottom)
	_timeline = Timeline.new()
	_timeline.size = bottom.size
	bottom.add_child(_timeline)
	_timeline.scrubbed.connect(func(f: float) -> void:
		_playing = false
		_frame = f)
	_timeline.key_picked.connect(_pick_key)
	_timeline.edited.connect(_edited)
	_title = _label(layer, "", 15, Color.WHITE)
	_title.position = Vector2(178, 4)
	_status = _label(layer, "", 10, Color(1, 0.8, 0.5))
	_status.position = Vector2(178, 26)


func _slider(parent: Node, id: String, text: String, low: float, high: float, step: float) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var name_label := _label(row, text, 9)
	name_label.custom_minimum_size.x = 100
	var s := HSlider.new()
	s.min_value = low
	s.max_value = high
	s.step = step
	s.custom_minimum_size = Vector2(76, 14)
	s.focus_mode = Control.FOCUS_NONE
	row.add_child(s)
	var value := _label(row, "", 9, Color.WHITE)
	s.value_changed.connect(func(v: float) -> void:
		value.text = str(snappedf(v, 0.01))
		if not _refreshing:
			_set_value(id, v))
	_sliders[id] = s


# --- Choosing and editing ----------------------------------------------------

func _show(m: String, a: String) -> void:
	if not Library.data().has(m) or not Library.data()[m].attacks.has(a):
		m = Library.data().keys()[0]
		a = Library.data()[m].attacks.keys()[0]
	if _model == null or m != monster_id or _kind.name != m:
		if _model:
			_model.queue_free()
		_kind = Species.named(m)
		_model = Species.model(_kind)
		add_child(_model)
		_zoom = 3.4 + 1.5 * _kind.shadow
	monster_id = m
	attack_id = a
	_move = Library.attack(m, a)
	_frame = 0.0
	_playing = true
	_distance = clampf((_move.range[0] + _move.range[1]) * 0.5, 0.8, 4.5 if not _kind.big else 10.0)
	for id in _buttons:
		_buttons[id].visible = id.begins_with(m + "/")
		_buttons[id].add_theme_color_override("font_color", Color(1, 0.95, 0.6) if id == m + "/" + a else Color(0.8, 0.82, 0.85))
	_pick_key(mini(_key, _move.keys.size() - 2))


func _pick_key(i: int) -> void:
	_key = i
	_refresh()


func _refresh() -> void:
	_refreshing = true
	_timeline.move = _move
	_timeline.selected = _key
	_title.text = "%s / %s" % [monster_id, attack_id]
	var key: Dictionary = _move.keys[_key]
	_key_title.text = "POSE: %s (frame %d)" % [key.name, key.frame]
	_set_slider("windup", Library.windup(_move))
	_set_slider("recovery", Library.recovery(_move))
	for id in ["damage", "reach", "arc"]:
		_set_slider(id, _move.hits[0][id])
	_set_slider("weight", Library.monster(monster_id).get("weapon_weight", 20.0))
	_set_slider("stagger", _move.hits[0].get("stagger", 1.0))
	_set_slider("distance", _distance)
	for k in POSE_RANGES:
		_set_slider(k, key.pose.get(k, Library.guard(monster_id)[k]))
	_refreshing = false


func _set_slider(id: String, v: float) -> void:
	_sliders[id].value = v
	_sliders[id].value_changed.emit(_sliders[id].value)


func _set_value(id: String, v: float) -> void:
	match id:
		"distance":
			_distance = v
			return
		"windup":
			Library.set_windup(_move, v)
		"recovery":
			Library.set_recovery(_move, v)
		"weight":  # Shared by all of this monster's attacks.
			Library.monster(monster_id).weapon_weight = v
		"damage", "reach", "arc", "stagger":
			for hit in _move.hits:
				hit[id] = v
		_:
			# Jump to the pose being changed, so the effect is visible.
			_move.keys[_key].pose[id] = v
			_playing = false
			_frame = _move.keys[_key].frame
	_edited()


func _edited() -> void:
	_dirty = true
	_refresh.call_deferred()


func _save() -> void:
	Library.save()
	_dirty = false
	_modified = FileAccess.get_modified_time(Library.PATH)


func _reload() -> void:
	if Library.reload():
		_dirty = false
		var f := _frame
		var playing := _playing
		_show(monster_id, attack_id)
		_frame = f
		_playing = playing


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT):
		_yaw -= event.relative.x * 0.008
		_pitch = clampf(_pitch - event.relative.y * 0.008, -1.4, 0.1)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom = maxf(_zoom * 0.92, 1.5)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom = minf(_zoom * 1.08, 22.0)
	if not event is InputEventKey or not event.pressed:
		return
	match event.keycode:
		KEY_SPACE:
			_playing = not _playing
		KEY_LEFT, KEY_RIGHT:
			_playing = false
			var step := (10.0 if event.shift_pressed else 1.0) * (1.0 if event.keycode == KEY_RIGHT else -1.0)
			_frame = clampf(roundf(_frame) + step, 0.0, _move.frames)
		KEY_UP, KEY_DOWN:
			var ids: Array = _buttons.keys()
			var at: int = ids.find(monster_id + "/" + attack_id) + (1 if event.keycode == KEY_DOWN else -1)
			var next: String = ids[posmod(at, ids.size())]
			_show(next.get_slice("/", 0), next.get_slice("/", 1))
		KEY_1, KEY_2, KEY_3, KEY_4:
			_speed = SPEEDS[event.keycode - KEY_1]
		KEY_O:
			_toggle_outline()
		KEY_S:
			_save()
		KEY_U:
			_reload()
		KEY_ENTER, KEY_KP_ENTER:
			_play_game(monster_id, attack_id)
		KEY_T, KEY_F4:
			_play_game("", "", "testing_ground")
		KEY_G, KEY_F2:
			_play_game("", "")
		KEY_ESCAPE:
			get_tree().quit()


## Into the testing ground against one attack, or the full level when none is given. Unsaved
## changes come along, since everything shares the loaded data.
func _play_game(kind: String, attack: String, scene := "") -> void:
	MobBand.only_attack = attack
	if kind != "":
		TestingGround.lineup = {kind: 1}
		TestingGround.skip_menu = true
		scene = "testing_ground"
	get_tree().change_scene_to_file("res://scenes/%s.tscn" % (scene if scene != "" else "hunt"))


# --- Playback ----------------------------------------------------------------

func _process(delta: float) -> void:
	_check += delta
	if _check > 0.4:
		_check = 0.0
		var modified := FileAccess.get_modified_time(Library.PATH)
		if modified != _modified and not _dirty:
			_modified = modified
			_reload()
	if _playing and _sheet == "":
		_frame += delta * Library.FPS * _speed
		if _frame > _move.frames + LOOP_PAUSE:
			_frame = 0.0
	_pose(delta)
	var poise_hit := Library.stagger(monster_id, _move)
	var blows := ceili(Items.Sword.BASE_POISE / poise_hit)
	_status.text = "stagger %d: knocks back in %d hit%s   " % [poise_hit, blows, "" if blows == 1 else "s"] + "%sspeed %d%%%s" % ["" if _playing else "PAUSED   ", _speed * 100, "   unsaved changes (S to save)" if _dirty else ""]
	_timeline.frame = _frame
	_timeline.queue_redraw()


func _pose(delta: float) -> void:
	var f := minf(_frame, _move.frames)
	var at := Library.travel(_move, f)
	at.x = minf(at.x, maxf(_distance - 0.3 - (0.0 if _kind.flies else _kind.radius), 0.0))  # Stopped by the target, as in the game.
	_model.position = Vector3(0, 1.2 if _kind.flies else 0.0, -at.x)
	_model.apply_pose(_model.carry(Library.sample(_move, f, Library.guard(monster_id))), 1.0, at.y)
	_model.sway(delta * (_speed if _playing else 0.0), 0.0)
	if _move.has("rock"):
		_model.hold_rock(f >= _move.rock[0] and f < _move.rock[1])
	_model.show_glint(Library.glint(_move, f))
	_target.position = Vector3(0, 0, -_distance)
	_target.visible = not _post_hidden
	var live := Library.live_hit(_move, f)
	var gap := _distance - at.x
	var hit: Dictionary = _move.hits[maxi(live, 0)]
	var thrown: bool = hit.has("thrown")
	var flown: float = (f - hit.from) / maxf(_distance / 13.0 * 60.0, 39.0)  # As in thrown_rock.gd.
	_rock.visible = thrown and flown >= 0.0 and flown < 1.0
	if _rock.visible:
		_rock.position = Vector3(0, lerpf(3.0, 0.2, flown) + 4.0 * flown * (1.0 - flown), lerpf(-1.0, -_distance, flown))
	var struck: bool = (thrown and flown >= 1.0 and flown < 1.15) or live >= 0 and not thrown and absf(gap) <= hit.reach and (gap > 0.0 or hit.arc > 90.0)
	if struck != _target.get_meta("struck", false):
		_target.set_meta("struck", struck)
		Art.tint(_target, Color(1, 0.2, 0.15, 0.7) if struck else Color.TRANSPARENT)
	_zone.clear_surfaces()
	HitZone.fan(_zone, Vector3(0, 0.012, -_distance if thrown else -at.x), 0.0, hit.reach, deg_to_rad(hit.arc), struck if thrown else live >= 0)
	var basis := Basis.from_euler(Vector3(_pitch, _yaw, 0))
	var focus := Vector3(0, 0.45 + 0.35 * _kind.shadow, -at.x * 0.85 - 0.4)
	_behind_cam.global_transform = Transform3D(basis, focus + basis.z * _zoom)


## Test hook: --sheet <folder> saves one image per attack, showing each key pose in order
## (or just the attack given with --attack), then quits. --view top|front changes the angle.
func _make_sheets() -> void:
	const CELL := Vector2i(360, 330)
	var args := OS.get_cmdline_user_args()
	var ids: Array = [monster_id + "/" + attack_id] if "--attack" in args else _buttons.keys()
	DirAccess.make_dir_recursive_absolute(_sheet)
	for id: String in ids:
		_show(id.get_slice("/", 0), id.get_slice("/", 1))
		_zoom = 1.8 + 2.8 * _kind.shadow
		var frames: Array = []
		for key in _move.keys.slice(1, -1):
			frames.append(key.frame)
		var cols := 4
		var sheet := Image.create(CELL.x * cols, CELL.y * ceili(frames.size() / float(cols)), false, Image.FORMAT_RGBA8)
		for i in frames.size():
			_frame = frames[i]
			for wait in 14:  # Let the flail chain settle and the picture catch up.
				_model.sway(0.03, 0.0)
				await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			if img.get_height() != 540:
				img.resize(960, 540, Image.INTERPOLATE_NEAREST)  # The size the panels are laid out at.
			sheet.blit_rect(img, Rect2i(Vector2i(270, 85), CELL), Vector2i((i % cols) * CELL.x, (i / cols) * CELL.y))
		sheet.save_png("%s/%s.png" % [_sheet, id.replace("/", "_")])
		if id == ids[0]:
			get_viewport().get_texture().get_image().save_png("%s/lab.png" % _sheet)
	get_tree().quit()
