extends "res://scripts/enemies/mob_model.gd"
## A goblin's looks: huge wide head, saucer eyes, toothy mouth, long ears, stubby body.
## Every goblin shares this rig and proportions; KINDS picks skin, horns, clothes and weapon.
## Faces local -Z, feet at y = 0, top of the skull at HEIGHT (horns and ears reach past it).

## Three quarters of the hunter, who stands 1.57 m to the crown of the hood.
const HEIGHT := 1.18
## From the concept's units to meters. The meshes are baked at this size: change both together.
const SIZE := 0.807
## Meters its body moves ahead of its feet' true spot as a blow lands. Only for looks.
const STEP_IN := 0.28
const RUST := Color(0.23, 0.185, 0.165)
const BANNER := Color(0.27, 0.24, 0.29)

const Look = preload("res://scripts/core/look.gd")

## How far along each weapon the warning glint appears.
const GLINT_AT := {"sword": -0.55, "mace": -0.55, "flail": -0.4, "hatchet": -0.32, "axe": -0.5, "spear": -1.2}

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
		"speed": 5.4, "circle": 4.6, "ranged": true, "rest": [2.6, 3.8]},
]

## The paints each was sculpted with, and the kind of thing (in Look.KINDS) each stands for.
const PAINTS := {
	"bearer": [[Color(0.22, 0.23, 0.17), "moss skin"], [Color(0.17, 0.17, 0.15), "moss skin"], [Color(0.10, 0.09, 0.10), "plum"], [Color(0.16, 0.14, 0.11), "bark"]],
	"mauler": [[Color(0.27, 0.22, 0.21), "rose skin"], [Color(0.23, 0.19, 0.17), "rose skin"], [Color(0.13, 0.12, 0.10), "body"], [Color(0.17, 0.16, 0.15), "body"]],
	"greybeard": [[Color(0.28, 0.22, 0.16), "rust skin"], [Color(0.23, 0.19, 0.14), "rust skin"], [Color(0.15, 0.10, 0.08), "bark"], [Color(0.23, 0.11, 0.08), "red"]],
	"sneak": [[Color(0.25, 0.25, 0.16), "olive skin"], [Color(0.14, 0.11, 0.08), "wood"], [Color(0.18, 0.16, 0.12), "wood"]],
	"chopper": [[Color(0.19, 0.22, 0.21), "teal skin"], [Color(0.16, 0.17, 0.16), "teal skin"], [Color(0.15, 0.11, 0.08), "wood"], [Color(0.18, 0.14, 0.10), "wood"]],
	"lancer": [[Color(0.26, 0.16, 0.15), "red"], [Color(0.21, 0.14, 0.12), "red"], [Color(0.10, 0.09, 0.10), "plum"], [Color(0.16, 0.12, 0.10), "bark"]],
}
const SHARED_PAINTS := [[Color(0.23, 0.22, 0.25), "steel"], [Color(0.33, 0.30, 0.24), "bone"]]

var _chain: Node3D  # Flail chain, swinging from the end of the shaft.
var _cloth: ImmediateMesh
var _cloth_t := 0.0
var _step := 0.0
var _fling := 0.0  # How straight the flail chain is flung out.

static var _paints := {}  # One painted material for each kind.


## The parts are sculpted and painted from the concept art (see concepts/source/goblins.gd) and
## baked into one library of meshes per goblin. This only hangs them on the joints.
func build(which: Dictionary) -> void:
	kind = which
	var wide: float = kind.wide
	var parts: MeshLibrary = load("res://assets/models/goblins/%s.res" % kind.name)
	body = _joint(self, Vector3.ZERO)
	_part(parts, "body", body)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var hip := _joint(body, Vector3(side * 0.105 * wide, 0.60, 0.03) * SIZE)
		_part(parts, "leg%d" % i, hip)
		legs.append(hip)
		var shoulder := _joint(body, Vector3(side * 0.245 * wide, 0.96, -0.015) * SIZE)
		_part(parts, "arm%d" % i, shoulder)
		var elbow := _joint(shoulder, Vector3(0, -0.24, 0) * SIZE)
		_part(parts, "fore%d" % i, elbow)
		var wrist := _joint(elbow, Vector3(0, -0.22, 0) * SIZE)
		_part(parts, "hand%d" % i, wrist)
		arms.append(shoulder)
		elbows.append(elbow)
		wrists.append(wrist)
	head = _joint(body, Vector3(0, 1.10, -0.12) * SIZE)
	_part(parts, "head", head)
	mouth = _joint(head, Vector3(0, 0.035, -0.075) * SIZE)
	_part(parts, "mouth", mouth)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var ear := _joint(head, Vector3(side * 0.175 * lerpf(1.0, wide, 0.7), 0.155, -0.055) * SIZE)
		_part(parts, "ear%d" % i, ear)
		ears.append(ear)
	if kind.weapon == "flail":
		_chain = _joint(wrists[1], Vector3(0, -0.36, 0.092) * SIZE)
		for k in 4:
			Art.sphere(_chain, 0.019, Vector3(0, -0.024 - k * 0.043, 0), IRON, Vector3(1, 1.3, 1), 6)
		_spiked_ball(_chain, Vector3(0, -0.253, 0), 0.075)
	if kind.off == "banner":
		_build_banner(wrists[0])
	_bake_joints()
	_add_glint(wrists[1], Vector3(0, GLINT_AT[kind.weapon], 0.092) * SIZE, 0.8)


