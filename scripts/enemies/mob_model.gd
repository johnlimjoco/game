extends Node3D
## What every monster's looks have in common: a jointed rig built from simple parts, and the
## pose angles from attack_library.gd that drive it. Faces local -Z, feet at y = 0.
## The style throughout: storybook shapes, saucer eyes with pin pupils and big toothy mouths,
## made grubby with scars, patches, rust and broken teeth.

const Art = preload("res://scripts/core/art.gd")

const BONE := Color(0.90, 0.85, 0.70)
const EYE := Color(0.98, 0.95, 0.82)
const DARK := Color(0.09, 0.07, 0.09)
const MOUTH := Color(0.42, 0.08, 0.12)
const TONGUE := Color(0.82, 0.33, 0.38)
const IRON := Color(0.42, 0.43, 0.48)
const IRON_DARK := Color(0.24, 0.24, 0.30)
const WOOD := Color(0.50, 0.33, 0.20)
const LEATHER := Color(0.36, 0.23, 0.15)
const CLOTH := Color(0.86, 0.80, 0.66)

var kind: Dictionary
var body: Node3D  # Everything; squashed, leaned and spun as a whole.
var head: Node3D
var mouth: Node3D
var legs: Array[Node3D] = []
var arms: Array[Node3D] = []  # Left, right.
var elbows: Array[Node3D] = []
var wrists: Array[Node3D] = []
var ears: Array[Node3D] = []

var _twist := 0.0
var _glint: Node3D


func build(which: Dictionary) -> void:
	kind = which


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


## Merge each joint's parts, so a monster costs about a dozen draw calls, not eighty.
func _bake_joints() -> void:
	for joint in _joints(self):
		Art.bake(joint)


## A four-pointed sparkle, shown as a warning before a hit.
func _add_glint(parent: Node3D, at: Vector3, size := 1.0) -> void:
	_glint = _joint(parent, at)
	for ray_size in [Vector3(0.5, 0.035, 0.035), Vector3(0.035, 0.5, 0.035), Vector3(0.035, 0.035, 0.5), Vector3.ONE * 0.11]:
		var ray := Art.soft(_glint, ray_size * size, Vector3.ZERO, EYE)
		ray.material_override = Art.glow(Color(1.0, 0.93, 0.7), 1.5)
		ray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glint.visible = false


func show_glint(amount: float) -> void:
	_glint.visible = amount > 0.02
	if _glint.visible:
		_glint.scale = Vector3.ONE * amount


func _radians(x: float, y: float, z: float) -> Vector3:
	return Vector3(deg_to_rad(x), deg_to_rad(y), deg_to_rad(z))


## A tapering horn, tusk or claw through a list of points.
func _horn(points: Array, radius: float, parent: Node3D = null, color := BONE) -> void:
	var n := points.size() - 1
	var to := parent if parent else head
	for i in n:
		var r0 := radius * (1.0 - float(i) / n)
		var r1 := radius * (1.0 - float(i + 1) / n)
		Art.place_between(Art.cylinder(to, r0, r1, 1.0, Vector3.ZERO, color, 6), points[i], points[i + 1])
		Art.sphere(to, r0, points[i], color, Vector3.ONE, 6)


## Ease the rig toward a pose (see attack_library.gd for the keys; angles in degrees).
## weight 1 sets it exactly. `lift` raises the body and `tilt` (radians) rocks it sideways.
func apply_pose(p: Dictionary, weight: float, lift := 0.0, tilt := 0.0) -> void:
	var lean := deg_to_rad(p.lean)
	_twist = lerp_angle(_twist, deg_to_rad(p.twist), weight)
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
	legs[0].rotation.x = lerpf(legs[0].rotation.x, deg_to_rad(p.legl), weight)
	legs[1].rotation.x = lerpf(legs[1].rotation.x, deg_to_rad(p.legr), weight)
	mouth.scale = Vector3(1.0, lerpf(mouth.scale.y, p.gape, weight), 1.0)
	head.rotation.x = -pitch * 0.7
	head.rotation.z = -tilt


## Adjust a pose for whatever the monster always carries.
func carry(p: Dictionary) -> Dictionary:
	return p


## Fill in `p` for standing about and moving. step: -1 to 1, the swing of the legs;
## run: 0 to 1, share of full speed; eager: rushing in to attack.
func move_pose(p: Dictionary, step: float, run: float, t: float, eager: bool) -> void:
	p.squash += sin(t * 5.0) * 0.02
	p.gape += 0.12 * sin(t * 3.0)
	p.legl = step * 40.0 * run
	p.legr = -step * 40.0 * run


## Reeling from a blow that broke its poise.
func hurt_pose(p: Dictionary) -> void:
	p.merge({"sx": 85.0, "sz": 75.0, "lx": 85.0, "lz": -75.0, "lean": 32.0, "gape": 1.6, "legl": 50.0, "legr": 28.0}, true)


## Small motions on top of any pose.
func fidget(t: float, _hop: float, _run: float) -> void:
	head.rotation.z += sin(t * 1.1) * 0.05


## Animate the parts that hang loose.
func sway(_delta: float, _speed: float) -> void:
	pass


## Whether something is held ready to throw.
func hold_rock(_on: bool) -> void:
	pass
