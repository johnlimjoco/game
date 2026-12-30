extends RefCounted
## How the hunter's feet meet the ground, and what the rest of the body makes of it. On the move the
## feet follow a stride whose standing foot keeps exactly to the ground; standing, or swinging a
## weapon, each foot stays where it was put until the body has moved on, and then takes a step.

const Motion = preload("res://scripts/hunter/motion.gd")
const Spring := Motion.Spring

const RUN := 6.5  # m/s at which the stride is a full run.
const TOE := 0.11  # The ball of the foot ahead of the ankle, and the heel behind it.
const HEEL := 0.05

## Set by whoever owns this: where the feet want to stand, as [across, along (forward is negative), turned out].
var stand_left := Vector3(-0.12, -0.14, 0.12)
var stand_right := Vector3(0.13, 0.10, -0.45)
var step_time := 0.27
## Never stride, only step. For swings, which move the body by themselves.
var step_only := false

var striding := false
var phase := 0.0
var amount := 0.0  # 0 standing or walking slowly, 1 at a full run.
var pace := 0.0    # The same for a walk.
var changed := false  # Started or stopped striding this frame.
var contact := [1.0, 1.0]  # How firmly each foot is on the ground.

var _planted: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]  # In the world.
var _facing := [0.0, 0.0]
var _step := [-1.0, -1.0]  # How far through a step each foot is, or -1.
var _from: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _from_facing := [0.0, 0.0]
var _length := [0.27, 0.27]
var _lift := [0.0, 0.0]
var _ground := [0.0, 0.0]
var _known := false
var _t := 0.0

var _was_velocity := Vector3.ZERO
var _was_yaw := 0.0
var _was_at := Vector3.ZERO
var _speed := Spring.new(3.2)
var _push := Spring.new(1.9, 0.62)   # Leaning into speeding up and back from stopping,
var _bank := Spring.new(1.9, 0.70)   # and into turns. Both swing past a little and settle.
var _turning := Spring.new(3.0)
var _sink := Spring.new(2.6, 0.55)   # Knees giving under a landing or a stop.
var _low := Spring.new(5.0)          # The lower foot, on uneven ground.
var _shift := Spring.new(0.9, 0.9)


## Forget where the feet were, after being put somewhere else.
func reset() -> void:
	_known = false


## Come down with this much speed.
func land(speed: float) -> void:
	_sink.speed -= clampf(speed, 0.0, 14.0) * 0.26


## Fill in the feet, hips, chest and head of `p` for a frame. `drawn`: the hunter as drawn, on the
## ground. ground: a Callable giving the height of the ground at a place in the world.
func update(p: PackedFloat32Array, was: PackedFloat32Array, drawn: Transform3D, velocity: Vector3, ground: Callable, delta: float) -> void:
	_t += delta
	var yaw := drawn.basis.get_euler().y
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	var inward := drawn.basis.inverse()
	_known = _known and drawn.origin.distance_to(_was_at) < 1.2  # Not after being put somewhere else.
	_was_at = drawn.origin
	if not _known:
		_was_velocity = flat
		_was_yaw = yaw
	var push := (inward * (flat - _was_velocity) / maxf(delta, 0.001)).limit_length(45.0)
	_was_velocity = flat
	var turn := wrapf(yaw - _was_yaw, -PI, PI) / maxf(delta, 0.001)
	_was_yaw = yaw
	_turning.to(clampf(turn, -9.0, 9.0), delta)
	_push.to(clampf(push.z, -40.0, 40.0), delta)
	var speed := flat.length()
	_speed.to(speed, delta)
	# Going round a bend pulls outward, so the body leans in.
	_bank.to(clampf(_turning.at * speed, -40.0, 40.0), delta)
	_sink.to(0.0, delta)
	amount = clampf((_speed.at - 2.2) / (RUN - 2.2), 0.0, 1.0)
	pace = clampf(_speed.at / 2.4, 0.0, 1.0)

	var strode := striding
	striding = not step_only and (speed > 0.9 or (strode and speed > 0.55))
	changed = strode != striding
	if not _known:
		_plant_all(drawn, yaw, ground)
	elif changed and striding:
		_set_off(drawn, inward * flat)
	elif changed:
		_come_to_rest(was, drawn, yaw)
	if striding:
		_stride(p, drawn, inward * flat, speed, ground, delta)
	else:
		_stand(p, drawn, yaw, flat, ground, delta)
	_known = true
	_carry(p, delta)


