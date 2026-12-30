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
const Motion = preload("res://scripts/hunter/motion.gd")
const Gait = preload("res://scripts/hunter/gait.gd")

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
## m/s² when speeding up or turning, and when stopping: low enough to see the weight shift, high enough to stay planted.
@export var acceleration := 40.0
@export var deceleration := 46.0
## Fraction of ground control kept in the air.
@export var air_control := 0.35
@export var turn_speed := 13.0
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
@export var running_attack_run_up := 1.08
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
var _chest: Node3D  # The waist: everything from the ribs up turns on it.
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
var _was_grounded := true
var _falling := 0.0
var _lean := 0.0
var _joints: Array[Node3D] = []
var _held_joints: Array[Transform3D] = []  # The joints when a roll or a fall began, to ease out of.
var _ease := 1.0
# The body as numbers (see motion.gd): what it's in, what it's going for, and what's left of the way.
var _gait := Gait.new()
var _pose := Motion.blank()
var _pose_speed := Motion.blank()
var _goal := Motion.blank()
var _slack := Motion.blank()
var _slack_speed := Motion.blank()
var _doing := ""
var _alert := 0.0  # 1 on guard, 0 at ease.
var _moves: Dictionary = Moves.MOVES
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
var _point_at := BLADE_TOP - BLADE_LENGTH + 0.01  # The point of it, along its own Y.
var _reach := SWORD_REACH
var _weight_felt := 0.05  # Seconds a swing hangs on what it hits.
var stowed: Array = []  # [guard, point] of a blade on the back, in body space at rest, that holds the cloak down. Empty without one.
var _sheathed_hilt: Node3D  # The sword on the back.
var _out := 0.0  # 0 with the sword on the back, 1 in the hand.
var _blade: Node3D  # The sword inside the hand, that comes there from the back.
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

# Standing guard: knees bent, left foot forward, shoulders turned, eyes ahead.
const THIGH := 0.335
const SHIN := 0.343  # Knee to ankle.
const HIP_HEIGHT := 0.755
const ANKLE_HEIGHT := 0.077
const UPPER_ARM := 0.223
const FOREARM := 0.216
const SHOULDER := Vector3(0.191, 1.126, 0.008)
const NECK := Vector3(0, 1.247, 0)
const WAIST := Vector3(0, 0.88, 0)
## The middle of the closed right fist, from the wrist.
const BACK_GRIP := Vector3(0.20, 1.335, 0.215)
const BACK_WAY := Vector3(-0.394, -0.918, 0.046)  # Which way the blade runs down it.
const REACH_BACK := {"sx": 2.75, "sy": 0.0, "sz": 0.25, "el": 2.0, "wx": 0.6, "wz": 0.0}
const FIST := Vector3(-0.027, -0.095, 0.0)
const MOST_WRIST := 1.25
## The poses were drawn for a hunter with shorter legs. Points of that frame and of this one,
## [height, thickness], for keeping whichever is lowest just as far off the ground.
const DRAWN_FOR := {"hip": 0.62, "thigh": 0.3, "shin": 0.21, "sole": 0.11, "trunk": [[0.62, 0.13], [1.0, 0.14], [1.32, 0.2]]}
const FRAME := {"hip": HIP_HEIGHT, "thigh": THIGH, "shin": SHIN, "sole": ANKLE_HEIGHT, "trunk": [[0.755, 0.12], [1.126, 0.13], [1.40, 0.17]]}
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
	_chest = _pivot(_body, WAIST)
	for side in [-1.0, 1.0]:
		var hip := _pivot(_body, Vector3(side * 0.081, HIP_HEIGHT, 0))
		var knee := _pivot(hip, Vector3(0, -THIGH, 0))
		_legs.append(hip)
		_knees.append(knee)
		_ankles.append(_pivot(knee, Vector3(0, -SHIN, 0)))
		var shoulder := _pivot(_chest, Vector3(side * SHOULDER.x, SHOULDER.y, SHOULDER.z) - WAIST)
		var elbow := _pivot(shoulder, Vector3(0, -UPPER_ARM, 0))
		_arms.append(shoulder)
		_elbows.append(elbow)
		_wrists.append(_pivot(elbow, Vector3(0, -FOREARM, 0)))
	_head = _pivot(_chest, NECK - WAIST)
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
	var joints: Array[Node3D] = [_body, _head, _legs[0], _legs[1], _knees[0], _knees[1], _ankles[0], _ankles[1], _arms[0], _arms[1], _elbows[0], _elbows[1], _wrists[0], _wrists[1], _chest]
	_joints = joints
	# The model is fitted to the joints at rest.
	for joint in joints:
		held.append(joint.transform)
		joint.basis = Basis.IDENTITY
	for i in 2:
		_arms[i].position = Vector3((2.0 * i - 1.0) * SHOULDER.x, SHOULDER.y, SHOULDER.z) - WAIST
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
	if not _blade or not _sword.visible:
		return
	_blade.transform = Transform3D.IDENTITY
	if _out < 1.0:
		# Over the shoulder on its way from the back to the hand, or home again.
		var back := _within(_chest) * on_back()
		var hand := _within(_sword)
		var u := smoothstep(0.25, 1.0, _out)
		var over := Basis.looking_at(-_chest.basis.z + Vector3(0.3, 0.8, 1.6), Vector3.RIGHT) * Basis(Vector3.RIGHT, PI * 0.5)
		var first := back.basis.get_rotation_quaternion().slerp(over.get_rotation_quaternion(), u)
		var last := over.get_rotation_quaternion().slerp(hand.basis.get_rotation_quaternion(), u)
		var at := back.origin.lerp(hand.origin, smoothstep(0.25, 0.55, _out))
		_blade.transform = hand.affine_inverse() * Transform3D(Basis(first.slerp(last, u)).scaled(Vector3.ONE * 0.8), at)


