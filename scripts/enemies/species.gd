extends RefCounted
## Every kind of monster: how it looks and moves. What its attacks do is in data/mob_attacks.json.

const GoblinModel = preload("res://scripts/enemies/goblin_model.gd")
const BearModel = preload("res://scripts/enemies/bear_model.gd")
const TrollModel = preload("res://scripts/enemies/troll_model.gd")
const BatModel = preload("res://scripts/enemies/bat_model.gd")

## height, radius: size of the solid body. girth: how far the body reaches past a goblin's, so
## the sword connects with its hide and not its middle. long: extra half-length on all fours. push: share of a knockback it feels.
## big: solid to the hunter, topples over when slain. sight: how near before it notices.
## walk: leg swing per meter (radians). bounce: how much it bobs along. turn: how fast it
## turns while chasing. varied: picks at random among the attacks that suit the distance.
## watches: how near the hunter gets before it stops and stares, long before it attacks.
## clambers: walks over fallen logs, paws on top, where others have to go round.
## shadow: how big it is on screen next to a goblin (for the Attack Lab's camera).
const DEFAULTS := {
	"height": 1.18, "radius": 0.26, "girth": 0.0, "push": 1.0, "big": false, "sight": 7.5,
	"walk": 4.6, "bounce": 0.07, "turn": 10.0, "speed": 4.6, "circle": 3.6, "ranged": false,
	"varied": false, "clambers": false, "rest": [1.5, 2.3], "shadow": 1.0, "flies": false, "watches": 0.0,
}
const BEAR := {
	"name": "bear", "height": 3.45, "radius": 1.42, "girth": 1.28, "long": 1.35, "push": 0.12, "big": true, "sight": 13.0,
	"walk": 1.9, "bounce": 0.10, "turn": 4.0, "speed": 5.4, "circle": 5.7, "ranged": true, "varied": true,
	"rest": [0.7, 1.6], "shadow": 4.3, "clambers": true, "watches": 42.0,
}
const TROLL := {
	"name": "troll", "height": 3.6, "radius": 0.85, "girth": 0.7, "push": 0.08, "big": true, "sight": 14.0,
	"walk": 1.5, "bounce": 0.12, "turn": 2.6, "speed": 2.7, "circle": 5.0, "ranged": true, "varied": true,
	"rest": [0.5, 1.3], "shadow": 3.2,
}
const BAT := {
	"name": "bat", "height": 0.35, "radius": 0.14, "girth": 0.21, "sight": 11.0, "shadow": 0.63, "flies": true,
}


static func all() -> Array:
	return (GoblinModel.KINDS + [BEAR, TROLL, BAT]).map(func(k: Dictionary) -> Dictionary: return DEFAULTS.merged(k, true))


static func named(id: String) -> Dictionary:
	for k: Dictionary in all():
		if k.name == id:
			return k
	return {}


static func model(kind: Dictionary) -> Node3D:
	var m: Node3D
	match kind.name:
		"bear": m = BearModel.new()
		"troll": m = TrollModel.new()
		"bat": m = BatModel.new()
		_: m = GoblinModel.new()
	m.build(kind)
	return m
