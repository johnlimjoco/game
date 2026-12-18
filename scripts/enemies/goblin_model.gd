extends Node3D
## A goblin's looks: huge wide head, saucer eyes, toothy mouth, long ears, stubby body.
## Every goblin shares this rig and proportions; KINDS picks skin, horns, clothes and weapon.
## Faces local -Z, feet at y = 0, top of the skull at HEIGHT (horns and ears reach past it).

const Art = preload("res://scripts/core/art.gd")

## Three quarters of the hunter, who stands 1.57 m to the crown of the hood.
const HEIGHT := 1.18

const BONE := Color(0.90, 0.85, 0.70)
const EYE := Color(0.98, 0.95, 0.82)
const DARK := Color(0.09, 0.07, 0.09)
const MOUTH := Color(0.42, 0.08, 0.12)
const TONGUE := Color(0.82, 0.33, 0.38)
const IRON := Color(0.42, 0.43, 0.48)
const IRON_DARK := Color(0.24, 0.24, 0.30)
const WOOD := Color(0.50, 0.33, 0.20)
const LEATHER := Color(0.36, 0.23, 0.15)
const BANNER := Color(0.86, 0.80, 0.66)

## How far along each weapon the warning glint appears.
const GLINT_AT := {"sword": -0.6, "mace": -0.52, "flail": -0.4, "hatchet": -0.34, "axe": -0.6, "spear": -0.95}

## speed (m/s, default 4.6) and circle (m, default 3.6) set how a goblin moves while waiting;
## ranged ones pick whichever attack suits the distance and may jump the queue on a hunter
## who keeps away; rest is the [min, max] seconds between attacks (default 0.5 to 1.3).
const KINDS := [
	{"name": "bearer", "skin": Color(0.40, 0.62, 0.30), "cloth": Color(0.30, 0.25, 0.36),
		"horns": "pair", "weapon": "sword", "off": "banner", "wide": 1.0},
	{"name": "mauler", "skin": Color(0.80, 0.42, 0.50), "cloth": Color(0.34, 0.30, 0.26),
		"horns": "stubs", "weapon": "mace", "off": "shield", "wide": 1.12},
	{"name": "greybeard", "skin": Color(0.80, 0.50, 0.26), "cloth": Color(0.42, 0.22, 0.16),
		"horns": "topknot", "weapon": "flail", "off": "", "wide": 1.15, "beard": Color(0.60, 0.17, 0.12)},
	{"name": "sneak", "skin": Color(0.56, 0.66, 0.26), "cloth": Color(0.46, 0.32, 0.20),
		"horns": "single", "weapon": "hatchet", "off": "", "wide": 0.86},
	{"name": "chopper", "skin": Color(0.36, 0.58, 0.56), "cloth": Color(0.55, 0.35, 0.18),
		"horns": "helmet", "weapon": "axe", "off": "", "wide": 1.0},
	# Reads as a muted #cb4154 in clear daylight; the rainy light cools and darkens it.
	{"name": "lancer", "skin": Color("b84a54"), "cloth": Color(0.25, 0.23, 0.27),
		"horns": "mohawk", "weapon": "spear", "off": "", "wide": 1.1, "hair": Color(0.10, 0.09, 0.13),
		"speed": 5.4, "circle": 4.6, "ranged": true, "rest": [1.6, 2.8]},
]

var kind: Dictionary
var body: Node3D  # Everything; squashed, leaned and spun as a whole.
var head: Node3D
var mouth: Node3D
var legs: Array[Node3D] = []
var arms: Array[Node3D] = []  # Left, right.
var elbows: Array[Node3D] = []
var wrists: Array[Node3D] = []
var ears: Array[Node3D] = []

var _chain: Node3D  # Flail chain, swinging from the end of the shaft.
var _cloth: ImmediateMesh
var _cloth_t := 0.0
var _twist := 0.0
var _glint: Node3D
var _fling := 0.0  # How straight the flail chain is flung out.


