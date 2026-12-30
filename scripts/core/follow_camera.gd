extends Camera3D
## Over-the-shoulder camera behind the hunter, like an action-game chase cam.
## The mouse is captured, so moving it (or the right stick) always orbits around the hunter,
## who stays centered side to side and low on the screen. Framed like Monster Hunter: close behind,
## the hunter filling well over a third of the screen, feet near the bottom and head near the middle.

@export var target: Node3D
## The hunter swings where this camera faces (the fixed overhead one can't be aimed).
@export var aims_attacks := true
@export var distance := 4.0
@export var pivot_height := 0.8  # Mid-body.
## How far up the screen the hunter sits: 0 is the bottom edge, 1 the top.
@export var screen_height := 0.28
@export var shoulder_offset := 0.0
## Tilted gently down.
@export var pitch_deg := -8.0
## Horizontal follow is tight, so the hunter stays put on screen and the ground
## moves under them; vertical follow is softer, smoothing steps and jumps.
@export var follow_speed := 25.0
@export var vertical_follow_speed := 7.0
@export var mouse_sensitivity := 0.15
## Pull in rather than go through walls, ground and big trunks (physics layer 4).
@export var collides := false
const BLOCKERS := 8
const CLEARANCE := 0.3

var yaw := 0.0
var pitch := 0.0
var _pivot := Vector3.ZERO
var _reach := 1.0  # Share of the full distance there is room for.
var _lift := 0.0  # Extra downward tilt, to see over a hillside right behind the hunter.
var _ball := SphereShape3D.new()
var _shake := 0.0
var _t := 0.0


func _ready() -> void:
	# This camera smooths itself every frame, so physics interpolation must leave it alone.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_to_group("view")
	projection = PROJECTION_PERSPECTIVE
	fov = 55.0
	near = 0.1
	if far < 400.0 or not collides:
		far = 400.0
	_ball.radius = CLEARANCE
	pitch = deg_to_rad(pitch_deg)
	if target:
		yaw = target.global_rotation.y
		_pivot = target.global_position
	_update()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= deg_to_rad(event.relative.x * mouse_sensitivity)
		pitch = clampf(pitch - deg_to_rad(event.relative.y * mouse_sensitivity), deg_to_rad(-60.0), deg_to_rad(20.0))


func _process(delta: float) -> void:
	_t += delta
	_shake = maxf(_shake - delta * 2.6, 0.0)
	# Gamepad right stick orbits too.
	var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if stick.length() > 0.2:
		yaw -= stick.x * 2.5 * delta
		pitch = clampf(pitch - stick.y * 1.8 * delta, deg_to_rad(-60.0), deg_to_rad(20.0))
	if target:
		# Interpolated transform keeps the camera smooth between physics ticks.
		var goal := target.get_global_transform_interpolated().origin
		var h := Vector2(_pivot.x, _pivot.z).lerp(Vector2(goal.x, goal.z), 1.0 - exp(-follow_speed * delta))
		_pivot = Vector3(h.x, lerpf(_pivot.y, goal.y, 1.0 - exp(-vertical_follow_speed * delta)), h.y)
	_make_room(delta)
	_update()


## Jump straight to the target, after it has been moved.
func snap() -> void:
	_pivot = target.global_position
	_make_room(-1.0)
	_update()


## With a slope close behind, swings up over it. Otherwise closes in at once when something is
## in the way, and eases back out afterward.
func _make_room(delta: float) -> void:
	if not collides:
		return
	# Only while looking down at the hunter: looking up at the mountain stays possible.
	var most := deg_to_rad(40.0) * smoothstep(0.0, deg_to_rad(-8.0), pitch)
	var want := 0.0
	var best := -1.0
	for k in 5:
		var room := _room_at(pitch - most * k / 4.0)
		if room > best + 0.05:
			best = room
			want = most * k / 4.0
		if room > 0.8 or most == 0.0:
			break
	_lift = want if delta < 0.0 else lerpf(_lift, want, 1.0 - exp(-6.0 * delta))
	var clear := _room_at(pitch - _lift)
	_reach = clear if clear < _reach or delta < 0.0 else lerpf(_reach, clear, 1.0 - exp(-5.0 * delta))


## Share of the full distance the camera can back away at this pitch before touching something.
func _room_at(tilt: float) -> float:
	var b := Basis.from_euler(Vector3(maxf(tilt, deg_to_rad(-75.0)), yaw, 0.0))
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _ball
	query.collision_mask = BLOCKERS
	query.transform = Transform3D(Basis.IDENTITY, _pivot + Vector3(0, pivot_height, 0))
	query.motion = _arm(b) * distance
	return get_world_3d().direct_space_state.cast_motion(query)[0]


## From the hunter to the camera, per meter of distance: back, and up just enough to put the
## hunter lower on the screen without changing where the camera looks.
func _arm(b: Basis) -> Vector3:
	return b.z + b.y * (1.0 - 2.0 * screen_height) * tan(deg_to_rad(fov * 0.5))


## Jolt the view, for heavy blows landing nearby. Weaker with distance.
func shake(amount: float, at: Vector3) -> void:
	_shake = maxf(_shake, amount * (1.0 - smoothstep(4.0, 18.0, at.distance_to(_pivot))))


func _update() -> void:
	var b := Basis.from_euler(Vector3(maxf(pitch - _lift, deg_to_rad(-75.0)), yaw, 0.0))
	var pivot := _pivot + Vector3(0, pivot_height, 0)
	global_transform = Transform3D(b, pivot + _arm(b) * distance * _reach + b.x * shoulder_offset
		+ (b.x * sin(_t * 71.0) + b.y * sin(_t * 93.0)) * _shake * 0.22)
