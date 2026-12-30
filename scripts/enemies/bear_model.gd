extends "res://scripts/enemies/mob_model.gd"
## A bear nearly four times the hunter's height when it rears up: almost black, with brown only
## where light catches its fur, and pale eyes that shine out of the dark. One skinned mesh, sculpted
## and painted by concepts/source/bear.gd.
##
## Like the hunter, it moves by its feet: every paw stays where it was put down until it is lifted,
## the trunk is carried over them, and limbs reach for their places. Attacks give the pose of trunk
## and arms (attack_library.gd); the pose key "stand" goes from all fours to reared up.

const Motion = preload("res://scripts/hunter/motion.gd")
const Voice = preload("res://scripts/enemies/bear_voice.gd")
const Library = preload("res://scripts/combat/attack_library.gd")
const Spring := Motion.Spring

enum { HIPS, WAIST, CHEST, NECK, HEAD, JAW, EAR_L, EAR_R, THIGH_L, THIGH_R, SHIN_L, SHIN_R, FOOT_L, FOOT_R, ARM_L, ARM_R, FORE_L, FORE_R, PAW_L, PAW_R, COUNT }
## Where the joints are on the sculpted bear, which stands on all fours. In the baker's order.
const REST: Array[Vector3] = [
	Vector3(0, 1.10, 0.95), Vector3(0, 1.22, 0.45), Vector3(0, 1.28, -0.10), Vector3(0, 1.32, -0.62), Vector3(0, 1.34, -1.02), Vector3(0, 1.21, -1.16),
	Vector3(-0.256, 1.623, -1.056), Vector3(0.256, 1.623, -1.056),
	Vector3(-0.36, 1.02, 0.95), Vector3(0.36, 1.02, 0.95), Vector3(-0.42, 0.60, 0.72), Vector3(0.42, 0.60, 0.72), Vector3(-0.42, 0.17, 1.00), Vector3(0.42, 0.17, 1.00),
	Vector3(-0.56, 1.10, -0.30), Vector3(0.56, 1.10, -0.30), Vector3(-0.61, 0.66, -0.14), Vector3(0.61, 0.66, -0.14), Vector3(-0.60, 0.18, -0.36), Vector3(0.60, 0.18, -0.36),
]
## How much bigger it is than it was sculpted. Joints and paws are worked out at the sculpted size and
## the whole is enlarged, so its strides grow with it and come slower.
const SIZE := 1.5
const REARED := deg_to_rad(79.0)  # How far the trunk tips up to stand.
const ANKLE := 0.18  # Height of a planted paw's joint, and how far ahead of it the toes bend.
const TOES := 0.20
const EYES := Color(1.0, 0.87, 0.58)
const EYE_SHAPE := Vector3(1.0, 0.62, 0.7)  # Narrowed: round ones look like a cartoon's.
## Frames by which the hips are ahead of a blow, and the paws' last bit of whip behind it.
const LEAD := 4.0
const DRAG := 2.0
## When each paw comes down in a stride, walking and at a gallop: left and right hind, left and right fore.
const WALK := [0.0, 0.5, 0.75, 0.25]
const GALLOP := [-0.12, 0.0, 0.46, 0.58]

var _skeleton: Skeleton3D
var _poses: Array[Transform3D] = []
var _eyes: Array[Node3D] = []
var _breath: CPUParticles3D
var _dust: GPUParticles3D
var _voice: Node3D
## How dark it is where the bear is, 0 to 1. Set by the level.
var gloom := 0.0
var _hidden := 0.0
var _flare := 0.0
var _blink := 3.0
var _near := 1.0  # Eyes grow with distance, so they never shrink to nothing.
var _clods: GPUParticles3D
var _stand := 0.0  # mob.gd asks, for how much room the body takes.
var _t := 0.0

# The pose asked for, and what is left over from the one before when an action changes.
var _shown := {}
var _speeds := {}
var _slack := {}
var _slack_speed := {}
var _since := 0.0
var _doing := ""
var _doing_time := 0.0
var _posed := {}  # A pose set from outside, in the Attack Lab.

# Paws: left and right hind, left and right fore.
var _planted: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]  # In the world.
var _air := [-1.0, -1.0, -1.0, -1.0]  # How far through the air each is, or -1 on the ground.
var _air_from := [0.0, 0.0, 0.0, 0.0]  # The part of the stride at which it left.
var _from: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var _fling := [0.0, 0.0, 0.0, 0.0]  # How wide a paw is thrown on its way forward.
var _lead := 0  # Which forepaw goes widest; they take turns.
var _hop := [false, false, false, false]  # Catching up, out of turn.
var _facing := [0.0, 0.0, 0.0, 0.0]
var _known := false
var _striding := false
var _phase := 0.0
var _was_at := Vector3.ZERO
var _was_yaw := 0.0
var _was_velocity := Vector3.ZERO

var _pace := Spring.new(2.2)
var _turning := Spring.new(2.2)
var _push := Spring.new(1.6, 0.6)
var _bank := Spring.new(1.6, 0.75)
var _slope := Spring.new(2.5)
var _height := Spring.new(3.5)
var _look := Spring.new(1.7, 0.85)
var _look_up := Spring.new(1.7, 0.85)
var _nod := Spring.new(2.6, 0.45)  # Blows felt: along the spine, and sideways.
var _knock := Spring.new(2.2, 0.42)
var _jaw := Spring.new(4.5, 0.7)
var _pump := [Spring.new(5.0, 0.7), Spring.new(5.0, 0.7)]  # Shoulder blades, driven up by the paws below.
var _sway := Spring.new(2.4, 0.35)  # Loose flesh and ears, lagging behind.