func build(kind_index: int) -> void:
	kind = KINDS[kind_index % KINDS.size()]
	var skin: Color = kind.skin
	var cloth: Color = kind.cloth
	var wide: float = kind.wide
	body = _joint(self, Vector3.ZERO)
	for side in [-1.0, 1.0]:
		# Stubby legs and big bare feet.
		var hip := _joint(body, Vector3(side * 0.1 * wide, 0.3, 0))
		Art.capsule(hip, Vector3.ZERO, Vector3(0, -0.21, 0), 0.066, skin)
		Art.cylinder(hip, 0.078, 0.078, 0.07, Vector3(0, -0.15, 0), LEATHER)
		Art.soft(hip, Vector3(0.15, 0.085, 0.24), Vector3(0, -0.252, -0.05), skin)
		for toe in [-1.0, 0.0, 1.0]:
			Art.cylinder(hip, 0.02, 0.0, 0.06, Vector3(toe * 0.045, -0.262, -0.185), BONE, 4, Vector3(-90, 0, 0))
		legs.append(hip)
	# Pot belly in a ragged tunic with a torn hem, belt and tooth buckle.
	Art.sphere(body, 0.2, Vector3(0, 0.43, -0.01), cloth, Vector3(wide, 0.95, 0.92))
	Art.sphere(body, 0.15, Vector3(0, 0.56, 0), skin, Vector3(wide * 1.1, 0.7, 0.9))
	for k in 9:
		var a := TAU * k / 9.0
		Art.cylinder(body, 0.0, 0.085, 0.13 + 0.05 * (k % 3), Vector3(sin(a) * 0.165 * wide, 0.28, cos(a) * 0.15), cloth, 5)
	Art.cylinder(body, 0.208, 0.208, 0.06, Vector3(0, 0.38, -0.01), LEATHER).scale = Vector3(wide, 1, 0.93)
	Art.soft(body, Vector3(0.09, 0.08, 0.05), Vector3(0, 0.38, -0.205), BONE)
	# Strap across the chest.
	Art.soft(body, Vector3(0.05, 0.36, 0.05), Vector3(0.02, 0.5, -0.175), LEATHER, Vector3(8, 0, 42))
	for side in [-1.0, 1.0]:
		var shoulder := _joint(body, Vector3(side * 0.19 * wide, 0.57, 0))
		Art.capsule(shoulder, Vector3.ZERO, Vector3(0, -0.14, 0), 0.045, skin)
		var elbow := _joint(shoulder, Vector3(0, -0.15, 0))
		Art.capsule(elbow, Vector3.ZERO, Vector3(0, -0.12, 0), 0.05, skin)
		Art.cylinder(elbow, 0.063, 0.058, 0.08, Vector3(0, -0.08, 0), LEATHER)
		Art.sphere(elbow, 0.068, Vector3(0, -0.18, 0), skin, Vector3(1, 1, 1.1), 6)
		arms.append(shoulder)
		elbows.append(elbow)
		wrists.append(_joint(elbow, Vector3(0, -0.18, 0)))
	_build_head(skin)
	_build_weapon(wrists[1], kind.weapon)
	if kind.off == "shield":
		_build_shield(wrists[0])
	elif kind.off == "banner":
		_build_banner(wrists[0])
	# Merge each joint's parts, so a goblin costs about a dozen draw calls, not eighty.
	for joint in _joints(self):
		Art.bake(joint)
	# A four-pointed sparkle near the weapon's end, shown as a warning before a hit.
	_glint = _joint(wrists[1], Vector3(0, GLINT_AT[kind.weapon], 0))
	for size in [Vector3(0.5, 0.035, 0.035), Vector3(0.035, 0.5, 0.035), Vector3(0.035, 0.035, 0.5), Vector3.ONE * 0.11]:
		var ray := Art.soft(_glint, size, Vector3.ZERO, EYE)
		ray.material_override = Art.glow(Color(1.0, 0.93, 0.7), 1.5)
		ray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glint.visible = false


