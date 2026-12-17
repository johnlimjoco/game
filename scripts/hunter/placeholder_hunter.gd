extends CharacterBody3D
## Playable placeholder hunter: a ranger in a moss-green hooded cloak and leather armor,
## with a longbow and quiver on the back and a sword at the hip.
## Run (walk with a light stick tilt), jump, dodge roll and sword attacks, camera-relative, all animated by code.
## Faces local -Z.

const Art = preload("res://scripts/core/art.gd")
const Moves = preload("res://scripts/hunter/sword_moves.gd")

const CLOAK := Color(0.27, 0.36, 0.21)
const CLOAK_DARK := Color(0.19, 0.26, 0.15)
const LEATHER := Color(0.42, 0.29, 0.18)
const LEATHER_DARK := Color(0.26, 0.18, 0.12)
const CLOTH := Color(0.32, 0.30, 0.24)
const SKIN := Color(0.80, 0.64, 0.52)
const METAL := Color(0.50, 0.50, 0.52)
const WOOD := Color(0.45, 0.31, 0.19)
const FLETCH := Color(0.85, 0.84, 0.78)
const BLADE := Color(0.78, 0.80, 0.84)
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

## True while the blade is live in a swing (for hit detection later).
var attack_active := false

## True during the middle of a roll: attacks will pass through (for later combat).
var invulnerable := false

## Scripted input for automated tests (x = right, y = forward). Zero means use the player's input.
var test_input := Vector2.ZERO
## Scripted world-space direction for automated tests; overrides camera-relative input.
var test_dir := Vector3.ZERO

var _body: Node3D
var _cloak: Node3D
var _legs: Array[Node3D] = []  # Hip pivots.
var _knees: Array[Node3D] = []
var _arms: Array[Node3D] = []  # Shoulder pivots.
var _elbows: Array[Node3D] = []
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
# Attacks.
var _attack := ""  # Name of the move playing, or "" when not attacking.
var _attack_t := 0.0  # Seconds into the move.
var _attack_dir := Vector3.FORWARD
var _attack_buffer := 0.0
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
var _trail_points: Array = []  # [base, tip] world positions, newest last.

## Leg-cycle radians per meter travelled, tuned so planted feet don't slide.
const STRIDE_RATE := 3.0


func _ready() -> void:
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.6
	var cs := CollisionShape3D.new()
	cs.shape = capsule
	cs.position.y = 0.8
	add_child(cs)
	floor_snap_length = 0.4
	floor_max_angle = deg_to_rad(50.0)
	_build_model()


