extends RefCounted
## Helpers for building code-generated art with painted materials.

## Multiplies the segment count of every round shape: higher is smoother and less blocky.
const SMOOTHNESS := 2

static var _cache := {}
static var _brush: NoiseTexture2D


## Soft noise that the shaders stretch into brush strokes.
static func brush() -> NoiseTexture2D:
	if _brush == null:
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = 0.03
		n.fractal_octaves = 4
		_brush = NoiseTexture2D.new()
		_brush.width = 256
		_brush.height = 256
		_brush.seamless = true
		_brush.generate_mipmaps = true
		_brush.noise = n
	return _brush


static func _painted(color: Color, shader := "scenery") -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % shader)
	m.set_shader_parameter("tone", color)
	m.set_shader_parameter("strokes", brush())
	m.set_shader_parameter("strength", 0.98)
	m.set_shader_parameter("sun_color", 1.0)
	m.set_shader_parameter("glare", 0.32)
	m.set_shader_parameter("gloom", 0.10)
	return m


## Shared painted material for a color.
static func mat(color: Color) -> ShaderMaterial:
	var key := "m%s" % color
	if not _cache.has(key):
		_cache[key] = _painted(color)
	return _cache[key]


## Double-sided version, for thin surfaces like wing membranes.
static func mat_double(color: Color) -> ShaderMaterial:
	var m := _painted(color, "scenery_thin")
	m.set_shader_parameter("still", false)
	return m


## Material that takes its color from the mesh's vertex colors (terrain).
static func mat_vertex_color() -> ShaderMaterial:
	return _painted(Color.WHITE)


## For the land, whose vertex colors say what covers it. `colors`: gold, green, woods, rock, snow, dirt.
static func mat_ground(colors: Dictionary) -> ShaderMaterial:
	var m := _painted(Color.WHITE, "scenery_ground")
	for key: String in colors:
		m.set_shader_parameter(key, colors[key])
	return m


static func glow(color: Color, energy: float) -> StandardMaterial3D:
	var key := "g%s%s" % [color, energy]
	if not _cache.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = color
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = energy
		_cache[key] = m
	return _cache[key]


static func shade(color: Color, amount: float) -> Color:
	return Color(color.r * amount, color.g * amount, color.b * amount, 1.0)


## One of a few clearly different shades, for things like planks and stones that vary by chance.
static func step_shade(color: Color, amount: float) -> Color:
	return shade(color, snappedf(amount, 0.2))


