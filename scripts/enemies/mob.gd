extends CharacterBody3D
## Any monster on foot (bats fly: see bat.gd): loiters with its band, charges when the hunter comes near, circles until it's
## its turn, then picks one of its attacks from data/mob_attacks.json and commits to it.
## Hits wear down its poise; when that runs out it is knocked back.
## species.gd says how each kind looks and moves.

const Art = preload("res://scripts/core/art.gd")
const Species = preload("res://scripts/enemies/species.gd")
const Rock = preload("res://scripts/enemies/thrown_rock.gd")
const ShockRing = preload("res://scripts/combat/shock_ring.gd")
const Stepper = preload("res://scripts/core/stepper.gd")
const Library = preload("res://scripts/combat/attack_library.gd")

enum State { IDLE, CHASE, ATTACK, HURT, DEAD }

const WANDER_SPEED := 1.3
const GRAVITY := 30.0
const HURT_TIME := 0.7  # Seconds out of action after a knockback.
const BIG_HURT_TIME := 1.8  # Toppling something huge earns a longer opening.
## Layer for big bodies the hunter can't walk through.
const HULL := 16
## Frames over which an attack blends in from the running pose.
const BLEND_FRAMES := 7.0
## Seconds without being hit before poise recovers.
const POISE_RECOVERY := 2.5
const ICY := Color(0.45, 0.72, 1.0, 0.30)  # Tint while chilled.

var kind_index := 0  # Which of Species.all().
var number := 0  # Tells apart several of the same kind.
var kind := {}
var band: Node3D  # The mob_band that owns this monster.
var target: CharacterBody3D
var home := Vector3.ZERO
var state := State.IDLE
var id := ""  # Key into the attack data, like "mauler".
var health := 1
var attack := {}  # The attack being performed.

## Can attack from afar, so it doesn't queue behind goblins still running to get close.
var ranged := false
## Optional: how it stalks the hunter before a fight (haunt.gd).
var haunt: RefCounted

var _speed := 4.6
var _circle_range := 3.6
var _rest_span: Array = [1.5, 2.3]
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
var _rest := 0.0  # Seconds before it attacks again.
var _poise := 0.0
var _since_hit := 0.0
var _landed := -1  # Last hit window that connected or was dodged through.
var _gravity := GRAVITY
var _pace := 1.0  # Below 1 while chilled: everything it does takes longer.
var _chill_left := 0.0
var _chilled := 1.0
var _hopped := false
var _stuck := 0.0
var _detour := 0.0  # Seconds left walking sideways around an obstacle.
var _flash := 0.0
var _step_offset := 0.0
var _collision: CollisionShape3D
var _fade := 0.0  # How see-through it is.
var _hull: StaticBody3D  # Big bodies only: a long shape on all fours, a round one reared up.
var _plan_left := 0.0  # Seconds before a varied fighter thinks again.
var _last := ""  # Attack used last.
var _shaken := -1  # Last hit window that shook the ground or let a rock fly.
var _shaken_off := false  # The hunter rolled out of the way of this charge.


func _ready() -> void:
	add_to_group("enemies")
	kind = Species.all()[kind_index]
	id = kind.name
	ranged = kind.ranged
	_speed = kind.speed
	_circle_range = kind.circle
	_rest_span = kind.rest
	_rng.seed = 40 + kind_index + number * 97
	_t = _rng.randf() * 10.0
	_circle = 1.0 if (kind_index + number) % 2 == 0 else -1.0
	# Layer 2: monsters bump into the world, the hunter (layer 3) and each other.
	collision_layer = 2
	collision_mask = 1 | 2 | 4
	floor_snap_length = 0.35
	floor_max_angle = deg_to_rad(50.0)
	var capsule := CapsuleShape3D.new()
	capsule.radius = kind.radius
	capsule.height = kind.height
	_collision = CollisionShape3D.new()
	_collision.shape = capsule
	_collision.position.y = kind.height * 0.5
	add_child(_collision)
	if kind.big:
		_add_hull()
	if kind.clambers:
		for logs: Node in get_tree().get_nodes_in_group("logs"):
			add_collision_exception_with(logs)
	_model = Species.model(kind)
	add_child(_model)


