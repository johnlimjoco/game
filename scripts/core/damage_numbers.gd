extends Control
## Numbers that pop off enemies when the hunter's weapon lands. Bigger hits get bigger,
## hotter numbers; a hit that breaks an enemy's poise (or kills it) bursts larger still.
## Anything can show one: get_tree().call_group("damage_numbers", "pop", at, amount, heavy)

const LIFE := 0.85
const HEAVY_LIFE := 1.15
## Damage at which numbers reach full size. Raise it as weapons get stronger.
const FULL_SIZE_AT := 60.0
const LIGHT := Color(0.97, 0.95, 0.88)
const STRONG := Color(1.0, 0.82, 0.35)
const BREAK := Color(1.0, 0.50, 0.18)

var _numbers: Array[Dictionary] = []
var _side := 1.0


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	add_to_group("damage_numbers")


func pop(at: Vector3, amount: int, heavy: bool) -> void:
	var power := clampf(amount / FULL_SIZE_AT, 0.0, 1.0)
	var font_size := roundi(lerpf(15.0, 32.0, power)) + (5 if heavy else 0)
	var label := Label.new()
	label.text = str(amount)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", BREAK if heavy else LIGHT.lerp(STRONG, minf(power * 1.5, 1.0)))
	label.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.06))
	label.add_theme_constant_override("outline_size", 6)
	label.visible = false
	add_child(label)
	label.size = label.get_minimum_size()
	label.pivot_offset = label.size * 0.5
	_side = -_side  # Alternate sides, so quick hits don't pile up on each other.
	_numbers.append({"label": label, "at": at, "t": 0.0, "side": _side, "heavy": heavy})


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	for n in _numbers.duplicate():
		n.t += delta
		var label: Label = n.label
		var k: float = n.t / (HEAVY_LIFE if n.heavy else LIFE)
		if k >= 1.0 or cam == null:
			label.queue_free()
			_numbers.erase(n)
			continue
		label.visible = not cam.is_position_behind(n.at)
		# Burst out fast, hang, then fade.
		var out := 1.0 - pow(1.0 - minf(k * 2.5, 1.0), 3.0)
		var drift := Vector2(n.side * 26.0 * out, -34.0 * out - 10.0 * k)
		label.position = (cam.unproject_position(n.at) + drift - label.size * 0.5).round()
		label.scale = Vector2.ONE * lerpf(1.7 if n.heavy else 1.35, 1.0, smoothstep(0.0, 0.14, n.t))
		label.modulate.a = 1.0 - smoothstep(0.65, 1.0, k)
