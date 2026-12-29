extends Node
## Bakes the goblins for the game: samples every rig part on the graphics card, wraps a mesh
## round it, paints it and saves one MeshLibrary per goblin. args: out_folder scale [kinds...]
const NAMES := ["bearer", "mauler", "greybeard", "sneak", "chopper", "lancer"]
const PARTS := ["body", "head", "mouth", "leg1", "leg0", "ear1", "ear0", "arm1", "arm0", "fore1", "fore0", "hand1", "hand0"]
## Low corner, high corner and voxel size of each part, before mirroring to face -Z.
const BOXES := [
	[Vector3(-0.42, 0.24, -0.34), Vector3(0.42, 1.22, 0.36), 0.012], [Vector3(-0.42, 0.62, -0.34), Vector3(0.42, 1.74, 0.56), 0.0095],
	[Vector3(-0.22, 1.00, 0.10), Vector3(0.22, 1.32, 0.46), 0.0075], [Vector3(-0.42, -0.02, -0.22), Vector3(0.02, 0.72, 0.34), 0.011],
	[Vector3(-0.02, -0.02, -0.22), Vector3(0.42, 0.72, 0.34), 0.011], [Vector3(-0.72, 1.04, -0.10), Vector3(-0.10, 1.50, 0.32), 0.0085],
	[Vector3(0.10, 1.04, -0.10), Vector3(0.72, 1.50, 0.32), 0.0085], [Vector3(-0.42, 0.64, -0.12), Vector3(-0.14, 1.08, 0.14), 0.011],
	[Vector3(0.14, 0.64, -0.12), Vector3(0.42, 1.08, 0.14), 0.011], [Vector3(-0.42, 0.42, -0.12), Vector3(-0.14, 0.80, 0.14), 0.010],
	[Vector3(0.14, 0.42, -0.12), Vector3(0.42, 0.80, 0.14), 0.010], [Vector3(-0.60, -0.90, -0.34), Vector3(0.04, 1.02, 0.14), 0.0085],
	[Vector3(-0.02, -0.62, -0.30), Vector3(0.58, 1.10, 0.30), 0.0085],
]
var _shader: Shader

func _pass(size: Vector2i, params: Dictionary) -> Image:
	var v := SubViewport.new(); v.size = size; v.use_hdr_2d = true; v.transparent_bg = true; v.disable_3d = true
	v.render_target_update_mode = SubViewport.UPDATE_ONCE
	var r := ColorRect.new(); r.size = size
	var m := ShaderMaterial.new(); m.shader = _shader; m.set_shader_parameter("res", Vector2(size))
	for k in params: m.set_shader_parameter(k, params[k])
	r.material = m; v.add_child(r); add_child(v)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var i := v.get_texture().get_image(); v.queue_free(); i.convert(Image.FORMAT_RGBAF); return i