## Upright walls round the body, so the hunter slides along it instead of climbing or sinking in.
func _add_hull() -> void:
	_hull = StaticBody3D.new()
	_hull.collision_layer = HULL
	_hull.collision_mask = 0
	_hull.add_to_group("hulls")
	var long: float = kind.get("long", 0.0)
	for half: float in ([long, 0.0] if long > 0.0 else [0.0]):
		var points := PackedVector3Array()
		for k in 16:
			var a := TAU * k / 16.0
			var rim := Vector3(sin(a) * kind.girth, 0, cos(a) * kind.girth + half * signf(cos(a)))
			points.append(rim)
			points.append(rim + Vector3(0, kind.height, 0))
		var shape := CollisionShape3D.new()
		shape.shape = ConvexPolygonShape3D.new()
		shape.shape.points = points
		_hull.add_child(shape)
	add_child(_hull)


## On all fours a bear is long; on its hind legs it isn't.
func _is_long() -> bool:
	return kind.get("long", 0.0) > 0.0 and _model._stand < 0.5


## Keep the solid hull in step with the pose. It lets go during a charge (which would otherwise
## shove a rolling hunter along) and once the monster is down.
func _update_hull() -> void:
	var off := state == State.DEAD or (state == State.ATTACK and Library.lunge_speed(attack, frame()) > 6.0)
	# Lunges carry on through the hunter, so a roll goes under them and not into a wall of fur.
	collision_mask = 1 | 2 | (0 if off else 4)
	for i in _hull.get_child_count():
		var shape: CollisionShape3D = _hull.get_child(i)
		shape.disabled = off or (_hull.get_child_count() > 1 and (i == 0) != _is_long())


## The middle of the part of the body closest to a point, level with the feet. Its hide is
## `kind.girth` nearer than that.
func nearest(to: Vector3) -> Vector3:
	if not _is_long():
		return global_position
	var ahead := -global_basis.z
	return global_position + ahead * clampf((to - global_position).dot(ahead), -kind.long, kind.long)


## Where a blow from a point lands, for sparks and damage numbers.
func hit_spot(from: Vector3) -> Vector3:
	var at := nearest(from)
	return at + _flat(from - at).normalized() * kind.girth * 0.9 + Vector3(0, clampf(kind.height * 0.55, minf(kind.height * 0.75, 1.0), 1.7), 0)


## How far a point is from its body, in any direction: 0 if touching.
func gap_to(at: Vector3) -> float:
	var middle := nearest(at)
	var wide: float = maxf(kind.girth, kind.radius)
	middle.y = clampf(at.y, middle.y + minf(wide, kind.height * 0.5), middle.y + maxf(kind.height - wide, kind.height * 0.5))
	return maxf(at.distance_to(middle) - wide, 0.0)


## Slowed by cold: moving, turning and attacking at a share of its usual pace for some seconds.
## Something huge feels it less.
func chill(share: float, time: float) -> void:
	_chilled = lerpf(share, 1.0, 0.35) if kind.big else share
	_chill_left = maxf(_chill_left, time)
	if _pace < 1.0:
		return  # Already icy.
	if _flash <= 0.0:
		_flash = 0.01  # Turns icy as soon as the white flash is over.


## Advances the cold, and gives how much of the time that passed the monster gets to use.
func _slowed(delta: float) -> float:
	if _chill_left > 0.0:
		_chill_left -= delta
		if _chill_left <= 0.0 and _flash <= 0.0:
			Art.tint(_model, Color.TRANSPARENT)
	# Being thrown about is not its own doing, so that happens at full speed.
	_pace = _chilled if _chill_left > 0.0 and state != State.HURT and state != State.DEAD else 1.0
	return delta * _pace


func _slide() -> void:
	velocity *= _pace
	move_and_slide()
	velocity /= _pace


func is_alive() -> bool:
	return state != State.DEAD


## Put the monster back at a spot, healthy and calm.
func revive(at: Vector3) -> void:
	home = at
	global_position = at
	rotation.y = _rng.randf() * TAU
	velocity = Vector3.ZERO
	_chill_left = 0.0
	Art.tint(_model, Color.TRANSPARENT)
	health = int(Library.monster(id).health)
	_poise = Library.monster(id).poise
	_rest = _rng.randf_range(0.0, _rest_span[1])  # So a band doesn't all swing as one.
	_cooldowns.clear()
	if haunt:
		haunt.calm()
	visible = true
	collision_layer = 2
	_model.transform = Transform3D.IDENTITY
	_model.hold_rock(false)
	_plan = ""
	_set_state(State.IDLE)
	reset_physics_interpolation()


