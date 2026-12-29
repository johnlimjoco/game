extends Node3D
## A fireball: swells at the tip of the staff while it's charged, then flies until it meets a
## monster or something solid. It has three levels and nothing in between: level 1 only hurts what
## it touches, 2 and 3 burst and burn everything near. Past RANGE a level 1 fizzles out, and the
## others start to drop.

const Art = preload("res://scripts/core/art.gd")
const ShockRing = preload("res://scripts/combat/shock_ring.gd")
const Stagger = preload("res://scripts/combat/stagger.gd")
const FIRE = preload("res://shaders/fire.gdshader")

const WORLD := 1
const RANGE := 18.0  # Meters it flies straight.
const DROP := 14.0  # m/s² levels 2 and 3 fall with from there on.
const LIFE := 6.0  # Seconds before one that never lands goes out.
# For levels 1, 2 and 3.
const DAMAGE := [12.0, 40.0, 75.0]
const BLAST := [0.0, 2.2, 3.6]  # Reach of the burst in meters.
const SPEED := [22.0, 20.0, 18.0]
const SIZE := [0.13, 0.26, 0.42]
const FORCE := [2.0, 5.0, 8.0]
## Low, so a blast rarely stops a whole band in its tracks: that is for the others to do.
const STAGGER := [0.6, 0.58, 0.55]
## Share of the damage left at the edge of a burst.
const EDGE := 0.6

var level := 1
var weight := 20.0  # Of the staff, for stagger damage.
var windup := 0.3  # Seconds spent on it.

var _ball: MeshInstance3D
var _light: OmniLight3D
var _way := Vector3.ZERO
var _velocity := Vector3.ZERO
var _flown := 0.0
var _was := Vector3.ZERO
var _now := Vector3.ZERO
var _time := 0.0
var _flying := false
var _since_ember := 0.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	top_level = true
	_ball = orb()
	add_child(_ball)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.55, 0.2)
	_light.shadow_enabled = false
	add_child(_light)
	show_size(1.0, 0.0)


static func orb() -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 24
	mesh.rings = 12
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var m := ShaderMaterial.new()
	m.shader = FIRE
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## at: the level to look like, in between while it swells from one to the next.
## born: 0 to 1 as it first lights up.
func show_size(at: float, born: float) -> void:
	var under := clampi(floori(at), 1, 2)
	var amount := (at - 1.0) / 2.0
	_ball.scale = Vector3.ONE * maxf(lerpf(SIZE[under - 1], SIZE[under], at - under) * born, 0.01)
	_light.light_energy = lerpf(0.5, 2.4, amount) * born
	_light.omni_range = lerpf(2.5, 6.5, amount)


## from: the caster's chest, so nothing standing closer than the staff's tip is skipped.
func launch(from: Vector3, tip: Vector3, to: Vector3) -> void:
	show_size(level, 1.0)
	global_position = tip
	_way = (to - tip).normalized()
	_velocity = _way * SPEED[level - 1]
	_now = tip
	_flying = true
	_sweep(from, tip)


func _physics_process(delta: float) -> void:
	if not _flying:
		return
	_time += delta
	if _time > LIFE or (level == 1 and _flown >= RANGE):
		_fizzle()
		return
	if _flown >= RANGE:
		_velocity.y -= DROP * delta
		_way = _velocity.normalized()
	var step := _velocity * delta
	if _flown < RANGE:
		step = step.limit_length(RANGE - _flown)  # So the range is exact.
	_flown += step.length() + 0.0001
	_was = _now
	_sweep(_now, _now + step)


func _process(delta: float) -> void:
	if not _flying:
		return
	global_position = _was.lerp(_now, Engine.get_physics_interpolation_fraction()) if _time > 0.0 else _now
	if level == 1:
		_ball.scale = Vector3.ONE * SIZE[0] * lerpf(1.0, 0.45, smoothstep(RANGE * 0.7, RANGE, _flown))  # Burning low.
	_since_ember += delta
	if _since_ember > 0.03:
		_since_ember = 0.0
		embers(get_parent(), global_position, 1, 0.03 + _ball.scale.x * 0.16, _ball.scale.x * 1.1)


