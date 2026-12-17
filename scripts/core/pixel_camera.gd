extends Camera3D
## Fixed-angle orthographic camera that snaps to the pixel grid,
## so 3D pixel art stays crisp instead of shimmering as it moves.

@export var target: Node3D
@export var pitch_deg := -27.0
@export var yaw_deg := 35.0
@export var distance := 60.0
@export var follow_speed := 6.0

var _focus := Vector3.ZERO


func _ready() -> void:
	# This camera smooths itself every frame, so physics interpolation must leave it alone.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	projection = PROJECTION_ORTHOGONAL
	near = 0.5
	far = 200.0
	if target:
		_focus = target.global_position
	_update()


func _process(delta: float) -> void:
	if target:
		_focus = _focus.lerp(target.get_global_transform_interpolated().origin, 1.0 - exp(-follow_speed * delta))
	_update()


func _update() -> void:
	var b := Basis.from_euler(Vector3(deg_to_rad(pitch_deg), deg_to_rad(yaw_deg), 0.0))
	# Size of one screen pixel in world units.
	var texel := size / get_viewport().get_visible_rect().size.y
	# Snap the focus point to the pixel grid in camera space.
	var local := b.inverse() * _focus
	local.x = snappedf(local.x, texel)
	local.y = snappedf(local.y, texel)
	global_transform = Transform3D(b, b * local + b.z * distance)
