extends Node3D
## An item lying on the ground, waiting to be picked up, with a shaft of light to find it by.

const Items = preload("res://scripts/items/items.gd")
const GLOW := Color(1.0, 0.86, 0.5)

static var _shaft: ImageTexture

var id := ""
var _light: MeshInstance3D
var _t := randf() * TAU


func _ready() -> void:
	add_to_group("pickups")
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var look := Items.model(id)
	look.rotation = Vector3(PI * 0.5, 0, 0)  # Flat on the ground, pointing away.
	look.position = Vector3(0, 0.05, 0.45 if Items.ITEMS[id].type == "Sword" else 0.0)
	add_child(look)
	var shaft := QuadMesh.new()
	shaft.size = Vector2(0.7, 1.5)
	_light = MeshInstance3D.new()
	_light.mesh = shaft
	_light.position.y = 0.75
	_light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	m.albedo_texture = _stepped_shaft()
	_light.material_override = m
	add_child(_light)


## Brightest low in the middle, stepping down to nothing on every side.
static func _stepped_shaft() -> ImageTexture:
	if _shaft == null:
		var im := Image.create(32, 64, false, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 32:
				var side := 1.0 - absf((x + 0.5) / 16.0 - 1.0)
				var up := 1.0 - (y + 0.5) / 64.0
				var bright := 0.75 * side * side * (1.0 - up)
				im.set_pixel(x, y, Color(GLOW, 0.42 if bright > 0.36 else (0.18 if bright > 0.10 else 0.0)))
		_shaft = ImageTexture.create_from_image(im)
	return _shaft


func _process(delta: float) -> void:
	_t += delta
	_light.material_override.albedo_color.a = 0.55 + 0.25 * sin(_t * 2.2)
