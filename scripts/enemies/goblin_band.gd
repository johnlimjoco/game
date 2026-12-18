extends Node3D
## A goblin warband: spawns one of each kind, shares alarms, and takes turns attacking so
## the hunter never faces everyone at once. A fresh band arrives a while after it's beaten.

const Goblin = preload("res://scripts/enemies/goblin.gd")
const Model = preload("res://scripts/enemies/goblin_model.gd")

const SIGHT_RANGE := 7.5
const MAX_ATTACKERS := 2
const RESPAWN_DELAY := 8.0
## Least time between two goblins starting to swing, so attacks can be read one by one.
const START_GAP := 0.7
const SPOTS := [Vector3(0, 0, 0), Vector3(1.6, 0, 1.5), Vector3(-0.6, 0, -2.2), Vector3(2.6, 0, -0.6), Vector3(1.1, 0, -3.2), Vector3(-2.0, 0, -1.2)]

## Practice mode, set by the Attack Lab: only this goblin, using only this attack.
static var only_kind := ""
static var only_attack := ""

## Beyond this distance the hunter counts as running away, and ranged goblins may cut in.
const KITE_RANGE := 4.0

var target: CharacterBody3D
## Places the band can gather; the first is where it starts.
var camps: Array[Vector3] = [Vector3.ZERO]
var goblins: Array[CharacterBody3D] = []
var beaten := 0  # How many goblins the hunter has felled.

var _attackers: Array[CharacterBody3D] = []
var _respawn := 0.0
var _gap := 0.0


func _ready() -> void:
	for i in Model.KINDS.size():
		if only_kind != "" and Model.KINDS[i].name != only_kind:
			continue
		var g: CharacterBody3D = Goblin.new()
		g.kind_index = i
		g.band = self
		g.target = target
		add_child(g)
		goblins.append(g)
	gather(camps[0])


## Bring the whole band back, healthy, to a camp.
func gather(camp: Vector3) -> void:
	_attackers.clear()
	_respawn = RESPAWN_DELAY if only_kind == "" else 2.0
	for i in goblins.size():
		goblins[i].revive(camp + SPOTS[i] + Vector3(0, 0.5, 0))


func alert_all() -> void:
	for g in goblins:
		g.alert()


## Ask for a turn to attack. Returns true while the goblin holds one.
func claim(g: CharacterBody3D) -> bool:
	if g in _attackers:
		return true
	if g.ranged and g.global_position.distance_to(target.global_position) > KITE_RANGE:
		# Only goblins actually swinging count against it, not ones still giving chase;
		# otherwise running away would tie up every turn with goblins that can't catch up.
		var swinging := _attackers.filter(func(a): return a.state == Goblin.State.ATTACK)
		if swinging.size() >= MAX_ATTACKERS:
			return false
		_attackers.append(g)
		return true
	if _attackers.size() >= MAX_ATTACKERS:
		return false
	# Nearest waiting goblin goes first, so turns pass around instead of sticking.
	var mine := g.global_position.distance_squared_to(target.global_position)
	for other in goblins:
		if other != g and other.ready_to_attack() and not other in _attackers \
				and other.global_position.distance_squared_to(target.global_position) < mine:
			return false
	_attackers.append(g)
	return true


## Called by a goblin about to swing; spaces the swings out.
func may_start() -> bool:
	if _gap > 0.0:
		return false
	_gap = START_GAP
	return true


func release(g: CharacterBody3D) -> void:
	_attackers.erase(g)


func _physics_process(delta: float) -> void:
	_gap -= delta
	var alive := 0
	for g in goblins:
		if g.is_alive():
			alive += 1
			if g.state == Goblin.State.IDLE and g.global_position.distance_to(target.global_position) < SIGHT_RANGE and not target.is_dead():
				alert_all()
	if alive == 0:
		_respawn -= delta
		if _respawn <= 0.0:
			# Arrive at the camp farthest from the hunter, never on top of them.
			var far := camps[0]
			for camp in camps:
				if camp.distance_to(target.global_position) > far.distance_to(target.global_position):
					far = camp
			gather(far)
