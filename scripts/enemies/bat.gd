extends "res://scripts/enemies/mob.gd"
## A bat: dies to a single hit, if you can land one. It flits about above the sword's reach,
## screeches, then charges down faster than anyone can run. Having passed, it hangs low and winded
## for a moment before it climbs back up for another go: the charge and that moment are the only
## chances to hit it. Its position is the middle of its body, in the air.

const FLIT_SPEED := 8.5
const CATCH_UP_SPEED := 12.5  # While the hunter is getting away.
const CLIMB_SPEED := 5.5
## Heights over the hunter's feet it flits between: the sword reaches 2.1, or 3.3 from a jump.
const LOW := 3.7
const HIGH := 4.9
const READY_HEIGHT := 3.4  # It only charges from at least this high, if there's room to climb.
const SKIM := 0.95  # Height at which a charge levels out, to pass through the hunter.
const WINDED_HEIGHT := 1.15
const PAST := 2.2  # How far beyond the hunter it gets before it gives up a charge.
const ROOST := 4.0  # Height over its home while nobody is near.

var _opening := true  # Still owes the hunter its first charge.
var _way := Vector3.ZERO  # Where it is flitting to, relative to the hunter.
var _way_left := 0.0
var _dive := Vector3.FORWARD
var _roll := 0.0


func _ready() -> void:
	super()
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	# Flies over the hunter and through its own kind; only the world stops it.
	collision_mask = 1
	_collision.position.y = 0.0


func revive(at: Vector3) -> void:
	super(at)
	home = at + Vector3(0, ROOST + _rng.randf_range(-0.4, 0.8), 0)
	global_position = home
	_opening = true
	_way_left = 0.0
	reset_physics_interpolation()


func alert() -> void:
	if state == State.IDLE:
		_set_state(State.CHASE)
		_opening = true
		_rest = number * 0.55  # The colony comes one after another.


func give_up() -> void:
	super()
	_opening = true


func gap_to(at: Vector3) -> float:
	return maxf(at.distance_to(global_position) - kind.radius, 0.0)


func hit_spot(_from: Vector3) -> Vector3:
	return global_position + Vector3(0, 0.1, 0)


func _physics_process(delta: float) -> void:
	if not visible:
		return
	delta = _slowed(delta)
	_time += delta
	_clock += delta
	_rest -= delta
	var chest := target.global_position + Vector3(0, 1.0, 0)
	var to := chest - global_position
	var want := Vector3.ZERO
	var grip := 34.0  # m/s² it can change course by.
	if target.is_dead() and state == State.CHASE:
		_set_state(State.IDLE)
	match state:
		State.IDLE:
			# Lazy loops round the roost.
			var loop := home + Vector3(cos(_clock * 0.9 + number * 1.7) * 1.8, sin(_clock * 1.7 + number) * 0.35, sin(_clock * 0.9 + number * 1.7) * 1.8)
			want = ((loop - global_position) * 2.0).limit_length(_speed)
			_face(_flat(velocity), 1.0 - exp(-6.0 * delta))
		State.CHASE:
			_flit(delta)
			want = (target.global_position + _way - global_position) * 5.0
			want = want.limit_length(CATCH_UP_SPEED if _flat(to).length() > 7.5 else FLIT_SPEED)
			want.y = minf(want.y, CLIMB_SPEED)
			_face(_flat(to), 1.0 - exp(-12.0 * delta))
			var plan := "dive" if _opening else "swoop"
			if band.only_attack != "" and Library.monster(id).attacks.has(band.only_attack):
				plan = band.only_attack
			var near: float = Library.attack(id, plan).range[1]
			# Under a low roof it makes do with the height it has.
			var up: bool = global_position.y - target.global_position.y > READY_HEIGHT or _rest < -1.5
			if _rest <= 0.0 and up and _flat(to).length() < near and _sees(chest) and not band.peaceful:
				_start_attack(plan)
				_opening = false
			elif _rest < -3.0 and to.length() > near:
				_opening = true  # The hunter got away for a while: charge again.
		State.ATTACK:
			var f := frame()
			grip = 60.0
			if f < attack.track_until:
				var aim := _intercept(chest)
				_dive = aim
				_face(_flat(aim), 1.0 - exp(-14.0 * delta))
				# Pulls back and up, so the dive is easy to see coming.
				want = Vector3(0, 1.0, 0) - _flat(aim) * 1.2
			else:
				var speed: float = Library.lunge_speed(attack, f)
				if speed > 0.0:
					grip = INF
					if _dive.y < 0.0 and global_position.y < target.global_position.y + SKIM:
						_dive = _flat(_dive).normalized()
					want = _dive * speed
					_bite(f)
					if _flat(to).dot(_dive) < -PAST:
						_time = attack.lunge[0].to / Library.FPS  # Missed, or bitten and gone by.
				elif f >= attack.lunge[0].to:
					# Winded: hangs low, fluttering.
					grip = 220.0 if velocity.length() > 4.0 else 12.0
					want = Vector3(sin(_clock * 5.0) * 0.5, (target.global_position.y + WINDED_HEIGHT - global_position.y) * 3.0, cos(_clock * 4.0) * 0.5)
					want.y = clampf(want.y, -3.0, 3.0)
			if f >= attack.frames:
				_rest = _rng.randf_range(0.5, 1.5)
				_set_state(State.CHASE)
		State.HURT:
			_set_state(State.CHASE)
		State.DEAD:
			velocity.y -= 26.0 * delta
			move_and_slide()
			if _time >= 0.55 or get_slide_collision_count() > 0:
				Art.puff(get_parent(), global_position, Color(0.42, 0.34, 0.46), 8, 0.12, 0.8)
				visible = false
			return
	velocity = want if grip == INF else velocity.move_toward(want, grip * delta)
	_slide()