func _build_model() -> void:
	# Chunky storybook proportions, about four heads tall: big hooded head,
	# short sturdy legs, big boots, and a short cloak that ends at the hips
	# so the legs and their contact with the ground are always visible.
	_body = Node3D.new()
	add_child(_body)
	# Legs: thigh -> knee joint -> boot. Foot soles sit at y = 0 when standing.
	for side in [-1.0, 1.0]:
		var hip := Node3D.new()
		hip.position = Vector3(side * 0.11, 0.62, 0)
		_body.add_child(hip)
		Art.capsule(hip, Vector3.ZERO, Vector3(0, -0.28, 0), 0.085, CLOTH)
		var knee := Node3D.new()
		knee.position = Vector3(0, -0.3, 0)
		hip.add_child(knee)
		Art.capsule(knee, Vector3(0, -0.02, 0), Vector3(0, -0.2, 0), 0.092, LEATHER_DARK)
		Art.soft(knee, Vector3(0.2, 0.06, 0.2), Vector3(0, -0.03, 0), LEATHER)
		Art.soft(knee, Vector3(0.16, 0.11, 0.27), Vector3(0, -0.26, -0.05), LEATHER_DARK)
		_legs.append(hip)
		_knees.append(knee)
	# Hips and leather jerkin, belt with pouches.
	Art.soft(_body, Vector3(0.36, 0.2, 0.26), Vector3(0, 0.66, 0), CLOTH)
	Art.soft(_body, Vector3(0.42, 0.42, 0.3), Vector3(0, 0.87, 0), LEATHER)
	Art.soft(_body, Vector3(0.15, 0.36, 0.31), Vector3(0, 0.88, -0.005), LEATHER_DARK)
	Art.soft(_body, Vector3(0.44, 0.07, 0.32), Vector3(0, 0.68, 0), LEATHER_DARK)
	Art.soft(_body, Vector3(0.07, 0.06, 0.04), Vector3(0, 0.68, -0.17), METAL)
	for side in [-1.0, 1.0]:
		Art.soft(_body, Vector3(0.1, 0.11, 0.07), Vector3(side * 0.17, 0.63, -0.15), LEATHER)
	# Big head in a deep hood with a pointed tip; the hood's cowl falls softly onto the shoulders.
	Art.sphere(_body, 0.08, Vector3(0, 1.08, 0), SKIN, Vector3.ONE, 6)
	Art.sphere(_body, 0.2, Vector3(0, 1.28, -0.02), SKIN, Vector3(1, 1.02, 1), 8)
	Art.sphere(_body, 0.245, Vector3(0, 1.31, 0.04), CLOAK, Vector3(1.05, 1.05, 1.08), 8)
	Art.cylinder(_body, 0.12, 0.0, 0.32, Vector3(0, 1.43, 0.26), CLOAK_DARK, 6, Vector3(62, 0, 0))
	Art.soft(_body, Vector3(0.4, 0.16, 0.3), Vector3(0, 1.07, 0.05), CLOAK)
	Art.soft(_body, Vector3(0.3, 0.22, 0.16), Vector3(0, 1.12, 0.14), CLOAK_DARK)
	# Arms: pauldron, sleeve -> elbow joint -> bracer and hand.
	for side in [-1.0, 1.0]:
		Art.sphere(_body, 0.11, Vector3(side * 0.24, 1.0, 0), LEATHER_DARK, Vector3(1.2, 0.75, 1.1), 6)
		var shoulder := Node3D.new()
		shoulder.position = Vector3(side * 0.25, 0.98, 0)
		_body.add_child(shoulder)
		Art.capsule(shoulder, Vector3.ZERO, Vector3(side * 0.02, -0.19, 0), 0.062, CLOTH)
		var elbow := Node3D.new()
		elbow.position = Vector3(side * 0.02, -0.2, 0)
		shoulder.add_child(elbow)
		Art.capsule(elbow, Vector3.ZERO, Vector3(side * 0.01, -0.16, 0), 0.064, LEATHER)
		Art.sphere(elbow, 0.062, Vector3(side * 0.01, -0.23, -0.01), SKIN, Vector3(0.9, 1.1, 1.0), 6)
		_arms.append(shoulder)
		_elbows.append(elbow)
	# Short cloak from the shoulders to the hips, flaring to a darker hem.
	_cloak = Node3D.new()
	_cloak.position = Vector3(0, 1.04, 0.1)
	_body.add_child(_cloak)
	var drape := Art.cylinder(_cloak, 0.36, 0.24, 0.5, Vector3(0, -0.25, 0.03), CLOAK, 7)
	drape.scale = Vector3(1, 1, 0.6)
	var hem := Art.cylinder(_cloak, 0.37, 0.35, 0.08, Vector3(0, -0.52, 0.03), CLOAK_DARK, 7)
	hem.scale = Vector3(1, 1, 0.61)
	# Longbow slung across the back.
	var bow := Node3D.new()
	bow.position = Vector3(-0.04, 0.84, 0.3)
	bow.rotation_degrees = Vector3(0, 0, -26)
	bow.scale = Vector3.ONE * 0.72
	_body.add_child(bow)
	var prev := Vector3(0, -0.8, 0)
	for k in range(1, 5):
		var y := -0.8 + k * 0.4
		var p := Vector3(-0.15 * (1.0 - pow(y / 0.8, 2.0)), y, 0)
		Art.place_between(Art.cylinder(bow, 0.028, 0.028, 1.0, Vector3.ZERO, WOOD, 5), prev, p)
		prev = p
	Art.soft(bow, Vector3(0.06, 0.16, 0.06), Vector3(-0.15, 0, 0), LEATHER_DARK)
	Art.place_between(Art.cylinder(bow, 0.008, 0.008, 1.0, Vector3.ZERO, FLETCH, 4), Vector3(0, -0.8, 0), Vector3(0, 0.8, 0))
	# Quiver over the right shoulder.
	var quiver := Node3D.new()
	quiver.position = Vector3(0.12, 0.92, 0.3)
	quiver.rotation_degrees = Vector3(0, 0, -20)
	quiver.scale = Vector3.ONE * 0.78
	_body.add_child(quiver)
	Art.cylinder(quiver, 0.085, 0.095, 0.62, Vector3.ZERO, LEATHER_DARK, 6)
	for k in 3:
		var x := (k - 1) * 0.04
		Art.cylinder(quiver, 0.012, 0.012, 0.2, Vector3(x, 0.4, 0), WOOD, 4)
		Art.soft(quiver, Vector3(0.05, 0.09, 0.012), Vector3(x, 0.46, 0), FLETCH)
	# Sword at the left hip, hilt forward.
	var sword := Node3D.new()
	sword.position = Vector3(-0.25, 0.68, 0.0)
	sword.rotation_degrees = Vector3(-28, 0, -6)
	sword.scale = Vector3.ONE * 0.8
	_body.add_child(sword)
	Art.soft(sword, Vector3(0.08, 0.72, 0.045), Vector3(0, -0.4, 0), LEATHER_DARK)
	Art.soft(sword, Vector3(0.09, 0.06, 0.055), Vector3(0, -0.74, 0), METAL)
	_sheathed_hilt = Node3D.new()
	sword.add_child(_sheathed_hilt)
	Art.soft(_sheathed_hilt, Vector3(0.22, 0.035, 0.05), Vector3(0, 0.0, 0), METAL)
	Art.soft(_sheathed_hilt, Vector3(0.035, 0.16, 0.035), Vector3(0, 0.1, 0), LEATHER)
	Art.soft(_sheathed_hilt, Vector3(0.05, 0.045, 0.05), Vector3(0, 0.2, 0), METAL)
	# The same sword drawn, in the right hand. The blade runs along -Y (continuing
	# the forearm); the wrist rotation angles it.
	_sword = Node3D.new()
	_sword.position = Vector3(0.01, -0.23, -0.01)
	_sword.scale = Vector3.ONE * 0.8
	_elbows[1].add_child(_sword)
	Art.soft(_sword, Vector3(0.035, 0.16, 0.035), Vector3(0, 0.0, 0), LEATHER)
	Art.soft(_sword, Vector3(0.05, 0.045, 0.05), Vector3(0, 0.1, 0), METAL)
	Art.soft(_sword, Vector3(0.24, 0.035, 0.05), Vector3(0, -0.09, 0), METAL)
	Art.soft(_sword, Vector3(0.09, 0.74, 0.022), Vector3(0, -0.48, 0), BLADE)
	_sword.visible = false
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


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_SPACE:
			request_jump()
		elif event.physical_keycode == KEY_SHIFT:
			request_roll()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		# A click while the mouse is free only recaptures it (handled by main).
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			request_attack()
	elif event is InputEventJoypadButton and event.pressed:
		if event.button_index == JOY_BUTTON_X:
			request_attack()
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


