extends Control
## The inventory: slots laid out like a body, and a bag of cells below them. Opens at the right
## with I (Back on a pad), leaving the hunter in view. The game stands still meanwhile.
## Click to lift something and click again to put it down: in a slot, in the bag, or outside the
## panel to leave it on the ground. Right-click wears it, or puts it away, at once.

const Items = preload("res://scripts/items/items.gd")
const ItemIcon = preload("res://scripts/core/item_icon.gd")

const CELL := 26.0
const PANEL := Rect2(652, 96, 296, 414)
const BAG_AT := Vector2(18, 288)
const PLACES := {"helmet": Rect2(116, 40, 64, 60), "body": Rect2(112, 110, 72, 88), "legs": Rect2(116, 208, 64, 64),
	"main_hand": Rect2(26, 74, 60, 136), "off_hand": Rect2(210, 74, 60, 136)}

const GOLD := Color(0.93, 0.82, 0.52)
const PALE := Color(0.82, 0.80, 0.76)
const BACK := Color(0.055, 0.05, 0.055, 0.96)
const WELL := Color(0.025, 0.022, 0.028)
const EDGE := Color(0.42, 0.34, 0.20)
const EDGE_DIM := Color(0.23, 0.20, 0.16)
const LINE := Color(0.13, 0.12, 0.13)
const GOOD := Color(0.35, 0.60, 0.30, 0.28)
const BAD := Color(0.75, 0.20, 0.15, 0.30)

var game: Node3D
var hunter: CharacterBody3D

var _icons: Control
var _lifted := ""  # Item on the pointer.
var _on_pointer: Control
var _tip: PanelContainer
var _tip_name: Label
var _tip_text: Label
var _mouse_before := Input.MOUSE_MODE_CAPTURED


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	visible = false
	_icons = Control.new()
	_icons.position = PANEL.position
	_icons.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_icons)
	_tip = PanelContainer.new()
	_tip.mouse_filter = MOUSE_FILTER_IGNORE
	var look := StyleBoxFlat.new()
	look.bg_color = Color(0.03, 0.03, 0.035, 0.96)
	look.border_color = EDGE
	look.set_border_width_all(1)
	look.set_content_margin_all(8)
	_tip.add_theme_stylebox_override("panel", look)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 3)
	_tip.add_child(lines)
	_tip_name = _label(lines, 13, GOLD)
	_tip_text = _label(lines, 11, PALE)
	_tip_text.custom_minimum_size.x = 190
	_tip_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_tip)


