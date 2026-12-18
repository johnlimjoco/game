extends "res://scripts/enemies/mob_model.gd"
## A dark brown bear, two and a half times the hunter's height when it rears up (3.9 m).
## Goes on all fours and fights on its hind legs: the pose key "stand" blends between the two.
## Old and battered: ragged fur, a torn ear, a scarred eye and arrows nobody came back for.

const FUR := Color(0.36, 0.235, 0.155)
const FUR_DARK := Color(0.215, 0.135, 0.095)
const BELLY := Color(0.48, 0.34, 0.225)
const MUZZLE := Color(0.55, 0.41, 0.28)
const SCAR := Color(0.62, 0.36, 0.32)
const CLAW := Color(0.80, 0.74, 0.58)

const HIP_Y := 1.0
const FOURS := -82.0  # Pitch of the spine on all fours, and reared up.
const REARED := -3.0

var _hips: Node3D
var _spine: Node3D
var _tail: Node3D
var _stand := 0.0
var _rng := RandomNumberGenerator.new()


func build(which: Dictionary) -> void:
	super(which)
	_rng.seed = 3
	body = _joint(self, Vector3.ZERO)
	_hips = _joint(body, Vector3(0, HIP_Y, 1.1))
	for side in [-1.0, 1.0]:
		# Thick hind legs with flat, clawed feet.
		var leg := _joint(_hips, Vector3(side * 0.42, 0, 0))
		Art.soft(leg, Vector3(0.62, 0.95, 0.74), Vector3(0, -0.25, 0), FUR)
		Art.capsule(leg, Vector3(0, -0.4, 0.02), Vector3(0, -0.78, 0), 0.22, FUR_DARK)
		Art.soft(leg, Vector3(0.46, 0.24, 0.72), Vector3(0, -0.88, -0.14), FUR_DARK)
		_claws(leg, Vector3(0, -0.93, -0.46), 0.36, 0.15)
		_tufts(leg, Vector3(0, -0.42, 0.2), 0.26, 4, 0.22, FUR)
		legs.append(leg)
	# The torso runs up +Y from the hips; the belly faces -Z.
	_spine = _joint(_hips, Vector3.ZERO)
	_spine.rotation_degrees.x = FOURS
	Art.sphere(_spine, 0.66, Vector3(0, 0.12, 0.04), FUR, Vector3(1.0, 0.95, 0.95), 9)
	Art.sphere(_spine, 0.80, Vector3(0, 0.78, 0.0), FUR, Vector3(1.0, 1.05, 0.92), 10)
	Art.sphere(_spine, 0.66, Vector3(0, 0.72, -0.24), BELLY, Vector3(0.92, 1.1, 0.85), 9)
	Art.sphere(_spine, 0.74, Vector3(0, 1.42, 0.1), FUR, Vector3(1.1, 0.85, 0.95), 10)
	Art.sphere(_spine, 0.5, Vector3(0, 1.55, 0.42), FUR_DARK, Vector3(1.05, 0.95, 0.8), 8)  # Shoulder hump.
	# Ragged fur down the back and round the neck.
	for k in 9:
		var y := 0.15 + k * 0.2
		var back := 0.62 + 0.2 * sin(PI * minf(y / 1.7, 1.0)) + (0.12 if y > 1.2 else 0.0)
		_tuft(_spine, Vector3(_rng.randf_range(-0.12, 0.12), y, back - 0.08), Vector3(_rng.randf_range(-0.2, 0.2), -0.65, 0.75), 0.3, 0.13, FUR_DARK)
		for side in [-1.0, 1.0]:
			_tuft(_spine, Vector3(side * (0.52 + 0.14 * sin(y * 2.0)), y, back * 0.62), Vector3(side * 0.6, -0.8, 0.35), 0.26, 0.12, FUR if k % 2 == 0 else FUR_DARK)
	for k in 9:
		var a := TAU * k / 9.0
		_tuft(_spine, Vector3(sin(a) * 0.5, 1.82, cos(a) * 0.42), Vector3(sin(a), -0.7, cos(a)), 0.36, 0.16, FUR_DARK)
	# Three old claw marks across the belly, a bald patch, and arrows in the back.
	for k in 3:
		Art.soft(_spine, Vector3(0.045, 0.44, 0.06), Vector3(0.16 + k * 0.12, 0.95, -0.76 + k * 0.035), SCAR, Vector3(-8, 0, -24))
	for shot in [[Vector3(0.28, 1.5, 0.72), Vector3(0.25, -0.35, 0.9)], [Vector3(-0.12, 1.15, 0.72), Vector3(-0.3, 0.15, 0.95)], [Vector3(0.5, 0.6, 0.5), Vector3(0.7, -0.2, 0.6)]]:
		var out: Vector3 = shot[1].normalized()
		Art.place_between(Art.cylinder(_spine, 0.022, 0.022, 1.0, Vector3.ZERO, WOOD, 5), shot[0], shot[0] + out * 0.52)
		for turn in 2:
			var vane := Art.box(_spine, Vector3(0.11, 0.17, 0.012), Vector3.ZERO, CLOTH)
			vane.transform = Transform3D(Basis(Quaternion(Vector3.UP, out)) * Basis(Vector3.UP, turn * PI / 2.0), shot[0] + out * 0.46)
	_tail = _joint(_hips, Vector3(0, 0.12, 0.62))
	Art.sphere(_tail, 0.16, Vector3.ZERO, FUR_DARK)
	for side in [-1.0, 1.0]:
		# Forelegs as long as the shoulders are high, ending in great paws.
		var shoulder := _joint(_spine, Vector3(side * 0.62, 1.5, 0.0))
		Art.sphere(shoulder, 0.36, Vector3(side * 0.04, -0.04, 0), FUR, Vector3(1, 1.15, 1.1), 8)
		Art.capsule(shoulder, Vector3(0, -0.1, 0), Vector3(0, -0.56, 0), 0.25, FUR)
		var elbow := _joint(shoulder, Vector3(0, -0.62, 0))
		Art.capsule(elbow, Vector3.ZERO, Vector3(0, -0.42, 0), 0.215, FUR_DARK)
		_tufts(elbow, Vector3(0, -0.12, 0.14), 0.2, 5, 0.26, FUR)
		var paw := _joint(elbow, Vector3(0, -0.52, 0))
		Art.soft(paw, Vector3(0.5, 0.34, 0.56), Vector3(0, -0.04, -0.07), FUR_DARK)
		_claws(paw, Vector3(0, -0.1, -0.33), 0.4, 0.24)
		arms.append(shoulder)
		elbows.append(elbow)
		wrists.append(paw)
	_build_head()
	_bake_joints()
	_add_glint(head, Vector3(0, 0.62, -0.9), 2.4)


