extends Control
## The hunter's health, stamina and poise, and the screen that marks a death.

const WIDTH := 180.0
const POISE_COLOR := Color(0.62, 0.70, 0.82)

var hunter: CharacterBody3D

var _health: ColorRect
var _health_lag: ColorRect  # Pale bar trailing behind, showing what a hit just took.
var _stamina: ColorRect
var _poise: ColorRect
var _breaks := 0
var _break_flash := 0.0
var _shade: ColorRect
var _death: Label
var _refused := 0
var _flash := 0.0


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_bar(Vector2(8, 24), 8, Color(0.06, 0.05, 0.07, 0.8), 2)
	_health_lag = _bar(Vector2(10, 26), 6, Color(0.85, 0.75, 0.5), 0)
	_health = _bar(Vector2(10, 26), 6, Color(0.70, 0.18, 0.16), 0)
	_bar(Vector2(8, 36), 5, Color(0.06, 0.05, 0.07, 0.8), 2)
	_stamina = _bar(Vector2(10, 38), 3, Color(0.42, 0.68, 0.30), 0)
	_bar(Vector2(8, 45), 5, Color(0.06, 0.05, 0.07, 0.8), 2)
	_poise = _bar(Vector2(10, 47), 3, POISE_COLOR, 0)
	_shade = ColorRect.new()
	_shade.color = Color(0.03, 0.02, 0.03)
	_shade.modulate.a = 0.0
	_shade.mouse_filter = MOUSE_FILTER_IGNORE
	_shade.set_anchors_preset(PRESET_FULL_RECT)
	add_child(_shade)
	_death = Label.new()
	_death.text = "THE HUNT ENDS HERE"
	_death.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_death.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_death.set_anchors_preset(PRESET_FULL_RECT)
	_death.add_theme_font_size_override("font_size", 34)
	_death.add_theme_color_override("font_color", Color(0.75, 0.72, 0.60))
	_death.modulate.a = 0.0
	add_child(_death)


func _bar(at: Vector2, height: float, color: Color, border: float) -> ColorRect:
	var r := ColorRect.new()
	r.position = at
	r.size = Vector2(WIDTH + border * 2.0, height + border * (1.0 if border > 0.0 else 0.0))
	r.color = color
	r.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(r)
	return r


func _process(delta: float) -> void:
	_health.size.x = WIDTH * hunter.health / hunter.MAX_HEALTH
	_health_lag.size.x = maxf(move_toward(_health_lag.size.x, _health.size.x, 60.0 * delta), _health.size.x)
	_stamina.size.x = WIDTH * hunter.stamina / hunter.MAX_STAMINA
	# When poise breaks the bar shows empty for a moment before it comes back.
	if hunter.poise_breaks != _breaks:
		_breaks = hunter.poise_breaks
		_break_flash = hunter.KNOCKBACK_TIME
	_break_flash -= delta
	_poise.size.x = WIDTH * (0.0 if _break_flash > 0.0 else clampf(hunter.poise / hunter.max_poise, 0.0, 1.0))
	if hunter.refused != _refused:
		_refused = hunter.refused
		_flash = 0.25
	_flash -= delta
	_stamina.color = Color(0.9, 0.35, 0.25) if _flash > 0.0 else Color(0.42, 0.68, 0.30)


func show_death() -> void:
	var tween := create_tween()
	tween.tween_interval(0.7)
	tween.tween_property(_shade, "modulate:a", 0.8, 1.2)
	tween.parallel().tween_property(_death, "modulate:a", 1.0, 1.2)


func hide_death() -> void:
	var tween := create_tween().set_parallel()
	tween.tween_property(_shade, "modulate:a", 0.0, 0.5)
	tween.tween_property(_death, "modulate:a", 0.0, 0.3)
