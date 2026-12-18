extends CharacterBody3D
## A goblin: loiters with its band, charges when the hunter comes near, circles until it's
## its turn, then picks one of its attacks from data/goblin_attacks.json and commits to it.
## Hits wear down its poise; when that runs out it is knocked back.

const Art = preload("res://scripts/core/art.gd")
const Model = preload("res://scripts/enemies/goblin_model.gd")
const Stepper = preload("res://scripts/core/stepper.gd")
const Library = preload("res://scripts/combat/attack_library.gd")

enum State { IDLE, CHASE, ATTACK, HURT, DEAD }

const WANDER_SPEED := 1.3
const CHASE_SPEED := 4.6  # The hunter runs 6.5, so goblins can be outrun. Some kinds override it.
const GRAVITY := 30.0
const HURT_TIME := 0.7  # Seconds out of action after a knockback.
## Distance at which goblins wait for their turn.
const CIRCLE_RANGE := 3.6
## Frames over which an attack blends in from the running pose.
const BLEND_FRAMES := 7.0
## Seconds without being hit before poise recovers.
const POISE_RECOVERY := 2.5

var kind_index := 0
var band: Node3D  # The goblin_band that owns this goblin.
var target: CharacterBody3D
var home := Vector3.ZERO
var state := State.IDLE
var id := ""  # Key into the attack data, like "mauler".
var health := 1
var attack := {}  # The attack being performed.

## Can attack from afar, so it doesn't queue behind goblins still running to get close.
var ranged := false

var _speed := CHASE_SPEED
var _circle_range := CIRCLE_RANGE
var _rest_span: Array = [0.5, 1.3]
var _model: Node3D
var _rng := RandomNumberGenerator.new()
var _time := 0.0  # Seconds in the current state.
var _t := 0.0
var _stride := 0.0
var _wander := Vector3.ZERO
var _wander_left := 0.0
var _circle := 1.0  # Direction to circle the hunter.
var _plan := ""  # Attack it wants to use next.
var _clock := 0.0
var _cooldowns := {}  # When each attack may be used again, on _clock.
var _rest := 0.0  # Seconds before it wants another turn.
var _poise := 0.0
var _since_hit := 0.0
var _landed := -1  # Last hit window that connected or was dodged through.
var _gravity := GRAVITY
var _hopped := false
var _stuck := 0.0
var _detour := 0.0  # Seconds left walking sideways around an obstacle.
var _flash := 0.0
var _step_offset := 0.0
var _collision: CollisionShape3D


func _ready() -> void:
	add_to_group("enemies")
	var kind: Dictionary = Model.KINDS[kind_index]
	id = kind.name
	ranged = kind.get("ranged", false)
	_speed = kind.get("speed", CHASE_SPEED)
	_circle_range = kind.get("circle", CIRCLE_RANGE)
	_rest_span = kind.get("rest", _rest_span)
	_rng.seed = 40 + kind_index
	_t = _rng.randf() * 10.0
	_circle = 1.0 if kind_index % 2 == 0 else -1.0
	# Layer 2: goblins bump into the world, the hunter (layer 3) and each other.
	collision_layer = 2
	collision_mask = 1 | 2 | 4
	floor_snap_length = 0.35
	floor_max_angle = deg_to_rad(50.0)
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.26
	capsule.height = Model.HEIGHT
	_collision = CollisionShape3D.new()
	_collision.shape = capsule
	_collision.position.y = Model.HEIGHT * 0.5
	add_child(_collision)
	_model = Model.new()
	add_child(_model)
	_model.build(kind_index)


func is_alive() -> bool:
	return state != State.DEAD


## Put the goblin back at a spot, healthy and calm.
func revive(at: Vector3) -> void:
	home = at
	global_position = at
	rotation.y = _rng.randf() * TAU
	velocity = Vector3.ZERO
	health = int(Library.monster(id).health)
	_poise = Library.monster(id).poise
	_rest = 0.0
	_cooldowns.clear()
	visible = true
	collision_layer = 2
	_set_state(State.IDLE)
	reset_physics_interpolation()