func _build_head() -> void:
	head = _joint(_spine, Vector3(0, 1.98, -0.06))
	Art.capsule(head, Vector3(0, -0.2, 0.12), Vector3(0, 0.15, -0.1), 0.42, FUR)
	Art.sphere(head, 0.56, Vector3(0, 0.3, -0.22), FUR, Vector3(1.12, 0.94, 1.0), 11)
	for side in [-1.0, 1.0]:
		for k in 3:  # Shaggy cheeks.
			_tuft(head, Vector3(side * 0.5, 0.2 - k * 0.12, -0.16 + k * 0.05), Vector3(side * 0.8, -0.55 - k * 0.2, 0.25), 0.3, 0.13, FUR if k != 1 else FUR_DARK)
	# Long muzzle, black nose, hanging jaw.
	Art.soft(head, Vector3(0.56, 0.38, 0.66), Vector3(0, 0.2, -0.76), MUZZLE)
	Art.sphere(head, 0.13, Vector3(0, 0.33, -1.1), DARK, Vector3(1.25, 0.85, 0.8), 7)
	mouth = _joint(head, Vector3(0, 0.07, -0.74))
	Art.soft(mouth, Vector3(0.5, 0.32, 0.56), Vector3(0, -0.07, 0), MOUTH)
	Art.soft(mouth, Vector3(0.25, 0.1, 0.46), Vector3(0.02, -0.16, -0.05), TONGUE)
	Art.soft(mouth, Vector3(0.46, 0.12, 0.54), Vector3(0, -0.25, 0.02), FUR_DARK)
	for side in [-1.0, 1.0]:
		for k in 4:
			var long: float = [0.24, 0.1, 0.12, 0.09][k]
			if side > 0.0 and k == 0:
				long = 0.13  # A broken fang.
			Art.cylinder(mouth, 0.0, 0.042 if k == 0 else 0.032, long, Vector3(side * (0.15 + k * 0.022), 0.08 - long * 0.5, -0.27 + k * 0.12), BONE, 5)
			Art.cylinder(mouth, 0.036, 0.0, long * 0.8, Vector3(side * (0.13 + k * 0.022), -0.2 + long * 0.4, -0.25 + k * 0.12), BONE, 5)
	for side in [-1.0, 1.0]:
		Art.sphere(head, 0.15, Vector3(side * 0.27, 0.46, -0.64), EYE, Vector3(1, 1, 0.7), 8)
		Art.sphere(head, 0.046, Vector3(side * 0.245, 0.45, -0.745), DARK, Vector3(1, 1, 0.6), 6)
		Art.soft(head, Vector3(0.4, 0.13, 0.2), Vector3(side * 0.27, 0.6, -0.62), FUR_DARK, Vector3(0, 0, side * 24))
		var ear := _joint(head, Vector3(side * 0.42, 0.74, -0.1))
		ear.rotation_degrees.z = side * -18.0
		Art.sphere(ear, 0.2, Vector3.ZERO, FUR_DARK, Vector3(1, 1.05, 0.5), 8)
		Art.sphere(ear, 0.12, Vector3(0, 0, -0.07), MUZZLE, Vector3(1, 1.05, 0.5), 7)
		if side > 0.0:
			# Torn: a ragged notch the color of the head behind it.
			_horn([Vector3(0.05, 0.22, -0.02), Vector3(0.03, 0.05, -0.12)], 0.07, ear, SCAR)
		ears.append(ear)
	# The scar runs from the brow over the left eye to the cheek.
	Art.soft(head, Vector3(0.05, 0.56, 0.05), Vector3(-0.31, 0.5, -0.725), SCAR, Vector3(12, 0, 14))