func is_attacking() -> bool:
	return _attack != ""


func _start_attack(name: String, dir: Vector3) -> void:
	_attack = name
	_attack_t = 0.0
	_attack_buffer = 0.0
	_drawn = sheathe_delay
	# Snap to face the stick direction: attacks go where the player points.
	_attack_dir = dir.normalized() if dir.length() > 0.1 else -global_basis.z
	rotation.y = atan2(-_attack_dir.x, -_attack_dir.z)
	var move: Dictionary = Moves.MOVES[name]
	if move.has("hop") and is_on_floor():
		velocity.y = move.hop
		floor_snap_length = 0.0


## Advance the current attack, chain buffered presses, or start a new attack.
func _update_attack(delta: float, dir: Vector3) -> void:
	_attack_buffer -= delta
	if is_attacking():
		_attack_t += delta
		var move: Dictionary = Moves.MOVES[_attack]
		var k: float = _attack_t / move.dur
		attack_active = k >= move.active[0] and k <= move.active[1]
		if _attack_buffer > 0.0 and k >= move.cancel and move.next != "":
			_start_attack(move.next, dir)
		elif k >= 1.0:
			_combo_next = move.next
			_combo_window = 0.3
			_attack = ""
			attack_active = false
		return
	_combo_window -= delta
	# An attack can cut off the end of a roll, springing up out of the kneel.
	if _attack_buffer > 0.0 and is_rolling() and 1.0 - _roll_left / roll_time >= roll_cancel:
		_end_roll()
	if _attack_buffer > 0.0 and is_on_floor() and not is_rolling():
		var speed := Vector2(velocity.x, velocity.z).length()
		if speed > run_speed * running_attack_speed:
			_start_attack("run", dir)
		elif _combo_window > 0.0 and _combo_next != "":
			_start_attack(_combo_next, dir)
		else:
			_start_attack("slash1", dir)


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
	_jump_buffer -= delta
	_roll_buffer -= delta
	_coyote = 0.12 if is_on_floor() else _coyote - delta

	_update_attack(delta, dir)

	# Start a roll: in the stick direction, or straight ahead if none.
	# A roll can cut off an attack once its swing has landed.
	var can_roll: bool = not is_attacking() or _attack_t / Moves.MOVES[_attack].dur > Moves.MOVES[_attack].active[1]
	if _roll_buffer > 0.0 and not is_rolling() and is_on_floor() and can_roll:
		_roll_buffer = 0.0
		_attack = ""
		attack_active = false
		_roll_left = roll_time
		_roll_dir = dir.normalized() if dir.length() > 0.1 else -global_basis.z
		rotation.y = atan2(-_roll_dir.x, -_roll_dir.z)

	if is_rolling():
		_roll_left -= delta
		var k := 1.0 - _roll_left / roll_time
		invulnerable = k > 0.05 and k < 0.6
		# Full speed through the dive and somersault, then slide to a stop while kneeling.
		var roll_v := _roll_dir * lerpf(roll_speed, roll_end_speed, smoothstep(0.55, 1.0, k))
		velocity.x = roll_v.x
		velocity.z = roll_v.z
		if _roll_left <= 0.0:
			_end_roll()
	elif is_attacking():
		# Attacks drive their own forward lunge.
		var move: Dictionary = Moves.MOVES[_attack]
		var lunge := _attack_dir * Moves.lunge_speed(move, _attack_t / move.dur)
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
	if _jump_buffer > 0.0 and _coyote > 0.0 and not is_rolling() and not is_attacking():
		_jump_buffer = 0.0
		_coyote = 0.0
		velocity.y = jump_velocity
		floor_snap_length = 0.0  # Don't snap back to the ground on takeoff.
	elif is_on_floor():
		floor_snap_length = 0.4
	_step_up(Vector3(velocity.x, 0.0, velocity.z) * delta)
	move_and_slide()

	# Turn smoothly to face the way we're moving (rolls keep their heading).
	if dir.length() > 0.05 and not is_rolling() and not is_attacking():
		var target_yaw := atan2(-dir.x, -dir.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, 1.0 - exp(-turn_speed * delta))


