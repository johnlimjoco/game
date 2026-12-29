extends Skeleton3D
## The hunter as drawn in the concept art (concepts/): the ranger or the wizard, on the same
## frame. The body is one skinned mesh and the cloak is simulated cloth; both are sculpted and
## painted by concepts/source/hunters.gd. Faces -Z, soles at y = 0.

const Cloak = preload("res://scripts/hunter/cloak.gd")

enum { BODY, HEAD, HIP_L, HIP_R, KNEE_L, KNEE_R, ANKLE_L, ANKLE_R, SHOULDER_L, SHOULDER_R, ELBOW_L, ELBOW_R, HAND_L, HAND_R }

var outfit := "ranger"
var _joints: Array[Node3D] = []  # What each bone follows, in the order above.
var _cloak: MeshInstance3D
var _hunter: Node3D
var _body: Node3D


## joints: pivots in the order of the bones above, all somewhere under `body`, at rest.
func setup(hunter: Node3D, body: Node3D, joints: Array[Node3D]) -> void:
	_hunter = hunter
	_body = body
	_joints = joints
	for i in joints.size():
		add_bone("b%d" % i)
		set_bone_rest(i, _pose(i))
		set_bone_pose(i, _pose(i))
	var parts: MeshLibrary = load("res://assets/models/hunters/%s.res" % outfit)
	var skin := MeshInstance3D.new()
	skin.mesh = parts.get_item_mesh(0)
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/painted.gdshader")
	m.set_shader_parameter("paint", parts.get_meta("paint"))
	skin.material_override = m
	add_child(skin)
	skin.skin = create_skin_from_rest_transforms()
	skin.skeleton = NodePath("..")
	skin.extra_cull_margin = 1.0
	_cloak = Cloak.new()
	add_child(_cloak)
	_cloak.setup(outfit, parts.get_item_mesh(1), parts.get_meta("cloak"))


## A joint's place inside the body.
func _pose(i: int) -> Transform3D:
	var node := _joints[i]
	var xf := Transform3D.IDENTITY
	while node != _body:
		xf = node.transform * xf
		node = node.get_parent()
	return xf


## Call after the hunter has been posed for the frame.
func follow(delta: float, ground: float) -> void:
	var poses: Array[Transform3D] = []
	for i in _joints.size():
		poses.append(_pose(i))
		set_bone_pose(i, poses[i])
	var bumps := [
		[Vector3(0, 0.78, 0.0), Vector3(0, 1.08, 0.0), 0.165],
		[Vector3(-0.09, 1.08, 0.0), Vector3(0.09, 1.08, 0.0), 0.15],
	]
	var arms: Array[Transform3D] = []
	for i in 2:
		var knee := poses[KNEE_L + i]
		var elbow := poses[ELBOW_L + i]
		bumps.append([poses[HIP_L + i].origin, knee.origin, 0.125])
		bumps.append([knee.origin, poses[ANKLE_L + i].origin, 0.10])
		bumps.append([poses[SHOULDER_L + i].origin, elbow.origin, 0.085])
		bumps.append([elbow.origin, poses[HAND_L + i].origin, 0.085])
		arms.append(poses[SHOULDER_L + i] * get_bone_rest(SHOULDER_L + i).affine_inverse())
	_cloak.follow(_hunter.get_global_transform_interpolated() * _body.transform, arms, bumps, ground, delta)
