extends "res://rig.gd"
## Bakes the ranger and the wizard as single skinned meshes, plus the cloth of their cloaks.
## args: out_folder [outfits...]
const Cut = preload("res://cloak_cut.gd")
const LIMBS := [ # low corner, high corner, voxel, share of triangles kept
	[Vector3(-0.46, 0.20, -0.40), Vector3(0.46, 1.78, 0.42), 0.0125, 0.30], [Vector3(-0.60, 0.95, -0.95), Vector3(0.60, 2.32, 0.60), 0.0125, 0.30],
	[Vector3(-0.32, -0.03, -0.24), Vector3(0.05, 1.12, 0.36), 0.0115, 0.22], [Vector3(-0.05, -0.03, -0.24), Vector3(0.32, 1.12, 0.36), 0.0115, 0.22],
	[Vector3(-0.46, 0.55, -0.32), Vector3(-0.08, 1.62, 0.32), 0.0100, 0.26], [Vector3(0.08, 0.55, -0.32), Vector3(0.46, 1.62, 0.32), 0.0100, 0.26]]
enum { BODY, HEAD, HIP_L, HIP_R, KNEE_L, KNEE_R, ANKLE_L, ANKLE_R, SHOULDER_L, SHOULDER_R, ELBOW_L, ELBOW_R, HAND_L, HAND_R }

func _ready() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	_shader = load("res://rig2.gdshader")
	var a := OS.get_cmdline_user_args()
	for outfit in ["ranger", "wizard"]:
		if a.size() > 1 and not outfit in a.slice(1): continue
		var who := 0 if outfit == "ranger" else 1; var jobs := []; var note := ""
		for part in 6:
			var box: Array = LIMBS[part]; var lo: Vector3 = box[0]; var vox: float = box[2]; var dims := Vector3i(((box[1] - lo) / vox).ceil())
			var cols := int(ceil(sqrt(dims.z * dims.y / float(dims.x)))); var size := Vector2i(cols * dims.x, ceili(dims.z / float(cols)) * dims.y)
			var base := {"who": who, "part": part, "lo": lo, "vox": vox, "dims": dims, "cols": cols}
			var img := await _pass(size, base.merged({"what": 0}))
			var job := {"part": part, "base": base, "lo": lo, "vox": vox, "dims": dims, "cols": cols, "w": size.x, "data": img.get_data().to_float32_array()}
			job.task = WorkerThreadPool.add_task(_wrap.bind(job)); jobs.append(job)
		var ps := PackedVector3Array(); var ns := PackedVector3Array(); var cs := PackedColorArray(); var bs := PackedInt32Array(); var ws := PackedFloat32Array(); var index := PackedInt32Array()
		for job: Dictionary in jobs:
			while not WorkerThreadPool.is_task_completed(job.task): await get_tree().process_frame
			WorkerThreadPool.wait_for_task_completion(job.task)
			if job.points.is_empty(): print("EMPTY ", outfit, job.part); continue
			var arrays := await _painted(job.points, job.base); arrays[Mesh.ARRAY_INDEX] = job.tris
			var im := ImporterMesh.new(); im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays); im.generate_lods(60.0, 25.0, [])
			for level in im.get_surface_lod_count(0):
				var fewer := im.get_surface_lod_indices(0, level)
				if fewer.size() < job.tris.size() * LIMBS[job.part][3]: im = _only(arrays, fewer); break
			var got := im.get_surface_arrays(0); var from := ps.size()
			ps.append_array(got[Mesh.ARRAY_VERTEX]); ns.append_array(got[Mesh.ARRAY_NORMAL]); cs.append_array(got[Mesh.ARRAY_COLOR])
			for p: Vector3 in got[Mesh.ARRAY_VERTEX]:
				var pull := _weigh(outfit, job.part, p); var keys := pull.keys(); keys.sort_custom(func(x, y): return pull[x] > pull[y])
				var sum := 0.0
				for k in mini(4, keys.size()): sum += pull[keys[k]]
				for k in 4: bs.append(keys[k] if k < keys.size() else 0); ws.append(pull[keys[k]] / sum if k < keys.size() else 0.0)
			for i: int in got[Mesh.ARRAY_INDEX]: index.append(from + i)
			note += " %d:%d" % [job.part, got[Mesh.ARRAY_INDEX].size() / 3]
		var all := []; all.resize(Mesh.ARRAY_MAX); all[Mesh.ARRAY_VERTEX] = ps; all[Mesh.ARRAY_NORMAL] = ns; all[Mesh.ARRAY_COLOR] = cs; all[Mesh.ARRAY_BONES] = bs; all[Mesh.ARRAY_WEIGHTS] = ws; all[Mesh.ARRAY_INDEX] = index
		var body := ImporterMesh.new(); body.add_surface(Mesh.PRIMITIVE_TRIANGLES, all); body.generate_lods(60.0, 25.0, [])
		var library := MeshLibrary.new(); library.create_item(0); library.set_item_name(0, "body"); library.set_item_mesh(0, body.get_mesh())
		library.create_item(1); library.set_item_name(1, "cloak"); library.set_item_mesh(1, await _cloth(outfit, who))
		print(outfit, " ", ResourceSaver.save(library, "%s/%s.res" % [a[0], outfit], ResourceSaver.FLAG_COMPRESS), note)
	print("SAVED"); get_tree().quit()

