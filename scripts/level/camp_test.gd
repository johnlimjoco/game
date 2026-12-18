extends Node
## Test tool (`-- --camps`): visits every goblin camp, checks the band is standing where it
## should, fights it for a while, then tries the ways to fall and to die. Prints what happened.

const Mob = preload("res://scripts/enemies/mob.gd")
const FIGHT_TIME := 45.0

var hunt: Node3D

var _hunter: CharacterBody3D


func _ready() -> void:
	_hunter = hunt._hunter
	_run()


func _wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await get_tree().physics_frame


## Walk up to a colony and stand there for a while: do they come, do they land bites?
func _visit_bats(band: Node3D) -> void:
	var camp: Vector3 = band.camps[0]
	var spot := camp + Vector3(8, 0, 0)
	spot.y = hunt._level.height_at(spot.x, spot.z) + 0.5
	_hunter.revive(spot)
	_hunter.test_dir = Vector3.ZERO
	var bites := 0
	var first := -1.0
	var last := 100
	var far := 0.0
	for t in 1200:
		await get_tree().physics_frame
		if _hunter.health < last:
			bites += 1
			if first < 0.0:
				first = t / 60.0
		if _hunter.health < 40:
			_hunter.health = 100
		last = _hunter.health
		for g in band.mobs:
			far = maxf(far, g.global_position.distance_to(camp))
	print("BATS at %s: %d bites in 20 s, first after %.1f s, farthest from the roost %.0f m" % [camp.round(), bites, first, far])


func _run() -> void:
	var level: Node3D = hunt._level
	var colonies: Array = hunt._bands.filter(func(b): return b.members.has("bat"))
	print("BATS: %d colonies" % colonies.size())
	for i in range(0, colonies.size(), maxi(colonies.size() / 5, 1)):
		await _visit_bats(colonies[i])
	for band: Node3D in hunt._bands.filter(func(b): return not b.members.has("bat")):
		# Stand back on the closest trail, far enough not to be noticed yet.
		var camp: Vector3 = band.camps[0]
		var spot := Vector3.INF
		for line: PackedVector3Array in [level.field_trail, level.west_trail, level.climb, level.east_trail, level.warren]:
			for p in line:
				if p.distance_to(camp) > 13.0 and p.distance_to(camp) < spot.distance_to(camp):
					spot = p
		_hunter.revive(spot + Vector3(0, 0.5, 0))
		_hunter.test_dir = Vector3.ZERO
		await _wait(3.0)
		var off: Array = []
		for i in band.mobs.size():
			var g: CharacterBody3D = band.mobs[i]
			off.append("%s %.1f m away%s" % [g.id, g.global_position.distance_to(band.posts[i]), "" if g.is_on_floor() else " IN THE AIR"])
		print("CAMP %s at %s: %s" % [band.name, camp.round(), ", ".join(off)])
		var fallen := 0
		var deaths := 0
		var lost := {}
		var stuck := 0
		var t := 0
		while t < FIGHT_TIME * 60.0 and band.mobs.any(func(g): return g.is_alive()):
			t += 1
			await get_tree().physics_frame
			var near: CharacterBody3D = null
			for g: CharacterBody3D in band.mobs:
				if g.is_alive():
					if near == null or g.global_position.distance_to(_hunter.global_position) < near.global_position.distance_to(_hunter.global_position):
						near = g
					if g.state == Mob.State.CHASE and g._stuck > 0.34:
						stuck += 1
				elif not g.visible and g.health > 0 and not lost.has(g):
					lost[g] = true
			if _hunter.health <= 25:
				deaths += 1
				_hunter.health = 100
			if _hunter.global_position.distance_to(camp) > 60.0:
				fallen += 1
				_hunter.revive(spot + Vector3(0, 0.5, 0))
			if near == null:
				break
			var to := near.global_position - _hunter.global_position
			to.y = 0.0
			_hunter.test_dir = to.normalized() * (1.0 if to.length() > 1.1 else 0.11)
			if to.length() < 2.2 and t % 10 == 0:
				_hunter.request_attack()
		var left: int = band.mobs.filter(func(g): return g.is_alive()).size()
		print("    fought %.0f s: %d left, %d went over an edge, hunter patched up %d times, strayed %d, goblins blocked %d times" % [t / 60.0, left, lost.size(), deaths, fallen, stuck])
	_hunter.test_dir = Vector3.ZERO
	# Falls: into the river, into the chasm. Each should end back on safe ground.
	var rim: Vector3 = level._over_gorge(level.field_trail)[0]
	var bridge: PackedVector3Array = level._over_gorge(level.secret_trail)
	for fall: Array in [["off the rope bridge", bridge[0], bridge[bridge.size() / 2] + Vector3(0, 0.5, 4)], ["into the gorge", rim, rim + Vector3(26, 0, -20)], ["into the chasm", level._along(level.warren, 0.18), Vector3(206, 40, -246)]]:
		_hunter.revive(fall[1] + Vector3(0, 0.5, 0))
		hunt._footing.clear()
		await _wait(2.0)
		var before := _hunter.global_position
		_hunter.global_position = fall[2]
		_hunter.reset_physics_interpolation()
		var t := 0
		while t < 1200 and _hunter.global_position.distance_to(before) > 4.0:
			t += 1
			await get_tree().physics_frame
		print("FALL %s: %s after %.1f s, health %d, at %s" % [fall[0], "back safe" if t < 1200 else "NEVER CAME BACK", t / 60.0, _hunter.health, _hunter.global_position.round()])
	hunt._rest = 0
	_hunter.revive(level.climb[0] + Vector3(0, 0.5, 0))
	await _wait(1.0)
	_hunter._mercy = 0.0
	_hunter.take_hit(_hunter.global_position + Vector3(1, 0, 0), 999)
	await _wait(5.0)
	print("SLAIN at the foot of the winding path: back at %s with %d health (rest spot %s)" % [_hunter.global_position.round(), _hunter.health, hunt._rests[hunt._rest].round()])
	get_tree().quit()
