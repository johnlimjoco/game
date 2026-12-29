extends CharacterBody3D
## The playable hunter, here with a sword; other weapons extend this (see scripts/items/items.gd).
## A ranger in moss green whose face is lost in the shadow of
## a deep hood, only the eyes showing, with leather belts, bracers and boots and a broad sword.
## Run (walk with a light stick tilt), jump, dodge roll and sword attacks, camera-relative, all animated by code.
## Faces local -Z.

const Art = preload("res://scripts/core/art.gd")
const Moves = preload("res://scripts/hunter/sword_moves.gd")
const Stagger = preload("res://scripts/combat/stagger.gd")
const Stepper = preload("res://scripts/core/stepper.gd")
const HunterModel = preload("res://scripts/hunter/hunter_model.gd")

const LEATHER := Color(0.29, 0.22, 0.165)
const LEATHER_DARK := Color(0.20, 0.155, 0.125)
const METAL := Color(0.50, 0.50, 0.52)
const BRASS := Color(0.46, 0.38, 0.24)
const BLADE := Color(0.78, 0.80, 0.84)
const WHIRL_GRIP := Color(0.42, 0.15, 0.13)
const TRAIL := Color(1.0, 0.97, 0.9)
## How many frames of blade positions the swing trail keeps.
const TRAIL_LENGTH := 9
## Curve points drawn between each pair of trail samples.
const TRAIL_SUBDIV := 5

## Reference walking pace for the animation; the stick scales speed between 0 and run_speed.
@export var walk_speed := 3.2
@export var run_speed := 6.5
## m/s² when speeding up or turning, and when stopping: high values feel snappy and planted.
@export var acceleration := 55.0
@export var deceleration := 75.0
## Fraction of ground control kept in the air.
@export var air_control := 0.35
@export var turn_speed := 20.0
@export var gravity := 30.0
## Falling is faster than rising, so jumps feel weighty instead of floaty.
@export var fall_gravity_scale := 1.7
## Ledges up to this height (tiles, curbs, small rocks) are stepped onto instead of blocking.
@export var max_step := 0.45
@export var jump_velocity := 8.5
@export var roll_speed := 9.5
@export var roll_end_speed := 2.0
@export var roll_time := 0.6
## Normalized roll time from which an attack can cut in (the kneeling recovery).
@export var roll_cancel := 0.74

## Seconds the sword stays drawn after the last attack.
@export var sheathe_delay := 4.0
## Above this fraction of run speed, attacking starts the leaping running attack.
@export var running_attack_speed := 0.75
## ...but only after running this many meters without stopping, swinging or rolling, so that
## attacking while holding forward gives the combo.
@export var running_attack_run_up := 1.35
## The running attack also needs the camera to face within this many degrees of the way the
## hunter is running. Running diagonally is exactly 45, hence the little slack.
@export var running_attack_angle := 45.0
const ANGLE_SLACK := 2.0
## How fast the body whips round to face a swing (done before the blade is live).
@export var attack_turn_speed := 28.0

signal defeated

const MAX_HEALTH := 100
const BASE_POISE := 40.0  # Without any armor.
## Distance from the hunter's center to an enemy's at which the sword connects.
const SWORD_REACH := 1.65
## Length of the blade, guard to point, before the sword's own 0.8 scale. Only the look: how far
## a swing hits is SWORD_REACH.
const BLADE_LENGTH := 1.125
const BLADE_TOP := -0.1  # Where it leaves the guard; it runs down -Y.
const POINT_LENGTH := 0.17
## Seconds out of control after being knocked back.
const KNOCKBACK_TIME := 0.75
## Seconds without being hit before poise starts to refill, and how fast it does (per second).
const POISE_DELAY := 3.0
const POISE_REGEN := 30.0
## Safe seconds after taking a hit: just enough to roll away, not to shrug it off.
const MERCY_TIME := 0.7
## A little longer after a knockback, so there's time to roll clear once back in control.
const KNOCKBACK_MERCY := 1.0

## Every swing, roll and jump is paid for from stamina, which only refills while resting.
const MAX_STAMINA := 100.0
const STAMINA_REGEN := 38.0  # Per second.
const STAMINA_DELAY := 0.65  # Seconds after spending before it starts to refill.
const ROLL_COST := 24.0
const JUMP_COST := 12.0

## Which item is in hand, and its skill (see scripts/items/items.gd).
var weapon := "sword"
var skill := ""
var skill_time := 0.0  # Seconds between uses.
var skill_wait := 0.0  # Seconds until it can be used again.
var _skill_buffer := 0.0
var _after_skill := ""  # The swing that follows it.

## Set by equipment later: heavier weapons do more stagger damage, heavier armor adds poise.
var weapon_weight := 27.0
var max_poise := BASE_POISE
var max_health := MAX_HEALTH
var stamina_regen := STAMINA_REGEN

var health := MAX_HEALTH
## Worn away by stagger damage; when it's spent the hunter is knocked back.
var poise := max_poise
## Counts knockbacks, so the HUD can flash the bar.
var poise_breaks := 0
var stamina := MAX_STAMINA
## Counts presses refused for lack of stamina, so the HUD can flash the bar.
var refused := 0

## True while the blade is live in a swing.
var attack_active := false

## True during the middle of a roll: attacks pass through.
var invulnerable := false

## Scripted input for automated tests (x = right, y = forward). Zero means use the player's input.
var test_input := Vector2.ZERO
## Scripted world-space direction for automated tests; overrides camera-relative input.
var test_dir := Vector3.ZERO