## Move the body up or down so that its lowest point is as far off the ground as the pose meant.
func _settle() -> void:
	# Feet placed by the gait are on the ground already.
	var share := 1.0 if is_rolling() or _stagger > 0.0 or _dead else _attack_w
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
	# On the back, hilt over the right shoulder.
	_sheathed_hilt = Node3D.new()
	_chest.add_child(_sheathed_hilt)
	_sheathed_hilt.transform = on_back().scaled_local(Vector3.ONE * 0.8)
	make_blade(_sheathed_hilt, weapon)
	stowed = _along_back(BLADE_LENGTH * 0.8 + 0.08)
	# The same sword drawn, in the right hand. The blade runs along -Y (continuing
	# the forearm); the wrist rotation angles it.
	_sword = Node3D.new()
	_sword.scale = Vector3.ONE * 0.8
	_elbows[1].add_child(_sword)
	_blade = Node3D.new()
	_sword.add_child(_blade)
	make_blade(_blade, weapon)
	_sword.visible = false


## Where a sword's grip is when it's on the back, from the chest: flat over the cloak, hilt above the
## right shoulder and point toward the left heel.
static func on_back() -> Transform3D:
	var edge := Vector3(BACK_WAY.y, -BACK_WAY.x, 0).normalized()
	return Transform3D(Basis(edge, -BACK_WAY, edge.cross(-BACK_WAY)).orthonormalized(), BACK_GRIP - WAIST)


static func _along_back(long: float) -> Array:
	return [BACK_GRIP + BACK_WAY * 0.10, BACK_GRIP + BACK_WAY * long]


## Whether the cloak has a blade lying on it.
func is_stowed() -> bool:
	return _out <= 0.0 and not stowed.is_empty()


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
	var due: String = _moves[_attack].next if is_attacking() else (_combo_next if _combo_window > 0.0 else "")
	_after_skill = due if due != "" else _moves[skill].next
	_start_attack(skill)
	if _attack == skill:
		skill_wait = skill_time


func _start_attack(name: String) -> void:
	if not _spend(_moves[name].cost):
		_attack_buffer = 0.0
		return
	_attack = name
	_attack_t = 0.0
	_attack_buffer = 0.0
	_struck.clear()
	_drawn = sheathe_delay
	_attack_dir = _aim  # Set for the whole swing; the body whips round to it during the wind-up.
	var move: Dictionary = _moves[name]
	if move.has("hop") and is_on_floor():
		velocity.y = move.hop
		floor_snap_length = 0.0


## Hit every enemy the live blade can reach, once per swing.
func _strike_enemies() -> void:
	if not attack_active:
		return
	var move: Dictionary = _moves[_attack]
	var reach: float = move.get("reach", _reach)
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
		_hit_stop = _weight_felt
		_on_strike(enemy)
		var damage: int = move.get("damage", 1)
		var stagger: float = move.get("poise", Stagger.damage(weapon_weight, move.active[0] * move.dur, move.get("stagger", 1.0)))
		var broke: bool = enemy.take_hit(global_position, damage, move.get("force", 4.0), stagger)
		get_tree().call_group("damage_numbers", "pop", enemy.hit_spot(global_position), damage, broke)


