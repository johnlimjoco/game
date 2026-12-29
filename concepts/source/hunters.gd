extends "res://atlas.gd"
## Bakes the ranger and the wizard: a skinned body and the cloth of the cloak, each with its own
## painted texture (metas "paint" and "cloak"). args: out_folder [outfits...]
const Cut = preload("res://cloak_cut.gd")
const LIMBS := [ # low corner, high corner, voxel, share of triangles kept
	[Vector3(-0.46, 0.20, -0.40), Vector3(0.46, 1.78, 0.42), 0.0125, 0.30], [Vector3(-0.60, 0.95, -0.95), Vector3(0.60, 2.32, 0.60), 0.0125, 0.30],
	[Vector3(-0.32, -0.03, -0.24), Vector3(0.05, 1.12, 0.36), 0.0115, 0.22], [Vector3(-0.05, -0.03, -0.24), Vector3(0.32, 1.12, 0.36), 0.0115, 0.22],
	[Vector3(-0.46, 0.55, -0.32), Vector3(-0.08, 1.62, 0.32), 0.0100, 0.26], [Vector3(0.08, 0.55, -0.32), Vector3(0.46, 1.62, 0.32), 0.0100, 0.26]]
enum { BODY, HEAD, HIP_L, HIP_R, KNEE_L, KNEE_R, ANKLE_L, ANKLE_R, SHOULDER_L, SHOULDER_R, ELBOW_L, ELBOW_R, HAND_L, HAND_R }

func _ready() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	_shader = load("res://manpaint.gdshader")
	var a := OS.get_cmdline_user_args()
	for outfit in ["ranger", "wizard"]:
		if a.size() > 1 and not outfit in a.slice(1): continue
		var who := 0 if outfit == "ranger" else 1; var pieces := await _shapes(6, who, LIMBS)
		var library := MeshLibrary.new(); library.set_meta("paint", await _paint_all(pieces, 0.0034))
		var ps := PackedVector3Array(); var ns := PackedVector3Array(); var uv := PackedVector2Array(); var bs := PackedInt32Array(); var ws := PackedFloat32Array(); var index := PackedInt32Array()
		for piece: Dictionary in pieces:
			var o: Array = piece.out; var from := ps.size(); uv.append_array(o[2])
			for n: Vector3 in o[1]: ns.append(Vector3(-n.x, n.y, -n.z))
			for c: Vector3 in o[0]:
				var p := Vector3(-c.x, c.y, -c.z) * Cut.SIZE; ps.append(p)
				var pull := _weigh(outfit, piece.base.part, p); var keys := pull.keys(); keys.sort_custom(func(x, y): return pull[x] > pull[y]); var sum := 0.0
				for k in mini(4, keys.size()): sum += pull[keys[k]]
				for k in 4: bs.append(keys[k] if k < keys.size() else 0); ws.append(pull[keys[k]] / sum if k < keys.size() else 0.0)
			for i: int in o[3]: index.append(from + i)
		var all := []; all.resize(Mesh.ARRAY_MAX); all[Mesh.ARRAY_VERTEX] = ps; all[Mesh.ARRAY_NORMAL] = ns; all[Mesh.ARRAY_TEX_UV] = uv; all[Mesh.ARRAY_BONES] = bs; all[Mesh.ARRAY_WEIGHTS] = ws; all[Mesh.ARRAY_INDEX] = index
		var body := ImporterMesh.new(); body.add_surface(Mesh.PRIMITIVE_TRIANGLES, all); body.generate_lods(60.0, 25.0, [])
		library.create_item(0); library.set_item_name(0, "body"); library.set_item_mesh(0, body.get_mesh())
		library.create_item(1); library.set_item_name(1, "cloak"); library.set_item_mesh(1, _cloth(outfit)); library.set_meta("cloak", await _cloth_paint(outfit, who))
		print(outfit, " ", ResourceSaver.save(library, "%s/%s.res" % [a[0], outfit], ResourceSaver.FLAG_COMPRESS), " tris ", index.size() / 3)
	print("SAVED"); get_tree().quit()

