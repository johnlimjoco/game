extends Control
## Over each monster: its name, health (red) and poise (gold), and the attack it's using.

const Library = preload("res://scripts/combat/attack_library.gd")
const Mob = preload("res://scripts/enemies/mob.gd")

var band: Node3D


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var font := get_theme_default_font()
	for g in band.mobs:
		if not g.is_alive():
			continue
		var tall: float = g.kind.height + (1.0 if g.id == "bear" else 0.5)
		var at: Vector3 = g.get_global_transform_interpolated().origin + Vector3(0, tall, 0)
		if cam.is_position_behind(at):
			continue
		var p := cam.unproject_position(at).clamp(Vector2(40, 34), size - Vector2(40, 20)).round()
		var wide := 70.0 if g.kind.big else 34.0
		var data := Library.monster(g.id)
		draw_rect(Rect2(p.x - wide * 0.5 - 1, p.y - 1, wide + 2, 8), Color(0.05, 0.05, 0.07, 0.8))
		draw_rect(Rect2(p.x - wide * 0.5, p.y, wide * clampf(g.health / float(data.health), 0, 1), 3), Color(0.85, 0.24, 0.2))
		draw_rect(Rect2(p.x - wide * 0.5, p.y + 4, wide * clampf(g._poise / float(data.poise), 0, 1), 2), Color(0.9, 0.75, 0.35))
		var text: String = g.id
		if g.state == Mob.State.ATTACK:
			text = g.attack.label
		elif g.state == Mob.State.HURT:
			text = "staggered"
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		draw_string_outline(font, p + Vector2(-w * 0.5, -4), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, 4, Color(0, 0, 0, 0.7))
		draw_string(font, p + Vector2(-w * 0.5, -4), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1, 0.95, 0.6) if g.state == Mob.State.ATTACK else Color(0.9, 0.9, 0.9))