func _on_strike(_enemy: Node3D) -> void:
	pass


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
		var move: Dictionary = _moves[_attack]
		var k: float = _attack_t / move.dur
		attack_active = k >= move.active[0] and k <= move.active[1]
		_steer_attack(move, k, delta)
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


## Slow weapons can still be turned while they are being raised.
func _steer_attack(_move: Dictionary, _k: float, _delta: float) -> void:
	pass


## Whether a roll may cut off the attack under way.
func _may_roll() -> bool:
	return not is_attacking() or _attack_t / _moves[_attack].dur > minf(_moves[_attack].cancel, 0.9)


## How the attack under way moves the hunter over the ground. dir: where the player steers.
func _attack_velocity(_dir: Vector3, _delta: float) -> Vector3:
	if _hit_stop > 0.0:
		return Vector3.ZERO
	var move: Dictionary = _moves[_attack]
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
		_hold_joints()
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
	if _dead or _stagger > 0.0:
		if _doing != "down":
			_hold_joints()
		_doing = "down"
		if _dead:
			_animate_death(delta)
		else:
			_animate_knockback(delta)
		_chest.basis = _chest.basis.slerp(Basis.IDENTITY, 1.0 - exp(-14.0 * delta)).orthonormalized()
		_ease_in(delta)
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
		_ankles[i].rotation = Vector3.ZERO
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
		_ankles[i].rotation = Vector3.ZERO
		_blend_arm(i, Vector3(0.3, 0, side * 1.2 * topple), 0.3, e)
	_sword.rotation = _sword.rotation.lerp(Vector3(-0.35 * topple, 0, 0), e)  # Slips from the guard.


## Roll progress (0..1) for drawing, smoothed between physics ticks.
func _roll_time_visual() -> float:
	var left := _roll_left - Engine.get_physics_interpolation_fraction() * get_physics_process_delta_time()
	return clampf(1.0 - left / roll_time, 0.0, 1.0)


func _animate_locomotion(delta: float) -> void:
	_t += delta
	var grounded := is_on_floor()
	_step_offset = lerpf(_step_offset, 0.0, 1.0 - exp(-18.0 * delta))
	if grounded and not _was_grounded:
		_gait.land(_falling)
		_gait.changed = true
	_falling = maxf(-velocity.y, 0.0)
	if is_rolling():
		_was_grounded = grounded
		_doing = "roll"
		_animate_roll()
		_ease_in(delta)
		return
	var drawn := get_global_transform_interpolated()
	_alert = lerpf(_alert, 1.0 if _on_guard() else 0.0, 1.0 - exp(-5.0 * delta))
	var goal := Motion.blank()
	var doing := "stand"
	if grounded:
		_place_feet()
		if not _was_grounded or _doing == "roll" or _doing == "down":
			_gait.reset()
		_gait.update(goal, _pose, drawn, velocity, _ground_under, delta)
		_stride = _gait.phase * TAU
		var rest: float = 1.0 - (_gait.pace if _gait.striding else 0.0)
		goal[Motion.HY] -= lerpf(0.045, 0.09, _alert) * rest
		goal[Motion.H_YAW] += lerpf(-0.14, GUARD_TWIST, _alert) * rest
		goal[Motion.H_PITCH] += lerpf(-0.03, GUARD_LEAN, _alert) * rest
		goal[Motion.C_YAW] += -0.10 * _alert * rest
		if _gait.striding:
			doing = "stride"
	else:
		_gait.reset()
		_animate_air(goal)
		doing = "air"
	_was_grounded = grounded
	doing = _shape(goal, doing, delta)
	_blend_to(goal, doing, delta)
	_apply_body(_pose)
	_swing_arms(delta, grounded)


## For weapons that move the whole body their own way: change the pose, and return a name for what
## the hunter is doing. The body flows from one thing into the next whenever the name changes.
func _shape(_goal: PackedFloat32Array, doing: String, _delta: float) -> String:
	return doing


## Where the feet stand when they come to rest.
func _place_feet() -> void:
	_gait.step_only = false
	_gait.step_time = 0.27
	_gait.stand_left = Vector3(-0.115, -0.11, 0.10).lerp(Vector3(-0.13, -0.23, 0.08), _alert)
	_gait.stand_right = Vector3(0.125, 0.09, -0.40).lerp(Vector3(0.14, 0.19, -0.75), _alert)


