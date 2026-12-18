extends Camera3D
## Over-the-shoulder camera behind the hunter, like an action-game chase cam.
## The mouse is captured, so moving it (or the right stick) always orbits around the hunter,
## who stays centered on screen.

@export var target: Node3D
## The hunter swings where this camera faces (the fixed overhead one can't be aimed).
@export var aims_attacks := true
@export var distance := 6.0
@export var pivot_height := 0.8  # Mid-body, so the hunter sits at screen center.
@export var shoulder_offset := 0.0
## Looking down at the hunter, so the ground around their feet stays in view.
@export var pitch_deg := -18.0
## Horizontal follow is tight, so the hunter stays put on screen and the ground
## moves under them; vertical follow is softer, smoothing steps and jumps.
@export var follow_speed := 25.0
@export var vertical_follow_speed := 7.0
@export var mouse_sensitivity := 0.15

var yaw := 0.0
var pitch := 0.0
var _pivot := Vector3.ZERO


func _ready() -> void:
	# This camera smooths itself every frame, so physics interpolation must leave it alone.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	projection = PROJECTION_PERSPECTIVE
	fov = 55.0
	near = 0.1
	far = 400.0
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
	_update()


func _update() -> void:
	var b := Basis.from_euler(Vector3(pitch, yaw, 0.0))
	var pivot := _pivot + Vector3(0, pivot_height, 0)
	global_transform = Transform3D(b, pivot + b.z * distance + b.x * shoulder_offset)