## If a low ledge blocks the way, lift the hunter onto it; floor snapping then settles them.
func _step_up(motion: Vector3) -> void:
	# Not while rising from a jump; but do work while perched on a tile corner,
	# which the rounded capsule doesn't count as floor.
	if velocity.y > 0.5 or motion.length() < 0.0001:
		return
	# Look a little further ahead than one frame, so slow walking still detects the ledge.
	var probe := motion.normalized() * maxf(motion.length(), 0.08)
	var from := global_transform
	if not test_move(from, probe):
		return  # Nothing in the way.
	var lift := Vector3.UP * max_step
	if test_move(from, lift):
		return  # No headroom.
	var raised := from.translated(lift)
	if test_move(raised, probe):
		return  # Still blocked higher up: a real wall.
	# Drop back down onto the ledge from above it.
	var ahead := raised.translated(probe)
	var hit := KinematicCollision3D.new()
	if test_move(ahead, -lift, hit):
		var rise := lift.y + hit.get_travel().y
		if rise > 0.01 and hit.get_normal().y > cos(floor_max_angle):
			global_position.y += rise + 0.01
			_step_offset -= rise + 0.01  # The model eases up instead of popping.


func _process(delta: float) -> void:
	_animate_locomotion(delta)
	_animate_sword(delta)
	_update_trail()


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
		_cloak.rotation.x = p.cloak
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
		_cloak.rotation.x = -(0.25 + 0.4 * (1.0 - rising)) - _lean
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
	_lean = lerpf(_lean, -0.42 * amount, 1.0 - exp(-10.0 * delta))
	var twist := s * 0.14 * amount
	_body.transform = Transform3D(Basis.from_euler(Vector3(_lean, twist, 0)), Vector3(0, bob + breathe + dip + _step_offset, 0))
	# The short cloak bounces with each step and lifts with speed.
	# Angles are measured in the world, so the body's forward lean doesn't swing the cloak up.
	_cloak.rotation.x = -(0.06 + amount * 0.4 + absf(s) * 0.1 * amount + sin(_t * 1.7) * 0.04) - _lean
	_cloak.rotation.z = sin(_t * 1.1) * 0.03