func _on_guard() -> bool:
	return _drawn > 0.0


## Height of the ground at a place, for the feet to stand on.
func _ground_under(at: Vector3) -> float:
	var from := Vector3(at.x, global_position.y + 0.65, at.z)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3(0, -1.25, 0), 1))
	return hit.position.y if hit else global_position.y


## One knee driven up on the way up; both legs reach for the ground on the way down.
func _animate_air(p: PackedFloat32Array) -> void:
	var fast := clampf(Vector2(velocity.x, velocity.z).length() / run_speed, 0.0, 1.0)
	var reach := smoothstep(3.0, -8.0, velocity.y)
	p[Motion.H_PITCH] = lerpf(-0.06, -0.18, fast) + reach * 0.10
	p[Motion.C_PITCH] = lerpf(0.04, -0.20, reach)
	p[Motion.H_YAW] = 0.10
	p[Motion.C_YAW] = -0.22
	Motion.put(p, Motion.LFX, Vector3(-0.09, 0.40, -0.24).lerp(Vector3(-0.10, 0.10, -0.24 * fast - 0.10), reach))
	Motion.put(p, Motion.RFX, Vector3(0.09, 0.20, 0.34 * fast + 0.10).lerp(Vector3(0.11, 0.14, 0.16), reach))
	p[Motion.LF_PITCH] = lerpf(-0.25, 0.12, reach)
	p[Motion.RF_PITCH] = lerpf(-0.95, -0.40, reach)


## Dive roll: the body pitches forward around a pivot that drops from hip
## height to a tight ball, so the somersault rolls along the ground.
func _animate_roll() -> void:
	var p := Moves.sample(Moves.ROLL, _roll_time_visual())
	var spin := Basis(Vector3.RIGHT, p.lean)
	var pivot := Vector3(0, p.pivot, 0)
	var curl := spin * Basis.from_scale(Vector3(1.0, p.squash, 1.0))
	_body.transform = Transform3D(curl, pivot - spin * pivot + Vector3(0, p.lift + p.drop + _step_offset, 0))
	# The back rounds into the ball.
	_chest.basis = Basis(Vector3.RIGHT, -0.45 * (1.0 - p.squash) / 0.4)
	_head.rotation = Vector3(-0.5 * (1.0 - p.squash) / 0.4, 0, 0)
	_arms[1].rotation = Vector3(p.sx, p.sy, p.sz)
	_elbows[1].rotation = Vector3(p.el, 0, 0)
	_sword.rotation.x = p.wx
	_arms[0].rotation = Vector3(p.lx, 0.0, p.lz)
	_elbows[0].rotation = Vector3(p.lel, 0, 0)
	for i in 2:
		_legs[i].rotation = Vector3(p.legl if i == 0 else p.legr, 0, 0)
		_knees[i].rotation = Vector3(p.kneel if i == 0 else p.kneer, 0, 0)
		_ankles[i].rotation = Vector3.ZERO
	_lean = 0.0


## Take over smoothly from however the joints were a moment ago.
func _hold_joints() -> void:
	_held_joints.clear()
	for joint in _joints:
		_held_joints.append(joint.transform.orthonormalized())
	_ease = 0.0


func _ease_in(delta: float) -> void:
	_ease += delta / 0.10
	if _ease >= 1.0 or _held_joints.is_empty():
		return
	var u := smoothstep(0.0, 1.0, _ease)
	for i in _joints.size():
		_joints[i].transform = _held_joints[i].interpolate_with(_joints[i].transform.orthonormalized(), u)


## Move toward a pose. When the hunter starts something else, the difference between the two poses
## fades away, along with the speed every part was moving at, instead of being cut off.
func _blend_to(goal: PackedFloat32Array, doing: String, delta: float) -> void:
	delta = maxf(delta, 0.0001)
	if _doing == "roll" or _doing == "down":
		_read_joints()
	if doing != _doing or (_gait.changed and is_on_floor()):
		for i in Motion.COUNT:
			_slack[i] = _pose[i] - goal[i]
			_slack_speed[i] = clampf(_pose_speed[i] - (goal[i] - _goal[i]) / delta if doing == _doing else _pose_speed[i], -6.0, 6.0)
		_gait.changed = false
	_doing = doing
	_goal = goal
	for i in Motion.COUNT:
		var quick := _quick(i)
		# Critically damped: the slack goes as fast as it can without swinging past.
		var push := _slack_speed[i] + quick * _slack[i]
		var fade := exp(-quick * delta)
		_slack[i] = (_slack[i] + push * delta) * fade
		_slack_speed[i] = (_slack_speed[i] - quick * push * delta) * fade
		var now := goal[i] + _slack[i]
		_pose_speed[i] = (now - _pose[i]) / delta
		_pose[i] = now


