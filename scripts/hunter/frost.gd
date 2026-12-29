extends Node3D
## An icy mist trailed by a wide swing of the staff, left to right, over half a circle before
## the caster. It barely hurts, but it slows whatever the swing passes over, then hangs about for
## a while and slows anything else that walks into it.

const Stagger = preload("res://scripts/combat/stagger.gd")
const SHADER = preload("res://shaders/frost.gdshader")

const WORLD := 1
const REACH := 6.5
const ARC := PI * 0.5  # To each side of straight ahead: half a circle.
const TALL := 2.6  # How far above the ground the swing still catches things.
const SWEEP := 0.30  # Seconds the swing takes from one side to the other.
const DAMAGE := 8
const SLOW := 0.5  # Share of its usual pace a chilled monster keeps.
const SLOW_TIME := 3.0
const LINGER := 5.0  # Seconds the mist hangs there.
const CLEARING := 0.9
const WISPS := 64
const ACROSS := 40  # Pieces the sheet is made of, around and outward.
const OUTWARD := 13

var weight := 20.0
var _time := 0.0
var _ahead := Vector3.FORWARD
var _struck: Array[Node] = []
var _mist: Array[ShaderMaterial] = []


func cast(at: Vector3, yaw: float) -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	top_level = true
	global_transform = Transform3D(Basis.IDENTITY, at)
	_ahead = Vector3.FORWARD.rotated(Vector3.UP, yaw)
	var parts: Array[GeometryInstance3D] = [haze(_drape(at, yaw)), wisps(WISPS)]
	for part in parts:
		add_child(part)
		var m: ShaderMaterial = part.material_override
		m.set_shader_parameter("ahead", Vector2(_ahead.x, _ahead.z))
		_mist.append(m)
	_scatter(parts[1].multimesh, at)


static func _misty(mi: GeometryInstance3D, wisp: bool) -> void:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("reach", REACH)
	m.set_shader_parameter("wisp", wisp)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func haze(mesh: Mesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	_misty(mi, false)
	return mi


static func wisps(count: int) -> MultiMeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_custom_data = true
	multi.mesh = quad
	multi.instance_count = count
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = multi
	mi.custom_aabb = AABB(Vector3(-9, -5, -9), Vector3(18, 10, 18))
	_misty(mi, true)
	return mi


## Wisps lie thick in the middle of the area and thin out toward its limits.
func _scatter(multi: MultiMesh, at: Vector3) -> void:
	for i in multi.instance_count:
		var far := lerpf(0.9, REACH - 0.5, sqrt(randf()))
		var off := lerpf(-ARC, ARC, (i + randf()) / multi.instance_count) * 0.88
		var spot := at + _ahead.rotated(Vector3.UP, -off) * far
		var ground := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(spot + Vector3(0, 1.6, 0), spot - Vector3(0, 2.6, 0), WORLD))
		var thick := randf_range(0.11, 0.22) * (1.0 - 0.6 * smoothstep(REACH * 0.45, REACH, far)) * (1.0 - 0.5 * smoothstep(ARC * 0.5, ARC, absf(off)))
		if ground:
			spot.y = ground.position.y + randf_range(0.12, 0.45)
		else:
			thick = 0.0
		multi.set_instance_transform(i, Transform3D(Basis.IDENTITY, spot - at))
		multi.set_instance_custom_data(i, Color(randf(), off, randf_range(0.9, 1.7), thick))


## A half disc laid over the lie of the land, left out wherever the ground drops away.
func _drape(at: Vector3, yaw: float) -> ArrayMesh:
	var space := get_world_3d().direct_space_state
	var points := PackedVector3Array()
	var flat := PackedVector2Array()
	var solid: Array[bool] = []
	for r in OUTWARD + 1:
		for k in ACROSS + 1:
			var out := Vector3.FORWARD.rotated(Vector3.UP, yaw + lerpf(-ARC, ARC, float(k) / ACROSS)) * REACH * r / OUTWARD
			var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + out + Vector3(0, 1.6, 0), at + out - Vector3(0, 2.6, 0), WORLD))
			solid.append(not ground.is_empty())
			points.append((ground.position - at if ground else out) + Vector3(0, 0.05, 0))
			flat.append(Vector2(out.x, out.z))
	var faces := PackedInt32Array()
	for r in OUTWARD:
		for k in ACROSS:
			var a := r * (ACROSS + 1) + k
			var corners: Array[int] = [a, a + 1, a + ACROSS + 2, a + ACROSS + 1]
			var low := INF
			var high := -INF
			var whole := true
			for c in corners:
				whole = whole and solid[c]
				low = minf(low, points[c].y)
				high = maxf(high, points[c].y)
			if whole and high - low < 1.0:
				for i: int in [0, 1, 2, 0, 2, 3]:
					faces.append(corners[i])
	var mesh := ArrayMesh.new()
	if faces.is_empty():
		return mesh
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = flat
	arrays[Mesh.ARRAY_INDEX] = faces
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Where the swing has got to after some seconds: radians to the right of straight ahead.
static func swept(time: float) -> float:
	var u := clampf(time / SWEEP, 0.0, 1.0)
	return lerpf(-ARC, ARC, lerpf(u, smoothstep(0.0, 1.0, u), 0.6))


func _process(delta: float) -> void:
	_time += delta
	for m in _mist:
		m.set_shader_parameter("swept", swept(_time) + maxf(_time - SWEEP, 0.0) * 6.0)
		m.set_shader_parameter("age", _time)
		m.set_shader_parameter("strength", 1.0 - smoothstep(LINGER - 0.5, LINGER + CLEARING, _time))
	if _time > LINGER + CLEARING:
		queue_free()


func _physics_process(_delta: float) -> void:
	if _time > LINGER:
		return
	var swinging := _time <= SWEEP + 0.05
	for enemy: Node3D in get_tree().get_nodes_in_group("enemies"):
		if not enemy.is_alive() or not enemy.visible:
			continue
		if enemy in _struck:
			# Still standing in it when the slowing would run out: it holds until they leave or it clears.
			if not swinging and not enemy.kind.flies and covers(enemy, ARC, 0.6):
				enemy.chill(SLOW, 0.1)
			continue
		if not covers(enemy, swept(_time), TALL if swinging else 0.6):
			continue
		# Hurt once, and slowed for a while from the moment the mist reaches it.
		_struck.append(enemy)
		if swinging:
			var broke: bool = enemy.take_hit(global_position, DAMAGE, 0.5, Stagger.damage(weight, 0.3, 0.3))
			get_tree().call_group("damage_numbers", "pop", enemy.hit_spot(global_position), DAMAGE, broke)
		if enemy.is_alive() and (swinging or not enemy.kind.flies):
			enemy.chill(SLOW, SLOW_TIME)


## Whether the mist has reached a monster. front: how far round the swing has come.
## tall: how high above the caster's feet it still counts.
func covers(enemy: Node3D, front: float, tall: float) -> bool:
	var to: Vector3 = enemy.nearest(global_position) - global_position
	if to.y > maxf(tall, Vector2(to.x, to.z).length() * 0.6) or to.y < -2.6:
		return false
	to.y = 0.0
	var wide: float = maxf(enemy.kind.girth, enemy.kind.radius)
	var far := to.length()
	if far - wide > REACH:
		return false
	if far > wide:
		var angle := -_ahead.signed_angle_to(to, Vector3.UP)
		var spare := asin(wide / far)
		if absf(angle) > ARC + spare or angle - spare > front:
			return false
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.9, 0), enemy.hit_spot(global_position), WORLD)).is_empty()