## Sword drawn/sheathed, the run-with-sword hold, and attack poses over locomotion.
func _animate_sword(delta: float) -> void:
	if not is_attacking():
		_drawn -= delta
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
		_apply_arm(hold, _drawn_w)

	if is_attacking():
		var move: Dictionary = Moves.MOVES[_attack]
		# Sample between physics ticks so swings stay smooth at any frame rate.
		var t := _attack_t + Engine.get_physics_interpolation_fraction() * get_physics_process_delta_time()
		_attack_pose = Moves.sample(move, clampf(t / move.dur, 0.0, 1.0))
		_attack_w = lerpf(_attack_w, 1.0, 1.0 - exp(-40.0 * delta))
	else:
		_attack_w = lerpf(_attack_w, 0.0, 1.0 - exp(-14.0 * delta))
	if _attack_w < 0.01 or _attack_pose.is_empty() or is_rolling():
		return
	var w := _attack_w
	var p := _attack_pose
	_apply_arm(p, w)
	# Body: twist uses angle blending so the finisher's full spin doesn't unwind.
	var rot := _body.rotation
	var body_y := lerpf(_body.position.y, p.drop + _step_offset, w)
	var basis := Basis.from_euler(Vector3(lerpf(rot.x, p.lean, w), lerp_angle(rot.y, p.twist, w), 0.0))
	_body.transform = Transform3D(basis, Vector3(0, body_y, 0))
	_arms[0].rotation.x = lerpf(_arms[0].rotation.x, p.lx, w)
	_arms[0].rotation.z = lerpf(_arms[0].rotation.z, p.lz, w)
	_elbows[0].rotation.x = lerpf(_elbows[0].rotation.x, p.lel, w)
	_legs[0].rotation.x = lerpf(_legs[0].rotation.x, p.legl, w)
	_legs[1].rotation.x = lerpf(_legs[1].rotation.x, p.legr, w)
	_knees[0].rotation.x = lerpf(_knees[0].rotation.x, p.kneel, w)
	_knees[1].rotation.x = lerpf(_knees[1].rotation.x, p.kneer, w)
	_cloak.rotation.x = lerpf(_cloak.rotation.x, p.cloak - _body.rotation.x, w)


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
		_trail_points.append([g * Vector3(0, -0.2, 0), g * Vector3(0, -0.84, 0)])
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
