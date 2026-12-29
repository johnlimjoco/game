extends "res://scripts/hunter/placeholder_hunter.gd"
## The hunter with a staff in hand, which makes a mage of them: fights with fire and frost.
## Hold attack to take a fireball up through three levels and let go to cast it; the frost staff's skill slows whatever it passes over.
## Meant to be hard going alone and a gift to a group: slow to cast, frail, and any hit at all
## breaks a spell, but nobody else hurts as many at once or slows them for the others.

const Fireball = preload("res://scripts/hunter/fireball.gd")
const Frost = preload("res://scripts/hunter/frost.gd")

const HEALTH := 60
const POISE := 20.0
const STAFF_WEIGHT := 16.0

## Seconds before a spell leaves the staff at all. It starts charging, and costing more, at CHARGE_FROM.
const CAST_TIME := 0.24
const CHARGE_FROM := 0.40
const LEVEL_AT := [1.6, 2.8]  # Seconds held for levels 2 and 3.
const RING_FULL := 4.0  # The charge ring is full. Nothing is gained or spent after level 3 starts.
const CHARGE_WALK := 1.4  # m/s while charging.
const REGEN := 26.0  # Stamina per second, at rest.
const QUICK_COST := 18.0
const CHARGE_DRAIN := 18.0  # Stamina per second until level 3, which leaves enough for a single roll.
const THROW_AT := 0.10  # Seconds from letting go until the ball leaves.
## Seconds rooted after a level 1, 2 and 3.
const RECOVERY := [0.45, 0.78, 1.1]

const FROST_TIME := 0.78
const FROST_AT := 0.18  # The swing sets off, trailing mist.
const FROST_COST := 34.0

const RANGE := 45.0
const TIP := Vector3(0, -0.90, 0)
const WOOD := Color(0.275, 0.215, 0.17)
const WOOD_DARK := Color(0.19, 0.145, 0.12)
const GRIP := Color(0.25, 0.15, 0.125)
const FROST_WOOD := Color(0.52, 0.55, 0.60)  # Pale, as if frozen through.
const FROST_DARK := Color(0.36, 0.40, 0.48)
const FROST_GRIP := Color(0.16, 0.26, 0.46)

# Poses as in sword_moves.gd, except that wx is the staff's own pitch in the world: PI stands it
# upright, less tips it forward.
const HOLD := {"sx": 0.42, "sy": 0.0, "sz": 0.30, "el": 0.95, "wx": 3.05, "wz": -0.06}
const RUN_HOLD := {"sx": 0.1, "sy": 0.0, "sz": 0.28, "el": 0.75, "wx": 2.25, "wz": -0.1}
const CHARGE := {"lean": 0.05, "twist": -0.35, "drop": -0.09, "sx": 1.30, "sy": 0.35, "sz": 0.25, "el": 0.55, "wx": 2.45, "wz": 0.0,
	"lx": 1.55, "lz": -0.25, "lel": 0.55, "legl": 0.40, "legr": -0.30, "kneel": -0.45, "kneer": -0.45, "cloak": -0.15}