## Knocked off a cliff or into the river: gone for good.
func fall_away() -> void:
	_set_state(State.DEAD)
	collision_layer = 0
	visible = false


## Lose interest: trot back to camp and recover.
func give_up() -> void:
	_set_state(State.IDLE)
	health = int(Library.monster(id).health)


func alert() -> void:
	if state == State.IDLE:
		_set_state(State.CHASE)
		if not kind.big:
			velocity.y = 4.0  # Startled hop.
			floor_snap_length = 0.0


## Called by the hunter's sword. `from` is where the blow came from.
## How full its poise bar shows, 0 to 1: empty for as long as it is staggered.
func poise_share() -> float:
	return 0.0 if state == State.HURT else clampf(_poise / float(Library.monster(id).poise), 0.0, 1.0)


## Returns true if it broke the monster's poise or killed it.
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
	Art.puff(get_parent(), hit_spot(from) + Vector3(0, -0.3, 0) if kind.big else global_position + Vector3(0, 0.7, 0) - away * 0.2, Color(1.0, 0.9, 0.6), 5, 0.06, 0.7)
	if _model.has_method("jolt"):
		_model.jolt(global_basis.inverse() * away, damage)
	band.alert_all()
	if health > 0 and _poise > 0.0:
		return false  # Shrugged off: it keeps swinging, so greedy attacks get punished.
	_poise = Library.monster(id).poise
	_gravity = GRAVITY
	_model.hold_rock(false)
	if kind.big:
		velocity = away * (force + 2.0) * kind.push
		collision_layer = 0 if health <= 0 else 2
		_set_state(State.DEAD if health <= 0 else State.HURT)
		if health <= 0:
			_shaken = -1
		return true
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
	_last = attack_id
	_landed = -1
	_shaken = -1
	_shaken_off = false
	_hopped = false
	_set_state(State.ATTACK)