var _body: Node3D
var _look: Skeleton3D  # The sculpted model that follows the joints below.
## What the hunter wears. Weapons don't change it; F6 swaps it until there is equipment.
static var outfit := "ranger"
var _legs: Array[Node3D] = []  # Hip pivots.
var _knees: Array[Node3D] = []
var _ankles: Array[Node3D] = []
var _head: Node3D  # Neck pivot.
var _arms: Array[Node3D] = []  # Shoulder pivots.
var _elbows: Array[Node3D] = []
var _wrists: Array[Node3D] = []
var _t := 0.0
var _stride := 0.0
var _jump_buffer := 0.0  # Seconds left on a jump press that hasn't happened yet.
var _roll_buffer := 0.0
var _coyote := 0.0  # Seconds since leaving the ground during which a jump still works.
var _roll_left := 0.0  # > 0 while rolling.
var _roll_dir := Vector3.FORWARD
var _step_offset := 0.0  # Visual offset that eases out after stepping up a ledge.
var _land := 0.0  # 1 right after landing, fading to 0: drives the landing crouch.
var _was_grounded := true
var _lean := 0.0
var _stance := 1.0  # Blend weight of the standing guard over the run cycle.
# Attacks.
var _attack := ""  # Name of the move playing, or "" when not attacking.
var _attack_t := 0.0  # Seconds into the move.
var _attack_dir := Vector3.FORWARD
var _aim := Vector3.FORWARD  # Where the next swing will go: the way the camera faces.
var _attack_buffer := 0.0
var _run_up := 0.0  # Meters run since the last stop, swing or roll.
var _combo_next := ""  # Move a press continues with shortly after a move ends.
var _combo_window := 0.0
var _attack_w := 0.0  # Blend weight of the attack pose over the locomotion pose.
var _attack_pose := {}  # Last sampled attack pose, held while blending out.
var _drawn := 0.0  # Seconds left before the sword is sheathed.
var _drawn_w := 0.0
var _sword: Node3D  # Blade in the right hand.
var _sheathed_hilt: Node3D  # Hilt showing above the scabbard when sheathed.
var _trail: MeshInstance3D
var _trail_mesh: ImmediateMesh
var _struck: Array[Node] = []  # Enemies already hit by the current swing.
var _hit_stop := 0.0  # Swing frozen for an instant on impact, so hits feel solid.
var _stagger := 0.0  # Seconds left being knocked back.
var _flinch := 0.0  # 1 right after a hit that poise absorbed, fading to 0.
var _since_hit := 0.0
var _mercy := 0.0
var _winded := 0.0  # Seconds until stamina refills.
var _dead := false
var _fall := 0.0
var _flash := 0.0
var _trail_points: Array = []  # [base, tip] world positions, newest last.

## Leg-cycle radians per meter travelled, tuned so planted feet don't slide.
const STRIDE_RATE := 2.5

# Standing guard: knees bent, left foot forward, shoulders turned, eyes ahead.
const THIGH := 0.335
const SHIN := 0.343  # Knee to ankle.
const HIP_HEIGHT := 0.755
const ANKLE_HEIGHT := 0.077
const UPPER_ARM := 0.223
const FOREARM := 0.216
const SHOULDER := Vector3(0.191, 1.126, 0.008)
const NECK := Vector3(0, 1.247, 0)
## The middle of the closed right fist, from the wrist.
const FIST := Vector3(-0.027, -0.095, 0.0)
const MOST_WRIST := 1.25
## The poses were drawn for a hunter with shorter legs. Points of that frame and of this one,
## [height, thickness], for keeping whichever is lowest just as far off the ground.
const DRAWN_FOR := {"hip": 0.62, "thigh": 0.3, "shin": 0.21, "sole": 0.11, "trunk": [[0.62, 0.13], [1.0, 0.14], [1.32, 0.2]]}
const FRAME := {"hip": HIP_HEIGHT, "thigh": THIGH, "shin": SHIN, "sole": ANKLE_HEIGHT, "trunk": [[0.755, 0.12], [1.126, 0.13], [1.40, 0.17]]}
const GUARD_CROUCH := 0.10
const GUARD_FEET := [0.23, -0.19]  # How far forward each foot stands (left, right).
const GUARD_SPREAD := 0.14
const GUARD_TWIST := -0.38
const GUARD_LEAN := -0.13
## The sword stays out while an enemy is this close.
const ALERT_RANGE := 12.0


## For testing: blows hurt but never kill.
var cannot_die := false


func _ready() -> void:
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.6
	var cs := CollisionShape3D.new()
	cs.shape = capsule
	cs.position.y = 0.8
	add_child(cs)
	# Layer 3: goblins are stopped by the hunter, but can't box the hunter in.
	collision_layer = 4
	collision_mask = 1 | 16  # The world, and bodies too big to run through.
	floor_snap_length = 0.4
	floor_max_angle = deg_to_rad(50.0)
	_build_model()


## The joints every animation turns. The model only follows them.
func _build_model() -> void:
	_body = Node3D.new()
	add_child(_body)
	for side in [-1.0, 1.0]:
		var hip := _pivot(_body, Vector3(side * 0.081, HIP_HEIGHT, 0))
		var knee := _pivot(hip, Vector3(0, -THIGH, 0))
		_legs.append(hip)
		_knees.append(knee)
		_ankles.append(_pivot(knee, Vector3(0, -SHIN, 0)))
		var shoulder := _pivot(_body, Vector3(side * SHOULDER.x, SHOULDER.y, SHOULDER.z))
		var elbow := _pivot(shoulder, Vector3(0, -UPPER_ARM, 0))
		_arms.append(shoulder)
		_elbows.append(elbow)
		_wrists.append(_pivot(elbow, Vector3(0, -FOREARM, 0)))
	_head = _pivot(_body, NECK)
	_dress()
	_build_weapon()
	# Swing trail: a fading ribbon in world space behind the blade.
	_trail_mesh = ImmediateMesh.new()
	_trail = MeshInstance3D.new()
	_trail.mesh = _trail_mesh
	_trail.top_level = true
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tm := StandardMaterial3D.new()
	tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tm.vertex_color_use_as_albedo = true
	tm.cull_mode = BaseMaterial3D.CULL_DISABLED
	_trail.material_override = tm
	add_child(_trail)


static func _pivot(parent: Node3D, at: Vector3) -> Node3D:
	var joint := Node3D.new()
	joint.position = at
	parent.add_child(joint)
	return joint


## Put on whatever the outfit is, over the same joints.
func _dress() -> void:
	var held := []
	var joints: Array[Node3D] = [_body, _head, _legs[0], _legs[1], _knees[0], _knees[1], _ankles[0], _ankles[1], _arms[0], _arms[1], _elbows[0], _elbows[1], _wrists[0], _wrists[1]]
	# The model is fitted to the joints at rest.
	for joint in joints:
		held.append(joint.transform)
		joint.basis = Basis.IDENTITY
	if _look:
		_look.free()
	_look = HunterModel.new()
	_look.outfit = outfit
	_body.add_child(_look)
	_look.setup(self, _body, joints)
	for i in joints.size():
		joints[i].transform = held[i]