static var _paint: ShaderMaterial


func build(which: Dictionary) -> void:
	super(which)
	var parts: MeshLibrary = load("res://assets/models/bear.res")
	if _paint == null:
		_paint = ShaderMaterial.new()
		_paint.shader = preload("res://shaders/painted.gdshader")
		_paint.set_shader_parameter("paint", parts.get_meta("paint"))
		_paint.set_shader_parameter("has_fur", true)
	body = _joint(self, Vector3.ZERO)
	_skeleton = Skeleton3D.new()
	body.add_child(_skeleton)
	for i in COUNT:
		_poses.append(Transform3D(Basis.IDENTITY, REST[i]))
		_skeleton.add_bone("b%d" % i)
		_skeleton.set_bone_rest(i, _poses[i])
		_skeleton.set_bone_pose(i, _poses[i])
	var skin := MeshInstance3D.new()
	skin.mesh = parts.get_item_mesh(0)
	skin.material_override = _paint
	skin.extra_cull_margin = 2.0
	_skeleton.add_child(skin)
	skin.skin = _skeleton.create_skin_from_rest_transforms()
	skin.skeleton = NodePath("..")
	head = _joint(body, REST[HEAD])
	for side: float in [-1.0, 1.0]:
		var eye := Art.sphere(head, 0.029, (Vector3(side * 0.158, 1.452, -1.532) - REST[HEAD]) * 0.84, EYES, EYE_SHAPE, 8)
		eye.rotation.z = side * 0.30  # Slanting down to the nose.
		var shine: StandardMaterial3D = Art.glow(EYES, 1.3).duplicate()
		shine.disable_fog = true  # They shine through any gloom,
		shine.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA  # and are drawn last.
		eye.material_override = shine
		eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_eyes.append(eye)
	_add_glint(head, Vector3(0, 0.25, -0.75), 1.5)
	_add_breath()
	_dust = _dirt(_cloud(), Vector3(0, 0.6, 0), 3.0, 0.85)
	_clods = _dirt(_clod(), Vector3(0, -11.0, 0), 0.0, 0.75)


## Dirt a paw throws up. Nothing comes out until _kick asks for it.
func _dirt(shape: Mesh, pull: Vector3, slowed: float, life: float) -> GPUParticles3D:
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 0.7))
	shrink.add_point(Vector2(0.25, 1.0))
	shrink.add_point(Vector2(1, 0.0))
	var by_age := CurveTexture.new()
	by_age.curve = shrink
	var how := ParticleProcessMaterial.new()
	how.gravity = pull
	how.damping_min = slowed
	how.damping_max = slowed
	how.scale_min = 0.5
	how.scale_max = 1.2
	how.scale_curve = by_age
	var it := GPUParticles3D.new()
	it.amount = 96
	it.lifetime = life
	it.emitting = false
	it.local_coords = false
	it.process_material = how
	it.draw_pass_1 = shape
	it.custom_aabb = AABB(Vector3(-14, -4, -14), Vector3(28, 10, 28))
	it.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(it)
	return it


func _cloud() -> Mesh:
	var puff := QuadMesh.new()
	puff.size = Vector2(0.95, 0.80) * SIZE
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/dust.gdshader")
	puff.material = m
	return puff


func _clod() -> Mesh:
	var lump := SphereMesh.new()
	lump.radius = 0.065 * SIZE
	lump.height = 0.13 * SIZE
	lump.radial_segments = 6
	lump.rings = 3
	lump.material = Art.mat(Color(0.17, 0.14, 0.10))
	return lump


## A paw tears at the ground flat out: dust hangs where it hit, and clods fly.
func _kick(at: Vector3, velocity: Vector3, landing: bool) -> void:
	const PUSH := GPUParticles3D.EMIT_FLAG_POSITION | GPUParticles3D.EMIT_FLAG_VELOCITY
	for k in 5 if landing else 3:
		var out := Vector3(randf_range(-1.0, 1.0), randf_range(0.3, 1.1), randf_range(-1.0, 1.0)) * 1.3
		_dust.emit_particle(Transform3D(Basis.IDENTITY, at + out * 0.12), out + velocity * 0.10, Color.WHITE, Color.WHITE, PUSH)
	for k in 3 if landing else 4:
		var out := Vector3(randf_range(-1.4, 1.4), randf_range(2.0, 4.2), randf_range(-1.4, 1.4))
		_clods.emit_particle(Transform3D(Basis.IDENTITY, at + Vector3(0, 0.05, 0)), out + velocity * (0.30 if landing else -0.12), Color.WHITE, Color.WHITE, PUSH)


