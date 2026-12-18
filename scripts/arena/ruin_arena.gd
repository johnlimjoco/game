extends Node3D
## Mood-test arena: a ring of ancient ruins in a misty highland valley.
## Everything is generated from code: terrain, paving, columns, statue, pines.

const Art = preload("res://scripts/core/art.gd")

const STONE := Color(0.62, 0.60, 0.55)
const STONE_DARK := Color(0.44, 0.44, 0.43)
const MOSS := Color(0.30, 0.38, 0.22)
const GRASS := Color(0.30, 0.35, 0.24)
const PINE := Color(0.14, 0.22, 0.19)
const BARK := Color(0.24, 0.19, 0.16)
const FIRE := Color(1.0, 0.55, 0.22)

## Radius of the column ring in metres; the ground is level inside it.
const RING_RADIUS := 19.0

## Horizontal direction toward the camera; keep that side low so it never blocks the view.
var camera_dir := Vector2(sin(deg_to_rad(35.0)), cos(deg_to_rad(35.0)))

var noise := FastNoiseLite.new()
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	rng.seed = 7
	noise.seed = 7
	noise.frequency = 0.035
	_build_ground()
	_build_paving()
	_build_columns()
	_build_statue(Vector3(-12.0, 0.0, -23.0))
	_build_trees()
	_build_rocks()
	_build_mountains()
	_add_collision(self)


## Give every piece of the arena a solid shape: exact terrain, simplified hulls for props.
func _add_collision(node: Node) -> void:
	for child in node.get_children():
		if child is MeshInstance3D:
			if child.name == "Ground":
				child.create_trimesh_collision()
			elif not child.has_meta("no_collision"):
				child.create_convex_collision(true, true)
		elif child is Node3D:
			_add_collision(child)


func near_side(x: float, z: float) -> float:
	var v := Vector2(x, z)
	if v.length() < 0.01:
		return 0.0
	return v.normalized().dot(camera_dir)


func height_at(x: float, z: float) -> float:
	var r := Vector2(x, z).length()
	var bumps := noise.get_noise_2d(x, z) * 1.2
	var lift := clampf(1.0 - near_side(x, z) * 1.3, 0.12, 1.0)
	var hills := smoothstep(22.0, 47.0, r) * (9.0 + noise.get_noise_2d(x * 0.5 + 100.0, z * 0.5) * 7.0) * lift
	var flat := 1.0 - smoothstep(18.0, 23.0, r)
	return lerpf(bumps + hills, -0.1, flat)


func _ground_color(x: float, z: float) -> Color:
	var e := 0.6
	var slope := absf(height_at(x + e, z) - height_at(x - e, z)) + absf(height_at(x, z + e) - height_at(x, z - e))
	var c := GRASS.lerp(MOSS, noise.get_noise_2d(x * 3.0, z * 3.0) * 0.5 + 0.5)
	c = c.lerp(STONE_DARK, clampf(slope * 0.6 - 0.2, 0.0, 1.0))
	return Art.shade(c, 0.9 + noise.get_noise_2d(x * 7.0 + 50.0, z * 7.0) * 0.12)