func _joint(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.set_meta("joint", true)
	parent.add_child(n)
	return n


func _joints(node: Node) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for child in node.get_children():
		if child.has_meta("joint"):
			out.append(child)
		out.append_array(_joints(child))
	return out


func _build_head(skin: Color) -> void:
	var shade := Art.shade(skin, 0.78)
	head = _joint(body, Vector3(0, 0.64, 0))
	# Wide skull and jowly jaw.
	Art.sphere(head, 0.26, Vector3(0, 0.27, 0), skin, Vector3(1.16, 1.04, 1.0), 10)
	Art.soft(head, Vector3(0.5, 0.26, 0.42), Vector3(0, 0.14, -0.02), skin)
	for side in [-1.0, 1.0]:
		# Saucer eyes with pin pupils and a heavy brow.
		Art.sphere(head, 0.092, Vector3(side * 0.125, 0.315, -0.205), EYE, Vector3(1, 1, 0.75), 8)
		Art.sphere(head, 0.034, Vector3(side * 0.112, 0.31, -0.268), DARK, Vector3(1, 1, 0.6), 6)
		Art.soft(head, Vector3(0.2, 0.05, 0.1), Vector3(side * 0.13, 0.405, -0.2), shade, Vector3(0, 0, side * 20))
		# Long ears, dark on the inside.
		var ear := _joint(head, Vector3(side * 0.27, 0.27, 0.02))
		ear.rotation_degrees = Vector3(0, 0, side * -68)
		Art.cylinder(ear, 0.085, 0.0, 0.34, Vector3(0, 0.15, 0), skin, 8).scale = Vector3(1, 1, 0.4)
		Art.cylinder(ear, 0.055, 0.0, 0.24, Vector3(0, 0.13, -0.02), shade, 8).scale = Vector3(1, 1, 0.4)
		ears.append(ear)
	# Pointed nose.
	Art.cylinder(head, 0.05, 0.012, 0.16, Vector3(0, 0.25, -0.31), shade, 6, Vector3(-78, 0, 0))
	# Big mouth that stretches open, with mismatched fangs.
	mouth = _joint(head, Vector3(0, 0.115, -0.205))
	Art.soft(mouth, Vector3(0.32, 0.15, 0.11), Vector3.ZERO, MOUTH)
	Art.soft(mouth, Vector3(0.16, 0.05, 0.09), Vector3(0, -0.045, -0.022), TONGUE)
	for k in 5:
		var x := (k - 2) * 0.062
		var z := -0.052 + absf(x) * 0.18
		var long := 0.075 if k % 2 == 1 else 0.05
		Art.cylinder(mouth, 0.0, 0.022, long, Vector3(x, 0.066 - long * 0.5 - absf(x) * 0.12, z), BONE, 4)
		if k % 2 == 0:
			Art.cylinder(mouth, 0.02, 0.0, 0.055, Vector3(x * 0.8, -0.045 + absf(x) * 0.1, z), BONE, 4)
	if kind.has("beard"):
		for k in 7:
			var a := (k - 3) * 0.42
			Art.cylinder(head, 0.0, 0.085, 0.24 - absf(k - 3) * 0.02, Vector3(sin(a) * 0.23, -0.02 + absf(a) * 0.07, -cos(a) * 0.19), kind.beard, 6, Vector3(12, 0, sin(a) * 18))
		for side in [-1.0, 1.0]:
			Art.soft(head, Vector3(0.17, 0.06, 0.08), Vector3(side * 0.085, 0.2, -0.265), kind.beard, Vector3(0, 0, side * -14))
	match kind.horns:
		"pair":
			for side in [-1.0, 1.0]:
				_horn([Vector3(side * 0.15, 0.48, 0), Vector3(side * 0.25, 0.6, 0.02), Vector3(side * 0.25, 0.74, -0.04)], 0.052)
		"stubs":
			for side in [-1.0, 1.0]:
				_horn([Vector3(side * 0.12, 0.49, -0.08), Vector3(side * 0.15, 0.63, -0.1)], 0.045)
			_horn([Vector3(0, 0.52, 0), Vector3(0, 0.64, 0.02)], 0.04)
		"single":
			_horn([Vector3(0, 0.49, -0.1), Vector3(0.01, 0.63, -0.15), Vector3(0, 0.75, -0.12)], 0.055)
		"topknot":
			Art.cylinder(head, 0.045, 0.05, 0.07, Vector3(0, 0.56, 0.03), LEATHER)
			for k in 5:
				var a := TAU * k / 5.0
				Art.cylinder(head, 0.045, 0.0, 0.2, Vector3(sin(a) * 0.035, 0.66, 0.05 + cos(a) * 0.035), kind.beard, 5, Vector3(cos(a) * 22 + 12, 0, -sin(a) * 22))
		"mohawk":
			# A crest of stiff spikes from the brow over the crown to the nape.
			for k in 9:
				var a := lerpf(-0.85, 1.9, k / 8.0)  # Angle over the top of the skull.
				var out := Vector3(0, cos(a), sin(a))
				var root := Vector3(0, 0.27, 0) + out * 0.245
				var tall := 0.17 + 0.09 * sin(PI * k / 8.0)
				var spike := Art.cylinder(head, 0.062, 0.0, 1.0, Vector3.ZERO, kind.hair, 6)
				Art.place_between(spike, root, root + (out + Vector3(0, 0.1, 0.25)).normalized() * tall)
				Art.sphere(head, 0.05, root, kind.hair, Vector3(0.75, 0.9, 1.2), 6)
		"helmet":
			Art.sphere(head, 0.272, Vector3(0, 0.34, 0.015), IRON, Vector3(1.14, 0.86, 1.0), 10)
			Art.cylinder(head, 0.318, 0.318, 0.05, Vector3(0, 0.41, 0.01), IRON_DARK, 10).scale = Vector3(1, 1, 0.88)
			for side in [-1.0, 1.0]:
				_horn([Vector3(side * 0.26, 0.46, 0.02), Vector3(side * 0.4, 0.52, 0.02), Vector3(side * 0.43, 0.66, 0)], 0.06)


## A tapering horn through a list of points.
func _horn(points: Array, radius: float) -> void:
	var n := points.size() - 1
	for i in n:
		var r0 := radius * (1.0 - float(i) / n)
		var r1 := radius * (1.0 - float(i + 1) / n)
		Art.place_between(Art.cylinder(head, r0, r1, 1.0, Vector3.ZERO, BONE, 6), points[i], points[i + 1])
		Art.sphere(head, r0, points[i], BONE, Vector3.ONE, 6)


## Weapons run along -Y from the hand, continuing the forearm, like the hunter's sword.
func _build_weapon(hand: Node3D, weapon: String) -> void:
	match weapon:
		"sword":
			# A crooked blade, hammered out of a few mismatched pieces.
			Art.cylinder(hand, 0.02, 0.02, 0.16, Vector3.ZERO, LEATHER, 5)
			Art.soft(hand, Vector3(0.2, 0.045, 0.06), Vector3(0, -0.09, 0), IRON_DARK)
			for k in 5:
				Art.soft(hand, Vector3(0.1 - k * 0.012, 0.16, 0.025), Vector3(0, -0.17 - k * 0.1, 0.018 * (1 if k % 2 == 0 else -1)), IRON, Vector3(0, 90, 16 * (1 if k % 2 == 0 else -1)))
		"mace":
			_shaft(hand, 0.5)
			_spiked_ball(hand, Vector3(0, -0.52, 0), 0.1)
		"flail":
			_shaft(hand, 0.34)
			_chain = _joint(hand, Vector3(0, -0.34, 0))
			for k in 4:
				Art.sphere(_chain, 0.022, Vector3(0, -0.03 - k * 0.05, 0), IRON, Vector3(1, 1.3, 1), 6)
			_spiked_ball(_chain, Vector3(0, -0.3, 0), 0.09)
		"hatchet":
			_shaft(hand, 0.36)
			_axe_blade(hand, -0.31, 1.0, 0.85)
		"spear":
			# Gripped past the middle: a long reach in front, the butt trailing behind.
			Art.cylinder(hand, 0.02, 0.022, 1.4, Vector3(0, -0.25, 0), WOOD, 6)
			Art.cylinder(hand, 0.03, 0.03, 0.16, Vector3.ZERO, LEATHER, 6)
			Art.cylinder(hand, 0.034, 0.028, 0.09, Vector3(0, -0.9, 0), IRON_DARK, 6)
			Art.cylinder(hand, 0.0, 0.058, 0.24, Vector3(0, -1.06, 0), IRON, 4).scale = Vector3(1, 1, 0.4)
			Art.cylinder(hand, 0.058, 0.03, 0.06, Vector3(0, -0.92, 0), IRON, 4).scale = Vector3(1, 1, 0.4)
			for k in 3:
				Art.soft(hand, Vector3(0.035, 0.15, 0.02), Vector3((k - 1) * 0.03, -0.8, 0.03), BANNER, Vector3(0, 0, (k - 1) * 16))
		"axe":
			_shaft(hand, 0.66)
			_axe_blade(hand, -0.58, 1.0, 1.2)
			_axe_blade(hand, -0.58, -1.0, 1.2)
			Art.cylinder(hand, 0.0, 0.03, 0.12, Vector3(0, -0.72, 0), IRON, 5)


func _shaft(hand: Node3D, length: float) -> void:
	Art.cylinder(hand, 0.022, 0.026, length + 0.1, Vector3(0, -length * 0.5 + 0.05, 0), WOOD, 6)
	Art.cylinder(hand, 0.031, 0.031, 0.1, Vector3.ZERO, LEATHER, 6)


func _spiked_ball(parent: Node3D, at: Vector3, radius: float) -> void:
	Art.sphere(parent, radius, at, IRON_DARK)
	for dir in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK,
			Vector3(1, 1, 1), Vector3(-1, 1, 1), Vector3(1, -1, 1), Vector3(1, 1, -1),
			Vector3(-1, -1, 1), Vector3(-1, 1, -1), Vector3(1, -1, -1), Vector3(-1, -1, -1)]:
		var d: Vector3 = dir.normalized()
		Art.place_between(Art.cylinder(parent, radius * 0.28, 0.0, 1.0, Vector3.ZERO, BONE, 4), at + d * radius * 0.85, at + d * radius * 1.65)