## The body over the feet.
func _carry(p: PackedFloat32Array, delta: float) -> void:
	var w := pace if striding else 0.0
	var beat := TAU * (phase - _duty() * 0.5)  # 0 with the left foot under the body.
	# Walking vaults over each leg; running sinks onto it and springs off.
	var bounce := cos(beat * 2.0) * lerpf(0.016, -0.040, smoothstep(0.1, 0.7, amount)) * w
	var rest := 1.0 - w
	var breath := sin(_t * 1.75)
	# Weight drifts from foot to foot, never quite the same way twice.
	_shift.to((sin(_t * 0.47) + sin(_t * 0.83 + 1.3) * 0.6) * 0.55, delta)
	var stopping := clampf(_push.at / 40.0, -1.0, 1.0)  # Positive when slowing down.
	p[Motion.HX] = -cos(beat) * lerpf(0.030, 0.014, amount) * w + _shift.at * 0.030 * rest
	p[Motion.HY] = bounce - 0.045 * amount * w - 0.02 * w + _sink.at + breath * 0.005 * rest - absf(stopping) * 0.05
	p[Motion.HZ] = -0.03 * amount * w + stopping * 0.05
	p[Motion.H_PITCH] = -0.05 * w - 0.17 * amount * w + stopping * 0.30 + _sink.at * 0.5
	p[Motion.H_ROLL] = clampf(_bank.at * 0.0075, -0.24, 0.24) - cos(beat) * 0.040 * w + _shift.at * 0.018 * rest
	# The hips swing with the leg going forward, and the shoulders the other way.
	var swing := sin(beat) * w
	p[Motion.H_YAW] = swing * lerpf(0.10, 0.17, amount)
	p[Motion.C_YAW] = -swing * lerpf(0.20, 0.40, amount) + _turning.at * 0.018
	p[Motion.C_PITCH] = -0.10 * amount * w - bounce * 1.1 + breath * 0.014 * rest + stopping * 0.16 + _sink.at * 0.9
	p[Motion.C_ROLL] = -p[Motion.H_ROLL] * 0.45
	# Eyes stay level and look into a turn before the body gets there.
	p[Motion.N_PITCH] = -0.05 * amount * w + sin(_t * 0.61) * 0.02 * rest
	p[Motion.N_YAW] = clampf(_turning.at * 0.075, -0.55, 0.55)
	var low := minf(_ground[0], _ground[1])
	p[Motion.HY] += _low.to(lerpf(low, (_ground[0] + _ground[1]) * 0.5, w * 0.7), delta)


## Share of a stride each foot spends on the ground.
func _duty() -> float:
	return lerpf(0.60, 0.27, amount)


## Meters covered by a full stride: both feet.
func _stride_length(speed: float) -> float:
	return 0.95 + 0.33 * speed


func _stride(p: PackedFloat32Array, drawn: Transform3D, heading: Vector3, speed: float, ground: Callable, delta: float) -> void:
	var long := _stride_length(speed)
	phase = fposmod(phase + speed * delta / long, 1.0)
	var duty := _duty()
	var along := heading.normalized()
	var ahead := long * duty * lerpf(0.50, 0.40, amount)
	var behind := long * duty - ahead
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var at := fposmod(phase + 0.5 * i, 1.0)
		var reach: float
		var up := 0.0
		var pitch := 0.0
		if at < duty:
			# On the ground, which slides past at exactly the hunter's speed.
			var u := at / duty
			reach = lerpf(ahead, -behind, u)
			pitch = lerpf(0.30, 0.0, smoothstep(0.0, 0.22, u)) * lerpf(1.0, 0.3, amount) - smoothstep(0.55, 1.0, u) * lerpf(0.55, 0.85, amount)
			contact[i] = 1.0
		else:
			var u := (at - duty) / (1.0 - duty)
			# Leaves and arrives at the speed of the ground, as far as a leg can.
			var pull := -long * (1.0 - duty) * lerpf(0.55, 0.30, amount)
			var u2 := u * u
			var u3 := u2 * u
			reach = (2.0 * u3 - 3.0 * u2 + 1.0) * -behind + (u3 - 2.0 * u2 + u) * pull + (3.0 * u2 - 2.0 * u3) * ahead + (u3 - u2) * pull
			# The heel kicks up behind, then the knee brings it through.
			up = pow(sin(PI * pow(u, 0.78)), 1.25) * lerpf(0.075, 0.34, amount) * lerpf(0.6, 1.0, pace)
			pitch = lerpf(-lerpf(0.55, 0.85, amount), lerpf(0.30, 0.09, amount), smoothstep(0.25, 0.95, u)) - sin(PI * minf(u * 1.6, 1.0)) * 0.55 * amount
			contact[i] = 0.0
		var foot := Vector3(side * lerpf(0.090, 0.060, amount), up, 0.0) + along * reach
		_ground[i] = lerpf(_ground[i], _height(ground, drawn, foot), 1.0 - exp(-22.0 * delta))
		foot.y += _ground[i]
		_write(p, i, foot, pitch, side * -0.06)