const THROW := {"keys": [
	[0.0, CHARGE],
	[0.14, {"lean": 0.16, "twist": -0.55, "drop": -0.12, "sx": 1.55, "sy": 0.3, "sz": 0.35, "el": 1.0, "wx": 2.95, "lx": 1.5, "lz": -0.2, "lel": 0.2,
		"legl": 0.35, "legr": -0.35, "kneel": -0.4, "kneer": -0.6, "cloak": -0.1}],
	[0.32, {"lean": -0.34, "twist": 0.45, "drop": -0.14, "sx": 1.60, "sy": 0.1, "sz": 0.05, "el": 0.05, "wx": 1.85, "lx": -0.5, "lz": -0.6, "lel": 0.4,
		"legl": 0.75, "legr": -0.55, "kneel": -0.75, "kneer": -0.35, "cloak": -0.6}],
	[0.6, {"lean": -0.26, "twist": 0.35, "drop": -0.12, "sx": 1.35, "sy": 0.1, "sz": 0.1, "el": 0.2, "wx": 2.05, "lx": -0.3, "lz": -0.5, "lel": 0.5,
		"legl": 0.65, "legr": -0.5, "kneel": -0.65, "kneer": -0.35, "cloak": -0.35}],
	[1.0, {"sx": 0.42, "sz": 0.30, "el": 0.95, "wx": 3.05}],
]}
# A flat, wide swing from hard left to hard right, turning from the hips (see _swing_yaw).
const SWING := {"keys": [
	[0.0, {"sx": 0.42, "sz": 0.30, "el": 0.95, "wx": 3.05}],
	[0.22, {"lean": -0.12, "twist": 0.85, "drop": -0.12, "sx": 1.35, "sy": 1.05, "sz": 0.0, "el": 0.45, "wx": 1.50, "lx": 0.5, "lz": -0.7, "lel": 0.8,
		"legl": 0.30, "legr": -0.45, "kneel": -0.6, "kneer": -0.5, "cloak": -0.2}],
	[0.42, {"lean": -0.30, "twist": 0.05, "drop": -0.17, "sx": 1.50, "sy": 0.15, "sz": 0.05, "el": 0.05, "wx": 1.42, "lx": 0.3, "lz": -1.0, "lel": 0.3,
		"legl": 0.65, "legr": -0.45, "kneel": -0.85, "kneer": -0.55, "cloak": -0.6}],
	[0.62, {"lean": -0.16, "twist": -0.80, "drop": -0.13, "sx": 1.40, "sy": -0.85, "sz": 0.25, "el": 0.05, "wx": 1.50, "lx": 0.7, "lz": -0.9, "lel": 0.3,
		"legl": 0.60, "legr": -0.40, "kneel": -0.7, "kneer": -0.5, "cloak": -0.7}],
	[0.74, {"lean": -0.12, "twist": -0.72, "drop": -0.10, "sx": 1.25, "sy": -0.75, "sz": 0.3, "el": 0.2, "wx": 1.75, "lx": 0.6, "lz": -0.7, "lel": 0.4,
		"legl": 0.5, "legr": -0.35, "kneel": -0.55, "kneer": -0.45, "cloak": -0.35}],
	[1.0, {"sx": 0.42, "sz": 0.30, "el": 0.95, "wx": 3.05}],
]}

## How full the charge ring is, 0 to 1. Only the level reached counts: see level().
var charge := 0.0
## For automated tests: a point to aim at instead of where the camera looks.
var test_target := Vector3.INF

var _holding := false
var _by_mouse := false
var _orb: Node3D
var _spell_time := 0.0  # How long the current throw or frost takes in all.
var _held := 0.0
var _cast := false  # The spell under way has gone off.
var _swell := 1.0  # The level the ball looks like, catching up with the real one.
var _staff := 3.05
var _staff_side := 0.0
var _staff_yaw := 0.0  # Swung round to the left, or to the right if negative.
var _crystal: MeshInstance3D


func _init() -> void:
	max_health = HEALTH
	health = HEALTH
	max_poise = POISE
	poise = POISE
	weapon_weight = STAFF_WEIGHT
	stamina_regen = REGEN


func _ready() -> void:
	super()
	_warm_up()


## Draw a speck of every effect once, so the first spell doesn't stall while the graphics
## card gets ready for them.
func _warm_up() -> void:
	var specks := Node3D.new()
	specks.position = Vector3(0, 0.5, 0)
	add_child(specks)
	var parts: Array[Node3D] = [Frost.haze(QuadMesh.new()), Frost.wisps(1), Fireball.orb(), Art.sphere(specks, 0.05, Vector3.ZERO, Color.WHITE)]
	parts[3].material_override = Art.glow(Color(1.0, 0.75, 0.3), 1.2)
	for part in parts:
		if part.get_parent() == null:
			specks.add_child(part)
		part.scale = Vector3.ONE * 0.01
	var light := OmniLight3D.new()
	light.light_energy = 0.01
	specks.add_child(light)
	Fireball.ShockRing.burst(specks, global_position + Vector3(0, 0.5, 0), 0.0, 0.02, PI, Color(1, 1, 1, 0.1))
	await get_tree().create_timer(0.3).timeout
	if is_instance_valid(specks):
		specks.queue_free()


## A gnarled staff, its head curling round an ember. It runs along -Y from the hand, like a blade.
func _build_weapon() -> void:
	_sheathed_hilt = Node3D.new()
	_body.add_child(_sheathed_hilt)
	_sword = Node3D.new()
	_elbows[1].add_child(_sword)
	_crystal = make_staff(_sword, weapon)