func ready_to_attack() -> bool:
	return state == State.CHASE and _rest <= 0.0


func alert() -> void:
	if state == State.IDLE:
		_set_state(State.CHASE)
		velocity.y = 4.0  # Startled hop.
		floor_snap_length = 0.0


## Called by the hunter's sword. `from` is where the blow came from.
## Returns true if it broke the goblin's poise or killed it.
func take_hit(from: Vector3, damage: int, force: float, stagger: float) -> bool:
	if state == State.DEAD:
		return false
	health -= damage
	var committed: bool = state == State.ATTACK and Library.armored(attack, frame())
	_poise -= stagger * (Library.Stagger.COMMITTED if committed else 1.0)
	_since_hit = 0.0
	var away := _flat(global_position - from).normalized()
	_flash = 0.09
	Art.tint(_model, Color(1.0, 0.96, 0.85, 0.6))
	Art.puff(get_parent(), global_position + Vector3(0, 0.7, 0) - away * 0.2, Color(1.0, 0.9, 0.6), 5, 0.06, 0.7)
	band.alert_all()
	if health > 0 and _poise > 0.0:
		return false  # Shrugged off: it keeps swinging, so greedy attacks get punished.
	_poise = Library.monster(id).poise
	_gravity = GRAVITY
	band.release(self)
	floor_snap_length = 0.0
	if health <= 0:
		velocity = away * (force + 3.5) + Vector3.UP * 7.0
		collision_layer = 0  # Doesn't block anyone while tumbling away.
		_set_state(State.DEAD)
	else:
		velocity = away * (force + 2.0) + Vector3.UP * 3.0
		_set_state(State.HURT)
	_face(-away, 1.0)
	return true


func _set_state(next: State) -> void:
	state = next
	_time = 0.0


## Current frame of the attack, at 60 per second.
func frame() -> float:
	return _time * Library.FPS


func _start_attack(attack_id: String) -> void:
	attack = Library.attack(id, attack_id)
	_cooldowns[attack_id] = _clock + attack.get("cooldown", 0.0)
	_plan = ""
	_landed = -1
	_hopped = false
	_set_state(State.ATTACK)


## Choose the next attack: whichever the band is restricted to, or a random one.
func _pick_attack() -> String:
	var ids: Array = Library.monster(id).attacks.keys()
	if band.only_attack in ids:
		return band.only_attack
	# Attacks with a cooldown sit out until it has run down.
	ids = ids.filter(func(a): return _cooldowns.get(a, 0.0) <= _clock)
	if ranged:
		var dist := _flat(target.global_position - global_position).length()
		for choice in ids:
			var reach: Array = Library.attack(id, choice).range
			if dist >= reach[0] and dist <= reach[1]:
				return choice
	return ids[_rng.randi() % ids.size()]


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


func _face(dir: Vector3, weight: float) -> void:
	if dir.length() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), weight)