## Change its mind several times a second about where to be.
func _flit(delta: float) -> void:
	_way_left -= delta
	if _way_left > 0.0 and get_slide_collision_count() == 0:
		return
	_way_left = _rng.randf_range(0.22, 0.6)
	var a := _rng.randf() * TAU
	var r := _rng.randf_range(3.5, 6.5)
	_way = Vector3(cos(a) * r, _rng.randf_range(LOW, HIGH), sin(a) * r)


## Which way to charge to meet the hunter if they keep going as they are: running in a straight
## line, whichever way, doesn't save them. Changing course or rolling once it sets off does.
func _intercept(chest: Vector3) -> Vector3:
	var speed: float = Library.lunge_speed(attack, attack.lunge[0].from)
	var along := _flat(target.velocity)
	var wait: float = maxf(attack.lunge[0].from - frame(), 0.0) / Library.FPS
	var at := chest
	for i in 4:
		at = chest + along * (wait + global_position.distance_to(at) / speed)
	return (at - global_position).normalized()


func _sees(at: Vector3) -> bool:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(global_position, at, 1)).is_empty()


func _bite(f: float) -> void:
	var live: int = Library.live_hit(attack, f)
	if live < 0 or live == _landed:
		return
	var hit: Dictionary = attack.hits[live]
	# Against the whole height of the hunter, not just the chest.
	var off := global_position - target.global_position
	off.y = maxf(absf(off.y - 0.8) - 0.5, 0.0)
	if off.length() <= hit.reach and target.take_hit(global_position - _dive, int(hit.damage), hit.knockback, Library.stagger(id, attack, live)):
		_landed = live


func _animate(delta: float) -> void:
	_t += delta
	var rest := Library.guard(id)
	var p := rest.duplicate()
	var weight := 1.0 - exp(-16.0 * delta)
	_model.show_glint(Library.glint(attack, frame()) if state == State.ATTACK else 0.0)
	var along := velocity.dot(-global_basis.z)
	var side := velocity.dot(global_basis.x)
	if state == State.ATTACK:
		var f := frame() + Engine.get_physics_interpolation_fraction() * _pace
		p = Library.sample(attack, f, rest)
		weight = clampf(f / 5.0, 0.1, 1.0)
		if f > attack.track_until:
			p.lean += rad_to_deg(asin(clampf(_dive.y, -0.9, 0.9)))
	else:
		p.lean += clampf(-along * 5.0, -35.0, 25.0)
		p.gape += 0.3 * sin(_t * 9.0)
	_roll = lerpf(_roll, clampf(-side * 0.09, -0.8, 0.8), 1.0 - exp(-10.0 * delta))
	_model.sway(delta, velocity.length())
	# Each wingbeat bobs the body.
	_model.apply_pose(p, weight, sin(_model._flap - 0.6) * -0.05, _roll)
	_model.fidget(_t, 0.0, 0.0)
	if state == State.DEAD:
		_model.rotation = Vector3(_time * 13.0, 0, _time * 5.0)