## Returns the stone in its head, which glows.
static func make_staff(parent: Node3D, id := "staff") -> MeshInstance3D:
	var frost := id == "frost_staff"
	var wood := FROST_WOOD if frost else WOOD
	var dark := FROST_DARK if frost else WOOD_DARK
	var bends: Array[Vector3] = [Vector3(0.008, 0.60, 0), Vector3(-0.010, 0.36, 0.006), Vector3(0.0, 0.10, 0), Vector3(0.004, -0.14, 0), Vector3(-0.012, -0.40, -0.006), Vector3(0.012, -0.64, 0.004), Vector3(0.0, -0.76, 0)]
	for i in bends.size() - 1:
		Art.capsule(parent, bends[i], bends[i + 1], lerpf(0.017, 0.024, i / 5.0), wood)
	for k in 3:
		# Three roots grow up round the ember and nearly close over it.
		var out := Vector3(cos(TAU * k / 3.0 + 0.4), 0, sin(TAU * k / 3.0 + 0.4))
		var curl: Array[Vector3] = [Vector3(0, -0.74, 0), out * 0.062 + Vector3(0, -0.81, 0), out * 0.082 + Vector3(0, -0.90, 0), out * 0.040 + Vector3(0, -0.99, 0)]
		for i in 3:
			Art.capsule(parent, curl[i], curl[i + 1], 0.017 - i * 0.004, wood if k else dark)
	Art.cylinder(parent, 0.030, 0.030, 0.035, Vector3(0, -0.735, 0), BRASS, 10)
	Art.cylinder(parent, 0.024, 0.020, 0.06, Vector3(0.007, 0.59, 0), BRASS, 10)
	Art.cylinder(parent, 0.027, 0.027, 0.17, Vector3(0, 0.0, 0), FROST_GRIP if frost else GRIP, 10)
	var crystal := Art.sphere(parent, 0.040, TIP, Color.WHITE, Vector3(0.85, 1.25, 0.85), 6)
	crystal.material_override = Art.glow(Color(0.45, 0.80, 1.0) if frost else Color(1.0, 0.45, 0.12), 1.3)
	return crystal


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			hold_attack()
			_by_mouse = true
		elif not event.pressed:
			release_attack()
	elif event is InputEventJoypadButton and event.button_index == JOY_BUTTON_X:
		if event.pressed:
			hold_attack()
		else:
			release_attack()
	else:
		super(event)


## A quick shot.
func request_attack() -> void:
	_attack_buffer = 0.25
	_holding = false


func hold_attack() -> void:
	_attack_buffer = 0.25
	_holding = true
	_by_mouse = false


func release_attack() -> void:
	_holding = false


## What a fireball let go now would be.
func level() -> int:
	return 3 if _held >= LEVEL_AT[1] else (2 if _held >= LEVEL_AT[0] else 1)


## How far round the charge ring a moment of the charge is.
static func ring_share(held: float) -> float:
	return clampf((held - CHARGE_FROM) / (RING_FULL - CHARGE_FROM), 0.0, 1.0)


func is_charging() -> bool:
	return _attack == "charge"


func _update_attack(delta: float) -> void:
	_attack_buffer -= delta
	if _by_mouse and _holding and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_holding = false  # Let go while the game wasn't listening, as in a menu.
	if _holding and not is_attacking():
		_attack_buffer = maxf(_attack_buffer, 0.05)  # Held on through a recovery: the next one starts by itself.
	_attack_t += delta
	match _attack:
		"charge":
			_attack_dir = _aim
			_grow(delta)
			if not _holding and _attack_t >= CAST_TIME:
				_begin("throw", RECOVERY[level() - 1])
		"throw":
			if not _cast:
				_attack_dir = _aim
			if _attack_t >= THROW_AT and not _cast:
				_throw()
		"frost":
			if not _cast:
				_attack_dir = _aim
			if _attack_t >= FROST_AT and not _cast:
				_loose_frost()
	if is_attacking() and _attack != "charge" and _attack_t >= _spell_time:
		_attack = ""
	if is_attacking() or not is_on_floor():
		return
	if is_rolling():
		if (_attack_buffer <= 0.0 and _skill_buffer <= 0.0) or 1.0 - _roll_left / roll_time < roll_cancel:
			return
		_end_roll()
	if _skill_buffer > 0.0:
		_skill_buffer = 0.0
		if skill_wait > 0.0 or not _spend(FROST_COST):
			return
		_begin("frost", FROST_TIME)
	elif _attack_buffer > 0.0:
		_attack_buffer = 0.0
		if not _spend(QUICK_COST):
			_holding = false
			return
		_begin("charge", 0.0)
		charge = 0.0
		_held = 0.0
		_swell = 1.0
		_drop_orb()
		_orb = Fireball.new()
		get_parent().add_child(_orb)
		_place_orb()


