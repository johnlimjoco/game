extends "res://atlas.gd"
## Bakes the bear for the game: one skinned body, painted on one texture (meta "paint").
## Its joints are listed in the game's bear_model.gd, in the same order. args: out_file
const PIECES := [ # low corner, high corner, voxel, share of triangles kept
	[Vector3(-1.16, 0.05, -1.80), Vector3(1.16, 2.20, 1.52), 0.021, 0.16], [Vector3(-0.72, 0.84, 0.22), Vector3(0.72, 2.10, 2.12), 0.0145, 0.16],
	[Vector3(-0.28, 0.86, 0.90), Vector3(0.28, 1.36, 2.00), 0.0125, 0.16],
	[Vector3(-0.74, -0.02, -1.26), Vector3(-0.12, 0.54, -0.42), 0.0125, 0.14], [Vector3(0.12, -0.02, -1.26), Vector3(0.74, 0.54, -0.42), 0.0125, 0.14],
	[Vector3(-1.04, -0.02, -0.06), Vector3(-0.16, 0.64, 1.06), 0.0145, 0.14], [Vector3(0.16, -0.02, -0.06), Vector3(1.04, 0.64, 1.06), 0.0145, 0.14]]
enum { HIPS, WAIST, CHEST, NECK, HEAD, JAW, EAR_L, EAR_R, THIGH_L, THIGH_R, SHIN_L, SHIN_R, FOOT_L, FOOT_R, ARM_L, ARM_R, FORE_L, FORE_R, PAW_L, PAW_R }

func _ready() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	_shader = load("res://bearpaint.gdshader")
	var a := OS.get_cmdline_user_args(); var pieces := await _shapes(PIECES.size(), 0, PIECES)
	var library := MeshLibrary.new(); library.set_meta("paint", await _paint_all(pieces, 0.0075))
	var ps := PackedVector3Array(); var ns := PackedVector3Array(); var uv := PackedVector2Array(); var bs := PackedInt32Array(); var ws := PackedFloat32Array(); var index := PackedInt32Array()
	for piece: Dictionary in pieces:
		var o: Array = piece.out; var from := ps.size(); uv.append_array(o[2])
		for n: Vector3 in o[1]: ns.append(Vector3(-n.x, n.y, -n.z))
		for c: Vector3 in o[0]:
			var p := Vector3(-c.x, c.y, -c.z); ps.append(p)
			var pull := _weigh(piece.base.part, p); var keys := pull.keys(); keys.sort_custom(func(x, y): return pull[x] > pull[y]); var sum := 0.0
			for k in mini(4, keys.size()): sum += pull[keys[k]]
			for k in 4: bs.append(keys[k] if k < keys.size() else 0); ws.append(pull[keys[k]] / sum if k < keys.size() else 0.0)
		for i: int in o[3]: index.append(from + i)
	var all := []; all.resize(Mesh.ARRAY_MAX); all[Mesh.ARRAY_VERTEX] = ps; all[Mesh.ARRAY_NORMAL] = ns; all[Mesh.ARRAY_TEX_UV] = uv; all[Mesh.ARRAY_BONES] = bs; all[Mesh.ARRAY_WEIGHTS] = ws; all[Mesh.ARRAY_INDEX] = index
	var body := ImporterMesh.new(); body.add_surface(Mesh.PRIMITIVE_TRIANGLES, all); body.generate_lods(60.0, 25.0, [])
	library.create_item(0); library.set_item_name(0, "body"); library.set_item_mesh(0, body.get_mesh())
	print("bear ", ResourceSaver.save(library, a[0], ResourceSaver.FLAG_COMPRESS), " tris ", index.size() / 3)
	print("SAVED"); get_tree().quit()

## Along the spine: how much each of its joints pulls at a distance from the tail end.
func _spine(z: float) -> Dictionary:
	var at := [0.95, 0.45, -0.10, -0.62, -1.02]; var out := {}
	if z >= 0.70: return {HIPS: 1.0}
	for k in 4:
		var a: float = (at[k] + at[k + 1]) * 0.5 + 0.22; var b := a - 0.44
		if k == 3: a = -0.72; b = -0.98
		if z > a: return {k: 1.0}
		if z >= b: var u := smoothstep(a, b, z); return {k: 1.0 - u, k + 1: u}
	return {HEAD: 1.0}

## How far a point is from a limb's bones.
func _off(p: Vector3, bones: Array) -> float:
	return minf(p.distance_to(Geometry3D.get_closest_point_to_segment(p, bones[0], bones[1])), p.distance_to(Geometry3D.get_closest_point_to_segment(p, bones[1], bones[2])))

## Which joints pull on a point of the rest pose. +X is the bear's right.
func _weigh(part: int, p: Vector3) -> Dictionary:
	var side := 1 if p.x > 0.0 else 0
	match part:
		0:
			var out := _spine(p.z); var wide := smoothstep(0.02, 0.24, absf(p.x))
			# Only what lies close round a limb goes with it, so raising an arm doesn't drag the belly along.
			var q := Vector3(absf(p.x), p.y, p.z); var under := smoothstep(0.62, 0.46, p.y) * smoothstep(0.08, 0.20, q.x)
			var hind := maxf(smoothstep(0.44, 0.27, _off(q, [Vector3(0.42, 0.98, 0.93), Vector3(0.43, 0.60, 0.74), Vector3(0.42, 0.15, 1.00)])) * smoothstep(1.22, 0.86, p.y), under * smoothstep(0.52, 0.40, absf(p.z - 0.86))) * wide
			var fore := maxf(smoothstep(0.52, 0.34, _off(q, [Vector3(0.60, 1.10, -0.28), Vector3(0.61, 0.66, -0.16), Vector3(0.60, 0.15, -0.36)])) * smoothstep(1.36, 0.98, p.y), under * smoothstep(0.60, 0.48, absf(p.z + 0.28))) * wide
			for k: int in out: out[k] *= 1.0 - maxf(hind, fore)
			var knee := smoothstep(0.76, 0.46, p.y); var elbow := smoothstep(0.82, 0.54, p.y); var foot := smoothstep(0.27, 0.12, p.y)
			if hind >= fore: out[THIGH_L + side] = hind * (1.0 - knee); out[SHIN_L + side] = hind * knee * (1.0 - foot); out[FOOT_L + side] = hind * knee * foot
			else: out[ARM_L + side] = fore * (1.0 - elbow); out[FORE_L + side] = fore * elbow * (1.0 - foot); out[PAW_L + side] = fore * elbow * foot
			return out
		1:
			var neck := smoothstep(-0.96, -0.62, p.z); var ear := smoothstep(1.596, 1.678, p.y) * smoothstep(0.137, 0.20, absf(p.x)) * (1.0 - neck)
			return {NECK: neck, HEAD: (1.0 - neck) * (1.0 - ear), EAR_L + side: ear}
		2: return {JAW: 1.0}
		3, 4:
			var up := smoothstep(0.17, 0.32, p.y); return {FOOT_L + 4 - part: 1.0 - up, SHIN_L + 4 - part: up}
	var up := smoothstep(0.17, 0.32, p.y); return {PAW_L + 6 - part: 1.0 - up, FORE_L + 6 - part: up}
