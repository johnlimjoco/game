extends Node
## Light for where the camera is: open daylight, the green gloom of the old forest, or the
## lamplit caves. Changes little by little over the ground, and takes a few seconds to catch
## up as well, like eyes adjusting.

const Level = preload("res://scripts/level/highland_level.gd")

var level: Level
var camera: Camera3D
var sun: DirectionalLight3D
var day: Environment
## The environment the camera uses, blended from the others.
var env: Environment

var _woods := 0.0  # How much of the forest's light is showing, 0 to 1.
var _cave := 0.0




func _ready() -> void:
	env = day.duplicate()
	env.sky = day.sky.duplicate()
	env.sky.sky_material = day.sky.sky_material.duplicate()
	camera.environment = env
	update(-1.0)


func _process(delta: float) -> void:
	update(delta)


## A negative delta skips the easing, for jumps from place to place.
func update(delta := -1.0) -> void:
	var p := camera.global_position
	var above := p.y - level.height_at(p.x, p.z)
	var woods := level.forest_depth(p.x, p.z) * smoothstep(48.0, 18.0, above)
	# The caves darken over the first stretch in from each opening.
	var inside := level.in_cave(p)
	var door := 1e9
	for mouth: Vector3 in [level.cave_mouth, level.cave_exit, level.crack]:
		door = minf(door, mouth.distance_to(p))
	var cave := smoothstep(2.0, 30.0, door) if inside else 0.0
	_woods = woods if delta < 0.0 else lerpf(_woods, woods, 1.0 - exp(-delta * 0.7))
	_cave = cave if delta < 0.0 else lerpf(_cave, cave, 1.0 - exp(-delta * 1.4))
	# No daylight reaches this far in, so don't spend time on its shadows.
	sun.visible = not (inside and door > 60.0)
	sun.directional_shadow_max_distance = lerpf(420.0, 160.0, maxf(_woods, _cave))
	env.fog_light_color = day.fog_light_color.lerp(Color(0.29, 0.43, 0.33), _woods).lerp(Color(0.10, 0.07, 0.07), _cave)
	env.fog_depth_begin = lerpf(lerpf(day.fog_depth_begin, 9.0, _woods), 10.0, _cave)
	# Blend how thick the haze is, not how far it reaches: that keeps each step looking even.
	env.fog_depth_end = 1.0 / lerpf(lerpf(1.0 / day.fog_depth_end, 1.0 / 330.0, _woods * _woods), 1.0 / 160.0, _cave * _cave)
	env.fog_depth_curve = lerpf(lerpf(day.fog_depth_curve, 0.62, _woods), 1.5, _cave)
	env.ambient_light_color = day.ambient_light_color.lerp(Color(0.56, 0.72, 0.54), _woods).lerp(Color(0.52, 0.50, 0.66), _cave)
	# Ahead of the haze, so the first shade isn't a dark patch.
	env.ambient_light_energy = lerpf(day.ambient_light_energy * lerpf(1.0, 1.75, sqrt(_woods)), 0.75, _cave)