func _begin(spell: String, time: float) -> void:
	_attack = spell
	_attack_t = 0.0
	_attack_dir = _aim
	_spell_time = time
	_cast = false


## The ball swells for as long as there is stamina to feed it.
func _grow(delta: float) -> void:
	_winded = STAMINA_DELAY
	if _held >= CHARGE_FROM and level() < 3:
		if stamina <= 0.0:
			return
		stamina = maxf(stamina - CHARGE_DRAIN * delta, 0.0)
	_held += delta
	var before := level()
	charge = ring_share(_held)
	if level() > before:
		var top := level() == 3
		Fireball.embers(get_parent(), _orb.global_position, 12 if top else 6, 0.07 if top else 0.05, 0.9 if top else 0.6)


func _throw() -> void:
	_cast = true
	if _orb == null:
		return
	_orb.level = level()
	_orb.weight = weapon_weight
	_orb.windup = [CAST_TIME, LEVEL_AT[0], LEVEL_AT[1]][level() - 1]
	_orb.launch(global_position + Vector3(0, 1.0, 0), _orb.global_position, _target())
	_orb = null
	charge = 0.0


func _loose_frost() -> void:
	_cast = true
	skill_wait = skill_time
	var frost := Frost.new()
	frost.weight = weapon_weight
	get_parent().add_child(frost)
	frost.cast(global_position, atan2(-_attack_dir.x, -_attack_dir.z))
	get_tree().call_group("view", "shake", 0.3, global_position)


## What the middle of the screen is on: a monster, the ground, or far away.
func _target() -> Vector3:
	if test_target != Vector3.INF:
		return test_target
	var chest := global_position + Vector3(0, 0.9, 0)
	var cam := get_viewport().get_camera_3d()
	if cam == null or not cam.get("aims_attacks") or test_dir != Vector3.ZERO:
		return chest + _attack_dir * RANGE
	var way := -cam.global_basis.z
	# From level with the mage on, so nothing between them and the camera counts.
	var flat := Vector3(way.x, 0, way.z).normalized()
	var skip := (global_position - cam.global_position).dot(flat) / maxf(way.dot(flat), 0.1)
	var from := cam.global_position + way * maxf(skip, 0.0)
	var to := from + way * RANGE
	var wall := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))
	if wall:
		to = wall.position
	var far := from.distance_to(to)
	var along := 0.5
	while along < far:
		var at := from + way * along
		for enemy: Node3D in get_tree().get_nodes_in_group("enemies"):
			if enemy.is_alive() and enemy.visible and enemy.gap_to(at) < 0.12:
				return at
		along += 0.2
	if (to - global_position).dot(flat) < 1.5:
		to = global_position + flat * 1.5 + Vector3(0, 0.2, 0)  # Looking nearly straight down.
	return to


func _drop_orb() -> void:
	if _orb:
		Fireball.embers(get_parent(), _orb.global_position, 6, 0.05, 0.5)
		_orb.queue_free()
		_orb = null
	charge = 0.0


func _break_off() -> void:
	if is_attacking():
		_attack = ""
	_holding = false
	_drop_orb()


func _exit_tree() -> void:
	if _orb and is_instance_valid(_orb):
		_orb.queue_free()


## Any hit breaks a spell that hasn't gone off yet, even one that poise would hold against.
func take_hit(from: Vector3, damage: int, force := 5.5, stagger := 1000.0, mercy := -1.0) -> bool:
	var spell := _attack
	var hurt := super(from, damage, force, stagger, mercy)
	if hurt and (_orb or (spell == "frost" and not _cast)):
		_break_off()
		_attack_buffer = 0.0
		_skill_buffer = 0.0
	return hurt


func _may_roll() -> bool:
	return not is_attacking() or is_charging() or _attack_t / _spell_time > 0.7