## Move along, stopping at the first monster or wall on the way.
func _sweep(from: Vector3, to: Vector3) -> void:
	var wall := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, WORLD))
	var end: Vector3 = wall.position if wall else to
	var steps := maxi(ceili(from.distance_to(end) / 0.15), 1)
	for i in steps:
		var at := from.lerp(end, (i + 1.0) / steps)
		for enemy: Node3D in get_tree().get_nodes_in_group("enemies"):
			if enemy.is_alive() and enemy.visible and enemy.gap_to(at) < maxf(_ball.scale.x, 0.2):
				_now = at
				_burst(at, enemy)
				return
	_now = end
	if wall:
		_burst(end - _way * 0.1)


## Goes out in a few sparks, harming nobody.
func _fizzle() -> void:
	_flying = false
	embers(get_parent(), _now, 5, 0.035, 0.35)
	queue_free()


func _burst(at: Vector3, touched: Node3D = null) -> void:
	_flying = false
	var reach: float = BLAST[level - 1]
	var power: float = DAMAGE[level - 1]
	var stagger := Stagger.damage(weight, windup, STAGGER[level - 1])
	var big := (level - 1) / 2.0
	for enemy: Node3D in get_tree().get_nodes_in_group("enemies"):
		if not enemy.is_alive() or not enemy.visible:
			continue
		var share := 1.0
		if enemy != touched:
			var gap: float = enemy.gap_to(at)
			if gap >= reach or not _reaches(at, enemy):
				continue
			share = lerpf(1.0, EDGE, gap / reach)
		var damage := roundi(power * share)
		var broke: bool = enemy.take_hit(at - _way * 0.5, damage, FORCE[level - 1] * share, stagger * share)
		get_tree().call_group("damage_numbers", "pop", enemy.hit_spot(at), damage, broke)
	embers(get_parent(), at, 6 + roundi(18.0 * big), 0.05 + 0.06 * big, 0.6 + reach * 0.8)
	if reach > 0.0:
		get_tree().call_group("view", "shake", 0.25 + 0.55 * big, at)
		var ground := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.2, 0), at - Vector3(0, 2.5, 0), WORLD))
		if ground:
			ShockRing.burst(get_parent(), ground.position + Vector3(0, 0.1, 0), 0.0, reach, PI, Color(1.0, 0.45, 0.12, 0.85))
	_bloom(maxf(reach, 0.45))


## Not through walls.
func _reaches(at: Vector3, enemy: Node3D) -> bool:
	var spot: Vector3 = enemy.hit_spot(at)
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at, spot, WORLD)).is_empty()


## Swell to the full size of the burst while burning away, so its reach shows.
func _bloom(reach: float) -> void:
	global_position = _now
	_light.light_energy = 3.0
	_light.omni_range = reach * 2.0 + 1.5
	var time := 0.18 + reach * 0.06
	var tween := create_tween().set_parallel()
	tween.tween_property(_ball, "scale", Vector3.ONE * reach, time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_method(func(v: float) -> void: _ball.material_override.set_shader_parameter("dissolve", v), 0.15, 1.0, time)
	tween.tween_property(_light, "light_energy", 0.0, time)
	tween.chain().tween_callback(queue_free)


## Glowing sparks that drift apart, rise and go out.
static func embers(parent: Node, at: Vector3, count: int, size: float, spread: float) -> void:
	for i in count:
		var ball := Art.sphere(parent, size * randf_range(0.6, 1.1), Vector3.ZERO, Color.WHITE, Vector3.ONE, 5)
		ball.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		ball.material_override = Art.glow([Color(1.0, 0.75, 0.3), Color(1.0, 0.45, 0.1), Color(0.85, 0.2, 0.05)][i % 3], 1.2)
		ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ball.global_position = at
		var a := randf() * TAU
		var out := Vector3(cos(a), randf_range(-0.2, 1.0), sin(a)) * spread * randf_range(0.4, 1.0)
		var tween := ball.create_tween().set_parallel()
		tween.tween_property(ball, "global_position", at + out + Vector3(0, 0.25, 0), 0.38).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tween.tween_property(ball, "scale", Vector3.ONE * 0.01, 0.38).set_ease(Tween.EASE_IN)
		tween.chain().tween_callback(ball.queue_free)