## A flared axe head; `side` -1 or 1 picks the edge it faces along Z.
func _axe_blade(hand: Node3D, y: float, side: float, s: float) -> void:
	for k in 3:
		var reach := 0.05 + k * 0.045
		Art.soft(hand, Vector3(0.03, (0.07 + k * 0.065) * s, 0.06 * s), Vector3(0, y, -side * reach * s), IRON_DARK if k == 0 else IRON)


func _build_shield(hand: Node3D) -> void:
	Art.cylinder(hand, 0.2, 0.2, 0.035, Vector3(0, -0.08, 0), IRON_DARK, 10)
	Art.cylinder(hand, 0.175, 0.175, 0.04, Vector3(0, -0.085, 0), WOOD, 10)
	Art.sphere(hand, 0.055, Vector3(0, -0.11, 0), IRON)
	for k in 6:
		var a := TAU * k / 6.0
		Art.sphere(hand, 0.018, Vector3(cos(a) * 0.14, -0.105, sin(a) * 0.14), IRON, Vector3.ONE, 6)


func _build_banner(hand: Node3D) -> void:
	Art.cylinder(hand, 0.02, 0.024, 1.15, Vector3(0, -0.4, 0), WOOD, 6)
	for y in [-0.6, -0.92]:
		Art.cylinder(hand, 0.034, 0.034, 0.05, Vector3(0, y, 0), LEATHER, 6)
	Art.cylinder(hand, 0.0, 0.035, 0.13, Vector3(0, -1.03, 0), BONE, 5)
	_cloth = ImmediateMesh.new()
	var flag := MeshInstance3D.new()
	flag.mesh = _cloth
	flag.material_override = Art.mat_double(BANNER)
	# Added below a plain joint, so baking leaves the moving cloth alone.
	var holder := _joint(hand, Vector3.ZERO)
	holder.set_meta("cloth", true)
	Art.cylinder(holder, 0.026, 0.026, 0.02, Vector3(0, -0.5, 0), LEATHER, 6)
	flag.set_meta("joint", true)
	holder.add_child(flag)


