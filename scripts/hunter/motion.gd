extends RefCounted
## The building blocks the hunter's movement is made of: a pose as a list of numbers, curves that
## pass through key poses without ever stopping at them, springs, and limbs that reach for a point.

## What each number of a pose means. Places are in meters from the hunter's own spot on the ground,
## facing -Z. Angles are in radians: pitch is negative leaning forward, yaw and roll positive to the left.
enum {
	HX, HY, HZ, H_PITCH, H_YAW, H_ROLL,        # Hips, from where they rest.
	C_PITCH, C_YAW, C_ROLL,                    # Chest, on top of the hips.
	N_PITCH, N_YAW,                            # Where the head looks, whatever the body does.
	LFX, LFY, LFZ, LF_PITCH, LF_YAW,           # Soles of the feet. Pitch is positive with the toes up.
	RFX, RFY, RFZ, RF_PITCH, RF_YAW,
	GX, GY, GZ, BX, BY, BZ,                    # The grip in the right fist, and which way the blade points.
	LEFT_ON, LHX, LHY, LHZ,                    # How much the left hand holds the hilt, and where it is otherwise.
	COUNT,
}
const FEET := [LFX, RFX]


static func blank() -> PackedFloat32Array:
	var p := PackedFloat32Array()
	p.resize(COUNT)
	return p


## A direction from how far it points up, and how far round to the left, in degrees. Past 90 up is over the back.
static func way(up: float, left: float) -> Vector3:
	return Basis(Vector3.UP, deg_to_rad(left)) * Basis(Vector3.RIGHT, deg_to_rad(up)) * Vector3.FORWARD


static func put(p: PackedFloat32Array, at: int, v: Vector3) -> void:
	p[at] = v.x
	p[at + 1] = v.y
	p[at + 2] = v.z


static func get3(p: PackedFloat32Array, at: int) -> Vector3:
	return Vector3(p[at], p[at + 1], p[at + 2])


## Pulled toward a goal with some give. damping 1 arrives without swinging past; less overshoots a little.
class Spring:
	var at := 0.0
	var speed := 0.0
	var quick: float
	var damping: float

	func _init(hertz: float, damp := 1.0, start := 0.0) -> void:
		quick = TAU * hertz
		damping = damp
		at = start

	func to(goal: float, delta: float) -> float:
		var left := minf(delta, 0.1)
		while left > 0.0:
			var step := minf(left, 1.0 / 120.0)
			speed += ((goal - at) * quick * quick - speed * 2.0 * damping * quick) * step
			at += speed * step
			left -= step
		return at


## A smooth curve through values at given times. It never stops at a key on the way, nor swings past one.
## speed: how fast the value is already changing at the start.
static func curve(times: PackedFloat32Array, values: PackedFloat32Array, t: float, speed := 0.0) -> float:
	var last := times.size() - 1
	if t >= times[last]:
		return values[last]
	var i := 0
	while i < last - 1 and t >= times[i + 1]:
		i += 1
	var span := times[i + 1] - times[i]
	var u := clampf((t - times[i]) / span, 0.0, 1.0)
	var a := speed if i == 0 else _slope(times, values, i)
	var b := 0.0 if i + 1 == last else _slope(times, values, i + 1)
	var u2 := u * u
	var u3 := u2 * u
	return (2.0 * u3 - 3.0 * u2 + 1.0) * values[i] + (u3 - 2.0 * u2 + u) * span * a \
		+ (3.0 * u2 - 2.0 * u3) * values[i + 1] + (u3 - u2) * span * b


static func _slope(times: PackedFloat32Array, values: PackedFloat32Array, i: int) -> float:
	var before := (values[i] - values[i - 1]) / (times[i] - times[i - 1])
	var after := (values[i + 1] - values[i]) / (times[i + 1] - times[i])
	if before * after <= 0.0:
		return 0.0
	return 2.0 * before * after / (before + after)


## Where a limb of two bones bends so that its end reaches a point. pole: the way it bends.
static func bend(from: Vector3, to: Vector3, upper: float, lower: float, pole: Vector3) -> Vector3:
	var gap := to - from
	var far := clampf(gap.length(), absf(upper - lower) + 0.02, upper + lower - 0.0015)
	var along := gap.normalized() if gap.length() > 0.001 else Vector3.DOWN
	var x := (upper * upper - lower * lower + far * far) / (2.0 * far)
	var side := (pole - along * pole.dot(along)).normalized()
	return from + along * x + side * sqrt(maxf(upper * upper - x * x, 0.0))


## Turned so that -Y runs along `down` and X lies as near `right` as it can.
static func hang(down: Vector3, right: Vector3) -> Basis:
	var y := -down.normalized()
	var x := (right - y * right.dot(y)).normalized()
	return Basis(x, y, x.cross(y))