func _physics_process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	var to_target := _flat(target.global_position - global_position)
	var dist := to_target.length()
	var aim := to_target.normalized()
	var turn := 1.0 - exp(-10.0 * delta)
	var want := Vector3.ZERO  # Walking velocity this state asks for.
	var rate := 30.0
	_since_hit += delta
	_rest -= delta
	_clock += delta
	if _since_hit > POISE_RECOVERY:
		_poise = Library.monster(id).poise
	if target.is_dead() and state == State.CHASE:
		_set_state(State.IDLE)
		home = global_position
	match state:
		State.IDLE:
			want = _idle_walk(delta)
			_face(want, turn)
		State.CHASE:
			if _rest <= 0.0 and band.claim(self):
				if _plan == "" or ranged:  # Ranged kinds re-choose as the distance changes.
					_plan = _pick_attack()
				var reach: Array = Library.attack(id, _plan).range
				if dist > reach[1]:
					want = aim * _speed
				elif dist < reach[0]:
					# Too close for this one: back off, or switch if the hunter keeps crowding.
					want = -aim * _speed * 0.6
					if _time > 1.2 and band.only_attack == "":
						_plan = _pick_attack()
						_time = 0.0
				elif is_on_floor() and band.may_start():
					_start_attack(_plan)
			else:
				# Wait for a turn: hold a ring around the hunter, prowling sideways.
				var gap := clampf((dist - _circle_range) / 1.5, -1.0, 1.0)
				var sideways := Vector3(-aim.z, 0, aim.x) * _circle * (1.0 - absf(gap)) * 0.45
				want = (aim * gap + sideways) * _speed
			want = _around_obstacles(want, delta)
			_face(aim, turn)
		State.ATTACK:
			_attack_step(aim, dist, delta)
			rate = INF
			want = -global_basis.z * Library.lunge_speed(attack, frame())
			if frame() >= attack.frames:
				band.release(self)
				_rest = _rng.randf_range(_rest_span[0], _rest_span[1])
				_set_state(State.CHASE)
		State.HURT:
			rate = 14.0
			if _time >= HURT_TIME:
				_rest = _rng.randf_range(0.2, 0.6)
				_set_state(State.CHASE)
		State.DEAD:
			rate = 2.0
			if _time >= 0.8:
				Art.puff(get_parent(), global_position + Vector3(0, 0.4, 0), Color(0.78, 0.76, 0.82), 10, 0.2, 0.9)
				visible = false
				return
	var flat := want if rate == INF else _flat(velocity).move_toward(want, rate * delta)
	velocity.x = flat.x
	velocity.z = flat.z
	if is_on_floor() and velocity.y <= 0.0:
		velocity.y = 0.0
		floor_snap_length = 0.35
	else:
		velocity.y -= _gravity * delta
	_step_offset -= Stepper.step_up(self, flat * delta, 0.45)
	move_and_slide()
	if global_position.y < -20.0:
		revive(home)


## Everything an attack does apart from moving forward: aim, hop, and hit.
func _attack_step(aim: Vector3, dist: float, delta: float) -> void:
	var f := frame()
	if f < attack.track_until:
		if attack.has("lead"):
			# Aim where the hunter will be, not where they are.
			aim = _flat(target.global_position + target.velocity * attack.lead - global_position).normalized()
		_face(aim, 1.0 - exp(-7.0 * delta))
	elif attack.has("steer") and Library.lunge_speed(attack, f) > 5.0 and dist > 1.0:
		# A charge can bend a little after a runner, but not round a well-timed dodge.
		var off := (-global_basis.z).signed_angle_to(aim, Vector3.UP)
		if absf(off) < PI * 0.4:
			var most := deg_to_rad(attack.steer) * delta
			rotation.y += clampf(off, -most, most)
	if attack.has("hop") and not _hopped and f >= attack.hop.from:
		# Gravity is matched to the hop, so it lands on exactly the frame the data says.
		_hopped = true
		var air: float = (attack.hop.to - attack.hop.from) / Library.FPS
		_gravity = 8.0 * attack.hop.height / (air * air)
		velocity.y = 4.0 * attack.hop.height / air
		floor_snap_length = 0.0
	elif _hopped and f >= attack.hop.to:
		_gravity = GRAVITY
	var live: int = Library.live_hit(attack, f)
	if live < 0 or live == _landed:
		return
	var hit: Dictionary = attack.hits[live]
	if dist > hit.reach or absf(target.global_position.y - global_position.y) > 1.3:
		return
	if dist > 0.35 and (-global_basis.z).angle_to(aim) > deg_to_rad(hit.arc):
		return
	if target.take_hit(global_position, int(hit.damage), hit.knockback, Library.stagger(id, attack, live)):
		_landed = live