## The goblin's right side is its +X, so part 0 of a pair is the left one.
func _part(parts: MeshLibrary, id: String, joint: Node3D) -> void:
	if not _paints.has(kind.name):
		_paints[kind.name] = ShaderMaterial.new()
		_paints[kind.name].shader = preload("res://shaders/painted.gdshader")
		_paints[kind.name].set_shader_parameter("paint", parts.get_meta("paint"))
		var paints := PackedVector4Array()
		for each: Array in PAINTS[kind.name] + SHARED_PAINTS:
			paints.append(Vector4(each[0].r, each[0].g, each[0].b, Look.row(each[1])))
		_paints[kind.name].set_shader_parameter("paint_count", paints.size())
		paints.resize(8)
		_paints[kind.name].set_shader_parameter("paints", paints)
	var holder := _joint(joint, Vector3.ZERO)  # Kept out of _bake_joints, which would melt it down.
	holder.set_meta("sculpted", true)
	var mi := MeshInstance3D.new()
	mi.mesh = parts.get_item_mesh(parts.find_item_by_name(id))
	mi.material_override = _paints[kind.name]
	holder.add_child(mi)


func _bake_joints() -> void:
	for joint in _joints(self):
		if not joint.has_meta("sculpted"):
			Art.bake(joint)


func _spiked_ball(parent: Node3D, at: Vector3, radius: float) -> void:
	Art.sphere(parent, radius, at, RUST)
	for dir in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK,
			Vector3(1, 1, 1), Vector3(-1, 1, 1), Vector3(1, -1, 1), Vector3(1, 1, -1),
			Vector3(-1, -1, 1), Vector3(-1, 1, -1), Vector3(1, -1, -1), Vector3(-1, -1, -1)]:
		var d: Vector3 = dir.normalized()
		Art.place_between(Art.cylinder(parent, radius * 0.28, 0.0, 1.0, Vector3.ZERO, IRON, 4), at + d * radius * 0.85, at + d * radius * 1.65)


func _build_banner(hand: Node3D) -> void:
	_cloth = ImmediateMesh.new()
	var flag := MeshInstance3D.new()
	flag.mesh = _cloth
	flag.material_override = Art.mat_double(BANNER)
	# Added below a plain joint, so baking leaves the moving cloth alone.
	var holder := _joint(hand, Vector3(0, 0.05, 0.092) * SIZE)
	holder.scale = Vector3.ONE * 0.75
	flag.set_meta("joint", true)
	holder.add_child(flag)


func apply_pose(p: Dictionary, weight: float, lift := 0.0, tilt := 0.0) -> void:
	super(p, weight, lift, tilt)
	# Short arms: it throws its whole body into a blow, so the weapon gets as far as the hit does.
	_step = lerpf(_step, minf(STEP_IN * p.get("step", 0.0), maxf(p.get("room", STEP_IN), 0.0)), weight)
	body.position.z = -_step
	legs[0].rotation.x += _step * 0.9
	legs[1].rotation.x -= _step * 0.9
	_fling = lerpf(_fling, p.chain, weight)
	if kind.off == "banner":
		# Cancel out the arm and body angles, so the pole stays upright.
		wrists[0].rotation.x = PI + 0.15 - arms[0].rotation.x - elbows[0].rotation.x - body.rotation.x


func move_pose(p: Dictionary, step: float, run: float, t: float, eager: bool) -> void:
	p.squash += sin(t * 5.0) * 0.02
	p.lean = -12.0 * run
	p.gape += 0.12 * sin(t * 3.0)
	p.sx += step * 23.0 * run
	p.lx -= step * 34.0 * run
	p.legl = step * 42.0 * run
	p.legr = -step * 42.0 * run
	if eager and run > 0.5:
		# Charging: weapon waved overhead, yelling.
		p.sx = 149.0 + step * 14.0
		p.sz = 20.0 + sin(t * 9.0) * 9.0
		p.el = 20.0
		p.wx = 17.0
		p.gape = 1.1 + 0.25 * sin(t * 16.0)


## The head bobbles a little and the ears flap along.
func fidget(t: float, hop: float, run: float) -> void:
	head.rotation.x += sin(t * 2.3) * 0.05
	head.rotation.z += sin(t * 1.7) * 0.08
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		ears[i].rotation.z = side * (sin(t * 4.0 + i) * 0.06 + hop * 5.0 - 0.15 * run)


## Fill in the free arm for goblins that always carry something in it.
func carry(p: Dictionary) -> Dictionary:
	if kind.off == "banner":
		p.merge({"lx": 115.0, "ly": 0.0, "lz": -20.0, "lel": 23.0}, true)
	elif kind.off == "shield" and is_equal_approx(p.lx, 12.0):
		p.merge({"lx": 43.0, "ly": -20.0, "lz": -12.0, "lel": 55.0}, true)
	return p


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