## The hand turns with what it holds, as far as a wrist can, and the weapon stays in the fist.
func _hold_weapon() -> void:
	var turn := Quaternion.IDENTITY
	if _sword.visible and _sword.get_child_count() > 0:
		turn = (_sword.basis.orthonormalized() * Basis(Vector3.RIGHT, -PI * 0.5)).get_rotation_quaternion()
		turn = Quaternion.IDENTITY.slerp(turn, minf(1.0, MOST_WRIST / maxf(turn.get_angle(), 0.01)))
	_wrists[1].quaternion = turn
	_sword.position = _wrists[1].position + turn * FIST


## Move the body up or down so that its lowest point is as far off the ground as the pose meant.
func _settle() -> void:
	var share := 1.0 - _stance * (1.0 - _attack_w)  # The guard plants the feet by itself.
	_body.position.y += (_lowest(DRAWN_FOR) - _lowest(FRAME)) * share


func _lowest(frame: Dictionary) -> float:
	var low := INF
	for point: Array in frame.trunk:
		low = minf(low, (_body.basis * Vector3(0, point[0], 0)).y - point[1])
	for i in 2:
		var knee: Vector3 = Vector3(0, frame.hip, 0) + _legs[i].basis * Vector3(0, -frame.thigh, 0)
		var ankle: Vector3 = knee + _legs[i].basis * _knees[i].basis * Vector3(0, -frame.shin, 0)
		low = minf(low, minf((_body.basis * knee).y - 0.07, (_body.basis * ankle).y - frame.sole))
	return low


func _build_weapon() -> void:
	# Sword at the left hip, hilt forward.
	var sword := Node3D.new()
	sword.position = Vector3(-0.20, 0.82, 0.0)
	sword.rotation_degrees = Vector3(-49, 0, -6)  # Laid well back, or its end drags on the ground.
	sword.scale = Vector3.ONE * 0.8
	_body.add_child(sword)
	Art.soft(sword, Vector3(0.11, BLADE_LENGTH - 0.03, 0.05), Vector3(0, -0.04 - (BLADE_LENGTH - 0.03) * 0.5, 0), LEATHER_DARK)
	Art.soft(sword, Vector3(0.1, 0.06, 0.06), Vector3(0, -BLADE_LENGTH + 0.01, 0), METAL)
	_sheathed_hilt = Node3D.new()
	sword.add_child(_sheathed_hilt)
	Art.soft(_sheathed_hilt, Vector3(0.26, 0.05, 0.06), Vector3(0, 0.0, 0), BRASS)
	Art.soft(_sheathed_hilt, Vector3(0.035, 0.16, 0.035), Vector3(0, 0.1, 0), LEATHER)
	Art.soft(_sheathed_hilt, Vector3(0.05, 0.045, 0.05), Vector3(0, 0.2, 0), BRASS)
	# The same sword drawn, in the right hand. The blade runs along -Y (continuing
	# the forearm); the wrist rotation angles it.
	_sword = Node3D.new()
	_sword.scale = Vector3.ONE * 0.8
	_elbows[1].add_child(_sword)
	make_blade(_sword, weapon)
	_sword.visible = false


## The drawn sword, also used where it lies on the ground or shows in the inventory.
static func make_blade(parent: Node3D, id := "sword") -> void:
	var whirl := id == "whirl_sword"
	Art.soft(parent, Vector3(0.035, 0.16, 0.035), Vector3(0, 0.0, 0), WHIRL_GRIP if whirl else LEATHER)
	Art.soft(parent, Vector3(0.05, 0.045, 0.05), Vector3(0, 0.1, 0), BRASS)
	if whirl:
		# A guard swept into two curls, like something turning, round a red stone.
		for side in [-1.0, 1.0]:
			Art.capsule(parent, Vector3(0, -0.09, 0), Vector3(side * 0.13, -0.10 - side * 0.03, 0), 0.026, BRASS)
			Art.capsule(parent, Vector3(side * 0.13, -0.10 - side * 0.03, 0), Vector3(side * 0.17, -0.10 - side * 0.11, 0), 0.020, BRASS)
		Art.sphere(parent, 0.034, Vector3(0, -0.09, 0), WHIRL_GRIP, Vector3(1, 1, 1.2), 6)
	else:
		Art.soft(parent, Vector3(0.28, 0.05, 0.06), Vector3(0, -0.09, 0), BRASS)
	# Broad blade with a darker fuller and a pointed end.
	var flat := BLADE_LENGTH - POINT_LENGTH
	Art.box(parent, Vector3(0.1, flat, 0.024), Vector3(0, BLADE_TOP - flat * 0.5, 0), BLADE)
	Art.box(parent, Vector3(0.026, flat - 0.1, 0.03), Vector3(0, BLADE_TOP - 0.02 - (flat - 0.1) * 0.5, 0), BRASS if whirl else METAL)
	Art.cylinder(parent, 0.0, 0.0707, POINT_LENGTH, Vector3(0, BLADE_TOP - flat - POINT_LENGTH * 0.5, 0), BLADE, 2, Vector3(0, 0, 0)).scale = Vector3(0.72, 1, 0.17)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_F6:
			outfit = "wizard" if outfit == "ranger" else "ranger"
			_dress()
		elif event.physical_keycode == KEY_SPACE:
			request_jump()
		elif event.physical_keycode == KEY_SHIFT:
			request_roll()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		# A click while the mouse is free only recaptures it (handled by main).
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			request_attack()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			request_skill()
	elif event is InputEventJoypadButton and event.pressed:
		if event.button_index == JOY_BUTTON_X:
			request_attack()
		elif event.button_index == JOY_BUTTON_Y:
			request_skill()
		elif event.button_index == JOY_BUTTON_A:
			request_jump()
		elif event.button_index == JOY_BUTTON_B:
			request_roll()


## Presses are buffered briefly, so pressing just before landing still works.
func request_jump() -> void:
	_jump_buffer = 0.15


func request_roll() -> void:
	_roll_buffer = 0.15


func request_attack() -> void:
	_attack_buffer = 0.25


## The skill of the weapon in hand, if it has one.
func request_skill() -> void:
	if skill != "":
		_skill_buffer = 0.25


## Pay for an action. Like any good duel, the last sliver of stamina still buys one.
func _spend(cost: float) -> bool:
	if stamina <= 1.0:
		refused += 1
		return false
	stamina = maxf(stamina - cost, 0.0)
	_winded = STAMINA_DELAY
	return true


func is_dead() -> bool:
	return _dead


func is_attacking() -> bool:
	return _attack != ""