func _stand(p: PackedFloat32Array, drawn: Transform3D, yaw: float, flat: Vector3, ground: Callable, delta: float) -> void:
	var stands := [stand_left, stand_right]
	var off := [0.0, 0.0]
	var want: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	for i in 2:
		var left: float = step_time * (1.0 - maxf(_step[i], 0.0))
		want[i] = drawn * Vector3(stands[i].x, 0.0, stands[i].y) + flat * left * 0.8
		var gap: Vector3 = want[i] - _planted[i]
		gap.y = 0.0
		off[i] = gap.length() + absf(wrapf(yaw + stands[i].z - _facing[i], -PI, PI)) * 0.16
	for i in 2:
		var other := 1 - i
		# One foot at a time, whichever is further out of place, unless it's urgent.
		if _step[i] < 0.0 and off[i] > 0.11 and (_step[other] < 0.0 and off[i] >= off[other] or _step[other] > (0.9 if step_only else 0.6) or off[i] > (1.1 if step_only else 0.75)):
			_step[i] = 0.0
			_from[i] = _planted[i]
			_from_facing[i] = _facing[i]
			_length[i] = step_time * lerpf(1.15, 0.80, clampf(off[i], 0.0, 1.0))
			_lift[i] = 0.045 + 0.10 * clampf(off[i], 0.0, 1.0)
	for i in 2:
		var pitch := 0.0
		contact[i] = 1.0
		if _step[i] >= 0.0:
			_step[i] = minf(_step[i] + delta / _length[i], 1.0)
			var u: float = _step[i]
			var eased := u * u * (3.0 - 2.0 * u)
			var goal := want[i]
			goal.y = ground.call(goal)
			_planted[i] = _from[i].lerp(goal, eased)
			_planted[i].y += sin(PI * u) * _lift[i]
			_facing[i] = lerp_angle(_from_facing[i], yaw + stands[i].z, eased)
			pitch = (-0.55 * sin(PI * minf(u * 1.8, 1.0)) + 0.22 * sin(PI * clampf(u * 1.8 - 0.8, 0.0, 1.0))) * clampf(off[i] * 2.0 + 0.4, 0.0, 1.0)
			contact[i] = 0.4
			if u >= 1.0:
				_step[i] = -1.0
		var foot := drawn.affine_inverse() * _planted[i]
		if _step[i] < 0.0:
			_ground[i] = clampf(foot.y, -0.4, 0.4)
			# The heel comes up when the body has gone on ahead of the foot.
			pitch = -0.6 * smoothstep(0.30, 0.62, foot.z)
		_write(p, i, foot, pitch, wrapf(_facing[i] - yaw, -PI, PI))


func _write(p: PackedFloat32Array, i: int, foot: Vector3, pitch: float, yaw: float) -> void:
	var k: int = Motion.FEET[i]
	Motion.put(p, k, foot)
	p[k + 3] = pitch
	p[k + 4] = yaw


func _height(ground: Callable, drawn: Transform3D, foot: Vector3) -> float:
	var at := drawn * Vector3(foot.x, 0.0, foot.z)
	return clampf(ground.call(at) - drawn.origin.y, -0.4, 0.4)


func _plant_all(drawn: Transform3D, yaw: float, ground: Callable) -> void:
	var stands := [stand_left, stand_right]
	for i in 2:
		_planted[i] = drawn * Vector3(stands[i].x, 0.0, stands[i].y)
		_planted[i].y = ground.call(_planted[i])
		_facing[i] = yaw + stands[i].z
		_step[i] = -1.0


## Start striding with whichever foot is further back.
func _set_off(drawn: Transform3D, heading: Vector3) -> void:
	var way := heading.normalized()
	var inward := drawn.affine_inverse()
	var back := 0 if (inward * _planted[0]).dot(way) < (inward * _planted[1]).dot(way) else 1
	phase = fposmod(_duty() - 0.5 * back, 1.0)


## Put each foot down from wherever the stride left it.
func _come_to_rest(was: PackedFloat32Array, drawn: Transform3D, yaw: float) -> void:
	for i in 2:
		var k: int = Motion.FEET[i]
		_planted[i] = drawn * Motion.get3(was, k)
		_facing[i] = yaw + was[k + 4]
		_step[i] = -1.0
		if was[k + 1] - _ground[i] > 0.02:
			_step[i] = 0.0
			_from[i] = _planted[i]
			_from_facing[i] = _facing[i]
			_length[i] = step_time * 0.8
			_lift[i] = 0.0
