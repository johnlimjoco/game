extends Node3D
## A boulder in flight. A shadow on the ground shows where it will land and fills in as it
## comes; it bursts there, or on anything solid or the hunter it meets on the way.

const Art = preload("res://scripts/core/art.gd")
const Troll = preload("res://scripts/enemies/troll_model.gd")

const SPEED := 13.0  # Along the ground.
const WORLD := 1

var hit := {}  # From the attack data: damage, knockback, shake, and reach (size of the impact).
var stagger := 0.0
var label := ""
var target: CharacterBody3D

var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _time := 0.0
var _air := 1.0  # Seconds in flight.
var _ball: Node3D
var _mark: MeshInstance3D
var _fill: MeshInstance3D


func launch(from: Vector3, to: Vector3) -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	top_level = true
	global_transform = Transform3D.IDENTITY
	_from = from
	var ray := PhysicsRayQueryParameters3D.create(to + Vector3(0, 5, 0), to - Vector3(0, 30, 0), WORLD)
	var ground := get_world_3d().direct_space_state.intersect_ray(ray)
	_to = ground.position if ground else to
	_air = clampf(Vector2(_to.x - from.x, _to.z - from.z).length() / SPEED, 0.65, 1.6)
	_ball = Node3D.new()
	add_child(_ball)
	Troll.boulder(_ball, 0.52)
	Art.bake(_ball)
	_mark = _disc(Color(0.05, 0.04, 0.05, 0.28))
	_fill = _disc(Color(0.65, 0.10, 0.06, 0.45))
	var up: Vector3 = ground.normal if ground else Vector3.UP
	for disc: MeshInstance3D in [_mark, _fill]:
		disc.transform = Transform3D(Basis(Quaternion(Vector3.UP, up)), _to + up * (0.05 if disc == _mark else 0.07))
	_process(0.0)


func _disc(color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = hit.reach
	mesh.bottom_radius = hit.reach
	mesh.height = 0.01
	mesh.radial_segments = 28
	mi.mesh = mesh
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = color
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


## Where it is after a share of its flight: a lob whose arc grows with the time it has.
func _at(u: float) -> Vector3:
	return _from.lerp(_to, u) + Vector3(0, 4.9 * _air * _air * u * (1.0 - u) * 1.6, 0)


func _process(_delta: float) -> void:
	var u := clampf((_time + Engine.get_physics_interpolation_fraction() / 60.0) / _air, 0.0, 1.0)
	_ball.position = _at(u)
	_ball.rotation = Vector3(-_time * 7.0, 0, _time * 2.0)
	_fill.scale = Vector3(maxf(u, 0.02), 1, maxf(u, 0.02))


func _physics_process(delta: float) -> void:
	var was := _at(clampf(_time / _air, 0.0, 1.0))
	_time += delta
	var now := _at(clampf(_time / _air, 0.0, 1.0))
	if _time >= _air:
		_burst(_to)
		return
	var chest := target.global_position + Vector3(0, 0.8, 0)
	if now.distance_to(chest) < 0.85 and target.take_hit(now, int(hit.damage), hit.knockback, stagger):
		_burst(now)
		return
	var blocked := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(was, now, WORLD))
	if blocked and _time > 0.1:
		_burst(blocked.position)


func _burst(at: Vector3) -> void:
	var off := target.global_position - at
	if Vector2(off.x, off.z).length() < hit.reach and absf(off.y) < 1.4:
		target.take_hit(at, int(hit.damage), hit.knockback, stagger)
	get_tree().call_group("view", "shake", hit.get("shake", 0.4), at)
	Art.puff(get_parent(), at + Vector3(0, 0.3, 0), Troll.ROCK, 9, 0.24, 1.9)
	Art.puff(get_parent(), at + Vector3(0, 0.15, 0), Color(0.62, 0.57, 0.47), 12, 0.2, 2.4)
	queue_free()