## The skill can cut in wherever the next swing of a combo could, and the combo goes on after it.
func _start_skill() -> void:
	_skill_buffer = 0.0
	if skill_wait > 0.0:
		return
	var due: String = Moves.MOVES[_attack].next if is_attacking() else (_combo_next if _combo_window > 0.0 else "")
	_after_skill = due if due != "" else Moves.MOVES[skill].next
	_start_attack(skill)
	if _attack == skill:
		skill_wait = skill_time


func _start_attack(name: String) -> void:
	if not _spend(Moves.MOVES[name].cost):
		_attack_buffer = 0.0
		return
	_attack = name
	_attack_t = 0.0
	_attack_buffer = 0.0
	_struck.clear()
	_drawn = sheathe_delay
	_attack_dir = _aim  # Set for the whole swing; the body whips round to it during the wind-up.
	var move: Dictionary = Moves.MOVES[name]
	if move.has("hop") and is_on_floor():
		velocity.y = move.hop
		floor_snap_length = 0.0


## Hit every enemy the live blade can reach, once per swing.
func _strike_enemies() -> void:
	if not attack_active:
		return
	var move: Dictionary = Moves.MOVES[_attack]
	var reach: float = move.get("reach", SWORD_REACH)
	for enemy: Node3D in get_tree().get_nodes_in_group("enemies"):
		if enemy in _struck or not enemy.is_alive():
			continue
		# Measured to its hide, which on a big body is well short of its middle.
		var to: Vector3 = enemy.nearest(global_position) - global_position
		var height := to.y
		to.y = 0.0
		if to.length() - enemy.kind.girth > reach or height > (2.1 if enemy.kind.flies else 1.3) or height < -1.3:
			continue
		# Swings cover the front; the spinning finisher hits all around.
		if to.length() > 0.4 and to.normalized().dot(_attack_dir) < move.get("arc", 0.15):
			continue
		if move.has("reach") and not _clear_to(enemy):
			continue
		_struck.append(enemy)
		_hit_stop = 0.05
		var damage: int = move.get("damage", 1)
		var stagger: float = move.get("poise", Stagger.damage(weapon_weight, move.active[0] * move.dur, move.get("stagger", 1.0)))
		var broke: bool = enemy.take_hit(global_position, damage, move.get("force", 4.0), stagger)
		get_tree().call_group("damage_numbers", "pop", enemy.hit_spot(global_position), damage, broke)


## Nothing solid in between, for cuts that go further than the blade.
func _clear_to(enemy: Node3D) -> bool:
	var chest := global_position + Vector3(0, 0.9, 0)
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(chest, enemy.hit_spot(chest), 1)).is_empty()


## Called by enemies. Returns false if the blow missed (rolling, or hit a moment ago).
## mercy: seconds of safety if poise holds; negative for the usual.
func take_hit(from: Vector3, damage: int, force := 5.5, stagger := 1000.0, mercy := -1.0) -> bool:
	if _dead or invulnerable or _mercy > 0.0:
		return false
	var away := global_position - from
	away.y = 0.0
	away = away.normalized()
	health = maxi(health - damage, 1 if cannot_die else 0)
	poise -= stagger
	_since_hit = 0.0
	_mercy = mercy if mercy >= 0.0 else MERCY_TIME
	_flash = 0.12
	Art.tint(_body, Color(1.0, 0.25, 0.2, 0.6))
	_winded = maxf(_winded, 0.3)
	if poise > 0.0 and health > 0:
		_flinch = 1.0  # Poise holds: it hurts, but whatever they were doing goes on.
		return true
	# Poise is spent: thrown back, facing the blow.
	poise = max_poise
	poise_breaks += 1
	if is_rolling():
		_end_roll()
	_attack = ""
	attack_active = false
	_hit_stop = 0.0
	_attack_buffer = 0.0
	_stagger = KNOCKBACK_TIME
	_attack_w = 0.0
	_mercy = KNOCKBACK_MERCY
	if away != Vector3.ZERO:
		rotation.y = atan2(away.x, away.z)
	velocity = away * (6.0 + force * 0.6) + Vector3.UP * 3.5
	floor_snap_length = 0.0
	if health == 0:
		_dead = true
		_fall = 0.0
		defeated.emit()
	return true


## Fell somewhere with no way out: put back on safe ground, worse for wear but never killed by it.
func return_to(at: Vector3, cost: int) -> void:
	var left := maxi(health - cost, 1)
	var rested := stamina
	var steady := poise
	revive(at)
	health = left
	stamina = rested
	poise = steady
	_attack = ""
	attack_active = false
	_roll_left = 0.0
	invulnerable = false


## Back on their feet at a spot, with full health.
func revive(at: Vector3) -> void:
	global_position = at
	velocity = Vector3.ZERO
	_break_off()
	health = max_health
	stamina = MAX_STAMINA
	poise = max_poise
	_flinch = 0.0
	skill_wait = 0.0
	_dead = false
	_attack_w = 0.0
	_stagger = 0.0
	_mercy = MERCY_TIME
	reset_physics_interpolation()


## Advance the current attack, chain buffered presses, or start a new attack.
func _update_attack(delta: float) -> void:
	_attack_buffer -= delta
	if is_attacking():
		if _hit_stop > 0.0:
			_hit_stop -= delta
			return
		_attack_t += delta
		var move: Dictionary = Moves.MOVES[_attack]
		var k: float = _attack_t / move.dur
		attack_active = k >= move.active[0] and k <= move.active[1]
		if _skill_buffer > 0.0 and k >= move.cancel and _attack != skill:
			_start_skill()
			return
		var next: String = _after_skill if _attack == skill else move.next
		if _attack_buffer > 0.0 and k >= move.cancel and next != "":
			_start_attack(next)
			return
		if k >= 1.0 and _attack_t > 0.0:
			_combo_next = next
			_combo_window = 0.3
			_attack = ""
			attack_active = false
		return
	_combo_window -= delta
	# An attack can cut off the end of a roll, springing up out of the kneel.
	if (_attack_buffer > 0.0 or (_skill_buffer > 0.0 and skill_wait <= 0.0)) and is_rolling() and 1.0 - _roll_left / roll_time >= roll_cancel:
		_end_roll()
	if _skill_buffer > 0.0 and is_on_floor() and not is_rolling():
		_start_skill()
		if is_attacking():
			return
	if _attack_buffer > 0.0 and is_on_floor() and not is_rolling():
		var speed := Vector2(velocity.x, velocity.z).length()
		var off := rad_to_deg(Vector3(velocity.x, 0.0, velocity.z).angle_to(_aim))
		if _run_up >= running_attack_run_up and speed > run_speed * running_attack_speed and off <= running_attack_angle + ANGLE_SLACK:
			_start_attack("run")
		elif _combo_window > 0.0 and _combo_next != "":
			_start_attack(_combo_next)
		else:
			_start_attack("slash1")