func _build_ground() -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(120, 120)
	pm.subdivide_width = 80
	pm.subdivide_depth = 80
	var arrays := pm.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Unshared vertices + one color per triangle = faceted low-poly terrain.
	for t in range(0, indices.size(), 3):
		var tri: Array[Vector3] = []
		var centre := Vector3.ZERO
		for k in 3:
			var v := verts[indices[t + k]]
			v.y = height_at(v.x, v.z)
			tri.append(v)
			centre += v / 3.0
		st.set_color(_ground_color(centre.x, centre.z))
		for v in tri:
			st.add_vertex(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Ground"
	mi.mesh = st.commit()
	mi.material_override = Art.mat_vertex_color()
	add_child(mi)


func _build_paving() -> void:
	for gx in range(-7, 8):
		for gz in range(-7, 8):
			var p := Vector2(gx, gz) * 1.6
			if p.length() > 11.5 or rng.randf() < 0.2:
				continue
			var tilt := Vector3(rng.randf_range(-3, 3), rng.randf_range(-5, 5), rng.randf_range(-3, 3))
			var c := Art.shade(STONE, snappedf(rng.randf_range(0.8, 1.02), 0.04))
			Art.box(self, Vector3(1.5, 0.3, 1.5), Vector3(p.x, rng.randf_range(-0.1, 0.03), p.y), c, tilt)


func _build_columns() -> void:
	var count := 12
	for i in count:
		var a := TAU * i / count + 0.13
		var x := cos(a) * RING_RADIUS
		var z := sin(a) * RING_RADIUS
		var base := Vector3(x, height_at(x, z), z)
		var roll := rng.randf()
		if near_side(x, z) > 0.2:
			# Camera side: only stumps, so the fight stays visible.
			_column(base, rng.randf_range(0.6, 1.8), true)
		elif roll < 0.5:
			_column(base, 7.5, false)
		elif roll < 0.8:
			_column(base, rng.randf_range(2.5, 5.0), true)
		else:
			_toppled_column(base, a)


func _column(base: Vector3, height: float, broken: bool) -> void:
	Art.box(self, Vector3(1.7, 0.5, 1.7), base + Vector3(0, 0.25, 0), STONE_DARK)
	Art.cylinder(self, 0.58, 0.52, height, base + Vector3(0, 0.5 + height / 2.0, 0), STONE, 8)
	Art.cylinder(self, 0.61, 0.59, 0.6, base + Vector3(0, 0.8, 0), MOSS, 8)
	if broken:
		Art.box(self, Vector3(0.6, 0.5, 0.7), base + Vector3(0.15, 0.6 + height, 0.1), STONE, Vector3(18, 30, 25))
	else:
		Art.box(self, Vector3(1.6, 0.5, 1.6), base + Vector3(0, 0.75 + height, 0), STONE_DARK)


func _toppled_column(base: Vector3, angle: float) -> void:
	Art.box(self, Vector3(1.7, 0.5, 1.7), base + Vector3(0, 0.25, 0), STONE_DARK)
	var along := Vector3(cos(angle + 1.3), 0, sin(angle + 1.3))
	for s in 2:
		var p := base + along * (2.2 + s * 3.4) + Vector3(0, 0.55, 0)
		var piece := Art.cylinder(self, 0.55, 0.55, 3.0, p, STONE, 8)
		piece.rotation = Vector3(0, -(angle + 1.3) + s * 0.25, PI / 2.0)


func _build_statue(at: Vector3) -> void:
	var s := Node3D.new()
	s.position = at + Vector3(0, height_at(at.x, at.z), 0)
	s.rotation.y = deg_to_rad(25.0)
	add_child(s)
	# A robed guardian king, hands resting on a planted greatsword.
	Art.box(s, Vector3(7, 2.2, 7), Vector3(0, 1.1, 0), STONE_DARK)
	Art.box(s, Vector3(5.6, 0.6, 5.6), Vector3(0, 2.5, 0), STONE)
	Art.cylinder(s, 2.3, 1.4, 6.5, Vector3(0, 6.0, 0), STONE, 10)
	Art.cylinder(s, 2.35, 2.2, 1.2, Vector3(0, 3.4, 0), MOSS, 10)
	Art.box(s, Vector3(3.0, 3.2, 1.8), Vector3(0, 10.6, 0), STONE)
	Art.box(s, Vector3(4.0, 0.9, 2.0), Vector3(0, 11.9, 0), STONE_DARK)
	Art.sphere(s, 0.85, Vector3(0, 13.1, 0.1), STONE, Vector3(1, 1.15, 1), 8)
	Art.cylinder(s, 0.95, 1.05, 0.7, Vector3(0, 13.9, 0.1), STONE_DARK, 8)
	for side in [-1.0, 1.0]:
		Art.box(s, Vector3(0.35, 0.8, 0.35), Vector3(side * 0.6, 14.5, 0.1), STONE_DARK)
		var arm := Art.cylinder(s, 0.45, 0.4, 1.0, Vector3.ZERO, STONE, 8)
		Art.place_between(arm, Vector3(side * 1.9, 11.6, 0), Vector3(side * 0.45, 9.6, 1.7))
	# Sword: crossguard at the hands, blade into the pedestal.
	Art.box(s, Vector3(0.5, 7.2, 0.14), Vector3(0, 6.0, 2.0), STONE_DARK)
	Art.box(s, Vector3(2.6, 0.35, 0.4), Vector3(0, 9.7, 2.0), STONE_DARK)
	Art.box(s, Vector3(0.35, 1.2, 0.35), Vector3(0, 10.5, 2.0), STONE)
	# Braziers either side of the pedestal.
	for side in [-1.0, 1.0]:
		var p := Vector3(side * 4.8, 0, 4.6)
		Art.box(s, Vector3(0.7, 1.6, 0.7), p + Vector3(0, 0.8, 0), STONE_DARK)
		Art.cylinder(s, 0.35, 0.9, 0.6, p + Vector3(0, 1.9, 0), STONE, 8)
		var fire := Art.sphere(s, 0.5, p + Vector3(0, 2.5, 0), FIRE, Vector3(1, 1.5, 1), 6)
		fire.material_override = Art.glow(FIRE, 3.0)
		var light := OmniLight3D.new()
		light.light_color = FIRE
		light.light_energy = 2.2
		light.omni_range = 11.0
		light.position = p + Vector3(0, 3.0, 0)
		s.add_child(light)


func _build_trees() -> void:
	var placed := 0
	while placed < 70:
		var a := rng.randf() * TAU
		var r := rng.randf_range(26.0, 60.0)
		var x := cos(a) * r
		var z := sin(a) * r
		if near_side(x, z) > 0.1 and r < 45.0:
			continue
		placed += 1
		_pine(Vector3(x, height_at(x, z) - 0.2, z), rng.randf_range(0.8, 1.6))


func _pine(base: Vector3, s: float) -> void:
	Art.cylinder(self, 0.32 * s, 0.22 * s, 2.0 * s, base + Vector3(0, 1.0 * s, 0), BARK, 6)
	var c := Art.shade(PINE, snappedf(rng.randf_range(0.8, 1.15), 0.05))
	for k in 3:
		var w := (2.2 - k * 0.55) * s
		var h := 2.8 * s
		Art.cylinder(self, w, 0.0, h, base + Vector3(0, (2.4 + k * 1.6) * s, 0), c, 7, Vector3(0, rng.randf() * 60.0, 0))


func _build_rocks() -> void:
	for i in 30:
		var a := rng.randf() * TAU
		var r := rng.randf_range(21.0, 40.0)
		var x := cos(a) * r
		var z := sin(a) * r
		var s := rng.randf_range(0.5, 2.2)
		var rock := Art.sphere(self, s, Vector3(x, height_at(x, z), z), Art.shade(STONE_DARK, rng.randf_range(0.8, 1.1)), Vector3(1.0, rng.randf_range(0.5, 0.9), rng.randf_range(0.7, 1.2)), 6)
		rock.rotation.y = rng.randf() * TAU


func _build_mountains() -> void:
	# Two rings of distant peaks; the fog turns them into layered silhouettes.
	for ring in 2:
		var count := 14 + ring * 6
		for i in count:
			var a := TAU * i / count + rng.randf_range(-0.12, 0.12) + ring * 0.2
			var r := (130.0 + ring * 50.0) + rng.randf_range(-15.0, 15.0)
			var h := rng.randf_range(22.0, 40.0) * (1.0 + ring * 0.6)
			var w := h * rng.randf_range(1.1, 1.6)
			var base := Vector3(cos(a) * r, -2.0, sin(a) * r)
			var rock := Art.shade(Color(0.30, 0.34, 0.42), 1.0 - ring * 0.08)
			var peak := Art.cylinder(self, w, 0.0, h, base + Vector3(0, h / 2.0, 0), rock, 6, Vector3(0, rng.randf() * 70.0, 0))
			peak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			peak.set_meta("no_collision", true)
			var cap_h := h * 0.28
			var cap := Art.cylinder(self, w * 0.28 * 1.04, 0.0, cap_h, base + Vector3(0, h - cap_h / 2.0 + 0.3, 0), Color(0.80, 0.83, 0.88), 6, peak.rotation_degrees)
			cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			cap.set_meta("no_collision", true)
