extends "res://scripts/enemies/mob_model.gd"
## A troll: four meters of belly and shoulders with a small head and not much in it.
## Drags a tree for a club. Moss, mushrooms and old junk have settled on it.

const SKIN := Color(0.45, 0.51, 0.53)
const SKIN_DARK := Color(0.34, 0.39, 0.42)
const PAUNCH := Color(0.60, 0.61, 0.55)
const NOSE := Color(0.62, 0.45, 0.44)
const MOSS := Color(0.34, 0.42, 0.20)
const HIDE := Color(0.40, 0.29, 0.20)
const CAP := Color(0.66, 0.27, 0.22)
const ROCK := Color(0.50, 0.50, 0.50)

var _rock: Node3D
var _lip: Node3D


func build(which: Dictionary) -> void:
	super(which)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	body = _joint(self, Vector3.ZERO)
	for side in [-1.0, 1.0]:
		# Short bowed legs and enormous flat feet.
		var leg := _joint(body, Vector3(side * 0.46, 1.0, 0))
		Art.capsule(leg, Vector3(0, 0.05, 0), Vector3(side * 0.06, -0.55, 0), 0.33, SKIN)
		Art.sphere(leg, 0.27, Vector3(side * 0.06, -0.5, -0.1), SKIN_DARK, Vector3(1, 0.9, 0.9), 7)
		Art.capsule(leg, Vector3(side * 0.06, -0.5, 0), Vector3(side * 0.05, -0.8, 0), 0.26, SKIN)
		Art.soft(leg, Vector3(0.62, 0.3, 0.98), Vector3(side * 0.06, -0.86, -0.2), SKIN)
		for toe in 3:
			Art.sphere(leg, 0.13, Vector3(side * 0.06 + (toe - 1) * 0.19, -0.88, -0.66 + absf(toe - 1) * 0.07), SKIN, Vector3(1, 0.85, 1.1), 6)
			Art.soft(leg, Vector3(0.13, 0.08, 0.1), Vector3(side * 0.06 + (toe - 1) * 0.19, -0.82, -0.75 + absf(toe - 1) * 0.07), BONE)
		legs.append(leg)
	# A great sagging belly under sloping shoulders.
	Art.sphere(body, 0.94, Vector3(0, 1.52, -0.12), SKIN, Vector3(1.08, 0.95, 1.0), 12)
	Art.sphere(body, 0.80, Vector3(0, 1.45, -0.36), PAUNCH, Vector3(1.0, 0.95, 0.86), 11)
	Art.sphere(body, 0.05, Vector3(0, 1.34, -1.04), SKIN_DARK, Vector3(1.2, 1, 0.6), 6)
	Art.sphere(body, 0.84, Vector3(0, 2.32, 0.08), SKIN, Vector3(1.22, 0.74, 0.88), 11)
	Art.sphere(body, 0.6, Vector3(0, 2.56, 0.36), SKIN_DARK, Vector3(1.4, 0.72, 0.8), 9)  # Hunched back.
	# Hide loincloth on a rope, with a skull for a buckle.
	for k in 13:
		var a := TAU * k / 13.0
		Art.cylinder(body, 0.02, 0.27, 0.55 + 0.16 * (k % 3), Vector3(sin(a) * 0.72, 0.88, cos(a) * 0.64 - 0.06), Art.shade(HIDE, 0.85 + 0.12 * (k % 2)), 5)
	Art.cylinder(body, 0.86, 0.9, 0.13, Vector3(0, 1.12, -0.1), Color(0.56, 0.47, 0.32), 12).scale = Vector3(1, 1, 0.92)
	Art.sphere(body, 0.17, Vector3(0.1, 1.12, -0.96), BONE, Vector3(0.95, 1.05, 0.8), 8)
	for side in [-1.0, 1.0]:
		Art.sphere(body, 0.045, Vector3(0.1 + side * 0.065, 1.13, -1.08), DARK, Vector3.ONE, 6)
	# A strap across the chest with a goblin's bent shield tied to it.
	for k in 9:
		var t := k / 8.0
		var at := Vector3(lerpf(0.78, -0.72, t), lerpf(2.62, 1.42, t), -0.62 - 0.42 * sin(PI * t))
		Art.soft(body, Vector3(0.24, 0.19, 0.12), at, LEATHER, Vector3(0, 0, 38))
	Art.cylinder(body, 0.26, 0.26, 0.06, Vector3(-0.28, 1.86, -1.08), IRON_DARK, 8, Vector3(78, 0, 12))
	Art.sphere(body, 0.09, Vector3(-0.28, 1.87, -1.13), IRON, Vector3(1, 1, 0.6), 6)
	# Warts, moss and mushrooms.
	for k in 16:
		var a := rng.randf() * TAU
		var y := rng.randf_range(1.5, 2.7)
		var wide := 0.98 - absf(y - 1.6) * 0.14
		Art.sphere(body, rng.randf_range(0.05, 0.10), Vector3(sin(a) * wide, y, cos(a) * wide * 0.82), SKIN_DARK if k % 3 else NOSE, Vector3.ONE, 6)
	for lump in [[Vector3(-0.62, 2.84, 0.22), 0.36], [Vector3(-0.2, 2.96, 0.48), 0.32], [Vector3(0.72, 2.78, 0.32), 0.28], [Vector3(0.28, 2.82, 0.66), 0.26]]:
		Art.sphere(body, lump[1], lump[0], MOSS, Vector3(1.15, 0.5, 1.0), 7)
		for k in 3:
			Art.cylinder(body, 0.05, 0.0, 0.3, lump[0] + Vector3((k - 1) * 0.16, -0.12, 0.2), Art.shade(MOSS, 0.8), 5, Vector3(155, 0, (k - 1) * 16))
	for cap in [[Vector3(-0.66, 2.98, 0.2), 0.15], [Vector3(-0.46, 3.0, 0.34), 0.1], [Vector3(0.74, 2.9, 0.34), 0.12]]:
		Art.cylinder(body, 0.045, 0.035, cap[1] * 1.6, cap[0], CLOTH, 5)
		Art.sphere(body, cap[1], cap[0] + Vector3(0, cap[1] * 0.8, 0), CAP, Vector3(1, 0.6, 1), 8)
	for side in [-1.0, 1.0]:
		# Arms that nearly reach the ground.
		var shoulder := _joint(body, Vector3(side * 1.0, 2.5, -0.02))
		Art.sphere(shoulder, 0.42, Vector3.ZERO, SKIN, Vector3(1, 0.95, 1), 8)
		Art.capsule(shoulder, Vector3.ZERO, Vector3(0, -0.68, 0), 0.27, SKIN)
		var elbow := _joint(shoulder, Vector3(0, -0.8, 0))
		Art.sphere(elbow, 0.26, Vector3(0, 0.02, 0.05), SKIN_DARK, Vector3.ONE, 7)
		Art.capsule(elbow, Vector3.ZERO, Vector3(0, -0.55, 0), 0.28, SKIN)
		Art.cylinder(elbow, 0.33, 0.31, 0.26, Vector3(0, -0.4, 0), LEATHER if side < 0.0 else IRON_DARK, 9)
		for k in 5:
			var a := TAU * k / 5.0
			Art.cylinder(elbow, 0.055, 0.0, 0.18, Vector3(sin(a) * 0.36, -0.4, cos(a) * 0.36), BONE if side < 0.0 else IRON, 5, Vector3(cos(a) * 90, 0, -sin(a) * 90))
		var hand := _joint(elbow, Vector3(0, -0.78, 0))
		Art.sphere(hand, 0.3, Vector3.ZERO, SKIN, Vector3(1, 0.95, 1.1), 8)
		for k in 4:
			Art.sphere(hand, 0.105, Vector3(side * -0.06 + (k - 1.5) * 0.15, -0.2, -0.16), SKIN, Vector3(1, 1.35, 1), 6)
		arms.append(shoulder)
		elbows.append(elbow)
		wrists.append(hand)
	_build_head()
	_build_club(wrists[1])
	_rock = _joint(wrists[0], Vector3(0, -0.55, -0.05))
	boulder(_rock, 0.52)
	_bake_joints()
	_rock.visible = false
	_add_glint(wrists[1], Vector3(0, -2.2, 0), 2.6)