## Whether a roll may cut off the attack under way.
func _may_roll() -> bool:
	return not is_attacking() or _attack_t / Moves.MOVES[_attack].dur > minf(Moves.MOVES[_attack].cancel, 0.9)


## How the attack under way moves the hunter over the ground. dir: where the player steers.
func _attack_velocity(_dir: Vector3, _delta: float) -> Vector3:
	if _hit_stop > 0.0:
		return Vector3.ZERO
	var move: Dictionary = Moves.MOVES[_attack]
	return _attack_dir * Moves.lunge_speed(move, _attack_t / move.dur)


## An attack was cut short by a roll, or by coming back to life.
func _break_off() -> void:
	pass


func is_rolling() -> bool:
	return _roll_left > 0.0


## Finish a roll, handing its last pose to the attack blender so the body eases
## out of the kneel instead of snapping to the run or idle pose.
func _end_roll() -> void:
	if _roll_left > 0.0:
		_attack_pose = Moves.sample(Moves.ROLL, 1.0 - _roll_left / roll_time)
	else:
		_attack_pose = Moves.sample(Moves.ROLL, 1.0)
	_attack_pose.lean = wrapf(_attack_pose.lean, -PI, PI)
	_attack_w = 1.0
	_roll_left = 0.0
	invulnerable = false


func _read_input() -> Vector2:
	if test_input != Vector2.ZERO:
		return test_input
	var v := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		v.y += 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		v.y -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		v.x += 1.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		v.x -= 1.0
	# Gamepad left stick, with a dead zone.
	var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), -Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
	if stick.length() > 0.2:
		v += stick
	return v.limit_length(1.0)


func _physics_process(delta: float) -> void:
	var input := _read_input()
	# Move relative to the active camera, flattened onto the ground.
	var cam := get_viewport().get_camera_3d()
	var forward := Vector3.FORWARD
	var right := Vector3.RIGHT
	if cam:
		forward = -cam.global_basis.z
		forward.y = 0.0
		forward = forward.normalized()
		right = Vector3(-forward.z, 0.0, forward.x)
	var dir := right * input.x + forward * input.y
	if test_dir != Vector3.ZERO:
		dir = test_dir
	if cam and cam.get("aims_attacks") and test_dir == Vector3.ZERO:
		_aim = forward
	else:
		_aim = dir.normalized() if dir.length() > 0.1 else -global_basis.z
	_jump_buffer -= delta
	_roll_buffer -= delta
	_coyote = 0.12 if is_on_floor() else _coyote - delta

	_skill_buffer -= delta
	skill_wait = maxf(skill_wait - delta, 0.0)
	_mercy -= delta
	_stagger -= delta
	_since_hit += delta
	if _since_hit > POISE_DELAY:
		poise = minf(poise + POISE_REGEN * delta, max_poise)
	_winded -= delta
	if _winded <= 0.0 and not is_attacking() and not is_rolling():
		stamina = minf(stamina + stamina_regen * delta, MAX_STAMINA)
	if _stagger > 0.0 or _dead:
		dir = Vector3.ZERO
		_attack_buffer = 0.0
		_jump_buffer = 0.0
		_roll_buffer = 0.0
	else:
		_update_attack(delta)
		_strike_enemies()

	# Start a roll: in the stick direction, or straight ahead if none.
	# Swings are a commitment: a roll can only cut off the tail end of one.
	if _roll_buffer > 0.0 and not is_rolling() and is_on_floor() and _may_roll() and _spend(ROLL_COST):
		_roll_buffer = 0.0
		_break_off()
		_attack = ""
		attack_active = false
		_roll_left = roll_time
		_roll_dir = dir.normalized() if dir.length() > 0.1 else -global_basis.z
		rotation.y = atan2(-_roll_dir.x, -_roll_dir.z)

	if is_rolling():
		_roll_left -= delta
		var k := 1.0 - _roll_left / roll_time
		invulnerable = k > 0.05 and k < 0.55
		# Full speed through the dive and somersault, then slide to a stop while kneeling.
		var roll_v := _roll_dir * lerpf(roll_speed, roll_end_speed, smoothstep(0.55, 1.0, k))
		velocity.x = roll_v.x
		velocity.z = roll_v.z
		if _roll_left <= 0.0:
			_end_roll()
	elif _stagger > 0.0 or _dead:
		# Knocked back, skidding to a stop.
		var skid := Vector3(velocity.x, 0.0, velocity.z).move_toward(Vector3.ZERO, 18.0 * delta)
		velocity.x = skid.x
		velocity.z = skid.z
	elif is_attacking():
		# Attacks drive their own forward lunge.
		var lunge := _attack_velocity(dir, delta)
		velocity.x = lunge.x
		velocity.z = lunge.z
	else:
		# Constant acceleration toward the target velocity: quick starts, short stops, sharp turns.
		var target := dir * run_speed
		var rate := acceleration if dir.length() > 0.05 else deceleration
		if not is_on_floor():
			rate *= air_control
		var horizontal := Vector3(velocity.x, 0.0, velocity.z).move_toward(target, rate * delta)
		velocity.x = horizontal.x
		velocity.z = horizontal.z

	if is_on_floor() and velocity.y <= 0.0:
		velocity.y = 0.0
	else:
		velocity.y -= gravity * (fall_gravity_scale if velocity.y < 0.0 else 1.0) * delta
	if _jump_buffer > 0.0 and _coyote > 0.0 and not is_rolling() and not is_attacking() and _spend(JUMP_COST):
		_jump_buffer = 0.0
		_coyote = 0.0
		velocity.y = jump_velocity
		floor_snap_length = 0.0  # Don't snap back to the ground on takeoff.
	elif is_on_floor():
		floor_snap_length = 0.4
	# The model eases up onto ledges instead of popping.
	_step_offset -= Stepper.step_up(self, Vector3(velocity.x, 0.0, velocity.z) * delta, max_step)
	move_and_slide()
	var pace := Vector2(velocity.x, velocity.z).length()
	if is_attacking() or is_rolling() or _stagger > 0.0 or pace <= run_speed * running_attack_speed:
		_run_up = 0.0
	else:
		_run_up += pace * delta

	if is_attacking():
		rotation.y = lerp_angle(rotation.y, atan2(-_attack_dir.x, -_attack_dir.z), 1.0 - exp(-attack_turn_speed * delta))
	# Turn smoothly to face the way we're moving (rolls keep their heading).
	if dir.length() > 0.05 and not is_rolling() and not is_attacking():
		var target_yaw := atan2(-dir.x, -dir.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, 1.0 - exp(-turn_speed * delta))