## How fast each part of the body catches up with a change.
func _quick(channel: int) -> float:
	return 17.0 if channel >= Motion.LFX and channel <= Motion.RF_YAW else 11.0


## The pose the joints are in, after something else has been turning them.
func _read_joints() -> void:
	var turned := _body.basis.orthonormalized()
	Motion.put(_pose, Motion.HX, _body.transform * Vector3(0, HIP_HEIGHT, 0) - Vector3(0, HIP_HEIGHT, 0))
	Motion.put(_pose, Motion.H_PITCH, turned.get_euler())
	Motion.put(_pose, Motion.C_PITCH, _chest.basis.get_euler())
	for i in 2:
		var ankle := _within(_ankles[i])
		var k: int = Motion.FEET[i]
		var turn := ankle.basis.orthonormalized().get_euler()
		Motion.put(_pose, k, ankle.origin - Vector3(0, ANKLE_HEIGHT, 0))
		_pose[k + 1] = maxf(_pose[k + 1], 0.0)
		_pose[k + 3] = clampf(turn.x, -1.2, 0.6)
		_pose[k + 4] = clampf(turn.y, -1.0, 1.0)
	_pose[Motion.N_PITCH] = 0.0
	_pose[Motion.N_YAW] = 0.0
	Motion.put(_pose, Motion.LHX, _within(_wrists[0]).origin)
	_pose_speed.fill(0.0)


## Where a joint is, from the hunter's own spot on the ground.
func _within(joint: Node3D) -> Transform3D:
	var at := Transform3D.IDENTITY
	while joint != self:
		at = joint.transform * at
		joint = joint.get_parent()
	return at


## Set the hips, chest and head, and bend the legs so the feet are where the pose has them.
func _apply_body(p: PackedFloat32Array) -> void:
	var turn := Basis.from_euler(Motion.get3(p, Motion.H_PITCH))
	var middle := Vector3(0, HIP_HEIGHT, 0)
	var hips := middle + Motion.get3(p, Motion.HX) + Vector3(0, _step_offset, 0)
	var ankles: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var soles: Array[Basis] = [Basis.IDENTITY, Basis.IDENTITY]
	for i in 2:
		var k: int = Motion.FEET[i]
		var pitch := p[k + 3]
		var flat := Basis(Vector3.UP, p[k + 4])
		soles[i] = flat * Basis(Vector3.RIGHT, pitch)
		# It rolls over the ball of the foot, or back on the heel.
		var hinge := Vector3(0, 0, -Gait.TOE if pitch < 0.0 else Gait.HEEL)
		ankles[i] = Motion.get3(p, k) + flat * hinge + soles[i] * (Vector3(0, ANKLE_HEIGHT, 0) - hinge)
		# Sink until a leg with its foot on the ground can reach it.
		var hip := hips + turn * (_legs[i].position - middle)
		var gap := Vector2(ankles[i].x - hip.x, ankles[i].z - hip.z).length()
		var tall := sqrt(maxf(pow((THIGH + SHIN) * 0.985, 2.0) - gap * gap, 0.09))
		hips.y -= maxf(hip.y - ankles[i].y - tall, 0.0) * _firm(i)
	_body.transform = Transform3D(turn, hips - turn * middle)
	_chest.basis = Basis.from_euler(Motion.get3(p, Motion.C_PITCH))
	var upper := turn * _chest.basis
	var look := (upper.inverse() * Basis.from_euler(Vector3(p[Motion.N_PITCH], p[Motion.N_YAW], 0))).get_rotation_quaternion()
	_head.quaternion = Quaternion.IDENTITY.slerp(look, minf(1.0, 1.05 / maxf(look.get_angle(), 0.01)))
	for i in 2:
		var hip := _body.transform * _legs[i].position
		var ahead := (soles[i] * Vector3.FORWARD).slerp(turn * Vector3.FORWARD, 0.5)
		var knee := Motion.bend(hip, ankles[i], THIGH, SHIN, ahead)
		var right := (ankles[i] - hip).cross(ahead)
		var thigh := Motion.hang(knee - hip, right)
		var shin := Motion.hang(ankles[i] - knee, right)
		_legs[i].basis = turn.inverse() * thigh
		_knees[i].basis = thigh.inverse() * shin
		_ankles[i].basis = shin.inverse() * soles[i]


