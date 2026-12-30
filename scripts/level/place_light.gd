extends Node
## Light for where the camera is: open daylight, the green gloom of the old forest, or the
## lamplit caves. Changes little by little over the ground, and takes a few seconds to catch
## up as well, like eyes adjusting.
## The dark heart of the forest is different: that darkness stays where it is (gloom.gdshader),
## so it shows from outside.

const Level = preload("res://scripts/level/highland_level.gd")

var level: Level
var camera: Camera3D
var sun: DirectionalLight3D
var day: Environment
## The environment the camera uses, blended from the others.
var env: Environment

## A thin mist that pales things little by little with distance, so far shapes sit back from near ones.
## 0 is none. The dark heart of the forest swallows it.
var mist := 1.0

var _woods := 0.0  # How much of the forest's light is showing, 0 to 1.
var _cave := 0.0
var _sun_energy := 1.0



func _ready() -> void:
	_sun_energy = sun.light_energy
	env = day.duplicate()
	env.sky = day.sky.duplicate()
	env.sky.sky_material = day.sky.sky_material.duplicate()
	camera.environment = env
	_add_gloom()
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
	env.fog_light_color = day.fog_light_color.lerp(Color(0.29, 0.43, 0.33).lerp(Color(0.50, 0.60, 0.55), mist), _woods).lerp(Color(0.10, 0.07, 0.07), _cave)
	env.fog_depth_begin = lerpf(lerpf(day.fog_depth_begin, 9.0, _woods), 10.0, _cave)
	# Blend how thick the haze is, not how far it reaches: that keeps each step looking even.
	env.fog_depth_end = 1.0 / lerpf(lerpf(1.0 / day.fog_depth_end, 1.0 / lerpf(330.0, 215.0, mist), _woods * _woods), 1.0 / 160.0, _cave * _cave)
	env.fog_depth_curve = lerpf(lerpf(day.fog_depth_curve * lerpf(1.0, 0.72, mist), 0.62, _woods), 1.5, _cave)
	env.ambient_light_color = day.ambient_light_color.lerp(Color(0.56, 0.72, 0.54), _woods).lerp(Color(0.52, 0.50, 0.66), _cave)
	# Ahead of the haze, so the first shade isn't a dark patch.
	env.ambient_light_energy = lerpf(day.ambient_light_energy * lerpf(1.0, 1.75, sqrt(_woods)), 0.75, _cave)
	sun.light_energy = _sun_energy


## A pass over the camera's picture that darkens what lies in the heart of the forest.
func _add_gloom() -> void:
	const MARGIN := 230.0
	const CELL := 4.0
	if level.pools.is_empty():
		return
	var box := Rect2(level.DARK_HEART[0], Vector2.ZERO)
	for q: Vector2 in level.DARK_HEART:
		box = box.expand(q)
	box = box.grow(MARGIN)
	var size := Vector2i((box.size / CELL).ceil())
	var map := Image.create(size.x, size.y, false, Image.FORMAT_RGF)
	for y in size.y:
		for x in size.x:
			var at := box.position + (Vector2(x, y) + Vector2(0.5, 0.5)) * CELL
			var ground := level.height_at(at.x, at.y)
			map.set_pixel(x, y, Color(level.darkness_at(at.x, at.y), ground, 0))
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/gloom.gdshader")
	m.set_shader_parameter("map", ImageTexture.create_from_image(map))
	m.set_shader_parameter("corner", box.position)
	m.set_shader_parameter("extent", Vector2(size) * CELL)
	var pools := PackedVector4Array()
	for pool: Array in level.pools:
		pools.append(Vector4(pool[0].x, pool[0].z, pool[1], 0))
	pools.resize(12)
	m.set_shader_parameter("pools", pools)
	m.render_priority = -90  # After the ink, before eyes and shafts of light, which shine through it.
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	var it := MeshInstance3D.new()
	it.mesh = quad
	it.material_override = m
	it.extra_cull_margin = 16384.0
	it.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	it.position = Vector3(0, 0, -1)
	it.layers = camera.cull_mask & (7 << 17)  # Only for this camera, like its outlines.
	camera.add_child(it)