func _attack_velocity(dir: Vector3, delta: float) -> Vector3:
	var want := dir * CHARGE_WALK if is_charging() else Vector3.ZERO
	return Vector3(velocity.x, 0.0, velocity.z).move_toward(want, 45.0 * delta)


func _strike_enemies() -> void:
	pass  # Spells do their own hitting.


func _end_roll() -> void:
	super()
	_attack_pose.wx = HOLD.wx


func _process(delta: float) -> void:
	super(delta)
	_swell = lerpf(_swell, level(), 1.0 - exp(-16.0 * delta))
	_place_orb()
	var lit := 1.0 + 0.12 * sin(_t * 3.0)
	_crystal.scale = Vector3(0.85, 1.25, 0.85) * (0.01 if _orb else lit)


## In the claw of the staff, moving with the drawn (not the simulated) mage.
func _place_orb() -> void:
	if _orb == null:
		return
	var drawn := get_global_transform_interpolated() * (global_transform.affine_inverse() * _sword.global_transform)
	var shiver := Vector3(sin(_t * 61.0), sin(_t * 47.0), 0) * 0.006 * (_swell - 1.0)
	var tip := TIP + Vector3(0, -0.15, 0) * (_swell - 1.0)  # Rides further out as it grows.
	_orb.global_position = drawn * (tip + shiver)
	_orb.show_size(_swell, smoothstep(0.0, CAST_TIME, _held))


func _animate_sword(delta: float) -> void:
	var amount := clampf(Vector2(velocity.x, velocity.z).length() / run_speed, 0.0, 1.0)
	_drawn_w = lerpf(_drawn_w, 0.0 if is_rolling() else 1.0, 1.0 - exp(-12.0 * delta))
	if is_rolling():
		_staff = HOLD.wx
		_staff_yaw = 0.0
		return
	var hold := {}
	for key in HOLD:
		hold[key] = lerpf(HOLD[key], RUN_HOLD[key], amount)
	hold.sx += sin(_stride) * 0.2 * amount
	_apply_arm(hold, _drawn_w)
	var legs := true
	if is_attacking():
		var t := _attack_t + Engine.get_physics_interpolation_fraction() * get_physics_process_delta_time()
		if is_charging():
			_attack_pose = CHARGE.duplicate()
			legs = amount < 0.05
		else:
			_attack_pose = Moves.sample(THROW if _attack == "throw" else SWING, clampf(t / _spell_time, 0.0, 1.0))
		_attack_w = lerpf(_attack_w, 1.0, 1.0 - exp(-(16.0 if is_charging() else 40.0) * delta))
	else:
		_attack_w = lerpf(_attack_w, 0.0, 1.0 - exp(-14.0 * delta))
	if _attack_w >= 0.01 and not _attack_pose.is_empty():
		_apply_pose(_attack_pose, _attack_w, legs)
	_staff_yaw = lerpf(_staff_yaw, _swing_yaw(), 1.0 - exp(-45.0 * delta))
	# The staff keeps its own bearing, however the arm holding it bends.
	var arm := (global_transform.affine_inverse() * _elbows[1].global_transform).basis.orthonormalized()
	_sword.basis = arm.inverse() * Basis(Vector3.UP, _staff_yaw) * Basis.from_euler(Vector3(_staff, 0, _staff_side))


## The staff points wherever the edge of the mist is, from hard left to hard right.
func _swing_yaw() -> float:
	if _attack != "frost":
		return 0.0
	var t := _attack_t + Engine.get_physics_interpolation_fraction() * get_physics_process_delta_time()
	if t < FROST_AT:
		return Frost.ARC * smoothstep(0.0, FROST_AT * 0.8, t)
	return -Frost.swept(t - FROST_AT) * (1.0 - smoothstep(FROST_AT + Frost.SWEEP + 0.08, FROST_TIME, t))


func _apply_arm(p: Dictionary, w: float) -> void:
	var arm := _arms[1]
	arm.rotation = Vector3(lerpf(arm.rotation.x, p.sx, w), lerpf(arm.rotation.y, p.sy, w), lerpf(arm.rotation.z, p.sz, w))
	_elbows[1].rotation.x = lerpf(_elbows[1].rotation.x, p.el, w)
	_staff = lerpf(_staff, p.wx, w)
	_staff_side = lerpf(_staff_side, p.wz, w)


func _update_trail() -> void:
	pass