## Its breath hangs in the cold air.
func _add_breath() -> void:
	_breath = CPUParticles3D.new()
	_breath.amount = 14
	_breath.lifetime = 1.5
	_breath.emitting = false
	_breath.local_coords = false
	_breath.position = Vector3(0, -0.10, -0.70)
	_breath.direction = Vector3(0, -0.1, -1)
	_breath.spread = 16.0
	_breath.gravity = Vector3(0, 0.25, 0)
	_breath.initial_velocity_min = 0.5
	_breath.initial_velocity_max = 1.0
	_breath.damping_min = 0.6
	_breath.damping_max = 0.9
	_breath.scale_amount_min = 0.5
	_breath.scale_amount_max = 1.0
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.25))
	grow.add_point(Vector2(1, 1.0))
	_breath.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.colors = [Color(1, 1, 1, 0.0), Color(1, 1, 1, 1.0), Color(1, 1, 1, 0.0)]
	fade.offsets = [0.0, 0.15, 1.0]
	_breath.color_ramp = fade
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/breath.gdshader")
	var quad := QuadMesh.new()
	quad.size = Vector2(0.7, 0.7)
	quad.material = m
	_breath.mesh = quad
	_breath.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	head.add_child(_breath)


func show_glint(amount: float) -> void:
	super(amount)
	for eye in _eyes:
		eye.scale = EYE_SHAPE * _near * (1.0 + amount * 0.3)
	_flare = amount


## A blow landed. push: which way it shoved, as the bear sees it.
func jolt(push: Vector3, damage: float) -> void:
	var hard := clampf(damage / 30.0, 0.35, 1.6)
	_nod.speed += push.z * hard * 1.5
	_knock.speed -= push.x * hard * 1.8


## Once a frame, from mob.gd.
func animate(mob: CharacterBody3D, delta: float) -> void:
	if _voice == null:
		_voice = Voice.new()
		head.add_child(_voice)
	_voice.update(mob, delta)
	_lurk(mob, delta)
	var rest := Library.guard(mob.id)
	var p := rest.duplicate()
	var lead := p
	var drag := p
	var doing := "move"
	var time: float = mob._time
	var limp := 0.0
	var fall := 0.0
	match mob.state:
		mob.State.ATTACK:
			doing = mob._last
			var f: float = mob.frame() + Engine.get_physics_interpolation_fraction() * mob._pace
			p = Library.sample(mob.attack, f, rest)
			lead = Library.sample(mob.attack, f + LEAD, rest)
			drag = Library.sample(mob.attack, f - DRAG, rest)
		mob.State.HURT:
			doing = "hurt"
			_reel(p, time, mob.BIG_HURT_TIME)
		mob.State.DEAD:
			doing = "dead"
			_collapse(p, time)
			limp = smoothstep(0.30, 0.85, time)
			fall = minf(pow(clampf((time - 0.15) / 0.80, 0.0, 1.0), 2.3), 1.0)
			if time > 0.95:
				fall -= 0.05 * exp(-(time - 0.95) * 7.0) * absf(sin((time - 0.95) * 13.0))
		_:
			var eager: bool = mob.state == mob.State.CHASE and mob._rest <= 0.0
			p.gape += (0.45 if eager else 0.0) + 0.12 * sin(_t * 2.1)
			p.lean += -2.0 if mob.state == mob.State.CHASE else 0.0
	if doing != _doing or time < _doing_time:
		_let_go(p)
	_doing = doing
	_doing_time = time
	_blend(p, delta)
	# Watch the hunter, as far as the neck turns.
	var to: Vector3 = mob.target.global_position + Vector3(0, 0.9, 0) - mob.global_position
	var local := mob.global_basis.inverse() * to
	var watching: float = 0.0 if mob.state in [mob.State.DEAD, mob.State.HURT] or (mob.state == mob.State.IDLE and to.length() > mob.kind.watches) else 1.0
	_look.to(clampf(atan2(-local.x, -local.z), -0.9, 0.9) * watching, delta)
	_look_up.to(clampf(atan2(local.y - 1.3 * SIZE, maxf(Vector2(local.x, local.z).length(), 0.8)), -0.35, 0.15) * watching, delta)
	var velocity: Vector3 = Vector3(mob.velocity.x, 0.0, mob.velocity.z) * mob._pace
	_solve(p, lead if doing == mob._last else p, drag if doing == mob._last else p, mob.get_global_transform_interpolated(), velocity, mob._step_offset, limp, fall, delta)