## Ease the rig toward a pose (see attack_library.gd for the keys; angles in degrees).
## weight 1 sets it exactly. `lift` raises the body and `tilt` (radians) rocks it sideways.
func apply_pose(p: Dictionary, weight: float, lift := 0.0, tilt := 0.0) -> void:
	var lean := deg_to_rad(p.lean)
	_twist = lerp_angle(_twist, deg_to_rad(p.twist), weight)
	_fling = lerpf(_fling, p.chain, weight)
	var tall := lerpf(body.scale.y, p.squash, weight)
	var pitch := lerp_angle(body.rotation.x, lean, weight)
	var wide := 1.0 / sqrt(tall)
	body.transform = Transform3D(
		Basis.from_euler(Vector3(pitch, _twist, tilt)) * Basis.from_scale(Vector3(wide, tall, wide)), Vector3(0, lift, 0))
	arms[1].rotation = arms[1].rotation.lerp(_radians(p.sx, p.sy, p.sz), weight)
	elbows[1].rotation.x = lerpf(elbows[1].rotation.x, deg_to_rad(p.el), weight)
	wrists[1].rotation.x = lerpf(wrists[1].rotation.x, deg_to_rad(p.wx), weight)
	arms[0].rotation = arms[0].rotation.lerp(_radians(p.lx, p.ly, p.lz), weight)
	elbows[0].rotation.x = lerpf(elbows[0].rotation.x, deg_to_rad(p.lel), weight)
	if kind.off == "banner":
		# Cancel out the arm and body angles, so the pole stays upright.
		wrists[0].rotation.x = PI + 0.15 - arms[0].rotation.x - elbows[0].rotation.x - body.rotation.x
	legs[0].rotation.x = lerpf(legs[0].rotation.x, deg_to_rad(p.legl), weight)
	legs[1].rotation.x = lerpf(legs[1].rotation.x, deg_to_rad(p.legr), weight)
	mouth.scale = Vector3(1.0, lerpf(mouth.scale.y, p.gape, weight), 1.0)
	head.rotation.x = -pitch * 0.7
	head.rotation.z = -tilt


