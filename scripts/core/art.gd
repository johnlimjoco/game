extends RefCounted
## Helpers for building code-generated art with toon materials.

## Multiplies the segment count of every round shape: higher is smoother and less blocky.
const SMOOTHNESS := 2

static var _cache := {}
static var _grain: NoiseTexture2D


## A small posterized noise texture, mapped in world space with sharp pixels,
## so big flat surfaces get pixel-art speckle instead of looking smooth.
static func grain() -> NoiseTexture2D:
	if _grain == null:
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_VALUE
		n.frequency = 0.18
		var g := Gradient.new()
		g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
		g.offsets = PackedFloat32Array([0.0, 0.38, 0.68])
		g.colors = PackedColorArray([Color(0.80, 0.80, 0.84), Color(0.92, 0.92, 0.93), Color(1, 1, 1)])
		_grain = NoiseTexture2D.new()
		_grain.width = 64
		_grain.height = 64
		_grain.seamless = true
		_grain.noise = n
		_grain.color_ramp = g
	return _grain


static func _toon(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.roughness = 1.0
	m.albedo_texture = grain()
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.16, 0.16, 0.16)
	return m


## Shared toon material for a color.
static func mat(color: Color) -> StandardMaterial3D:
	var key := "m%s" % color
	if not _cache.has(key):
		_cache[key] = _toon(color)
	return _cache[key]


## Double-sided version, for thin surfaces like wing membranes.
static func mat_double(color: Color) -> StandardMaterial3D:
	var m := _toon(color)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## Material that takes its color from the mesh's vertex colors (terrain).
static func mat_vertex_color() -> StandardMaterial3D:
	var m := _toon(Color.WHITE)
	m.vertex_color_use_as_albedo = true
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
