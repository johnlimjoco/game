extends RefCounted
## How the bear hunts the dark heart of the western forest. It keeps pace with the hunter between the
## trees, just near enough for its eyes to show, and keeps out of the light while it stalks. Linger in
## the dark and it comes closer, growls, and strikes. Light only buys time: it charges at the edge to
## scare its prey out, and if they stay, it comes in after them. After a while in there it goes back
## to the dark, to start again.
## It behaves like a real, furious bear at the bars of a cage: dead still and silent just before it
## strikes, and rushing up to the edge of the light to slam its paws down, blowing hard.

const Level = preload("res://scripts/level/highland_level.gd")

## Seconds in the dark before it strikes, and how soon the light calms it again.
const PATIENCE := 6.5
const CALMING := 3.0
## The same in the light: it shies for a moment when its prey gets there, then works itself up to going in.
const SHY := 1.5
const LIT_PATIENCE := 11.0
## How long it fights in the light before it has had enough.
const LIT_FIGHT := 14.0
## How far off it keeps: at first, and when it's about to strike.
const FAR := 19.0
const CLOSE := 11.0
## Walked right up to, it doesn't wait.
const TOO_CLOSE := 6.2
const PACE := 9.6  # Enough to keep up with someone running, going round the light.
## From this much nerve on it freezes and goes quiet.
const STILL := 0.80
const DEEP := 0.93  # Only prey this far into the dark interests it,
const LEAVE := 0.80  # and once it hunts, it follows out to here.
const NOTICE := 70.0  # Meters from which it hears someone.
## Meters outside a pool's edge that its body stays while it stalks.
const SHUN := 2.6

var level: Level
var hunting := false  # Following the hunter about, rather than waiting at its den.
var nerve := 0.0  # 0 to 1: how near it is to striking.
var strikes := 0

var _bluff := ""  # A mock charge at someone in the light: "rush" up to its edge, then "stay" there a while.
var _bluff_wait := 3.5
var _bluff_left := 0.0
var _edge := Vector3.INF
var _goal := Vector3.INF
var _goal_left := 0.0
var _side := 1.0
var _round := {}  # Which way it is going round each pool.
var _round_at := 0
var _lit := 0.0  # Seconds the hunter has been in the light.
var _bared := 0.0  # Seconds it has been fighting in the light.
var _trunks := PackedVector2Array()  # The ones close enough to matter,
var _wood := PackedVector2Array()  # out of all of them.
var _look_left := 0.0
var _passing := Vector2.INF  # The tree it is going round, and on which side.
var _pass_side := 1.0


func _init(in_level: Level) -> void:
	level = in_level
	for g: Array in level.giants:
		var at: Vector3 = g[0].origin
		if level.darkness_at(at.x, at.z) > LEAVE - 0.2:
			_wood.append(Vector2(at.x, at.z))


## How far a spot is from the nearest light: below 0 inside a pool.
func from_light(p: Vector3) -> float:
	var far := 1e9
	for pool: Array in level.pools:
		far = minf(far, Vector2(pool[0].x - p.x, pool[0].z - p.z).length() - pool[1] * 0.95)
	return far


func calm() -> void:
	hunting = false
	nerve = 0.0
	_goal_left = 0.0
	_bluff = ""
	_bared = 0.0


## Holding its breath, about to strike.
func is_still() -> bool:
	return hunting and nerve > STILL


func is_rushing() -> bool:
	return _bluff == "rush"


## Right at the edge of the light, face to face.
func is_at_edge() -> bool:
	return _bluff == "stay"


## Mock charges, for as long as the hunter hides in the light. They never hurt.
func _mock(mob: CharacterBody3D, lit: bool, dist: float, delta: float) -> void:
	if not lit:
		_bluff = ""
		_bluff_wait = maxf(_bluff_wait, 3.0)
		return
	_bluff_left -= delta
	match _bluff:
		"":
			_bluff_wait -= delta
			if _bluff_wait <= 0.0 and dist < 28.0:
				_edge = _edge_near(mob)
				_bluff_wait = 1.5
				if _edge != Vector3.INF:
					_bluff = "rush"
					_bluff_left = 5.0
		"rush":
			if mob._flat(_edge - mob.global_position).length() < 1.6 and mob.is_on_floor():
				_bluff = "stay"
				_bluff_left = mob._rng.randf_range(4.5, 6.5)
				mob._start_attack("stomp")
				mob.attack = mob.attack.duplicate()
				mob.attack["bluff"] = true
			elif _bluff_left <= 0.0:
				_bluff = ""
				_bluff_wait = 4.0
		"stay":
			if _bluff_left <= 0.0:
				_bluff = ""
				_bluff_wait = mob._rng.randf_range(8.0, 14.0)
				_goal_left = 0.0