## Choose the next attack: whichever the band is restricted to, or a random one.
func _pick_attack() -> String:
	var ids: Array = Library.monster(id).attacks.keys()
	if band.only_attack in ids:
		return band.only_attack
	# Attacks with a cooldown sit out until it has run down.
	ids = ids.filter(func(a): return _cooldowns.get(a, 0.0) <= _clock)
	var dist := _flat(target.global_position - global_position).length()
	if kind.varied:
		# Anything it isn't already too close for, though not the same thing twice running.
		var fits := ids.filter(func(a): return dist >= Library.attack(id, a).range[0])
		if fits.size() > 1:
			fits.erase(_last)
		if dist > 7.0:  # Far off: prefer whatever already reaches.
			var far := fits.filter(func(a): return dist <= Library.attack(id, a).range[1])
			fits = far if not far.is_empty() else fits
		_plan_left = 2.0
		return fits[_rng.randi() % fits.size()] if not fits.is_empty() else ids[0]
	if ranged:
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
	delta = _slowed(delta)
	_time += delta
	var to_target := _flat(target.global_position - global_position)
	var dist := to_target.length()
	var aim := to_target.normalized()
	var turn: float = 1.0 - exp(-kind.turn * delta)
	var want := Vector3.ZERO  # Walking velocity this state asks for.
	var rate := 30.0
	_since_hit += delta
	_rest -= delta
	_clock += delta
	_plan_left -= delta
	if kind.big:
		_update_hull()
	if _since_hit > POISE_RECOVERY:
		_poise = Library.monster(id).poise
	if target.is_dead() and state == State.CHASE:
		_set_state(State.IDLE)
		home = global_position
	if haunt:
		haunt.think(self, delta)
	match state:
		State.IDLE:
			if haunt and haunt.hunting:
				want = _around_obstacles(haunt.walk(self, delta), delta)
				_face(aim if want.length() < 2.5 else want, turn)
			elif dist < kind.watches and not target.is_dead() and _flat(home - global_position).length() < 6.0:
				_face(aim, turn * 0.5)  # Stock-still, only turning to follow them.
			else:
				want = _idle_walk(delta)
				_face(want, turn)
		State.CHASE:
			if _rest <= 0.0 and not band.peaceful:
				# Ranged kinds re-choose as the distance changes; varied ones stick with a choice
				# for a moment, unless the hunter has come too close for it.
				if _plan == "" or (ranged and not kind.varied) or (kind.varied and (_plan_left <= 0.0 or dist < Library.attack(id, _plan).range[0])):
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
				elif kind.big and (-global_basis.z).angle_to(aim) > deg_to_rad(50.0):
					pass  # Turn round first. Getting behind something this slow pays off.
				elif haunt and dist > 5.0 and haunt.is_blocked(global_position, target.global_position):
					want = haunt.way_round(global_position, target.global_position) * _speed  # No use lunging at a tree.
				elif is_on_floor():
					_start_attack(_plan)
			else:
				# Catching its breath: hold a ring around the hunter, prowling sideways.
				# Something huge doesn't back away from anyone: it stands its ground, catching its breath.
				var gap := clampf((dist - _circle_range) / 1.5, 0.0 if kind.big else -1.0, 1.0)
				var sideways := Vector3(-aim.z, 0, aim.x) * _circle * (1.0 - absf(gap)) * (0.12 if kind.big else 0.45)
				want = (aim * gap + sideways) * _speed
			if haunt and dist > 5.0:
				want = haunt.round_trunks(self, want)
			want = _around_obstacles(want, delta)
			_face(aim, turn)
		State.ATTACK:
			_attack_step(aim, dist, delta)
			rate = INF
			want = -global_basis.z * Library.lunge_speed(attack, frame())
			if attack.has("press"):
				# Already on top of the hunter: turn on the spot rather than run past them.
				want *= clampf((dist - attack.press) / 0.6, 0.0, 1.0)
			if attack.has("rock"):
				_model.hold_rock(frame() >= attack.rock[0] and frame() < attack.rock[1])
			if frame() >= attack.frames:
				_rest = _rng.randf_range(_rest_span[0], _rest_span[1])
				_set_state(State.CHASE)
		State.HURT:
			rate = 14.0
			if _time >= (BIG_HURT_TIME if kind.big else HURT_TIME):
				_rest = _rng.randf_range(0.2, 0.6)
				_set_state(State.CHASE)
		State.DEAD:
			rate = 2.0
			if kind.big:
				if _time >= 0.95 and _shaken < 0:
					_shaken = 0
					_thud(global_position + global_basis.z * 1.8 if id == "troll" else global_position, 0.7, 1.6)
				if _time < 3.0:
					velocity.y = -2.0
					velocity.x = 0.0
					velocity.z = 0.0
					move_and_slide()
					return
				for k in 3:
					Art.puff(get_parent(), global_position + Vector3(0, 0.6, 0) + global_basis.z * (k - 1) * 1.2, Color(0.78, 0.76, 0.82), 10, 0.45, 1.8)
				visible = false
				return
			if _time >= 0.8:
				Art.puff(get_parent(), global_position + Vector3(0, 0.4, 0), Color(0.78, 0.76, 0.82), 10, 0.2, 0.9)
				visible = false
				return
	if haunt:
		want = haunt.shun(self, want)
	if rate != INF and band.lost.is_valid() and is_on_floor():
		want = _mind_the_edge(want)
	var flat := want if rate == INF else _flat(velocity).move_toward(want, rate * delta)
	velocity.x = flat.x
	velocity.z = flat.z
	if is_on_floor() and velocity.y <= 0.0:
		velocity.y = 0.0
		floor_snap_length = 0.35
	else:
		velocity.y -= _gravity * delta
	_step_offset -= Stepper.step_up(self, flat * delta, 0.45)
	_slide()
	if kind.big and state == State.ATTACK and attack.has("steer"):
		_hit_the_wall()
	if global_position.y < -20.0 and not band.lost.is_valid():
		revive(home)


## Charging headlong into something solid ends the charge, and leaves it dazed a moment longer.
func _hit_the_wall() -> void:
	if not is_on_wall() or Library.lunge_speed(attack, frame()) < 6.0 or get_slide_collision_count() == 0:
		return
	for i in get_slide_collision_count():
		var bump := get_slide_collision(i)
		if bump.get_collider() is StaticBody3D and bump.get_normal().dot(global_basis.z) > 0.6:
			_time = attack.hits[-1].to / Library.FPS
			_thud(bump.get_position(), 0.6, 1.0)
			return