## How far the hips give way for a foot that can't reach the ground.
func _firm(i: int) -> float:
	return 0.0 if _doing == "air" else (_gait.contact[i] * (0.35 if _gait.striding else 1.0))


## Arms for weapons held in one hand: pumping against the legs, or up on guard.
func _swing_arms(delta: float, grounded: bool) -> void:
	var fast := 1.0 - exp(-16.0 * delta)
	if not grounded:
		for i in 2:
			var side := -1.0 if i == 0 else 1.0
			_blend_arm(i, Vector3(0.3, 0, side * 0.7), 0.6, fast)
		return
	var moving: float = _gait.pace if _gait.striding else 0.0
	_stance = lerpf(_stance, 1.0 - moving, 1.0 - exp(-12.0 * delta))
	# A touch behind the legs, as arms are.
	var s := sin(_stride - TAU * 0.5 * _gait._duty() - 0.35)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var swing: float = -side * -s * lerpf(0.42, 0.95, _gait.amount) * moving
		_blend_arm(i, Vector3(swing - 0.15 * _gait.amount, 0, side * lerpf(0.10, 0.20, _gait.amount)), 0.25 + 1.15 * _gait.amount + swing * 0.25, fast)
	# Free hand up in front, ready to balance or grab; sword hand low by the hip.
	var sway := sin(_t * 1.75 - 0.6) * 0.05
	var up := _stance * lerpf(0.35, 1.0, _alert)
	_blend_arm(0, Vector3(0.75 + sway, 0.25, -0.25), 1.25 + sway, up)
	_blend_arm(1, Vector3(0.1 - sway, 0.0, 0.42), 1.0 - sway, up)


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
	# Drawn quicker in the middle of a swing.
	_out = move_toward(_out, 1.0 if _drawn > 0.0 else 0.0, delta / (0.13 if is_attacking() else (0.36 if _drawn > 0.0 else 0.55)))
	_sword.visible = _out > 0.0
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
		_apply_arm(REACH_BACK, smoothstep(0.0, 0.35, _out) * (1.0 - smoothstep(0.55, 1.0, _out)) * (1.0 - _attack_w))

	if is_attacking():
		var move: Dictionary = _moves[_attack]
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
	var at := _body.position.lerp(Vector3(0, p.drop + _step_offset, 0), w)
	_chest.basis = _chest.basis.slerp(Basis.from_euler(Vector3(p.lean * 0.35, wrapf(p.twist, -PI, PI) * 0.35, 0)), w).orthonormalized()
	var basis := Basis.from_euler(Vector3(lerpf(rot.x, p.lean * 0.65, w), lerp_angle(rot.y, p.twist - wrapf(p.twist, -PI, PI) * 0.35, w), rot.z * (1.0 - w)))
	_body.transform = Transform3D(basis, at)
	_arms[0].rotation.x = lerpf(_arms[0].rotation.x, p.lx, w)
	_arms[0].rotation.z = lerpf(_arms[0].rotation.z, p.lz, w)
	_elbows[0].rotation.x = lerpf(_elbows[0].rotation.x, p.lel, w)
	if legs:
		_legs[0].rotation.x = lerpf(_legs[0].rotation.x, p.legl, w)
		_legs[1].rotation.x = lerpf(_legs[1].rotation.x, p.legr, w)
		_knees[0].rotation.x = lerpf(_knees[0].rotation.x, p.kneel, w)
		_knees[1].rotation.x = lerpf(_knees[1].rotation.x, p.kneer, w)
		for i in 2:
			_legs[i].rotation.y *= 1.0 - w
			_legs[i].rotation.z *= 1.0 - w
			_ankles[i].basis = _ankles[i].basis.slerp(Basis.IDENTITY, w)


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
		var move: Dictionary = _moves[_attack]
		var k: float = _attack_t / move.dur
		live = k >= move.active[0] - 0.1 and k <= move.active[1] + 0.05
	if live:
		var g := _sword.global_transform
		var tip := g * Vector3(0, _point_at, 0)
		if _moves[_attack].has("reach"):
			# The wind off the blade, out to as far as it cuts.
			var mid := get_global_transform_interpolated().origin
			var out := Vector3(tip.x - mid.x, 0.0, tip.z - mid.z).normalized()
			var wide: float = _moves[_attack].reach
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