func _ready() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	_shader = load("res://rig.gdshader")
	var a := OS.get_cmdline_user_args(); var f := float(a[1])
	for kind in NAMES.size():
		if a.size() > 2 and not NAMES[kind] in a.slice(2): continue
		var library := MeshLibrary.new(); var note := ""; var jobs := []
		for part in PARTS.size():
			var lo: Vector3 = BOXES[part][0]; var vox: float = BOXES[part][2]; var dims := Vector3i(((BOXES[part][1] - lo) / vox).ceil())
			var cols := int(ceil(sqrt(dims.z * dims.y / float(dims.x)))); var size := Vector2i(cols * dims.x, ceili(dims.z / float(cols)) * dims.y)
			var base := {"who": kind + 3, "part": part, "lo": lo, "vox": vox, "dims": dims, "cols": cols}
			var img := await _pass(size, base.merged({"what": 0}))
			var job := {"part": part, "base": base, "lo": lo, "vox": vox, "dims": dims, "cols": cols, "w": size.x, "data": img.get_data().to_float32_array()}
			job.task = WorkerThreadPool.add_task(_wrap.bind(job)); jobs.append(job)
		for job: Dictionary in jobs:
			while not WorkerThreadPool.is_task_completed(job.task): await get_tree().process_frame
			WorkerThreadPool.wait_for_task_completion(job.task)
			var points: PackedVector3Array = job.points
			if points.is_empty(): print("EMPTY ", NAMES[kind], " ", PARTS[job.part]); continue
			var w := 512; var h := ceili(points.size() / float(w)); var flat := PackedFloat32Array(); flat.resize(w * h * 4)
			for i in points.size(): flat[i * 4] = points[i].x; flat[i * 4 + 1] = points[i].y; flat[i * 4 + 2] = points[i].z
			var where := ImageTexture.create_from_image(Image.create_from_data(w, h, false, Image.FORMAT_RGBAF, flat.to_byte_array()))
			var normals := (await _pass(Vector2i(w, h), job.base.merged({"what": 1, "points": where}))).get_data().to_float32_array()
			var paint := (await _pass(Vector2i(w, h), job.base.merged({"what": 2, "points": where}))).get_data().to_float32_array()
			var ps := PackedVector3Array(); var ns := PackedVector3Array(); var cs := PackedColorArray(); var pivot := _pivot(job.part, kind)
			for i in points.size():
				var p := (points[i] - pivot) * f; ps.append(Vector3(-p.x, p.y, -p.z))
				var n := Vector3(normals[i * 4], normals[i * 4 + 1], normals[i * 4 + 2]) * 2.0 - Vector3.ONE; ns.append(Vector3(-n.x, n.y, -n.z).normalized())
				cs.append(Color(paint[i * 4], paint[i * 4 + 1], paint[i * 4 + 2]).srgb_to_linear())
			var arrays := []; arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = ps; arrays[Mesh.ARRAY_NORMAL] = ns; arrays[Mesh.ARRAY_COLOR] = cs; arrays[Mesh.ARRAY_INDEX] = job.tris
			var im := ImporterMesh.new(); im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays); im.generate_lods(60.0, 25.0, [])
			# The game shows a goblin at 100-odd pixels: a quarter of the triangles looks the same.
			for level in im.get_surface_lod_count(0):
				var fewer := im.get_surface_lod_indices(0, level)
				if fewer.size() < job.tris.size() * 0.3:
					im = _only(arrays, fewer); break
			library.create_item(job.part); library.set_item_name(job.part, PARTS[job.part]); library.set_item_mesh(job.part, im.get_mesh())
			note += " %s:%d/%d" % [PARTS[job.part], (im.get_surface_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3, im.get_surface_lod_count(0)]
		var err := ResourceSaver.save(library, "%s/%s.res" % [a[0], NAMES[kind]], ResourceSaver.FLAG_COMPRESS)
		print(NAMES[kind], " ", err, note)
	print("SAVED"); get_tree().quit()

## A mesh of just these triangles, without the points they no longer use.
func _only(arrays: Array, tris: PackedInt32Array) -> ImporterMesh:
	var to := {}; var ps := PackedVector3Array(); var ns := PackedVector3Array(); var cs := PackedColorArray(); var index := PackedInt32Array()
	for i in tris:
		if not to.has(i):
			to[i] = ps.size(); ps.append(arrays[Mesh.ARRAY_VERTEX][i]); ns.append(arrays[Mesh.ARRAY_NORMAL][i]); cs.append(arrays[Mesh.ARRAY_COLOR][i])
		index.append(to[i])
	var out := []; out.resize(Mesh.ARRAY_MAX); out[Mesh.ARRAY_VERTEX] = ps; out[Mesh.ARRAY_NORMAL] = ns; out[Mesh.ARRAY_COLOR] = cs; out[Mesh.ARRAY_INDEX] = index
	var im := ImporterMesh.new(); im.add_surface(Mesh.PRIMITIVE_TRIANGLES, out); im.generate_lods(60.0, 25.0, []); return im

## Where each part's joint sits, in the concept's space.
func _pivot(part: int, kind: int) -> Vector3:
	var wide: float = [1.0, 1.12, 1.12, 0.88, 1.0, 1.06][kind]; var s := -1.0 if part % 2 == 1 else 1.0
	match PARTS[part]:
		"head": return Vector3(0, 1.10, 0.12)
		"mouth": return Vector3(0, 1.135, 0.195)
		"leg0", "leg1": return Vector3(s * 0.105 * wide, 0.60, -0.03)
		"ear0", "ear1": return Vector3(s * 0.175 * lerpf(1.0, wide, 0.7), 1.255, 0.175)
		"arm0", "arm1": return Vector3(s * 0.245 * wide, 0.96, 0.015)
		"fore0", "fore1": return Vector3(s * 0.245 * wide, 0.72, 0.015)
		"hand0", "hand1": return Vector3(s * 0.245 * wide, 0.50, 0.015)
	return Vector3.ZERO

## Surface nets: one point in every cell the surface passes through, joined across its edges.
func _wrap(job: Dictionary) -> void:
	var dims: Vector3i = job.dims; var cols: int = job.cols; var w: int = job.w; var src: PackedFloat32Array = job.data; var lo: Vector3 = job.lo; var vox: float = job.vox
	var nx := dims.x; var ny := dims.y; var nz := dims.z; var d := PackedFloat32Array(); d.resize(nx * ny * nz)
	for z in nz:
		var ox := (z % cols) * nx; var oy := (z / cols) * ny
		for y in ny:
			var from := ((oy + y) * w + ox) * 4; var to := (z * ny + y) * nx
			for x in nx: d[to + x] = src[from + x * 4] - src[from + x * 4 + 1]
	var cell := PackedInt32Array(); cell.resize(nx * ny * nz); cell.fill(-1); var points := PackedVector3Array()
	var sx := 1; var sy := nx; var sz := nx * ny; var corner := [0, sx, sy, sx + sy, sz, sx + sz, sy + sz, sx + sy + sz]
	var edges := [[0, 1], [2, 3], [4, 5], [6, 7], [0, 2], [1, 3], [4, 6], [5, 7], [0, 4], [1, 5], [2, 6], [3, 7]]
	for z in nz - 1:
		for y in ny - 1:
			for x in nx - 1:
				var i := z * sz + y * sy + x
				if absf(d[i]) > vox * 2.0: continue
				var inside := 0
				for c: int in corner: inside += 1 if d[i + c] < 0.0 else 0
				if inside == 0 or inside == 8: continue
				var sum := Vector3.ZERO; var n := 0
				for e: Array in edges:
					var a: float = d[i + corner[e[0]]]; var b: float = d[i + corner[e[1]]]
					if (a < 0.0) == (b < 0.0): continue
					var t := a / (a - b); var pa := Vector3(e[0] & 1, (e[0] >> 1) & 1, e[0] >> 2); var pb := Vector3(e[1] & 1, (e[1] >> 1) & 1, e[1] >> 2)
					sum += pa.lerp(pb, t); n += 1
				cell[i] = points.size(); points.append(lo + (Vector3(x, y, z) + sum / n) * vox)
	var tris := PackedInt32Array(); var steps := [[sx, sy, sz], [sy, sz, sx], [sz, sx, sy]]
	for z in range(1, nz - 1):
		for y in range(1, ny - 1):
			for x in range(1, nx - 1):
				var i := z * sz + y * sy + x
				if absf(d[i]) > vox * 2.0: continue
				for s: Array in steps:
					var here := d[i] < 0.0
					if here == (d[i + s[0]] < 0.0): continue
					var q := [cell[i], cell[i - s[1]], cell[i - s[1] - s[2]], cell[i - s[2]]]
					if -1 in q: continue
					# Clockwise faces are the front in Godot.
					for t: int in ([0, 2, 1, 0, 3, 2] if here else [0, 1, 2, 0, 2, 3]): tris.append(q[t])
	job.points = points; job.tris = tris; job.data = PackedFloat32Array()