## In the dark there is nothing of it but the eyes. Once it attacks, its edges catch whatever light
## there is, and its black shape stands out against the forest.
func _lurk(mob: CharacterBody3D, delta: float) -> void:
	var calm: bool = mob.state == mob.State.IDLE
	_hidden = move_toward(_hidden, gloom * (1.0 if calm else 0.0 if mob.state == mob.State.DEAD else 0.15), delta * 1.6)
	_paint.set_shader_parameter("hidden", _hidden)
	(_breath.mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter("gloom", gloom)
	var cam := get_viewport().get_camera_3d()
	if cam:
		_near = clampf(cam.global_position.distance_to(head.global_position) / 11.0, 1.0, 3.0)
	_blink -= delta
	if _blink <= 0.0:
		_blink = randf_range(3.5, 9.0)
	if mob.haunt and mob.haunt.is_still():
		_blink = 2.0  # It doesn't even blink.
	var open := clampf(absf(_blink - 0.14) / 0.10, 0.08, 1.0) if calm else 1.0
	for eye in _eyes:
		eye.scale = EYE_SHAPE * Vector3(1.0, open, 1.0) * _near * (1.0 + _flare * 0.3)


## The Attack Lab sets poses frame by frame, then lets time pass with sway().
func apply_pose(p: Dictionary, _weight: float, _lift := 0.0, _tilt := 0.0) -> void:
	_posed = p


func sway(delta: float, _speed: float) -> void:
	if _posed.is_empty():
		return
	var drawn := global_transform
	var moved := drawn.origin - _was_at
	var velocity: Vector3 = moved / delta if _known and delta > 0.0001 and moved.length() < 1.2 else Vector3.ZERO
	_solve(_posed, _posed, _posed, drawn, velocity, 0.0, 0.0, 0.0, delta)


## Knocked off its feet, nearly: thrown back, then down on its forepaws, shaking its head.
func _reel(p: Dictionary, time: float, long: float) -> void:
	var at := PackedFloat32Array([0.0, 0.16, 0.42, 0.72, 1.10, 1.45, long])
	for part: Array in [
			["stand", [0, .52, .40, 0, 0, 0, 0]], ["lean", [0, 18, 10, -7, -6, -3, 0]], ["twist", [0, 20, 26, 8, -5, 2, 0]],
			["squash", [1, .96, .88, .76, .80, .90, 1]], ["gape", [.6, 1.8, 1.4, .9, .8, 1.0, .6]],
			["sx", [0, 78, 58, 8, 4, 0, 0]], ["sz", [5, 44, 36, 14, 10, 6, 5]], ["el", [6, 40, 40, 4, 6, 6, 6]],
			["lx", [0, 52, 48, 8, 4, 0, 0]], ["lz", [-5, -52, -40, -14, -10, -6, -5]], ["lel", [6, 50, 40, 4, 6, 6, 6]]]:
		p[part[0]] = Motion.curve(at, PackedFloat32Array(part[1]), time)


func _collapse(p: Dictionary, time: float) -> void:
	var at := PackedFloat32Array([0.0, 0.22, 0.55, 0.95, 1.4])
	for part: Array in [["stand", [0, .22, .06, 0, 0]], ["lean", [0, 14, 4, -6, -8]], ["twist", [0, 14, 18, 8, 6]], ["squash", [1, .98, .82, .86, .88]], ["gape", [.6, 1.8, 1.5, 1.1, .7]]]:
		p[part[0]] = Motion.curve(at, PackedFloat32Array(part[1]), time)


## An action changed: keep whatever the pose had, and the speed it had, to be worn off.
func _let_go(p: Dictionary) -> void:
	_since = 0.0
	for k: String in p:
		_slack[k] = _shown.get(k, p[k]) - p[k]
		_slack_speed[k] = clampf(_speeds.get(k, 0.0), -600.0, 600.0)


func _blend(p: Dictionary, delta: float) -> void:
	_since += delta
	const QUICK := 10.0
	var left := exp(-QUICK * _since)
	for k: String in p:
		if _slack.has(k):
			p[k] += (_slack[k] + (_slack_speed[k] + QUICK * _slack[k]) * _since) * left
		if delta > 0.0001:
			_speeds[k] = (p[k] - _shown.get(k, p[k])) / delta
		_shown[k] = p[k]


## Everything from a pose to the joints. drawn: the bear's place and heading in the world.
func _solve(p: Dictionary, lead: Dictionary, drag: Dictionary, drawn: Transform3D, velocity: Vector3, lift: float, limp: float, fall: float, delta: float) -> void:
	_t += delta
	_stand = p.stand
	var up := clampf(p.stand, 0.0, 1.15)
	var upright := minf(up, 1.0)
	var yaw := drawn.basis.get_euler().y
	var level := drawn.basis.inverse()
	drawn = drawn.scaled_local(Vector3.ONE * SIZE)
	var inward := drawn.affine_inverse()
	_known = _known and drawn.origin.distance_to(_was_at) < 1.2
	if not _known:
		_was_yaw = yaw
		_was_velocity = velocity
	var turn := clampf(wrapf(yaw - _was_yaw, -PI, PI) / maxf(delta, 0.001), -6.0, 6.0)
	var push := (level * (velocity - _was_velocity) / maxf(delta, 0.001)).limit_length(40.0)
	_was_at = drawn.origin
	_was_yaw = yaw
	_was_velocity = velocity
	_turning.to(turn, delta)
	_push.to(push.z, delta)
	var speed := velocity.length()
	_pace.to(speed, delta)
	_bank.to(_turning.at * minf(speed, 9.0), delta)
	_nod.to(0.0, delta)
	_knock.to(0.0, delta)

	var gallop := smoothstep(2.2, 4.8, _pace.at)
	var going := clampf(_pace.at / 1.1, 0.0, 1.0) * (1.0 - upright)
	var fury := smoothstep(7.5, 11.5, _pace.at) * (1.0 - upright)  # A charge, flat out.
	var paws := _place_paws(p, lead, drawn, inward, yaw, velocity, speed, gallop, upright, delta)

	# The trunk. A walk rolls from side to side over the paws; a gallop folds and stretches the spine.
	var beat := TAU * _phase
	var fold := cos(beat - TAU * 0.97) * gallop * going
	var rock := cos(beat - TAU * 0.30) * gallop * going
	# Flat out, the chest is thrown up off the hind paws and slams down onto the forepaws.
	var heave := (cos(beat - TAU * 0.17) + 0.22 * cos(beat * 2.0 - TAU * 0.30)) * fury
	var stroll := (1.0 - gallop) * going
	var rest := 1.0 - going
	var breath := sin(_t * 2.0)
	var low: float = (1.0 - p.squash) * 1.5
	var stopping := clampf(_push.at / 30.0, -1.0, 1.0) * (1.0 - upright)
	var hind_ground: float = (paws[0].ground + paws[1].ground) * 0.5
	var fore_ground: float = (paws[2].ground + paws[3].ground) * 0.5
	_height.to(clampf(hind_ground, -0.5, 0.5), delta)
	_slope.to(atan(clampf(fore_ground - hind_ground, -0.7, 0.7) / 1.36) * (1.0 - upright), delta)
	var hips := Vector3(0.0, lerpf(1.10, 1.13, upright) - 0.10 * sin(PI * upright), lerpf(0.95, 0.34, upright))
	hips.x += -cos(beat - TAU * 0.32) * 0.050 * stroll + sin(_t * 0.6) * 0.030 * rest
	hips.y += _height.at + lift / SIZE - low * lerpf(0.80, 1.0, upright) - 0.05 * going + cos(beat - TAU * 0.90) * 0.075 * gallop * going + absf(sin(beat)) * 0.030 * stroll - absf(stopping) * 0.10
	hips.z += stopping * 0.10 - fold * 0.10
	hips.y -= heave * 0.07 + fury * 0.03
	var bank := clampf(_bank.at * 0.012, -0.20, 0.20) * (1.0 - upright)
	var lean := deg_to_rad(p.lean) + _nod.at
	var tip := REARED * up + _slope.at
	var pitch := [
		tip * 0.80 + deg_to_rad(lead.lean) * 0.40 - rock * 0.10 + fold * 0.24 - stopping * 0.10 + heave * 0.22,
		tip * 0.94 + lean * 0.70 - rock * 0.04 - fold * 0.04 + breath * 0.008 * rest + heave * 0.27,
		tip * 1.00 + lean + rock * 0.03 - fold * 0.20 + stopping * 0.14 + breath * 0.012 * rest + heave * 0.31,
	]
	var twist := deg_to_rad(p.twist) + _knock.at
	var weave := sin(beat - TAU * 0.30) * 0.075 * stroll
	var bend := clampf(_turning.at * 0.075, -0.26, 0.26) * (1.0 - upright * 0.6)
	var yaws := [deg_to_rad(lead.twist) * 0.45 - bend * 0.8 + weave, twist * 0.75, twist + bend - weave]
	var rolls := [bank - cos(beat - TAU * 0.32) * 0.055 * stroll, bank, bank + cos(beat - TAU * 0.07) * 0.050 * stroll - _knock.at * 0.3]
	var spine: Array[Basis] = []
	for i in 3:
		spine.append(Basis.from_euler(Vector3(pitch[i], yaws[i], rolls[i])))
	_place(HIPS, spine[0], hips)
	_place(WAIST, spine[1], _from_joint(HIPS, WAIST))
	_place(CHEST, spine[2], _from_joint(WAIST, CHEST))

	# The head stays level and on its prey, low between the shoulders on the prowl.
	var roar: float = maxf(p.gape - 1.1, 0.0)
	var idle := sin(_t * 0.37) * smoothstep(0.2, 0.9, sin(_t * 0.23 + 1.0)) * rest * (1.0 - upright)
	var gaze := _look_up.at - 0.10 - 0.16 * upright + lean * 0.35 + roar * 0.30 * (1.0 - upright * 0.4) - sin(beat * 2.0) * 0.035 * stroll + fold * 0.10 * (1.0 - fury) + heave * 0.06 - 0.20 * maxf(idle, 0.0) - limp * 0.25
	var turned: float = yaws[2] * 0.35 + _look.at + bend * 1.2 + idle * 0.35 + (sin(_since * 21.0) * 0.30 * smoothstep(0.75, 0.95, _since) * smoothstep(1.55, 1.25, _since) if _doing == "hurt" else 0.0)
	var neck := Basis.from_euler(Vector3(lerpf(pitch[2], gaze, 0.45) - 0.10 * (1.0 - upright), lerpf(yaws[2], turned, 0.5), bank * 0.4))
	_place(NECK, neck, _from_joint(CHEST, NECK))
	var skull := Basis.from_euler(Vector3(gaze, turned, sin(_t * 0.9) * 0.03 * rest + _knock.at * 0.5))
	_place(HEAD, skull, _from_joint(NECK, HEAD))
	_jaw.to(clampf((p.gape - 0.55) * 0.52, 0.0, 0.72), delta)
	_place(JAW, skull * Basis(Vector3.RIGHT, -_jaw.at), _from_joint(HEAD, JAW))
	_sway.to(clampf(push.y - velocity.y + _nod.speed * 0.10 + _turning.at * 0.05, -0.4, 0.4), delta)
	for i in 2:
		_pump[i].to((0.035 + 0.13 * fury) if paws[2 + i].down else -0.021 - 0.05 * fury, delta)
		var side := -1.0 if i == 0 else 1.0
		var flat := clampf(roar * 0.9 + going * gallop * 0.4 * (1.0 - fury), 0.0, 0.8)  # Laid back in anger.
		_place(EAR_L + i, skull * Basis.from_euler(Vector3(flat + _sway.at * 0.5 + maxf(sin(_t * 1.1 + i * 2.4) - 0.93, 0.0) * 5.0, side * -0.2 * flat, side * -0.25 * flat)), _from_joint(HEAD, EAR_L + i))
	head.transform = _poses[HEAD]
	for eye in _eyes:
		eye.visible = fall < 0.6  # The light goes out of them.
	_breath.emitting = fall < 0.5 and (sin(_t * 2.0) > 0.35 or p.gape > 1.25)

	for i in 2:
		_leg(i, paws[i], limp)
		_arm(i, paws[i + 2], p, drag, yaws[2], lean, upright, limp)
	# Dying, it goes over on its left side all in one.
	var over := Basis(Vector3.BACK, fall * PI * 0.5)
	body.transform = Transform3D(Basis.from_scale(Vector3.ONE * SIZE), Vector3.ZERO) * Transform3D(over, Vector3(0.45 * fall, lerpf(1.1, 0.56, fall), 0.0) - over * Vector3(0, 1.1, 0))
	for i in COUNT:
		_skeleton.set_bone_pose(i, _poses[i])
	_known = true


func _place(i: int, turned: Basis, at: Vector3) -> void:
	_poses[i] = Transform3D(turned, at)


## Where a joint ends up on the one it hangs from.
func _from_joint(parent: int, joint: int) -> Vector3:
	return _poses[parent] * (REST[joint] - REST[parent])


## Lay a bone from one joint to the next.
func _lay(bone: int, next: int, from: Vector3, to: Vector3, right: Vector3) -> void:
	_place(bone, Motion.hang(to - from, right) * Motion.hang(REST[next] - REST[bone], Vector3.RIGHT).inverse(), from)


## A paw on the ground or in the air: where its joint is, given its sole, how it is tipped and turned.
func _joint_of(paw: Dictionary) -> Transform3D:
	var turned := Basis(Vector3.UP, paw.yaw)
	var tipped := turned * Basis(Vector3.RIGHT, paw.pitch)
	return Transform3D(tipped, paw.at + turned * Vector3(0, 0, -TOES) + tipped * Vector3(0, ANKLE, TOES))


func _leg(i: int, paw: Dictionary, limp: float) -> void:
	var side := -1.0 if i == 0 else 1.0
	var hip := _from_joint(HIPS, THIGH_L + i)
	var foot := _joint_of(paw)
	if limp > 0.0:
		foot = foot.interpolate_with(Transform3D(Basis(Vector3.RIGHT, -0.7), Vector3(0.10 + side * 0.24, 0.34, 0.72 + side * 0.16)), limp)
	var upper := REST[THIGH_L].distance_to(REST[SHIN_L])
	var lower := REST[SHIN_L].distance_to(REST[FOOT_L])
	var ahead := foot.basis * Vector3(side * 0.18, 0, -1)
	var knee := Motion.bend(hip, foot.origin, upper, lower, ahead)
	var end := knee + (foot.origin - knee).normalized() * lower
	var right := foot.basis.x
	_lay(THIGH_L + i, SHIN_L + i, hip, knee, right)
	_lay(SHIN_L + i, FOOT_L + i, knee, end, right)
	_place(FOOT_L + i, foot.basis, end)


## Arms swing freely as the pose says, and on all fours reach for the ground.
func _arm(i: int, paw: Dictionary, p: Dictionary, drag: Dictionary, turned: float, lean: float, upright: float, limp: float) -> void:
	var side := -1.0 if i == 0 else 1.0
	var upper := REST[ARM_L].distance_to(REST[FORE_L])
	var lower := REST[FORE_L].distance_to(REST[PAW_L])
	var shoulder := _from_joint(CHEST, ARM_L + i)
	var frame := Basis.from_euler(Vector3(lean * 0.6, turned, 0.0))
	var arm := _radians(p.lx, p.ly, p.lz) if i == 0 else _radians(p.sx, p.sy, p.sz)
	var bent: float = deg_to_rad(drag.lel if i == 0 else drag.el)
	var swing := frame * Basis.from_euler(arm)
	var fore := swing * Basis(Vector3.RIGHT, bent) * Vector3.DOWN
	var out := swing * Vector3.DOWN
	shoulder += out * (0.10 + 0.16 * maxf(out.y, 0.0)) * upright  # The whole shoulder goes with a reach.
	shoulder += _poses[CHEST].basis.x * side * 0.17 * upright  # Standing, it squares its shoulders.
	var elbow := shoulder + swing * Vector3.DOWN * upper
	var end := elbow + fore * lower
	var hand := Motion.hang(fore, frame.x) * Basis(Vector3.UP, side * -0.80) * Basis(Vector3.RIGHT, deg_to_rad(-52.0 + drag.wx * 0.5))
	var held: float = 1.0 - smoothstep(0.10, 0.42, p.stand)
	if held > 0.0:
		var ground := _joint_of(paw)
		if limp > 0.0:
			ground = ground.interpolate_with(Transform3D(Basis(Vector3.RIGHT, -0.8), Vector3(0.10 + side * 0.26, 0.36, -0.78 + side * 0.14)), limp)
		# Shoulders slide along the ribs, which gives a reach its length.
		var reach := ground.origin - shoulder
		shoulder += reach.normalized() * clampf(reach.length() - (upper + lower) * 0.96, 0.0, 0.20) * held
		shoulder.y += _pump[i].at * held * clampf(_pace.at, 0.0, 1.0)
		var back := Motion.bend(shoulder, ground.origin, upper, lower, Vector3(side * 0.22, 0.0, 1.0))
		end = end.lerp(ground.origin, held)
		elbow = Motion.bend(shoulder, end, upper, lower, elbow.lerp(back, held) - (shoulder + end) * 0.5)
		end = elbow + (end - elbow).normalized() * lower
		hand = Basis(hand.get_rotation_quaternion().slerp(ground.basis.get_rotation_quaternion(), held))
	var right := _poses[CHEST].basis.x
	_lay(ARM_L + i, FORE_L + i, shoulder, elbow, right)
	_lay(FORE_L + i, PAW_L + i, elbow, end, right)
	_place(PAW_L + i, hand, end)


## Where the four paws are for this frame, as the bear sees them.
func _place_paws(p: Dictionary, lead: Dictionary, drawn: Transform3D, inward: Transform3D, yaw: float, velocity: Vector3, speed: float, gallop: float, upright: float, delta: float) -> Array[Dictionary]:
	var heading := inward.basis * velocity
	var way := heading.normalized() if speed > 0.05 else Vector3.FORWARD
	var strode := _striding
	_striding = upright < 0.45 and (speed > 0.45 or (strode and speed > 0.25))
	var long := 1.15 + 0.34 * speed
	var fury := smoothstep(7.5, 11.5, _pace.at) * (1.0 - upright)
	var duty := minf(lerpf(0.66, 0.36, gallop), 1.25 / long)
	if _striding:
		if not strode:
			_phase = 0.62  # A hind paw goes first.
		_phase = fposmod(_phase + speed * delta / (long * SIZE), 1.0)
	var out: Array[Dictionary] = []
	var homes: Array[Vector3] = []
	var gaps := []
	for i in 4:
		var side := -1.0 if i % 2 == 0 else 1.0
		var home: Vector3
		if i < 2:
			var step: float = lead.legl if i == 0 else lead.legr
			home = Vector3(side * lerpf(0.40, 0.48, upright), 0, lerpf(1.00, 0.34 + side * 0.10, upright) - sin(deg_to_rad(step)) * 0.62)
		else:
			var swing: float = p.lx if i == 2 else p.sx
			var out_by: float = absf(p.lz if i == 2 else p.sz) - 5.0
			home = Vector3(side * (0.56 + sin(deg_to_rad(maxf(out_by, 0.0))) * 0.6), 0, -0.38 - sin(deg_to_rad(clampf(swing, -50.0, 50.0))) * 0.75)
		homes.append(home)
		var gap := drawn * home + velocity * 0.16 - _planted[i]
		gap.y = 0.0
		gaps.append(gap.length() / SIZE)
	for i in 4:
		var side := -1.0 if i % 2 == 0 else 1.0
		var home := homes[i]
		var bent: float = (p.lel if i == 2 else p.el) if i > 1 else 0.0
		var raking := smoothstep(8.0, 22.0, bent) * smoothstep(10.0, 24.0, absf(p.sx - p.lx)) if i > 1 and not _striding and _doing != "hurt" else 0.0
		var pitch := 0.0
		if not _known or (i > 1 and p.stand > 0.36):
			# Just arrived, or a paw off the ground: it comes down wherever the body is by then.
			_planted[i] = _on_ground(drawn * home, drawn)
			_facing[i] = yaw
			_air[i] = -1.0
		elif _striding:
			var offset := lerpf(WALK[i], GALLOP[i], gallop)
			var at := fposmod(_phase + offset, 1.0)
			var stance := duty * long * SIZE / maxf(speed, 0.3)
			var goal := (home + way * long * duty * 0.5).rotated(Vector3.UP, clampf(_turning.at * stance * 0.5, -0.5, 0.5))
			# Caught standing by a sudden start, a paw hops to where it should be by now.
			var due := (home + way * long * (duty * 0.5 - minf(at, duty))).rotated(Vector3.UP, clampf(_turning.at * stance * (0.5 - minf(at / duty, 1.0)), -0.5, 0.5))
			var stray := inward * _planted[i] - due
			if at < duty * 0.75 and _air[i] < 0.0 and Vector2(stray.x, stray.z).length() > 0.45:
				_hop[i] = true
				_air[i] = 0.0
				_from[i] = inward * _planted[i]
			elif at >= duty and _hop[i]:
				_hop[i] = false
				_air[i] = -1.0
			if _hop[i]:
				_air[i] = minf(_air[i] + delta / 0.13, 1.0)
				var u: float = _air[i]
				var spot := _from[i].lerp(due, u * u * (3.0 - 2.0 * u))
				spot.y = 0.0
				_planted[i] = _on_ground(drawn * spot, drawn) + Vector3(0, sin(PI * u) * 0.14 * SIZE, 0)
				_facing[i] = lerp_angle(_facing[i], yaw, 1.0 - exp(-16.0 * delta))
				pitch = -sin(PI * u) * 0.6
				if u >= 1.0:
					_hop[i] = false
					_air[i] = -1.0
			elif at < duty:
				if _air[i] >= 0.0:
					_planted[i] = _on_ground(_planted[i], drawn)
					if fury > 0.3:
						_kick(_planted[i], velocity, true)
					if _voice:
						_voice.step(_planted[i], clampf(speed / 12.0, 0.0, 1.0))
					_air[i] = -1.0
			else:
				var through := (at - duty) / (1.0 - duty)
				if _air[i] < 0.0 or not strode:
					_from[i] = inward * _planted[i]
					_air_from[i] = minf(through, 0.8)
					if fury > 0.3:
						_kick(_planted[i], velocity, false)
					_fling[i] = 0.0
					if i > 1:
						if i == 2:
							_lead = 1 - _lead
						_fling[i] = fury * (1.0 if i - 2 == _lead else 0.35)
				var u: float = clampf((through - _air_from[i]) / (1.0 - _air_from[i]), 0.0, 1.0)
				_air[i] = u
				# Leaves and arrives with the ground, so nothing jerks or scuffs.
				var pull := -way * long * (1.0 - duty) * lerpf(0.55, 0.35, gallop)
				var u2 := u * u
				var u3 := u2 * u
				var spot := _from[i] * (2.0 * u3 - 3.0 * u2 + 1.0) + pull * (u3 - 2.0 * u2 + u) + goal * (3.0 * u2 - 2.0 * u3) + pull * (u3 - u2)
				# Flat out, a forepaw is tucked under the chest, then thrown wide and far ahead.
				var thrown: float = sin(PI * pow(u, 1.9)) * _fling[i]
				spot += Vector3(side * 0.42 - way.x * 0.2, 0, -0.30) * thrown
				spot.y = 0.0
				var floor_at := _on_ground(drawn * spot, drawn)
				_planted[i] = floor_at + Vector3(0, SIZE * pow(sin(PI * pow(u, 0.85)), 1.2) * lerpf(0.15, 0.30, gallop) * (1.0 + (1.7 * fury if i > 1 else 0.15 * fury)), 0)
				_facing[i] = lerp_angle(_facing[i], yaw, 1.0 - exp(-16.0 * delta))
				pitch = -sin(PI * minf(u * 1.35, 1.0)) * lerpf(0.75, 1.15, gallop) + smoothstep(0.7, 1.0, u) * 0.18
		else:
			_hop[i] = false
			if strode and _air[i] >= 0.0:
				_from[i] = _planted[i]
				_air[i] = 0.35
			var mate := i ^ 1
			var across := (i + 2) % 4
			var free: bool = _air[mate] < 0.0 or gaps[i] > 0.5
			if upright < 0.3 and _air[across] >= 0.0 and gaps[i] < 0.5:
				free = false
			if _air[i] < 0.0 and free and gaps[i] > (0.20 if upright < 0.3 else 0.24) and (gaps[i] >= gaps[mate] or _air[mate] >= 0.0):
				_from[i] = _planted[i]
				_air[i] = 0.0
			if _air[i] >= 0.0:
				var time := lerpf(0.42, 0.24, clampf(gaps[i] * 1.2, 0.0, 1.0))
				_air[i] = minf(_air[i] + delta / time, 1.0)
				var u: float = _air[i]
				var goal := _on_ground(drawn * home + velocity * time * (1.0 - u), drawn)
				_planted[i] = _from[i].lerp(goal, u * u * (3.0 - 2.0 * u))
				_planted[i].y += SIZE * sin(PI * u) * lerpf(0.10, 0.22, clampf(gaps[i], 0.0, 1.0))
				_facing[i] = lerp_angle(_facing[i], yaw - side * 0.10, 1.0 - exp(-14.0 * delta))
				pitch = -sin(PI * minf(u * 1.3, 1.0)) * 0.6
				if u >= 1.0:
					_air[i] = -1.0
		var spot := inward * _planted[i]
		var ground := spot.y if _air[i] < 0.0 else clampf((inward * _on_ground(_planted[i], drawn)).y, -0.6, 0.6)
		if _air[i] < 0.0:
			# The heel lifts once the body has gone on ahead.
			pitch = -0.75 * smoothstep(0.24, 0.72, spot.z - (REST[FOOT_L].z if i < 2 else REST[PAW_L].z) * (1.0 if upright < 0.5 or i > 1 else 0.3))
		if raking > 0.0:
			spot = spot.lerp(home + Vector3(0, ground + 0.24 * raking, 0), raking)
			_planted[i] = lerp(_planted[i], _on_ground(drawn * home, drawn), raking)
			pitch = lerpf(pitch, -0.9, raking)
		elif i > 1 and _air[i] < 0.0 and not _striding and (p.lx if i == 2 else p.sx) < -12.0:
			# Scraping back through the dirt.
			spot = Vector3(home.x, ground, home.z)
			_planted[i] = drawn * spot
		out.append({"at": spot, "pitch": pitch, "yaw": wrapf(_facing[i] - yaw, -PI, PI), "ground": ground, "down": _air[i] < 0.0})
	return out


## The same place, on the ground.
func _on_ground(at: Vector3, drawn: Transform3D) -> Vector3:
	var from := Vector3(at.x, drawn.origin.y + 1.35 * SIZE, at.z)  # Clear of a log it climbs over.
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3(0, -2.05 * SIZE, 0), 1))
	return Vector3(at.x, hit.position.y if hit else drawn.origin.y, at.z)