static func boulder(parent: Node3D, radius: float) -> void:
	Art.sphere(parent, radius, Vector3.ZERO, ROCK, Vector3(1.0, 0.86, 0.95), 4)
	for k in 7:
		var a := k * 2.4
		var y := 1.0 - 2.0 * (k + 0.5) / 7.0
		var out := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
		Art.sphere(parent, radius * 0.5, out * radius * 0.62, Art.shade(ROCK, 0.82 + 0.07 * (k % 4)), Vector3(1, 0.8, 1), 3)
	Art.sphere(parent, radius * 0.45, Vector3(0.1, radius * 0.62, 0), MOSS, Vector3(1.2, 0.45, 1), 4)


func _build_head() -> void:
	head = _joint(body, Vector3(0, 2.74, -0.5))
	head.scale = Vector3.ONE * 1.12
	Art.capsule(head, Vector3(0, -0.12, 0.3), Vector3(0, 0.12, 0), 0.34, SKIN)
	# Small pointed skull on a wide jaw.
	Art.sphere(head, 0.36, Vector3(0, 0.42, -0.04), SKIN, Vector3(0.95, 1.0, 0.95), 9)
	Art.soft(head, Vector3(0.95, 0.52, 0.74), Vector3(0, 0.12, -0.14), SKIN)
	for side in [-1.0, 1.0]:
		# Eyes set wide, looking nowhere in particular.
		Art.sphere(head, 0.115, Vector3(side * 0.17, 0.46, -0.33), EYE, Vector3(1, 1, 0.75), 8)
		Art.sphere(head, 0.036, Vector3(side * 0.205, 0.45 + side * 0.02, -0.415), DARK, Vector3(1, 1, 0.6), 6)
		Art.soft(head, Vector3(0.27, 0.13, 0.16), Vector3(side * 0.17, 0.55, -0.33), SKIN_DARK, Vector3(0, 0, side * -7))
		var ear := _joint(head, Vector3(side * 0.37, 0.36, 0.02))
		ear.rotation_degrees.z = side * -105.0
		Art.cylinder(ear, 0.12, 0.02, 0.42, Vector3(0, 0.18, 0), SKIN, 7).scale = Vector3(1, 1, 0.45)
		Art.cylinder(ear, 0.07, 0.0, 0.28, Vector3(0, 0.17, -0.035), NOSE, 7).scale = Vector3(1, 1, 0.45)
		if side < 0.0:
			Art.cylinder(ear, 0.07, 0.07, 0.03, Vector3(0.02, 0.3, 0), IRON, 7, Vector3(70, 0, 0))
		ears.append(ear)
	# Long drooping nose with a wart.
	_horn([Vector3(0, 0.42, -0.36), Vector3(0, 0.28, -0.56), Vector3(0.02, 0.1, -0.64)], 0.1, head, NOSE)
	Art.sphere(head, 0.15, Vector3(0.015, 0.12, -0.6), NOSE, Vector3(1.05, 1.0, 0.9), 8)
	Art.sphere(head, 0.045, Vector3(0.12, 0.17, -0.68), SKIN_DARK, Vector3.ONE, 6)
	mouth = _joint(head, Vector3(0, -0.03, -0.42))
	Art.soft(mouth, Vector3(0.66, 0.24, 0.24), Vector3.ZERO, MOUTH)
	Art.soft(mouth, Vector3(0.28, 0.09, 0.2), Vector3(0.08, -0.06, -0.05), TONGUE)
	# The underbite: crooked tusks and stumps standing up from the jaw.
	_lip = _joint(head, Vector3(0, -0.15, -0.4))
	Art.soft(_lip, Vector3(0.78, 0.17, 0.34), Vector3.ZERO, SKIN_DARK)
	_horn([Vector3(-0.27, 0.04, -0.13), Vector3(-0.33, 0.2, -0.2), Vector3(-0.3, 0.36, -0.19)], 0.065, _lip)
	_horn([Vector3(0.27, 0.04, -0.13), Vector3(0.31, 0.16, -0.19)], 0.065, _lip)  # Snapped off.
	for k in 4:
		Art.box(_lip, Vector3(0.075, 0.1 + 0.035 * (k % 2), 0.05), Vector3(-0.135 + k * 0.09, 0.1, -0.17), BONE, Vector3(0, 0, (k - 1.5) * 7))
	# Three hairs.
	for k in 3:
		_horn([Vector3((k - 1) * 0.06, 0.74, -0.02), Vector3((k - 1) * 0.16, 0.96, 0.05), Vector3((k - 1) * 0.27, 1.02, 0.12)], 0.022, head, DARK)