func _label(parent: Node, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.mouse_filter = MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l


func open() -> void:
	if get_tree().paused or not game.can_change_gear():
		return
	_mouse_before = Input.mouse_mode
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh()


func close() -> void:
	if _lifted != "" and not Items.stow(_lifted):
		game.drop_ahead(_lifted)
	_lifted = ""
	visible = false
	get_tree().paused = false
	Input.mouse_mode = _mouse_before


func _input(event: InputEvent) -> void:
	var toggles: bool = event is InputEventKey and event.physical_keycode == KEY_I \
		or event is InputEventJoypadButton and event.button_index == JOY_BUTTON_BACK
	var closes: bool = event is InputEventKey and event.keycode in [KEY_ESCAPE, KEY_TAB]
	if not event.is_pressed() or event.is_echo() or not (toggles or (closes and visible)):
		return
	if visible:
		close()
	elif toggles and not get_tree().paused:
		open()
	else:
		return
	get_viewport().set_input_as_handled()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_point(event.position)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_click(event.position)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_quick(event.position)
		_refresh()
		_point(event.position)
	accept_event()


func _slot_at(at: Vector2) -> String:
	for slot: String in PLACES:
		if PLACES[slot].has_point(at - PANEL.position):
			return slot
	return ""


func _bag_area() -> Rect2:
	return Rect2(PANEL.position + BAG_AT, Vector2(Items.BAG) * CELL)


func _bag_entry(at: Vector2) -> Dictionary:
	var cell := Vector2i(((at - _bag_area().position) / CELL).floor())
	for e in Items.bag:
		if Rect2i(e.at, Items.ITEMS[e.id].size).has_point(cell):
			return e
	return {}


## The cell the lifted item would go in, with the pointer at its middle.
func _landing(at: Vector2) -> Vector2i:
	var size: Vector2i = Items.ITEMS[_lifted].size
	var cell := Vector2i(((at - _bag_area().position) / CELL - Vector2(size) * 0.5).round())
	return cell.clamp(Vector2i.ZERO, Items.BAG - size)


func _click(at: Vector2) -> void:
	var slot := _slot_at(at)
	if slot != "":
		if _lifted == "" or Items.ITEMS[_lifted].slot == slot:
			_lifted = game.equip(slot, _lifted)  # Takes up whatever was there.
	elif _bag_area().has_point(at):
		if _lifted == "":
			var e := _bag_entry(at)
			if not e.is_empty():
				Items.bag.erase(e)
				_lifted = e.id
			return
		var cell := _landing(at)
		var under := Items.covered(_lifted, cell)
		if under.size() > 1:
			return
		Items.bag.append({"id": _lifted, "at": cell})
		_lifted = ""
		if under.size() == 1:
			Items.bag.erase(under[0])
			_lifted = under[0].id
	elif _lifted != "" and not PANEL.has_point(at):
		game.drop_ahead(_lifted)
		_lifted = ""


func _quick(at: Vector2) -> void:
	if _lifted != "":
		return
	var slot := _slot_at(at)
	if slot != "":
		var id: String = Items.worn[slot]
		if id != "" and Items.stow(id):
			game.equip(slot, "")
	elif _bag_area().has_point(at):
		var e := _bag_entry(at)
		if e.is_empty():
			return
		Items.bag.erase(e)
		var before: String = game.equip(Items.ITEMS[e.id].slot, e.id)
		if before != "" and not Items.stow(before):
			game.drop_ahead(before)


## Show what is under the pointer, and carry along what is on it.
func _point(at: Vector2) -> void:
	queue_redraw()
	if _on_pointer:
		_on_pointer.position = at - _on_pointer.size * 0.5
	var slot := _slot_at(at)
	var id := ""
	var place := Rect2()
	if slot != "":
		id = Items.worn[slot]
		place = PLACES[slot]
		place.position += PANEL.position
	elif _bag_area().has_point(at):
		var e := _bag_entry(at)
		if not e.is_empty():
			id = e.id
			place = Rect2(_bag_area().position + Vector2(e.at) * CELL, Vector2(Items.ITEMS[id].size) * CELL)
	_tip.visible = _lifted == "" and (id != "" or slot != "")
	if not _tip.visible:
		return
	if id == "":
		_tip_name.text = Items.SLOTS[slot]
		_tip_text.text = "Empty"
	else:
		var item: Dictionary = Items.ITEMS[id]
		_tip_name.text = item.name
		_tip_text.text = "%s\n\n%s" % [item.type, Items.TYPES[item.type].text]
		if item.skill != "":
			_tip_text.text += "\n\nSkill: %s\n%s" % [Items.SKILLS[item.skill].name, Items.SKILLS[item.skill].text]
		_tip_text.text += "\n\nRight-click to %s." % ("put away" if slot != "" else "equip")
	_tip.reset_size()
	_tip.position = Vector2(PANEL.position.x - _tip.size.x - 4, clampf(place.position.y, 8, size.y - _tip.size.y - 8))


func _refresh() -> void:
	for old in _icons.get_children():
		_icons.remove_child(old)
		old.queue_free()
	for slot: String in PLACES:
		var place: Rect2 = PLACES[slot]
		_icon(Items.worn[slot], slot, place.grow(-3))
	for e in Items.bag:
		_icon(e.id, "", Rect2(BAG_AT + Vector2(e.at) * CELL, Vector2(Items.ITEMS[e.id].size) * CELL).grow(-1))
	if _on_pointer:
		_on_pointer.queue_free()
		_on_pointer = null
	if _lifted != "":
		_on_pointer = ItemIcon.new()
		_on_pointer.size = Vector2(Items.ITEMS[_lifted].size) * CELL
		_on_pointer.id = _lifted
		add_child(_on_pointer)
	_tip.visible = false
	queue_redraw()


func _icon(id: String, slot: String, place: Rect2) -> void:
	var icon := ItemIcon.new()
	icon.id = id
	icon.slot = slot
	icon.position = place.position
	icon.size = place.size
	_icons.add_child(icon)


func _draw() -> void:
	var mouse := get_local_mouse_position()
	draw_rect(PANEL, BACK)
	draw_rect(PANEL.grow(-1), EDGE, false, 2.0)
	draw_rect(PANEL.grow(-5), EDGE_DIM, false, 1.0)
	var font := get_theme_default_font()
	draw_string(font, PANEL.position + Vector2(0, 26), "INVENTORY", HORIZONTAL_ALIGNMENT_CENTER, PANEL.size.x, 14, GOLD)
	var pointed := _slot_at(mouse)
	for slot: String in PLACES:
		var r: Rect2 = PLACES[slot]
		r.position += PANEL.position
		draw_rect(r, WELL)
		if _lifted != "":
			if Items.ITEMS[_lifted].slot == slot:
				draw_rect(r, GOOD)  # Where it goes.
			elif slot == pointed:
				draw_rect(r, BAD)
		draw_rect(r, GOLD if slot == pointed else EDGE, false, 1.0)
	var bag := _bag_area()
	draw_rect(bag, WELL)
	for x in range(1, Items.BAG.x):
		draw_line(bag.position + Vector2(x * CELL, 0), bag.position + Vector2(x * CELL, bag.size.y), LINE, 1.0)
	for y in range(1, Items.BAG.y):
		draw_line(bag.position + Vector2(0, y * CELL), bag.position + Vector2(bag.size.x, y * CELL), LINE, 1.0)
	for e in Items.bag:
		draw_rect(Rect2(bag.position + Vector2(e.at) * CELL, Vector2(Items.ITEMS[e.id].size) * CELL).grow(-1), Color(0.16, 0.15, 0.22, 0.8))
	if _lifted != "" and bag.has_point(mouse):
		var cell := _landing(mouse)
		draw_rect(Rect2(bag.position + Vector2(cell) * CELL, Vector2(Items.ITEMS[_lifted].size) * CELL), GOOD if Items.covered(_lifted, cell).size() < 2 else BAD)
	draw_rect(bag, EDGE, false, 1.0)
