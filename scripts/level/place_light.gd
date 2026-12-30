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

## The mist that pales things with distance, so far shapes sit back from near ones (mist.gdshader):
## 1 is as designed, 0 is none. The dark heart of the forest swallows it.
var mist := 1.0

var _woods := 0.0  # How much of the forest's light is showing, 0 to 1.
var _cave := 0.0
var _mist := ShaderMaterial.new()
var _gloom := ShaderMaterial.new()
var _sun_energy := 1.0



func _ready() -> void:
	_sun_energy = sun.light_energy
	env = day.duplicate()
	env.sky = day.sky.duplicate()
	env.sky.sky_material = day.sky.sky_material.duplicate()
	env.fog_enabled = false  # The mist does its work.
	camera.environment = env
	_mist.shader = preload("res://shaders/mist.gdshader")
	_over_picture(_mist, -100)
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
	# By place: open country, forest, caves. In the caves, distance fades into the dark instead.
	_mist.set_shader_parameter("color", day.fog_light_color.lerp(Color(0.50, 0.60, 0.55), _woods).lerp(Color(0.13, 0.10, 0.11), _cave))
	_gloom.set_shader_parameter("woods", smoothstep(0.1, 0.5, _woods))
	_mist.set_shader_parameter("clear", lerpf(lerpf(25.0, 14.0, _woods), 14.0, _cave))
	_mist.set_shader_parameter("near_reach", lerpf(lerpf(38.0, 20.0, _woods), 22.0, _cave))
	_mist.set_shader_parameter("near_share", mist * lerpf(lerpf(0.30, 0.36, _woods), 0.31, _cave))
	_mist.set_shader_parameter("far_share", mist * lerpf(lerpf(0.26, 0.24, _woods), 0.21, _cave))
	_mist.set_shader_parameter("far_reach", lerpf(lerpf(420.0, 110.0, _woods), 90.0, _cave))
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
	var m := _gloom
	m.shader = preload("res://shaders/gloom.gdshader")
	m.set_shader_parameter("map", ImageTexture.create_from_image(map))
	m.set_shader_parameter("corner", box.position)
	m.set_shader_parameter("extent", Vector2(size) * CELL)
	var pools := PackedVector4Array()
	for pool: Array in level.pools:
		pools.append(Vector4(pool[0].x, pool[0].z, pool[1], 0))
	pools.resize(12)
	m.set_shader_parameter("pools", pools)
	_over_picture(m, -90)  # After the mist, before eyes and shafts of light, which shine through it.


## Lay something over everything solid the camera sees.
func _over_picture(m: ShaderMaterial, order: int) -> void:
	m.render_priority = order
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