## Something heavy comes down: dust, and a jolt to the view.
func _thud(at: Vector3, power: float, spread: float) -> void:
	get_tree().call_group("view", "shake", power, at)
	Art.puff(get_parent(), Vector3(at.x, global_position.y + 0.15, at.z), Color(0.62, 0.57, 0.47), 14, 0.22, spread)


## Everything an attack does apart from moving forward: aim, hop, and hit.
func _attack_step(aim: Vector3, dist: float, delta: float) -> void:
	var f := frame()
	if f < attack.track_until:
		if attack.has("lead"):
			# Aim where the hunter will be, not where they are.
			aim = _flat(target.global_position + target.velocity * attack.lead - global_position).normalized()
		# Big ones swing round slowly, so circling them works.
		var turn: float = attack.get("turn", 150.0 if kind.big else 100000.0)
		for spell: Dictionary in attack.get("chase", []):
			if f >= spell.from and f < spell.to:
				turn = spell.turn
		var most := deg_to_rad(turn) * delta
		var off := wrapf(atan2(-aim.x, -aim.z) - rotation.y, -PI, PI) if aim.length() > 0.01 else 0.0
		rotation.y += clampf(off * (1.0 - exp(-7.0 * delta)), -most, most)
	elif attack.has("steer") and Library.lunge_speed(attack, f) > 5.0:
		# A charge bends after a runner, but a roll right in front of it shakes it off for good.
		var off := (-global_basis.z).signed_angle_to(aim, Vector3.UP)
		if target.is_rolling() and dist < attack.get("shake_off", 0.0):
			_shaken_off = true
		if absf(off) > PI * 0.5 and dist > attack.get("past", INF):
			_time = attack.lunge[-1].to / Library.FPS  # Gone by: pull up.
			return
		if not _shaken_off and dist > 1.0 and absf(off) < PI * 0.4:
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
	if live < 0:
		return
	var hit: Dictionary = attack.hits[live]
	if live != _shaken:
		_shaken = live
		if hit.has("thrown"):
			_throw(hit, live)
		elif hit.has("shake"):
			if hit.arc > 90.0:
				_thud(global_position, hit.shake, hit.reach * 0.9)
				if not attack.has("bluff"):
					ShockRing.burst(get_parent(), global_position + Vector3(0, 0.12, 0), 0.0, hit.reach, PI, Color(0.80, 0.74, 0.60, 0.8))
			else:
				_thud(global_position - global_basis.z * hit.reach * 0.75, hit.shake, 2.4)
		if hit.has("sweep"):
			ShockRing.swipe(self, 1.3, hit.reach, deg_to_rad(hit.arc), (hit.to - hit.from) / Library.FPS / _pace, hit.sweep, Color(1.0, 0.96, 0.88, 0.95))
	if live == _landed or hit.has("thrown") or attack.has("bluff"):
		return
	if dist > hit.reach or absf(target.global_position.y - global_position.y) > 1.3:
		return
	if dist > 0.35 and (-global_basis.z).angle_to(aim) > deg_to_rad(hit.arc):
		return
	if target.take_hit(global_position, int(hit.damage), hit.knockback, Library.stagger(id, attack, live), hit.get("mercy", -1.0)):
		_landed = live


## Let fly at where the hunter is heading. Turning or stopping once it's in the air dodges it.
func _throw(hit: Dictionary, live: int) -> void:
	var ahead := -global_basis.z
	var to := _flat(target.global_position + target.velocity * attack.get("lead", 0.0) - global_position)
	var rock := Rock.new()
	rock.hit = hit
	rock.stagger = Library.stagger(id, attack, live)
	rock.target = target
	rock.label = attack.label
	get_parent().add_child(rock)
	rock.launch(_model.rock_at(), global_position + ahead * clampf(to.dot(ahead), 3.5, 24.0) + Vector3(0, target.global_position.y - global_position.y, 0))