func _process(delta: float) -> void:
	if _flash > 0.0:
		_flash -= delta
		if _flash <= 0.0:
			Art.tint(_body, Color.TRANSPARENT)
	if _dead:
		_animate_death(delta)
	elif _stagger > 0.0:
		_animate_knockback(delta)
	else:
		_animate_locomotion(delta)
		_animate_sword(delta)
	if _flinch > 0.0:
		_flinch = maxf(_flinch - delta * 5.0, 0.0)
		_body.transform *= Transform3D(Basis(Vector3.RIGHT, 0.2 * _flinch))
	_settle()
	_hold_weapon()
	_look.follow(delta, global_position.y if is_on_floor() else -INF)
	_update_trail()


## Thrown off the feet with arms flung wide, then skidding to a stop in a low crouch.
func _animate_knockback(delta: float) -> void:
	var k := 1.0 - _stagger / KNOCKBACK_TIME
	var thrown := 1.0 - smoothstep(0.3, 0.55, k)
	var crouch := smoothstep(0.3, 0.5, k) * (1.0 - smoothstep(0.75, 1.0, k))
	_step_offset = lerpf(_step_offset, 0.0, 1.0 - exp(-18.0 * delta))
	_lean = lerpf(_lean, 0.6 * thrown - 0.5 * crouch, 1.0 - exp(-25.0 * delta))
	_body.transform = Transform3D(Basis(Vector3.RIGHT, _lean), Vector3(0, -0.2 * crouch + _step_offset, 0))
	var e := 1.0 - exp(-22.0 * delta)
	_head.rotation = _head.rotation.lerp(Vector3(-0.5 * thrown + 0.3 * crouch, 0, 0), e)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		# In the air both legs trail in front; on landing one knee bends deep, the other braces.
		_legs[i].rotation = _legs[i].rotation.lerp(
			Vector3((0.9 if i == 0 else 0.5) * thrown + (1.35 if i == 0 else 0.1) * crouch, 0, side * 0.15), e)
		_knees[i].rotation.x = lerpf(_knees[i].rotation.x, -0.5 * thrown - (1.3 if i == 0 else 0.9) * crouch, e)
		_ankles[i].rotation.x = 0.0
		_blend_arm(i, Vector3(1.2 * thrown + 0.4 * crouch, 0, side * (1.1 * thrown + 0.7 * crouch)), 0.35, e)
	_sword.rotation = _sword.rotation.lerp(Vector3(-0.4, 0, 0), e)


## Buckle at the knees, then topple onto the back.
func _animate_death(delta: float) -> void:
	_fall += delta
	var buckle := smoothstep(0.0, 0.35, _fall)
	var topple := smoothstep(0.25, 0.85, _fall)
	topple *= topple
	_body.transform = Transform3D(Basis(Vector3.RIGHT, 1.5 * topple), Vector3(0, -0.2 * buckle * (1.0 - topple) + 0.2 * topple, 0))
	var e := 1.0 - exp(-10.0 * delta)
	_head.rotation = _head.rotation.lerp(Vector3(0.3 * topple, 0.4 * topple, 0), e)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		_legs[i].rotation = _legs[i].rotation.lerp(Vector3(0.9 * buckle * (1.0 - topple) + (0.25 if i == 0 else 0.0), 0, side * 0.2), e)
		_knees[i].rotation.x = lerpf(_knees[i].rotation.x, -1.6 * buckle * (1.0 - topple) - (0.7 if i == 0 else 0.1), e)
		_ankles[i].rotation.x = 0.0
		_blend_arm(i, Vector3(0.3, 0, side * 1.2 * topple), 0.3, e)
	_sword.rotation = _sword.rotation.lerp(Vector3(-0.35 * topple, 0, 0), e)  # Slips from the guard.


## Roll progress (0..1) for drawing, smoothed between physics ticks.
func _roll_time_visual() -> float:
	var left := _roll_left - Engine.get_physics_interpolation_fraction() * get_physics_process_delta_time()
	return clampf(1.0 - left / roll_time, 0.0, 1.0)