## A young tree, roots up, with iron spikes, a wheel rim and a helmet hammered onto it.
func _build_club(hand: Node3D) -> void:
	Art.cylinder(hand, 0.12, 0.15, 1.0, Vector3(0, -0.1, 0), LEATHER, 7)
	Art.cylinder(hand, 0.34, 0.14, 1.9, Vector3(0, -1.35, 0), WOOD, 8)
	Art.sphere(hand, 0.38, Vector3(0, -2.2, 0), WOOD, Vector3(1, 0.85, 1), 8)
	for k in 6:
		var a := TAU * k / 6.0
		var out := Vector3(cos(a), -0.35 + 0.3 * (k % 2), sin(a))
		_horn([Vector3(0, -2.2, 0) + out * 0.28, Vector3(0, -2.25, 0) + out * 0.62], 0.1, hand, Art.shade(WOOD, 0.75))
	for k in 9:
		var a := k * 2.4
		var out := Vector3(cos(a), 0.0, sin(a))
		var at := Vector3(0, -1.25 - k * 0.1, 0) + out * 0.22
		Art.place_between(Art.cylinder(hand, 0.05, 0.0, 1.0, Vector3.ZERO, IRON, 5), at, at + out * 0.26 - Vector3(0, 0.05, 0))
	for y in [-0.75, -1.7]:
		Art.cylinder(hand, 0.3 + (y + 1.7) * -0.06, 0.28 + (y + 1.7) * -0.06, 0.12, Vector3(0, y, 0), IRON_DARK, 9)