## Where it can come right up to the light the hunter stands in, on its own side.
func _edge_near(mob: CharacterBody3D) -> Vector3:
	var at: Vector3 = mob.target.global_position
	for pool: Array in level.pools:
		var middle: Vector3 = pool[0]
		if mob._flat(at - middle).length() > pool[1]:
			continue
		var out: Vector3 = mob._flat(mob.global_position - middle).normalized()
		for turn: float in [0.0, 20.0, -20.0, 40.0, -40.0, 65.0, -65.0]:
			var p: Vector3 = middle + out.rotated(Vector3.UP, deg_to_rad(turn)) * (pool[1] * 0.95 + SHUN + 0.9)
			p.y = level.height_at(p.x, p.z)
			if absf(p.y - middle.y) < 2.5 and _trunk_near(p) > 2.8 and from_light(p) > SHUN:
				return p
	return Vector3.INF


## Once a tick, before the monster acts: follow, strike or break off.
func think(mob: CharacterBody3D, delta: float) -> void:
	if mob.state == mob.State.DEAD:
		return
	var prey: CharacterBody3D = mob.target
	var at := prey.global_position
	var dist: float = mob._flat(at - mob.global_position).length()
	var busy: bool = hunting or mob.state == mob.State.CHASE
	var here: bool = not prey.is_dead() and (busy or dist < NOTICE) and level.darkness_at(at.x, at.z) > (LEAVE if busy else DEEP)
	_look_left -= delta
	if _look_left <= 0.0:
		_look_left = 0.5
		_trunks.clear()
		for t in _wood:
			if t.distance_squared_to(Vector2(mob.global_position.x, mob.global_position.z)) < 3600.0:
				_trunks.append(t)
	var lit := from_light(at) < 0.0
	_lit = _lit + delta if lit else 0.0
	if mob.state != mob.State.IDLE and from_light(mob.global_position) < 0.0:
		_bared += delta
	if mob.state == mob.State.CHASE and _bluff == "stay":
		mob._set_state(mob.State.IDLE)  # That was only a warning: it stays there, glaring.
	if mob.state == mob.State.CHASE:
		if not here or _bared > LIT_FIGHT:
			mob._set_state(mob.State.IDLE)
			mob._plan = ""
			nerve = 0.0
			_goal_left = 0.0
		return
	if mob.state != mob.State.IDLE:
		return
	hunting = here
	_mock(mob, lit and here, dist, delta)
	if mob.state != mob.State.IDLE:
		return
	if not here:
		nerve = 0.0
		if dist > 45.0:
			mob.health = int(mob.Library.monster(mob.id).health)  # Licked its wounds.
		return
	if lit:
		nerve = maxf(nerve - delta / CALMING, 0.0) if _lit < SHY else nerve + delta / LIT_PATIENCE
	elif dist < 30.0:
		nerve += delta / PATIENCE
	if mob.is_on_floor() and (nerve >= 1.0 or (not lit and dist < TOO_CLOSE)):
		nerve = 0.0
		_bluff = ""
		_bared = 0.0
		strikes += 1
		mob._rest = 0.0
		mob._set_state(mob.State.CHASE)


## Where to go while it follows: a dark spot among the trees ahead of the hunter and off to one side.
func walk(mob: CharacterBody3D, delta: float) -> Vector3:
	if is_still() or _bluff == "stay":
		return Vector3.ZERO
	if _bluff == "rush":
		return round_trunks(mob, mob._flat(_edge - mob.global_position).normalized() * PACE)
	var at: Vector3 = mob.target.global_position
	_goal_left -= delta
	var ring := lerpf(FAR, CLOSE, nerve)
	if _goal_left <= 0.0:
		_goal = _choose(mob, ring)
		_goal_left = 0.5 if mob.target.velocity.length() > 2.0 else mob._rng.randf_range(2.5, 4.5)
	if _goal == Vector3.INF:
		return Vector3.ZERO
	var to: Vector3 = mob._flat(_goal - mob.global_position)
	if to.length() < 1.0:
		return Vector3.ZERO
	var off: float = mob._flat(at - mob.global_position).length()
	# A slow prowl when there's no hurry; as fast as it takes when left behind.
	var pace := lerpf(1.8, PACE, clampf(maxf((to.length() - 3.0) / 6.0, (off - 21.0) / 5.0), 0.0, 1.0))
	return round_trunks(mob, to.limit_length(1.0) * pace)