## Don't walk off ledges: edge round the drop, or stop short of it.
func _mind_the_edge(want: Vector3) -> Vector3:
	if want.length() < 0.2:
		return want
	for turned: float in [0.0, 0.9 * _circle, -0.9 * _circle]:
		var way := want.rotated(Vector3.UP, turned)
		var ahead := global_transform.translated(way.normalized() * (0.65 + kind.radius) + Vector3(0, 0.7, 0))
		if test_move(ahead, Vector3(0, -3.2, 0)):
			return way
	return Vector3.ZERO


## Mill about near home: short walks between pauses.
func _idle_walk(delta: float) -> Vector3:
	var back := _flat(home - global_position)
	if back.length() > 6.0:
		return _around_obstacles(back.normalized() * _speed * 0.7, delta)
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
			Art.tint(_model, ICY if _chill_left > 0.0 and state != State.DEAD else Color.TRANSPARENT)
	_animate(delta * _pace)
	if kind.big:
		_clear_the_view(delta)


## Something this big would hide the whole fight when it gets between the camera and the hunter,
## so it turns see-through while it does.
func _clear_the_view(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.projection != Camera3D.PROJECTION_PERSPECTIVE:
		return
	var eye := _flat(cam.global_position)
	var line := _flat(target.global_position) - eye
	var near := _flat(nearest(cam.global_position))
	var along := clampf((near - eye).dot(line) / maxf(line.length_squared(), 0.01), 0.0, 1.0)
	var off := near.distance_to(eye + line * along)
	var blocks: bool = off < kind.girth + 0.5 and along < 0.92 and near.distance_to(_flat(target.global_position)) > 0.6
	var fade := move_toward(_fade, 0.72 if blocks else 0.0, delta * 5.0)
	if fade == _fade:
		return
	_fade = fade
	for mi: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		mi.transparency = _fade


## Bouncy cartoon motion: every pose is a few target angles the rig eases toward.
func _animate(delta: float) -> void:
	_t += delta
	var speed := _flat(velocity).length()
	var run := clampf(speed / _speed, 0.0, 1.0)
	_stride += speed * delta * kind.walk
	var s := sin(_stride)
	_step_offset = lerpf(_step_offset, 0.0, 1.0 - exp(-18.0 * delta))
	var hop: float = absf(cos(_stride)) * kind.bounce * run
	var tilt: float = s * (0.05 if kind.big else 0.1) * run
	var weight := 1.0 - exp(-16.0 * delta)
	_model.show_glint(Library.glint(attack, frame()) if state == State.ATTACK else 0.0)
	if _model.has_method("animate"):
		_model.animate(self, delta)  # Moves by itself, dying included.
		return
	var rest := Library.guard(id)
	var p := rest.duplicate()
	match state:
		State.ATTACK:
			# Sample between physics ticks, so swings stay smooth at any frame rate.
			var f := frame() + Engine.get_physics_interpolation_fraction() * _pace
			p = Library.sample(attack, f, rest)
			weight = clampf(f / BLEND_FRAMES, 0.05, 1.0)
			# Never step so far into a blow that it ends up inside the hunter.
			p.room = _flat(target.global_position - global_position).length() - 0.62
			tilt = 0.0
			hop = 0.0
		State.HURT, State.DEAD:
			_model.hurt_pose(p)
			weight = 1.0 - exp(-(9.0 if kind.big else 30.0) * delta)
		_:
			_model.move_pose(p, s, run, _t, state == State.CHASE and _rest <= 0.0)
			if kind.big:
				weight = 1.0 - exp(-8.0 * delta)
	_model.apply_pose(_model.carry(p), weight, hop + _step_offset, tilt)
	if state == State.DEAD and kind.big:
		# Timber: it teeters, then keels over, on its back.
		var fall := pow(clampf(_time / 0.95, 0.0, 1.0), 2.5) * PI * 0.5
		_model.rotation = Vector3(fall * 0.97, 0, 0)
		_model.position = Vector3(0, 0.75, 0) * (fall / PI * 2.0)
	elif state == State.DEAD:
		# Tumble backward head over heels, around the middle of the body.
		var spin := Basis(Vector3.RIGHT, _time * 11.0)
		var pivot := Vector3(0, kind.height * 0.47, 0)
		_model.body.transform = Transform3D(spin, pivot - spin * pivot)
	_model.fidget(_t, hop, run)
	_model.sway(delta, speed)