func _animate_locomotion(delta: float) -> void:
	_t += delta
	var speed := Vector2(velocity.x, velocity.z).length()
	var amount := clampf(speed / run_speed, 0.0, 1.0)
	var pace := clampf(speed / walk_speed, 0.0, 1.0)
	var grounded := is_on_floor()
	var ease_fast := 1.0 - exp(-16.0 * delta)
	_step_offset = lerpf(_step_offset, 0.0, 1.0 - exp(-18.0 * delta))
	if grounded and not _was_grounded:
		_land = 1.0
	_was_grounded = grounded
	_stance = lerpf(_stance, 1.0 - pace if grounded and not is_rolling() else 0.0, 1.0 - exp(-12.0 * delta))
	if is_rolling():
		_stance = 0.0
	# Parts only the guard moves; attacks take over the rest of the body themselves.
	var guard := _stance * (1.0 - _attack_w)
	_head.rotation = Vector3(0.06 + sin(_t * 1.3) * 0.03, -GUARD_TWIST + sin(_t * 0.7) * 0.07, 0) * guard
	for i in 2:
		_legs[i].rotation.z = (-1.0 if i == 0 else 1.0) * GUARD_SPREAD * guard
		_ankles[i].rotation = Vector3.ZERO
	_land = maxf(_land - delta * 6.0, 0.0)

	if is_rolling():
		# Dive roll: the body pitches forward around a pivot that drops from hip
		# height to a tight ball, so the somersault rolls along the ground.
		var t := _roll_time_visual()
		var p := Moves.sample(Moves.ROLL, t)
		var spin := Basis(Vector3.RIGHT, p.lean)
		var pivot := Vector3(0, p.pivot, 0)
		var curl := spin * Basis.from_scale(Vector3(1.0, p.squash, 1.0))
		_body.transform = Transform3D(curl, pivot - spin * pivot + Vector3(0, p.lift + p.drop + _step_offset, 0))
		_arms[1].rotation = Vector3(p.sx, p.sy, p.sz)
		_elbows[1].rotation.x = p.el
		_sword.rotation.x = p.wx
		_arms[0].rotation = Vector3(p.lx, 0.0, p.lz)
		_elbows[0].rotation.x = p.lel
		_legs[0].rotation.x = p.legl
		_legs[1].rotation.x = p.legr
		_knees[0].rotation.x = p.kneel
		_knees[1].rotation.x = p.kneer
		_lean = 0.0
		return

	if not grounded:
		# Airborne: one knee driven up, the other trailing, arms out for balance.
		var rising := clampf(velocity.y / jump_velocity, -1.0, 1.0)
		_legs[0].rotation.x = lerpf(_legs[0].rotation.x, 1.0, ease_fast)
		_legs[1].rotation.x = lerpf(_legs[1].rotation.x, -0.25, ease_fast)
		_knees[0].rotation.x = lerpf(_knees[0].rotation.x, -1.4, ease_fast)
		_knees[1].rotation.x = lerpf(_knees[1].rotation.x, -0.9, ease_fast)
		for i in 2:
			var side := -1.0 if i == 0 else 1.0
			_arms[i].rotation.x = lerpf(_arms[i].rotation.x, 0.3, ease_fast)
			_arms[i].rotation.z = lerpf(_arms[i].rotation.z, side * 0.7, ease_fast)
			_elbows[i].rotation.x = lerpf(_elbows[i].rotation.x, 0.6, ease_fast)
		_lean = lerpf(_lean, -0.2 * amount, ease_fast)
		_body.transform = Transform3D(Basis(Vector3.RIGHT, _lean), Vector3(0, _step_offset, 0))
		return

	# The leg cycle advances with distance covered, so planted feet keep pace with the ground.
	_stride += speed * delta * STRIDE_RATE
	var s := sin(_stride)
	var c := cos(_stride)
	# Stride grows from a walk to a long running stride.
	var amp := 0.5 * pace + 0.38 * amount
	_legs[0].rotation.x = s * amp
	_legs[1].rotation.x = -s * amp
	# Knees: soft while planted, folding hard as each leg swings through, so the
	# back foot kicks up behind when running.
	var fold := 0.6 + 1.3 * amount
	_knees[0].rotation.x = -(0.12 * pace + maxf(cos(_stride - 0.5), 0.0) * fold * pace) - 0.9 * _land
	_knees[1].rotation.x = -(0.12 * pace + maxf(-cos(_stride - 0.5), 0.0) * fold * pace) - 0.9 * _land
	# Arms pump against the legs with bent elbows.
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var swing := (-s if i == 0 else s) * amp * 1.1
		_arms[i].rotation.x = lerpf(_arms[i].rotation.x, swing, ease_fast)
		_arms[i].rotation.z = lerpf(_arms[i].rotation.z, side * 0.12 * amount, ease_fast)
		_elbows[i].rotation.x = lerpf(_elbows[i].rotation.x, 0.15 + 1.25 * amount, ease_fast)
	# Body: highest mid-flight when the legs are spread, lowest when a foot is
	# under the body; a crouch on landing; strong forward lean into the run.
	var bob := lerpf(absf(c) * 0.035 * pace, absf(s) * 0.09, amount) - 0.04 * amount
	var breathe := sin(_t * 2.0) * 0.012 * (1.0 - pace)
	var dip := -0.16 * _land * _land
	_lean = lerpf(_lean, lerpf(-0.42 * amount, GUARD_LEAN, _stance), 1.0 - exp(-10.0 * delta))
	var twist := s * 0.14 * amount
	var rock := sin(_t * 1.3) * 0.02  # Weight shifting between the feet.
	_body.transform = Transform3D(
		Basis.from_euler(Vector3(_lean, twist + GUARD_TWIST * _stance, 0)),
		Vector3(0, bob + breathe + dip - GUARD_CROUCH * _stance + _step_offset, 0))
	_guard_legs(HIP_HEIGHT - GUARD_CROUCH + breathe + dip, rock, guard)
	# Free hand up in front, ready to balance or grab; sword hand low by the hip.
	var sway := sin(_t * 2.0 - 0.6) * 0.05
	_blend_arm(0, Vector3(0.75 + sway, 0.25, -0.25), 1.25 + sway, _stance)
	_blend_arm(1, Vector3(0.1 - sway, 0.0, 0.42), 1.0 - sway, _stance)


## Bend the legs so both feet stay planted in the guard, however the body moves above them.
func _guard_legs(hip_height: float, rock: float, w: float) -> void:
	if w < 0.01:
		return
	for i in 2:
		var ahead: float = GUARD_FEET[i] + rock
		var down := hip_height - ANKLE_HEIGHT
		var d := clampf(Vector2(ahead, down).length(), 0.15, THIGH + SHIN - 0.002)
		var bend := PI - acos((THIGH * THIGH + SHIN * SHIN - d * d) / (2.0 * THIGH * SHIN))
		var hip := atan2(ahead, down) + acos((THIGH * THIGH + d * d - SHIN * SHIN) / (2.0 * THIGH * d))
		_legs[i].rotation.x = lerpf(_legs[i].rotation.x, hip - _lean, w)
		_knees[i].rotation.x = lerpf(_knees[i].rotation.x, -bend, w)
		_ankles[i].rotation.x = (bend - hip) * w  # Soles flat on the ground.


func _blend_arm(i: int, shoulder: Vector3, elbow: float, w: float) -> void:
	_arms[i].rotation = _arms[i].rotation.lerp(shoulder, w)
	_elbows[i].rotation.x = lerpf(_elbows[i].rotation.x, elbow, w)


func _enemy_near() -> bool:
	for enemy: Node3D in get_tree().get_nodes_in_group("enemies"):
		if enemy.is_alive() and enemy.global_position.distance_to(global_position) < ALERT_RANGE:
			return true
	return false