func move_pose(p: Dictionary, step: float, run: float, t: float, eager: bool) -> void:
	# Lumbers along swaying, dragging the club.
	p.squash += sin(t * 2.0) * 0.022
	p.gape += 0.12 * sin(t * 1.4) + (0.4 if eager else 0.0)
	p.twist += step * 9.0 * run
	p.legl = step * 33.0 * run
	p.legr = -step * 33.0 * run
	p.lx -= step * 26.0 * run
	p.sx += step * 9.0 * run


func hurt_pose(p: Dictionary) -> void:
	p.merge({"sx": 55.0, "sz": 50.0, "lx": 70.0, "lz": -55.0, "lean": 17.0, "gape": 1.8, "legl": 26.0, "legr": 8.0}, true)


func fidget(t: float, _hop: float, run: float) -> void:
	# Slow, puzzled looks about.
	head.rotation.z += sin(t * 0.7) * 0.14 * (1.0 - run)
	head.rotation.y = sin(t * 0.45) * 0.25 * (1.0 - run)
	_lip.position.y = -0.15 - (mouth.scale.y - 1.0) * 0.12
	for i in 2:
		ears[i].rotation.x = sin(t * 2.2 + i * 2.0) * 0.12


func hold_rock(on: bool) -> void:
	_rock.visible = on


## Where the held rock is, to throw it from there.
func rock_at() -> Vector3:
	return _rock.global_position
