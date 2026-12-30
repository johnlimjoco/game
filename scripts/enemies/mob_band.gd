extends Node3D
## A band of monsters: goblins by default, or whatever `members` lists. They share alarms, but
## each attacks whenever it's ready: only its own wind-ups and the pause after each attack hold it
## back. A fresh band arrives a while after it's beaten.

const Mob = preload("res://scripts/enemies/mob.gd")
const Bat = preload("res://scripts/enemies/bat.gd")
const Species = preload("res://scripts/enemies/species.gd")

const SPOTS := [Vector3(0, 0, 0), Vector3(1.6, 0, 1.5), Vector3(-0.6, 0, -2.2), Vector3(2.6, 0, -0.6), Vector3(1.1, 0, -3.2), Vector3(-2.0, 0, -1.2)]

## Practice mode, set by the Attack Lab: monsters that have this attack use nothing else.
static var only_attack := ""

var target: CharacterBody3D
## Places the band can gather; the first is where it starts.
var camps: Array[Vector3] = [Vector3.ZERO]
var mobs: Array[CharacterBody3D] = []
var beaten := 0  # How many the hunter has felled.
## Who is in the band, by name, repeats allowed; empty means one of each goblin.
var members: Array = []
## Exact spots for the goblins to stand, if the ground round the camp isn't open and level.
var posts: Array[Vector3] = []
## Whether a fresh band arrives after this one is beaten, and how many seconds later.
var returns := true
var respawn_delay := 8.0
## Beyond this distance from the hunter the full level puts the band to sleep.
var wake_range := 150.0
## Only create the members once the hunter first comes near.
var lazy := false
## Peaceful mobs gather round but never attack.
var peaceful := false
## Give up and go home when the hunter gets this far from the camp. 0 never does.
var leash := 0.0
## Optional check for places nobody can come back from: lost.call(position) -> bool.
var lost := Callable()

var _respawn := 0.0


func _ready() -> void:
	if not lazy:
		muster()


## Create everyone in `members`, replacing whoever was there.
func muster() -> void:
	for g in mobs:
		remove_child(g)  # At once, so nobody replaced gets in a last blow.
		g.queue_free()
	mobs.clear()
	var kinds := Species.all()
	var wanted: Array = members
	if wanted.is_empty():
		wanted = Species.GoblinModel.KINDS.map(func(k): return k.name)
	for i in kinds.size():
		for k in wanted.count(kinds[i].name):
			var g: CharacterBody3D = Bat.new() if kinds[i].flies else Mob.new()
			g.kind_index = i
			g.number = k
			g.band = self
			g.target = target
			add_child(g)
			mobs.append(g)
	gather(camps[0])


## Where a member stands when the band gathers: bigger ones farther apart.
func _spot(i: int, camp: Vector3) -> Vector3:
	if not posts.is_empty():
		return posts[i % posts.size()] + Vector3(0, 0.5, 0)
	var big: bool = mobs.any(func(g): return g.kind.big)
	var spot: Vector3 = SPOTS[i % SPOTS.size()].rotated(Vector3.UP, i / SPOTS.size() * 0.5)
	return camp + spot * ((2.4 if big else 1.0) + i / SPOTS.size()) + Vector3(0, 0.5, 0)


## Bring the whole band back, healthy, to a camp.
func gather(camp: Vector3) -> void:
	_respawn = respawn_delay
	for i in mobs.size():
		mobs[i].revive(_spot(i, camp))


## Whoever is still alive goes back to camp, rested. The fallen stay down.
func go_home() -> void:
	for i in mobs.size():
		if mobs[i].is_alive():
			mobs[i].revive(_spot(i, camps[0]))


## A sleeping band isn't drawn, simulated or collided with.
func set_awake(on: bool) -> void:
	if on and mobs.is_empty():
		muster()
	if visible != on:
		visible = on
		process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED


## How near the closest member is (or the camp, when none are left).
func distance_to(at: Vector3) -> float:
	var near := camps[0].distance_to(at)
	for g in mobs:
		if g.is_alive():
			near = minf(near, g.global_position.distance_to(at))
	return near


func alert_all() -> void:
	for g in mobs:
		g.alert()


func _physics_process(delta: float) -> void:
	var alive := 0
	for g in mobs:
		if g.is_alive():
			alive += 1
			if lost.is_valid() and not g.kind.flies and lost.call(g.global_position):
				g.fall_away()
				continue
			if leash > 0.0 and g.state == Mob.State.CHASE and target.global_position.distance_to(camps[0]) > leash:
				g.give_up()
				continue
			if g.state == Mob.State.IDLE and g.haunt == null and g.global_position.distance_to(target.global_position) < g.kind.sight and (leash <= 0.0 or target.global_position.distance_to(camps[0]) < leash) and not target.is_dead():
				alert_all()
	if alive == 0 and returns:
		_respawn -= delta
		if _respawn <= 0.0:
			# Arrive at the camp farthest from the hunter, never on top of them.
			var far := camps[0]
			for camp in camps:
				if camp.distance_to(target.global_position) > far.distance_to(target.global_position):
					far = camp
			gather(far)
