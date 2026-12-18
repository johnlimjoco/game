extends Node
## Test tool: runs a whole route without stopping, at full speed, and reports every place the
## hunter got stuck, fell, or had to be put back.

const Level = preload("res://scripts/level/highland_level.gd")

var level: Level
var hunter: CharacterBody3D
var route := "west"

var _line := PackedVector3Array()
var _at := 0
var _time := 0.0
var _best := 0.0
var _since := 0.0
var _snags := 0
var _rises := 0  # Frames spent off the ground.
var _last := Vector3.ZERO


func _ready() -> void:
	var l := level
	var parts: Array = {
		"west": [l.field_trail, l.west_trail, l.climb],
		"east": [l.field_trail, l.east_trail, l.warren],
		"hidden": [l.field_trail.slice(0, int(0.40 * (l.field_trail.size() - 1)) + 1), l.secret_trail, l.east_trail.slice(-10), l.warren],
		"crack": [l.field_trail, l.west_trail, l.climb.slice(0, int(0.41 * (l.climb.size() - 1)) + 1), l.crack_spur, l.crack_way],
	}[route]
	if "--backward" in OS.get_cmdline_user_args():
		parts.reverse()
		for i in parts.size():
			parts[i] = parts[i].duplicate()
			parts[i].reverse()
	for part: PackedVector3Array in parts:
		_line.append_array(part)
	hunter.global_position = _line[0] + Vector3(0, 0.6, 0)
	hunter.velocity = Vector3.ZERO
	_last = hunter.global_position


func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()


func _physics_process(delta: float) -> void:
	_time += delta
	_since += delta
	var p := hunter.global_position
	if not hunter.is_on_floor():
		_rises += 1
	if p.distance_to(_last) > 3.0:
		print("  put back at %s, from %s, point %d of %d" % [p.snapped(Vector3.ONE * 0.1), _last.snapped(Vector3.ONE * 0.1), _at, _line.size()])
		_snags += 1
		_since = 0.0
		hunter.global_position = _line[_at] + Vector3(0, 0.5, 0)
		p = hunter.global_position
	_last = p
	while _at < _line.size() - 1 and _flat(_line[_at] - p) < 1.6:
		_at += 1
		_since = 0.0
	if _at >= _line.size() - 1:
		print("WALK %s: done in %d:%02d, %d snags, %.1f s off the ground" % [route, int(_time) / 60, int(_time) % 60, _snags, _rises / 60.0])
		get_tree().quit()
		return
	if _since > 1.5:
		_snags += 1
		var why := "no contact"
		if hunter.get_slide_collision_count() > 0:
			var hit := hunter.get_slide_collision(hunter.get_slide_collision_count() - 1)
			why = "normal %s at %s" % [hit.get_normal().snapped(Vector3.ONE * 0.01), hit.get_position().snapped(Vector3.ONE * 0.1)]
		print("  STUCK at %s, heading for %s, point %d of %d, %s" % [p.snapped(Vector3.ONE * 0.1), _line[_at].snapped(Vector3.ONE * 0.1), _at, _line.size(), why])
		_at = mini(_at + 3, _line.size() - 1)
		hunter.global_position = _line[_at] + Vector3(0, 0.6, 0)
		_last = hunter.global_position
		_since = 0.0
	var to := _line[_at] - p
	to.y = 0.0
	hunter.test_dir = to.normalized()