## Sword drawn/sheathed, the run-with-sword hold, and attack poses over locomotion.
func _animate_sword(delta: float) -> void:
	if not is_attacking():
		_drawn = maxf(_drawn - delta, 0.5 if _enemy_near() else 0.0)
	_sword.visible = _drawn > 0.0
	_sheathed_hilt.visible = not _sword.visible
	_drawn_w = lerpf(_drawn_w, 1.0 if _sword.visible and not is_rolling() else 0.0, 1.0 - exp(-12.0 * delta))
	var speed := Vector2(velocity.x, velocity.z).length()
	var amount := clampf(speed / run_speed, 0.0, 1.0)
	# Sword drawn but not swinging: on guard when standing, trailing low when running.
	if _drawn_w > 0.01 and not is_rolling():
		var hold := {}
		for key in Moves.RUN_HOLD:
			hold[key] = lerpf(Moves.READY[key], Moves.RUN_HOLD[key], amount)
		hold.sx += sin(_stride) * 0.2 * amount
		# Between the two the point passes underneath: lift the hand and tip the blade out, clear of the ground.
		var passing := sin(PI * amount)
		hold.el += 1.2 * passing
		hold.wz += 0.8 * passing
		_apply_arm(hold, _drawn_w)

	if is_attacking():
		var move: Dictionary = Moves.MOVES[_attack]
		# Sample between physics ticks so swings stay smooth at any frame rate.
		var t := _attack_t if _hit_stop > 0.0 else _attack_t + Engine.get_physics_interpolation_fraction() * get_physics_process_delta_time()
		_attack_pose = Moves.sample(move, clampf(t / move.dur, 0.0, 1.0))
		_attack_w = lerpf(_attack_w, 1.0, 1.0 - exp(-40.0 * delta))
	else:
		_attack_w = lerpf(_attack_w, 0.0, 1.0 - exp(-14.0 * delta))
	if _attack_w < 0.01 or _attack_pose.is_empty() or is_rolling():
		return
	_apply_pose(_attack_pose, _attack_w)


## Blend the whole body toward a pose; without `legs` they keep walking.
func _apply_pose(p: Dictionary, w: float, legs := true) -> void:
	_apply_arm(p, w)
	# Body: twist uses angle blending so the finisher's full spin doesn't unwind.
	var rot := _body.rotation
	var body_y := lerpf(_body.position.y, p.drop + _step_offset, w)
	var basis := Basis.from_euler(Vector3(lerpf(rot.x, p.lean, w), lerp_angle(rot.y, p.twist, w), 0.0))
	_body.transform = Transform3D(basis, Vector3(0, body_y, 0))
	_arms[0].rotation.x = lerpf(_arms[0].rotation.x, p.lx, w)
	_arms[0].rotation.z = lerpf(_arms[0].rotation.z, p.lz, w)
	_elbows[0].rotation.x = lerpf(_elbows[0].rotation.x, p.lel, w)
	if legs:
		_legs[0].rotation.x = lerpf(_legs[0].rotation.x, p.legl, w)
		_legs[1].rotation.x = lerpf(_legs[1].rotation.x, p.legr, w)
		_knees[0].rotation.x = lerpf(_knees[0].rotation.x, p.kneel, w)
		_knees[1].rotation.x = lerpf(_knees[1].rotation.x, p.kneer, w)


## Blend the sword arm (right shoulder, elbow, wrist) toward a pose.
func _apply_arm(p: Dictionary, w: float) -> void:
	var arm := _arms[1]
	arm.rotation = Vector3(
		lerpf(arm.rotation.x, p.sx, w),
		lerpf(arm.rotation.y, p.sy, w),
		lerpf(arm.rotation.z, p.sz, w))
	_elbows[1].rotation.x = lerpf(_elbows[1].rotation.x, p.el, w)
	_sword.rotation.x = lerpf(_sword.rotation.x, p.wx, w)
	_sword.rotation.z = lerpf(_sword.rotation.z, p.wz, w)


## Record the blade's position while it's live and redraw the fading ribbon.
func _update_trail() -> void:
	var live := false
	if is_attacking():
		var move: Dictionary = Moves.MOVES[_attack]
		var k: float = _attack_t / move.dur
		live = k >= move.active[0] - 0.1 and k <= move.active[1] + 0.05
	if live:
		var g := _sword.global_transform
		var tip := g * Vector3(0, BLADE_TOP - BLADE_LENGTH + 0.01, 0)
		if Moves.MOVES[_attack].has("reach"):
			# The wind off the blade, out to as far as it cuts.
			var mid := get_global_transform_interpolated().origin
			var out := Vector3(tip.x - mid.x, 0.0, tip.z - mid.z).normalized()
			var wide: float = Moves.MOVES[_attack].reach
			_trail_points.append([mid + out * 1.0 + Vector3(0, tip.y - mid.y, 0), mid + out * wide + Vector3(0, tip.y - mid.y, 0)])
		else:
			_trail_points.append([g * Vector3(0, -0.2, 0), tip])
		if _trail_points.size() > TRAIL_LENGTH:
			_trail_points.pop_front()
	elif not _trail_points.is_empty():
		_trail_points.pop_front()
	_trail_mesh.clear_surfaces()
	if _trail_points.size() < 2:
		return
	# Fast swings move the blade a long way between frames; a smooth curve
	# through the samples turns the ribbon into a clean arc instead of a polygon.
	var bases: Array[Vector3] = []
	var tips: Array[Vector3] = []
	var n := _trail_points.size()
	for i in n - 1:
		var i0 := maxi(i - 1, 0)
		var i3 := mini(i + 2, n - 1)
		for sub in TRAIL_SUBDIV:
			var u := float(sub) / TRAIL_SUBDIV
			bases.append(_trail_points[i][0].cubic_interpolate(_trail_points[i + 1][0], _trail_points[i0][0], _trail_points[i3][0], u))
			tips.append(_trail_points[i][1].cubic_interpolate(_trail_points[i + 1][1], _trail_points[i0][1], _trail_points[i3][1], u))
	bases.append(_trail_points[n - 1][0])
	tips.append(_trail_points[n - 1][1])
	_trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var m := tips.size()
	for i in m:
		# Oldest end fades out; the ribbon narrows toward the tip as it ages.
		var a := float(i) / float(m - 1)
		_trail_mesh.surface_set_color(Color(TRAIL, 0.0))
		_trail_mesh.surface_add_vertex(tips[i].lerp(bases[i], 0.2 + 0.6 * a))
		_trail_mesh.surface_set_color(Color(TRAIL, 0.8 * a * a))
		_trail_mesh.surface_add_vertex(tips[i])
	_trail_mesh.surface_end()