## The cloth lies flat in the file: the game's shader bends it. UV is (across, down).
func _cloth(outfit: String) -> ArrayMesh:
	var across := 72; var down := 40; var uv := PackedVector2Array(); var ps := PackedVector3Array(); var ns := PackedVector3Array(); var index := PackedInt32Array()
	for r in down + 1:
		for c in across + 1:
			var u := c / float(across); var v := r / float(down) * Cut.hem(u); uv.append(Vector2(u, v)); ps.append(Cut.at(outfit, u, v)); ns.append(Vector3.BACK)
			if r < down and c < across:
				var i := r * (across + 1) + c
				for t in [i, i + across + 1, i + 1, i + 1, i + across + 1, i + across + 2]: index.append(t)
	var arrays := []; arrays.resize(Mesh.ARRAY_MAX); arrays[Mesh.ARRAY_VERTEX] = ps; arrays[Mesh.ARRAY_NORMAL] = ns; arrays[Mesh.ARRAY_TEX_UV] = uv; arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new(); mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays); return mesh

func _cloth_paint(outfit: String, who: int) -> Texture2D:
	var size := Vector2i(512, 512); var flat := PackedFloat32Array(); flat.resize(size.x * size.y * 4)
	for y in size.y:
		for x in size.x:
			var p := Cut.at(outfit, (x + 0.5) / size.x, (y + 0.5) / size.y) / Cut.SIZE; var k := (y * size.x + x) * 4
			flat[k] = -p.x; flat[k + 1] = p.y; flat[k + 2] = -p.z; flat[k + 3] = 10.0
	var where := ImageTexture.create_from_image(Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGBAF, flat.to_byte_array()))
	return await _finish(where, size, [{"who": who, "part": 9, "force": 1.0 if who == 0 else 30.0}])

## Which joints pull on a point of the rest pose. +X is the hunter's right.
func _weigh(outfit: String, part: int, p: Vector3) -> Dictionary:
	var side := 1 if p.x > 0.0 else 0
	var pull := Cut.arm_pull(p)
	match part:
		0:
			var robe := outfit == "wizard"
			if p.y > 0.85: return {BODY: 1.0 - pull, SHOULDER_L + side: pull} if robe else {BODY: 1.0}
			var down := smoothstep(0.80, 0.60, p.y) * (0.92 if robe else 0.8); var right := smoothstep(-0.10, 0.10, p.x)
			var low := smoothstep(0.50, 0.34, p.y) * 0.85 if robe else 0.0
			return {BODY: 1.0 - down, HIP_L: down * (1.0 - right) * (1.0 - low), HIP_R: down * right * (1.0 - low), KNEE_L: down * (1.0 - right) * low, KNEE_R: down * right * low}
		1:
			var up := lerpf(0.4, 1.0, smoothstep(0.92, 1.22, p.y)) if outfit == "wizard" else smoothstep(1.20, 1.33, p.y)
			return {HEAD: up, BODY: (1.0 - up) * (1.0 - pull), SHOULDER_L + side: (1.0 - up) * pull}
		2, 3:
			side = 3 - part; var hip := 1.0 - smoothstep(0.70, 0.86, p.y) * 0.6; var knee := 1.0 - smoothstep(0.365, 0.475, p.y); var foot := 1.0 - smoothstep(0.075, 0.135, p.y)
			return {BODY: 1.0 - hip, HIP_L + side: hip * (1.0 - knee), KNEE_L + side: knee * (1.0 - foot), ANKLE_L + side: foot}
		_:
			side = 5 - part; var fore := 1.0 - smoothstep(0.865, 0.94, p.y); var hand := 1.0 - smoothstep(0.672, 0.700, p.y)
			if outfit == "wizard" and absf(p.z) > 0.055: hand *= smoothstep(0.075, 0.055, absf(p.z))
			return {SHOULDER_L + side: 1.0 - fore, ELBOW_L + side: fore * (1.0 - hand), HAND_L + side: hand}
	return {BODY: 1.0}