func _tuft(parent: Node3D, at: Vector3, out: Vector3, long: float, wide: float, color: Color) -> void:
	Art.place_between(Art.cylinder(parent, wide, 0.0, 1.0, Vector3.ZERO, color, 5), at - out.normalized() * 0.05, at + out.normalized() * long)


func _tufts(parent: Node3D, at: Vector3, radius: float, count: int, long: float, color: Color) -> void:
	for k in count:
		var a := TAU * k / count
		var out := Vector3(sin(a), 0, cos(a))
		_tuft(parent, at * Vector3(1, 1, 0) + out * radius * 0.7, out + Vector3(0, -1.4, 0), long, 0.11, color)


func _claws(parent: Node3D, at: Vector3, spread: float, long: float) -> void:
	for k in 5:
		var x := (k / 4.0 - 0.5) * spread
		_horn([at + Vector3(x, 0.03, absf(x) * 0.35 + 0.06), at + Vector3(x, 0.0, absf(x) * 0.35 - long * 0.6), at + Vector3(x, -0.07, absf(x) * 0.35 - long)], 0.042, parent, CLAW)


func apply_pose(p: Dictionary, weight: float, lift := 0.0, tilt := 0.0) -> void:
	_stand = lerpf(_stand, p.stand, weight)
	_twist = lerp_angle(_twist, deg_to_rad(p.twist), weight)
	var up := clampf(_stand, 0.0, 1.15)
	var tall := lerpf(body.scale.y, p.squash, weight)
	body.transform = Transform3D(Basis.from_euler(Vector3(0, _twist, tilt)) * Basis.from_scale(Vector3(1.0 / sqrt(tall), tall, 1.0 / sqrt(tall))), Vector3(0, lift, 0))
	# Rearing up brings the hind legs under the body.
	_hips.position = Vector3(0, HIP_Y, lerpf(1.1, 0.25, minf(up, 1.0)))
	var pitch := deg_to_rad(lerpf(FOURS, REARED, up))
	var lean := lerp_angle(_spine.rotation.x - pitch, deg_to_rad(p.lean), weight) if weight < 1.0 else deg_to_rad(p.lean)
	_spine.rotation.x = pitch + lean
	# Arm angles are measured from hanging straight down, whichever way the spine is tipped.
	var gallop: float = p.run * (1.0 - minf(up, 1.0))
	var down := -pitch * (1.0 - minf(up, 1.0)) - lean * (1.0 - minf(up, 1.0))
	arms[1].rotation = arms[1].rotation.lerp(_radians(p.sx + p.legl * gallop, p.sy, p.sz) + Vector3(down, 0, 0), weight)
	arms[0].rotation = arms[0].rotation.lerp(_radians(p.lx + p.legr * gallop, p.ly, p.lz) + Vector3(down, 0, 0), weight)
	elbows[1].rotation.x = lerpf(elbows[1].rotation.x, deg_to_rad(p.el), weight)
	elbows[0].rotation.x = lerpf(elbows[0].rotation.x, deg_to_rad(p.lel), weight)
	wrists[1].rotation.x = lerpf(wrists[1].rotation.x, deg_to_rad(p.wx), weight)
	wrists[0].rotation.x = wrists[1].rotation.x
	legs[0].rotation.x = lerpf(legs[0].rotation.x, deg_to_rad(p.legl), weight)
	legs[1].rotation.x = lerpf(legs[1].rotation.x, deg_to_rad(p.legr), weight)
	mouth.scale = Vector3(1.0, lerpf(mouth.scale.y, p.gape, weight), 1.0)
	# Eyes stay on the hunter: level on all fours, looking down when reared up.
	head.rotation = Vector3(-_spine.rotation.x - deg_to_rad(16.0) * minf(up, 1.0), 0, -tilt)


func move_pose(p: Dictionary, step: float, run: float, t: float, eager: bool) -> void:
	p.squash += sin(t * 2.4) * 0.018
	p.gape += 0.1 * sin(t * 2.0) + (0.35 if eager else 0.0)
	# A rolling walk: opposite paws together.
	p.legl = step * 30.0 * run
	p.legr = -step * 30.0 * run
	p.sx = step * 30.0 * run
	p.lx = -step * 30.0 * run
	p.el += maxf(step, 0.0) * 24.0 * run
	p.lel += maxf(-step, 0.0) * 24.0 * run


func hurt_pose(p: Dictionary) -> void:
	p.merge({"stand": 0.55, "sx": 60.0, "sz": 40.0, "lx": 30.0, "lz": -50.0, "lean": 14.0, "gape": 1.5, "legr": 18.0}, true)


func fidget(t: float, _hop: float, run: float) -> void:
	head.rotation.z += sin(t * 1.3) * 0.06 * (1.0 - run)
	head.rotation.y = sin(t * 0.9) * 0.16 * (1.0 - run)
	_tail.rotation.y = sin(t * 7.0) * 0.3
	for i in 2:
		ears[i].rotation.x = sin(t * 3.0 + i * 2.0) * 0.1