## Mill about near home: short walks between pauses.
func _idle_walk(delta: float) -> Vector3:
	_wander_left -= delta
	if _wander_left <= 0.0:
		_wander_left = _rng.randf_range(0.8, 2.2)
		var spot := home + Vector3(_rng.randf_range(-2, 2), 0, _rng.randf_range(-2, 2))
		var walk := _rng.randf() < 0.5
		_wander = _flat(spot - global_position).limit_length(1.0) * WANDER_SPEED if walk else Vector3.ZERO
	return _wander


## If the way is blocked for a moment, walk sideways for a bit to get around it.
func _around_obstacles(want: Vector3, delta: float) -> Vector3:
	if want.length() > 1.0 and _flat(get_real_velocity()).length() < want.length() * 0.3:
		_stuck += delta
	else:
		_stuck = maxf(_stuck - delta, 0.0)
	if _stuck > 0.35:
		_stuck = 0.0
		_detour = 0.7
		_circle = -_circle
	if _detour > 0.0:
		_detour -= delta
		return want.rotated(Vector3.UP, 1.35 * _circle)
	return want


func _process(delta: float) -> void:
	if not visible:
		return
	if _flash > 0.0:
		_flash -= delta
		if _flash <= 0.0:
			Art.tint(_model, Color.TRANSPARENT)
	_animate(delta)


## Bouncy cartoon motion: every pose is a few target angles the rig eases toward.
func _animate(delta: float) -> void:
	_t += delta
	var speed := _flat(velocity).length()
	var run := clampf(speed / _speed, 0.0, 1.0)
	_stride += speed * delta * 4.6
	var s := sin(_stride)
	_step_offset = lerpf(_step_offset, 0.0, 1.0 - exp(-18.0 * delta))
	var hop := absf(cos(_stride)) * 0.07 * run
	var tilt := s * 0.1 * run
	var weight := 1.0 - exp(-16.0 * delta)
	_model.show_glint(Library.glint(attack, frame()) if state == State.ATTACK else 0.0)
	var p: Dictionary = Library.GUARD.duplicate()
	match state:
		State.ATTACK:
			# Sample between physics ticks, so swings stay smooth at any frame rate.
			var f := frame() + Engine.get_physics_interpolation_fraction()
			p = Library.sample(attack, f)
			weight = clampf(f / BLEND_FRAMES, 0.05, 1.0)
			tilt = 0.0
			hop = 0.0
		State.HURT, State.DEAD:
			p.merge({"sx": 85.0, "sz": 75.0, "lx": 85.0, "lz": -75.0, "lean": 32.0, "gape": 1.6, "legl": 50.0, "legr": 28.0}, true)
			weight = 1.0 - exp(-30.0 * delta)
		_:
			p.squash += sin(_t * 5.0) * 0.02
			p.lean = -12.0 * run
			p.gape += 0.12 * sin(_t * 3.0)
			p.sx += s * 23.0 * run
			p.lx -= s * 34.0 * run
			p.legl = s * 54.0 * run
			p.legr = -s * 54.0 * run
			if state == State.CHASE and run > 0.5 and _rest <= 0.0:
				# Charging: weapon waved overhead, yelling.
				p.sx = 149.0 + s * 14.0
				p.sz = 20.0 + sin(_t * 9.0) * 9.0
				p.el = 20.0
				p.wx = 17.0
				p.gape = 1.1 + 0.25 * sin(_t * 16.0)
	_model.apply_pose(_model.carry(p), weight, hop + _step_offset, tilt)
	if state == State.DEAD:
		# Tumble backward head over heels, around the middle of the body.
		var spin := Basis(Vector3.RIGHT, _time * 11.0)
		var pivot := Vector3(0, 0.55, 0)
		_model.body.transform = Transform3D(spin, pivot - spin * pivot)
	# The head bobbles a little and the ears flap along.
	_model.head.rotation.x += sin(_t * 2.3) * 0.05
	_model.head.rotation.z += sin(_t * 1.7) * 0.08
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		_model.ears[i].rotation.z = side * (deg_to_rad(-68.0) + sin(_t * 4.0 + i) * 0.06 + hop * 5.0 - 0.15 * run)
	_model.sway(delta, speed)
