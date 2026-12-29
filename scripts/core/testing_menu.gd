extends Control
## The testing ground's menu: who to fight, with which attacks, and a few helpful cheats.
## The game stands still while it's open.

const MobBand = preload("res://scripts/enemies/mob_band.gd")
const Species = preload("res://scripts/enemies/species.gd")
const Library = preload("res://scripts/combat/attack_library.gd")

const MOST := 8
const TITLES := {"bearer": "Goblin: banner bearer", "mauler": "Goblin: mauler", "greybeard": "Goblin: greybeard",
	"sneak": "Goblin: sneak", "chopper": "Goblin: chopper", "lancer": "Goblin: lancer", "bear": "Bear", "troll": "Troll", "bat": "Bat"}
const CHEATS := {"immortal": "Hunter can't die", "peaceful": "Mobs don't attack", "zones": "Show attack areas",
	"slow": "Half speed", "returns": "Mobs return when beaten"}
const GOLD := Color(1, 0.95, 0.6)

var ground: Node3D
var _counts := {}
var _attacks: OptionButton


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	process_mode = PROCESS_MODE_ALWAYS
	mouse_filter = MOUSE_FILTER_IGNORE
	visible = false
	var back := ColorRect.new()
	back.color = Color(0.07, 0.08, 0.11, 0.9)
	back.position = Vector2(8, 58)
	back.size = Vector2(284, 398)
	add_child(back)
	var box := VBoxContainer.new()
	box.position = Vector2(12, 8)
	box.size = back.size - Vector2(24, 16)
	box.add_theme_constant_override("separation", 3)
	back.add_child(box)
	_text(box, "TESTING GROUND", 15, GOLD)
	_text(box, "Who do you want to fight?", 11)
	var order := Species.all().map(func(k): return k.name)
	order = order.slice(6) + order.slice(0, 6)  # The newest first.
	for id: String in order:
		var row := HBoxContainer.new()
		box.add_child(row)
		var name_label := _text(row, TITLES.get(id, id), 12)
		name_label.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(_button("-", func() -> void: _change(id, -1), 24))
		var count := _text(row, "0", 12, Color.WHITE)
		count.custom_minimum_size.x = 20
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_counts[id] = count
		row.add_child(_button("+", func() -> void: _change(id, 1), 24))
	_text(box, "Attacks", 11)
	_attacks = OptionButton.new()
	_attacks.add_theme_font_size_override("font_size", 11)
	_attacks.focus_mode = FOCUS_NONE
	_attacks.fit_to_longest_item = false  # Or a long name pushes everything out of the panel.
	_attacks.clip_text = true
	_attacks.item_selected.connect(func(i: int) -> void: MobBand.only_attack = "" if i == 0 else _attacks.get_item_metadata(i))
	box.add_child(_attacks)
	for id: String in CHEATS:
		var check := Button.new()
		check.toggle_mode = true
		check.flat = true
		check.alignment = HORIZONTAL_ALIGNMENT_LEFT
		check.focus_mode = FOCUS_NONE
		check.add_theme_font_size_override("font_size", 11)
		for style: String in ["normal", "hover", "pressed", "hover_pressed"]:
			check.add_theme_stylebox_override(style, StyleBoxEmpty.new())
		check.button_pressed = ground.options[id]
		_mark(check, id)
		check.toggled.connect(func(on: bool) -> void:
			ground.options[id] = on
			_mark(check, id)
			ground.apply_options())
		box.add_child(check)
	var row := HBoxContainer.new()
	box.add_child(row)
	row.add_child(_button("FIGHT", fight, 120))
	row.add_child(_button("Clear all", func() -> void:
		ground.lineup.clear()
		_refresh(), 80))
	_refresh()


## Spelled out, since a small empty box barely shows against the dark panel.
func _mark(check: Button, id: String) -> void:
	var on: bool = ground.options[id]
	check.text = "%s   %s" % ["ON " if on else "off", CHEATS[id]]
	for part: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		check.add_theme_color_override(part, GOLD if on else Color(0.72, 0.74, 0.78))


func _text(parent: Node, text: String, font_size: int, color := Color(0.85, 0.87, 0.9)) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l


func _button(text: String, pressed: Callable, wide: float) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = FOCUS_NONE
	b.custom_minimum_size.x = wide
	b.add_theme_font_size_override("font_size", 11)
	for style: String in ["normal", "hover", "pressed"]:
		var s := StyleBoxFlat.new()
		s.bg_color = {"normal": Color(0.2, 0.24, 0.3), "hover": Color(0.3, 0.36, 0.44), "pressed": Color(0.45, 0.42, 0.25)}[style]
		s.set_corner_radius_all(3)
		b.add_theme_stylebox_override(style, s)
	b.pressed.connect(pressed)
	return b


func _change(id: String, by: int) -> void:
	ground.lineup[id] = clampi(ground.lineup.get(id, 0) + by, 0, MOST)
	_refresh()


func _refresh() -> void:
	for id: String in _counts:
		var n: int = ground.lineup.get(id, 0)
		_counts[id].text = str(n)
		_counts[id].add_theme_color_override("font_color", GOLD if n > 0 else Color(0.5, 0.52, 0.56))
	# Offer the attacks of whoever is picked.
	_attacks.clear()
	_attacks.add_item("All of them")
	var found := false
	for id: String in ground.lineup:
		if ground.lineup[id] > 0:
			for a: String in Library.monster(id).attacks:
				_attacks.add_item("Only %s: %s" % [id, Library.attack(id, a).label])
				_attacks.set_item_metadata(_attacks.item_count - 1, a)
				if a == MobBand.only_attack:
					_attacks.select(_attacks.item_count - 1)
					found = true
	if not found:
		MobBand.only_attack = ""


func open() -> void:
	_refresh()
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func fight() -> void:
	visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	ground.restart()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and not ground.inventory.visible:
		if event.keycode == KEY_TAB:
			get_viewport().set_input_as_handled()
			if visible:
				fight()
			else:
				open()
		elif visible and event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_R]:
			get_viewport().set_input_as_handled()
			fight()
		elif visible and event.keycode == KEY_F2:
			get_tree().change_scene_to_file("res://scenes/attack_lab.tscn")
		elif visible and event.keycode == KEY_G:
			get_tree().change_scene_to_file("res://scenes/hunt.tscn")
