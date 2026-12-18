extends Control
## The attack's timeline: wind-up, live and recovery stretches, key poses, and a playhead.
## Click or drag to scrub; click a key pose to select it, drag it to retime it.

const Library = preload("res://scripts/combat/attack_library.gd")

signal scrubbed(frame: float)
signal key_picked(index: int)
signal edited

const WINDUP := Color(0.78, 0.62, 0.25)
const LIVE := Color(0.85, 0.22, 0.18)
const REST := Color(0.27, 0.42, 0.55)
const BAR_Y := 26.0
const BAR_H := 14.0

var move := {}
var frame := 0.0
var selected := 1

var _drag := -2  # Key being dragged; -1 = playhead, -2 = nothing.


func _x(f: float) -> float:
	return 10.0 + f / move.frames * (size.x - 20.0)


func _draw() -> void:
	if move.is_empty():
		return
	var font := get_theme_default_font()
	var first: float = move.hits[0].from
	var last: float = move.hits[-1].to
	draw_rect(Rect2(_x(0), BAR_Y, _x(first) - _x(0), BAR_H), WINDUP)
	draw_rect(Rect2(_x(first), BAR_Y, _x(last) - _x(first), BAR_H), Color(LIVE, 0.4))
	draw_rect(Rect2(_x(last), BAR_Y, _x(move.frames) - _x(last), BAR_H), REST)
	for hit in move.hits:
		draw_rect(Rect2(_x(hit.from), BAR_Y, _x(hit.to) - _x(hit.from), BAR_H), LIVE)
	# White strip: from the glint on (or wherever "armor" says), it can't be interrupted.
	for i in int(move.frames):
		if Library.armored(move, i):
			draw_rect(Rect2(_x(i), BAR_Y - 3, _x(i + 1) - _x(i), 2), Color.WHITE)
	# Where it stops turning to follow the hunter.
	draw_line(Vector2(_x(move.track_until), BAR_Y), Vector2(_x(move.track_until), BAR_Y + BAR_H), Color.BLACK, 1.0)
	for i in move.keys.size():
		var key: Dictionary = move.keys[i]
		var at := Vector2(_x(key.frame), BAR_Y + BAR_H + 6)
		var color := Color(1, 0.95, 0.6) if i == selected else Color(0.75, 0.77, 0.8)
		draw_colored_polygon(PackedVector2Array([at + Vector2(0, -4), at + Vector2(4, 0), at + Vector2(0, 4), at + Vector2(-4, 0)]), color)
		var text := "%s %d" % [key.name, key.frame]
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
		var y: float = at.y + 14.0 + 10.0 * (i % 2)
		draw_string(font, Vector2(clampf(at.x - w * 0.5, 2, size.x - w - 2), y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, color)
	var head := _x(minf(frame, move.frames))
	draw_line(Vector2(head, BAR_Y - 8), Vector2(head, BAR_Y + BAR_H + 4), Color.WHITE, 2.0)
	var phase := "wind-up" if frame < first else ("LIVE" if frame <= last else "recovery")
	draw_string(font, Vector2(10, 14), "frame %d / %d   %.2fs   %s" % [minf(frame, move.frames), move.frames, frame / 60.0, phase], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_drag = -2
		if event.pressed:
			_drag = -1
			if event.position.y > BAR_Y + BAR_H:
				for i in move.keys.size():
					if absf(_x(move.keys[i].frame) - event.position.x) < 8.0:
						_drag = i
						key_picked.emit(i)
			_move_to(event.position.x)
	elif event is InputEventMouseMotion and _drag > -2:
		_move_to(event.position.x)


func _move_to(x: float) -> void:
	var f := clampf(roundf((x - 10.0) / (size.x - 20.0) * move.frames), 0.0, move.frames)
	if _drag > 0 and _drag < move.keys.size() - 1:
		f = clampf(f, move.keys[_drag - 1].frame + 1, move.keys[_drag + 1].frame - 1)
		if f != move.keys[_drag].frame:
			move.keys[_drag].frame = f
			edited.emit()
	scrubbed.emit(f)
