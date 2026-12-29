extends Control
## When the weapon's skill is ready again and, with a staff, where a spell will go and how far a
## fireball is charged.

const Items = preload("res://scripts/items/items.gd")

const FIRE := Color(1.0, 0.58, 0.18)
const FULL := Color(1.0, 0.92, 0.60)
const EMBER := Color(0.80, 0.36, 0.16)
const DARK := Color(0.06, 0.05, 0.07, 0.8)
const RING := 12.0  # Radius of the charge ring.
const WIDTH := 180.0  # As long as the bars above it.

var hunter: CharacterBody3D

var _label: Label
var _ready_flash := 0.0
var _waiting := false


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_label = Label.new()
	_label.position = Vector2(8, 58)
	_label.add_theme_font_size_override("font_size", 10)
	_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	add_child(_label)


func _process(delta: float) -> void:
	queue_redraw()
	_label.visible = hunter.skill != ""
	if hunter.skill == "":
		_waiting = false
		return
	var skill: Dictionary = Items.SKILLS[hunter.skill]
	var waiting: bool = hunter.skill_wait > 0.0
	if _waiting and not waiting:
		_ready_flash = 0.4
	_waiting = waiting
	_ready_flash -= delta
	_label.text = "Right-click  %s  %s" % [skill.name.to_lower(), str(ceili(hunter.skill_wait)) if waiting else "ready"]
	_label.add_theme_color_override("font_color", Color.WHITE if _ready_flash > 0.0 else (Color(0.62, 0.66, 0.72) if waiting else skill.color))


func _draw() -> void:
	if hunter.skill != "":
		var color: Color = Items.SKILLS[hunter.skill].color
		draw_rect(Rect2(8, 54, WIDTH + 4, 5), DARK)
		var share: float = 1.0 - hunter.skill_wait / hunter.skill_time
		draw_rect(Rect2(10, 55, WIDTH * share, 3), color if share >= 1.0 else color.darkened(0.4))
	if not hunter.has_method("is_charging"):
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null or not cam.get("aims_attacks") or hunter.is_dead():
		return
	var middle := get_viewport_rect().size * 0.5
	draw_circle(middle, 2.5, Color(0, 0, 0, 0.45))
	draw_circle(middle, 1.5, Color(1, 1, 1, 0.85))
	if hunter.is_charging():
		draw_arc(middle, RING, 0.0, TAU, 40, Color(0, 0, 0, 0.4), 4.0)
		var charge: float = hunter.charge
		var level: int = hunter.level()
		if charge > 0.0:
			draw_arc(middle, RING, -PI * 0.5, -PI * 0.5 + TAU * charge, 40, [EMBER, FIRE, FULL][level - 1], 2.5)
		# Three equal sections, one per level, with a thin line where each begins.
		for at: float in [hunter.CHARGE_FROM] + hunter.LEVEL_AT:
			var way := Vector2.from_angle(-PI * 0.5 + TAU * hunter.ring_share(at))
			draw_line(middle + way * (RING - 3.0), middle + way * (RING + 3.0), Color.WHITE, 1.0)
