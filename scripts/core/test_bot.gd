extends Node
## Plays the hunter automatically, to measure how dangerous the fights are.
##   mash     runs at the nearest goblin swinging nonstop
##   careful  stays out of reach, rolls through attacks, and only hits goblins that are
##            recovering, keeping enough stamina back for a roll
##   caster   for the mage: backs away while charging fireballs, rolls through attacks, and
##            uses frost when crowded
## Prints each round's outcome, then the totals, and quits.

const Mob = preload("res://scripts/enemies/mob.gd")
const ROUNDS := 12
const ROUND_LIMIT := 90.0  # Seconds.

var style := "mash"
var hunter: CharacterBody3D
var band: Node3D

var _round := 0
var _wins := 0
var _time := 0.0
var _tick := 0
var _rng := RandomNumberGenerator.new()
var _seed := 5
var _hurt := {}  # Damage taken, by attack.
var _last_health := 100
var _seen := {}  # Attacks already reacted to.


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--bot-seed")
	_seed = int(args[i + 1]) if i >= 0 else 5
	_rng.seed = _seed


func _physics_process(delta: float) -> void:
	_time += delta
	_tick += 1
	if hunter.health < _last_health:
		for g in band.mobs:
			if g.state == Mob.State.ATTACK and g._landed >= 0 and g.frame() - g.attack.hits[g._landed].to < 3.0:
				_hurt[g.attack.label] = _hurt.get(g.attack.label, 0) + _last_health - hunter.health
				break
	_last_health = hunter.health
	var alive: Array = band.mobs.filter(func(g): return g.is_alive())
	if hunter.is_dead() or alive.is_empty() or _time > ROUND_LIMIT:
		_finish_round(alive.size())
		return
	if style == "mash":
		_mash(alive)
	elif style == "caster":
		_caster(alive)
	else:
		_careful(alive)


func _finish_round(left: int) -> void:
	var result := "slain" if hunter.is_dead() else ("won" if left == 0 else "timeout")
	print("BOT %s round %d: %s after %.1fs, health %d, goblins left %d" % [style, _round, result, _time, hunter.health, left])
	_wins += 1 if result == "won" else 0
	_round += 1
	_time = 0.0
	_seen.clear()
	if _round >= ROUNDS:
		print("BOT %s won %d of %d, damage taken by attack: %s" % [style, _wins, ROUNDS, _hurt])
		get_tree().quit()
	for g in band.mobs:
		g._rng.seed = _seed * 1000 + _round * 100 + g.kind_index + g.number * 17
	hunter.revive(Vector3(-13.5, 0.6, 11.5))
	band.gather(band.camps[0])


func _nearest(list: Array) -> Node3D:
	var best: Node3D = list[0]
	for g in list:
		if _to(g).length() < _to(best).length():
			best = g
	return best


func _to(g: Node3D) -> Vector3:
	# To the hide of big ones, as if it were a goblin standing there.
	var v: Vector3 = g.nearest(hunter.global_position) - hunter.global_position
	v.y = 0.0
	return v.normalized() * maxf(v.length() - g.kind.girth, 0.05)


func _mash(alive: Array) -> void:
	var to := _to(_nearest(alive))
	hunter.test_dir = to.normalized() * (1.0 if to.length() > 1.1 else 0.11)
	if hunter.skill == "whirl" and alive.filter(func(g): return _to(g).length() < 4.0).size() >= 2:
		hunter.request_skill()
	if to.length() < 2.2 and _tick % 10 == 0:
		hunter.request_attack()


func _careful(alive: Array) -> void:
	if _dodge(alive):
		return
	var open := alive.filter(func(g): return g.state == Mob.State.HURT \
		or (g.state == Mob.State.ATTACK and g.frame() > g.attack.hits[-1].to))
	var threats := alive.filter(func(g): return g.state == Mob.State.ATTACK and g.frame() <= g.attack.hits[-1].to)
	if not open.is_empty() and hunter.stamina > 45.0:
		var g := _nearest(open)
		var to := _to(g)
		hunter.test_dir = to.normalized() * (1.0 if to.length() > 1.2 else 0.11)
		# A leap covers the last stretch, but only when already running that way; an ordinary
		# slash needs to be properly in reach.
		var v := Vector3(hunter.velocity.x, 0.0, hunter.velocity.z)
		var leaping: bool = v.length() > 5.0 and rad_to_deg(v.angle_to(to)) < hunter.running_attack_angle
		# Longer weapons start from further off.
		var further: float = maxf(hunter._reach - hunter.SWORD_REACH, 0.0) * 1.2
		if to.length() < (1.7 if leaping else 1.4) + further and not hunter.is_attacking() and threats.is_empty():
			if hunter.skill == "whirl" and hunter.skill_wait <= 0.0 and alive.filter(func(m): return _to(m).length() < 4.0).size() >= 2:
				hunter.request_skill()
			else:
				hunter.request_attack()
		return
	# Otherwise keep a little distance and wait for a swing.
	var to := _to(_nearest(alive))
	var gap := to.length() - 2.6
	hunter.test_dir = to.normalized() * clampf(gap, -1.0, 1.0)
	if hunter.global_position.length() > 16.0 and gap < 0.0:
		hunter.test_dir = to.normalized().rotated(Vector3.UP, 1.4)
	if hunter.test_dir.length() < 0.11:
		hunter.test_dir = to.normalized() * 0.11


## Roll through a swing about to land nearby. True if it did.
func _dodge(alive: Array) -> bool:
	# React to a swing about to land nearby, with a human-ish delay and some misses.
	for g in alive:
		if g.state != Mob.State.ATTACK:
			continue
		for i in g.attack.hits.size():
			var key := "%d_%d_%d" % [g.get_instance_id(), int(_tick - g.frame()), i]
			var due: float = g.attack.hits[i].from - g.frame()
			if g.attack.hits[i].to - g.attack.hits[i].from > 30.0:
				# A long charge is dodged when it gets close, not when it sets off.
				var charging: bool = due < 0.0 and g.frame() < g.attack.hits[i].to
				due = 5.0 if charging and _to(g).length() < 3.2 else 99.0
			if due < 8.0 and due > 0.0 and not _seen.has(key) and _to(g).length() < 4.0:
				_seen[key] = true
				if _rng.randf() < 0.85:
					hunter.test_dir = _to(g).normalized().rotated(Vector3.UP, 0.8)
					hunter.request_roll()
					return true
	return false


func _caster(alive: Array) -> void:
	var near := _nearest(alive)
	var to := _to(near)
	hunter.test_target = near.global_position + near.velocity * (to.length() / 20.0) + Vector3(0, 0.0 if near.kind.flies else 0.7, 0)
	if _dodge(alive):
		return
	var close := alive.filter(func(g): return _to(g).length() < 4.5).size()
	# Back off in an arc, or a wall ends the retreat.
	hunter.test_dir = -to.normalized().rotated(Vector3.UP, 0.7) if to.length() < 8.0 else to.normalized() * 0.11
	if hunter.is_charging():
		if hunter.level() == 3 or to.length() < 3.0 or hunter.stamina < 26.0:
			hunter.release_attack()
	elif hunter.skill == "frost" and close >= 2 and hunter.skill_wait <= 0.0 and hunter.stamina > 40.0:
		hunter.test_dir = to.normalized() * 0.11
		hunter.request_skill()
	elif to.length() > 5.5 and hunter.stamina > 60.0:
		hunter.hold_attack()
	elif to.length() > 2.5 and to.length() < 4.0 and hunter.stamina > 45.0 and not hunter.is_attacking():
		hunter.request_attack()