func _radians(x: float, y: float, z: float) -> Vector3:
	return Vector3(deg_to_rad(x), deg_to_rad(y), deg_to_rad(z))


## Fill in the free arm for goblins that always carry something in it.
func carry(p: Dictionary) -> Dictionary:
	if kind.off == "banner":
		p.merge({"lx": 115.0, "ly": 0.0, "lz": -20.0, "lel": 23.0}, true)
	elif kind.off == "shield" and is_equal_approx(p.lx, 12.0):
		p.merge({"lx": 43.0, "ly": -20.0, "lz": -12.0, "lel": 55.0}, true)
	return p


func show_glint(amount: float) -> void:
	_glint.visible = amount > 0.02
	if _glint.visible:
		_glint.scale = Vector3.ONE * amount


## Animate the parts that hang loose: the flail's chain and the banner's cloth.
func sway(delta: float, speed: float) -> void:
	_cloth_t += delta * (5.0 + speed)
	if _chain:
		# Hang straight down whatever the arm does, swinging as the goblin moves.
		var down := _chain.get_parent_node_3d().global_basis.orthonormalized().inverse() * Vector3.DOWN
		var swing := sin(_cloth_t * 1.3) * (0.25 + speed * 0.06)
		var target := Quaternion(Vector3.DOWN, (down + Vector3(swing, 0, swing * 0.5)).normalized())
		target = target.slerp(Quaternion.IDENTITY, _fling)
		_chain.quaternion = _chain.quaternion.slerp(target, 1.0 - exp(-(9.0 + 30.0 * _fling) * delta))
	if _cloth:
		# The pole is held upside down in hand space: its tip is -Y and -Z trails behind.
		_cloth.clear_surfaces()
		_cloth.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		var n := 7
		for i in n:
			var u0 := float(i) / n
			var u1 := float(i + 1) / n
			var a := _cloth_point(u0, 0.0)
			var b := _cloth_point(u0, 1.0)
			var c := _cloth_point(u1, 0.0)
			var d := _cloth_point(u1, 1.0)
			if i == n - 1:
				# Torn swallowtail end.
				var notch := (a + b) * 0.5
				_cloth_tri(a, c, notch)
				_cloth_tri(b, notch, d)
			else:
				_cloth_tri(a, c, b)
				_cloth_tri(b, c, d)
		_cloth.surface_end()


func _cloth_point(u: float, v: float) -> Vector3:
	var wave := sin(_cloth_t - u * 6.0) * 0.075 * u
	var ragged := 0.02 * sin(u * 23.0) if v > 0.5 else 0.0
	return Vector3(wave, -0.94 + v * (0.32 - u * 0.08) + u * 0.1 + ragged, -0.02 - u * 0.52)


func _cloth_tri(a: Vector3, b: Vector3, c: Vector3) -> void:
	_cloth.surface_set_normal((b - a).cross(c - a).normalized())
	for p in [a, b, c]:
		_cloth.surface_add_vertex(p)