static func box(parent: Node, size: Vector3, pos: Vector3, color: Color, rot_deg := Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _add(parent, mesh, pos, color, rot_deg)


## A rounded stand-in for a box: an ellipsoid filling roughly the same space.
## Used for characters and creatures, where hard boxes look too blocky.
static func soft(parent: Node, size: Vector3, pos: Vector3, color: Color, rot_deg := Vector3.ZERO) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 8 * SMOOTHNESS
	mesh.rings = 4 * SMOOTHNESS
	var mi := _add(parent, mesh, pos, color, rot_deg)
	mi.scale = size * 1.12
	return mi


static func cylinder(parent: Node, bottom: float, top: float, height: float, pos: Vector3, color: Color, segments := 8, rot_deg := Vector3.ZERO) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = bottom
	mesh.top_radius = top
	mesh.height = height
	mesh.radial_segments = maxi(segments * SMOOTHNESS, 10)
	mesh.rings = 0
	return _add(parent, mesh, pos, color, rot_deg)


static func sphere(parent: Node, radius: float, pos: Vector3, color: Color, scale := Vector3.ONE, segments := 8) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = maxi(segments * SMOOTHNESS, 12)
	mesh.rings = maxi(segments * SMOOTHNESS / 2, 6)
	var mi := _add(parent, mesh, pos, color, Vector3.ZERO)
	mi.scale = scale
	return mi


## A capsule (rounded at both ends) running from a to b, for limbs.
static func capsule(parent: Node, a: Vector3, b: Vector3, radius: float, color: Color) -> MeshInstance3D:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = (b - a).length() + radius * 2.0
	mesh.radial_segments = 8 * SMOOTHNESS
	mesh.rings = 2 * SMOOTHNESS
	var mi := _add(parent, mesh, Vector3.ZERO, color, Vector3.ZERO)
	place_between(mi, a, b)
	# place_between stretches along the axis; capsules keep their true size.
	mi.basis = mi.basis.orthonormalized()
	return mi


## Orient a unit-height mesh (like a height-1 cylinder) so it spans a -> b.
static func place_between(node: Node3D, a: Vector3, b: Vector3) -> void:
	var d := b - a
	var length := d.length()
	if length < 0.0001:
		return
	var y := d / length
	var x := y.cross(Vector3.FORWARD)
	if x.length() < 0.01:
		x = y.cross(Vector3.RIGHT)
	x = x.normalized()
	var z := x.cross(y)
	node.transform = Transform3D(Basis(x, y * length, z), (a + b) * 0.5)


static func _add(parent: Node, mesh: Mesh, pos: Vector3, color: Color, rot_deg: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(color)
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


## Merge every mesh under `node` into a single mesh with vertex colors, so a character
## made of many small parts costs one draw call per moving joint. Nodes tagged with the
## "joint" meta (and everything below them) are left alone, so they can still move.
static func bake(node: Node3D) -> MeshInstance3D:
	var parts: Array[MeshInstance3D] = []
	_collect_parts(node, parts)
	if parts.is_empty():
		return null
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for part in parts:
		var xf := part.transform
		var up := part.get_parent() as Node3D
		while up != node:
			xf = up.transform * xf
			up = up.get_parent() as Node3D
		var normal_basis := xf.basis.inverse().transposed()
		# Vertex colors are read as linear, material colors as sRGB.
		var color: Color = (part.material_override.get_shader_parameter("tone") if part.material_override is ShaderMaterial else part.material_override.albedo_color).srgb_to_linear()
		var first := verts.size()
		var arrays := part.mesh.surface_get_arrays(0)
		for v in arrays[Mesh.ARRAY_VERTEX]:
			verts.append(xf * v)
			colors.append(color)
		for n in arrays[Mesh.ARRAY_NORMAL]:
			normals.append((normal_basis * n).normalized())
		for i in arrays[Mesh.ARRAY_INDEX]:
			indices.append(first + i)
	for part in parts:
		part.free()
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = verts
	out[Mesh.ARRAY_NORMAL] = normals
	out[Mesh.ARRAY_COLOR] = colors
	out[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	if not _cache.has("vertex_color"):
		_cache["vertex_color"] = mat_vertex_color()
		_cache["vertex_color"].set_shader_parameter("still", false)
	mi.material_override = _cache["vertex_color"]
	node.add_child(mi)
	return mi


static func _collect_parts(node: Node, parts: Array[MeshInstance3D]) -> void:
	for child in node.get_children():
		if child.has_meta("joint"):
			continue
		if child is MeshInstance3D:
			parts.append(child)
		_collect_parts(child, parts)


## Tint every mesh under a node (hit flashes); pass a transparent color to clear it.
static func tint(node: Node, color: Color) -> void:
	var overlay: StandardMaterial3D = null
	if color.a > 0.0:
		overlay = StandardMaterial3D.new()
		overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		overlay.albedo_color = color
	for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if mi.has_method("tint"):
			mi.tint(color)
		else:
			mi.material_overlay = overlay


## A burst of little balls that fly apart and shrink away: hit sparks and death smoke.
static func puff(parent: Node, at: Vector3, color: Color, count: int, size: float, spread: float) -> void:
	for i in count:
		var angle := TAU * i / count + randf() * 0.6
		var ball := sphere(parent, size * randf_range(0.6, 1.1), at, color, Vector3.ONE, 6)
		ball.top_level = true
		ball.global_position = at
		ball.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		var out := Vector3(cos(angle), randf_range(0.1, 1.0), sin(angle)) * spread * randf_range(0.6, 1.0)
		var tween := ball.create_tween().set_parallel()
		tween.tween_property(ball, "global_position", at + out, 0.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tween.tween_property(ball, "scale", Vector3.ONE * 0.01, 0.4).set_ease(Tween.EASE_IN)
		tween.chain().tween_callback(ball.queue_free)