func _choose(mob: CharacterBody3D, ring: float) -> Vector3:
	var prey: CharacterBody3D = mob.target
	var at := prey.global_position
	var ahead: Vector3 = mob._flat(prey.velocity)
	if ahead.length() < 1.0:
		# They've stopped: prowl part of the way round them, one way and then the other.
		ahead = mob._flat(mob.global_position - at).rotated(Vector3.UP, mob._rng.randf_range(-1.2, 1.2))
	at += mob._flat(prey.velocity) * 1.2
	ahead = ahead.normalized()
	var best := INF
	var spot := Vector3.INF
	for turn: float in [0.0, 25.0, 45.0, 65.0, 90.0, 120.0]:
		for side: float in [1.0, -1.0]:
			var way := ahead.rotated(Vector3.UP, deg_to_rad(turn * side))
			var p := at + way * ring
			p.y = level.height_at(p.x, p.z)
			if from_light(p) < SHUN + 1.0 or level.darkness_at(p.x, p.z) < LEAVE - 0.05 or absf(p.y - at.y) > 7.0 or level.is_lost(p) or level.gorge_at(p.x, p.z) > 0.0:
				continue
			if _trunk_near(p) < 3.1:
				continue
			var cost: float = p.distance_to(mob.global_position) * 0.5 + absf(turn - 40.0) * 0.14 + (4.0 if side != _side else 0.0)
			# Crossing the hunter's path would give it away.
			var close := Geometry3D.get_closest_point_to_segment(at, mob.global_position, p)
			cost += maxf(9.0 - close.distance_to(at), 0.0) * 3.0
			if _behind_trunk(at, p):
				cost += 7.0  # Its eyes should show.
			if cost < best:
				best = cost
				spot = p
				_side = side
	return spot


func _behind_trunk(from: Vector3, p: Vector3) -> bool:
	var a := Vector2(from.x, from.z)
	var b := Vector2(p.x, p.z)
	for t in _trunks:
		if t.distance_squared_to(Geometry2D.get_closest_point_to_segment(t, a, b)) < 1.7:
			return true
	return false


## Whether a trunk stands where its body would pass on the way from one spot to another.
func is_blocked(from: Vector3, to: Vector3) -> bool:
	var a := Vector2(from.x, from.z)
	var b := Vector2(to.x, to.z)
	for t in _trunks:
		if t.distance_to(Geometry2D.get_closest_point_to_segment(t, a, b)) < 2.0:
			return true
	return false


## The way past the trunk that stands between two spots. It keeps to the side it first chose, or it would
## dither behind the tree.
func way_round(from: Vector3, to: Vector3) -> Vector3:
	var a := Vector2(from.x, from.z)
	var b := Vector2(to.x, to.z)
	var tree := Vector2.INF
	for t in _trunks:
		if t.distance_to(Geometry2D.get_closest_point_to_segment(t, a, b)) < 2.0 and t.distance_squared_to(a) < tree.distance_squared_to(a):
			tree = t
	if tree == Vector2.INF:
		return Vector3(b.x - a.x, 0, b.y - a.y).normalized()
	var aside := (b - a).normalized().orthogonal()
	if tree.distance_to(_passing) > 0.5:
		_passing = tree
		_pass_side = -1.0 if (tree - a).dot(aside) > 0.0 else 1.0
		# Not that side if another tree fills it.
		if _trunk_near(Vector3(tree.x, 0, tree.y) + Vector3(aside.x, 0, aside.y) * _pass_side * 3.6) < 2.4:
			_pass_side = -_pass_side
	var by := tree + aside * _pass_side * 3.8 - a
	if by.length() < 1.2:
		by = b - a
	return Vector3(by.x, 0, by.y).normalized()


func _trunk_near(p: Vector3) -> float:
	var far := 1e9
	for t in _trunks:
		far = minf(far, t.distance_squared_to(Vector2(p.x, p.z)))
	return sqrt(far)


## Bend the way round any trunk standing in it.
func round_trunks(mob: CharacterBody3D, want: Vector3) -> Vector3:
	var here := Vector2(mob.global_position.x, mob.global_position.z)
	var way := Vector2(want.x, want.z).normalized()
	for t in _trunks:
		var to := t - here
		var along := to.dot(way)
		if along <= 0.0 or along > 6.0:
			continue
		var beside := to.x * way.y - to.y * way.x
		if absf(beside) < 3.4:
			var bend := (1.0 - absf(beside) / 3.4) * (1.0 - along / 8.0) * 1.3
			return want.rotated(Vector3.UP, -bend if beside < 0.0 else bend)
	return want


## While it stalks it keeps out of the light: slide along its edge. In a fight nothing holds it back.
func shun(mob: CharacterBody3D, want: Vector3) -> Vector3:
	if mob.state != mob.State.IDLE:
		return want
	var here: Vector3 = mob._flat(mob.global_position)
	for pool: Array in level.pools:
		var out: Vector3 = here - mob._flat(pool[0])
		var gap: float = out.length() - pool[1] * 0.95 - SHUN
		out = out.normalized()
		if gap < -SHUN:
			return out * 4.0  # Done in there: back to the dark.
		if want.length() < 0.1 or want.dot(out) >= 0.0 or gap > 0.4 + want.length() * 0.09:
			continue
		# Keep going the way it first turned, or it would dither in front of the light.
		var along := Vector3(-out.z, 0, out.x)
		if _round.get(pool[0], 0.0) == 0.0 or Engine.get_physics_frames() - _round_at > 60:
			_round[pool[0]] = 1.0 if want.dot(along) >= 0.0 else -1.0
		_round_at = Engine.get_physics_frames()
		want = (along * _round[pool[0]] + out * 0.15) * want.length()
	return want