## Colors and normals at points of the concept, moved into the game's space.
func _painted(points: PackedVector3Array, base: Dictionary) -> Array:
	var w := 512; var h := ceili(points.size() / float(w)); var flat := PackedFloat32Array(); flat.resize(w * h * 4)
	for i in points.size(): flat[i * 4] = points[i].x; flat[i * 4 + 1] = points[i].y; flat[i * 4 + 2] = points[i].z
	var where := ImageTexture.create_from_image(Image.create_from_data(w, h, false, Image.FORMAT_RGBAF, flat.to_byte_array()))
	var normals := (await _pass(Vector2i(w, h), base.merged({"what": 1, "points": where}))).get_data().to_float32_array()
	var paint := (await _pass(Vector2i(w, h), base.merged({"what": 2, "points": where}))).get_data().to_float32_array()
	var ps := PackedVector3Array(); var ns := PackedVector3Array(); var cs := PackedColorArray()
	for i in points.size():
		ps.append(Vector3(-points[i].x, points[i].y, -points[i].z) * Cut.SIZE)
		ns.append(Vector3(1.0 - normals[i * 4] * 2.0, normals[i * 4 + 1] * 2.0 - 1.0, 1.0 - normals[i * 4 + 2] * 2.0).normalized())
		cs.append(Color(paint[i * 4], paint[i * 4 + 1], paint[i * 4 + 2]).srgb_to_linear())
	var out := []; out.resize(Mesh.ARRAY_MAX); out[Mesh.ARRAY_VERTEX] = ps; out[Mesh.ARRAY_NORMAL] = ns; out[Mesh.ARRAY_COLOR] = cs; return out

## The cloth lies flat in the file: the game's shader bends it. UV is (across, down).
func _cloth(outfit: String, who: int) -> ArrayMesh:
	var across := 72; var down := 40; var uv := PackedVector2Array(); var ps := PackedVector3Array(); var there := PackedVector3Array(); var index := PackedInt32Array()
	for r in down + 1:
		for c in across + 1:
			var u := c / float(across); var v := r / float(down) * Cut.hem(u); var p := Cut.at(outfit, u, v)
			uv.append(Vector2(u, v)); ps.append(p); there.append(Vector3(-p.x, p.y, -p.z) / Cut.SIZE)
			if r < down and c < across:
				var i := r * (across + 1) + c
				for t in [i, i + across + 1, i + 1, i + 1, i + across + 1, i + across + 2]: index.append(t)
	var arrays := await _painted(there, {"who": who, "part": 9, "force": 1.0 if who == 0 else 30.0})
	arrays[Mesh.ARRAY_VERTEX] = ps; arrays[Mesh.ARRAY_TEX_UV] = uv; arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new(); mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays); return mesh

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
