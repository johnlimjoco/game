extends "res://rig.gd"
## Shared by both bakers: unwraps a character and paints it at full detail into one texture.

## pieces: [{arrays (concept space), base (shader settings, with "part")}]. Adds "uv" and new
## arrays to each piece and returns the texture.
func _paint_all(pieces: Array, texel: float) -> Texture2D:
	var ps := PackedVector3Array(); var ns := PackedVector3Array(); var cs := PackedColorArray(); var index := PackedInt32Array()
	for k in pieces.size():
		var a: Array = pieces[k].arrays; var from := ps.size(); ps.append_array(a[Mesh.ARRAY_VERTEX]); ns.append_array(a[Mesh.ARRAY_NORMAL])
		for i in a[Mesh.ARRAY_VERTEX].size(): cs.append(Color8(k, 0, 0))
		for i: int in a[Mesh.ARRAY_INDEX]: index.append(from + i)
	var all := []; all.resize(Mesh.ARRAY_MAX); all[Mesh.ARRAY_VERTEX] = ps; all[Mesh.ARRAY_NORMAL] = ns; all[Mesh.ARRAY_COLOR] = cs; all[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new(); mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
	var err := mesh.lightmap_unwrap(Transform3D.IDENTITY, texel); if err: print("UNWRAP FAILED ", err)
	var size := mesh.get_lightmap_size_hint(); size = Vector2i(ceili(size.x / 4.0) * 4, ceili(size.y / 4.0) * 4)
	var got := mesh.surface_get_arrays(0); var hint := Vector2(mesh.get_lightmap_size_hint()) / Vector2(size)
	var uv := PackedVector2Array(); for u: Vector2 in got[Mesh.ARRAY_TEX_UV2]: uv.append(u * hint)
	var job := {"p": got[Mesh.ARRAY_VERTEX], "c": got[Mesh.ARRAY_COLOR], "i": got[Mesh.ARRAY_INDEX], "uv": uv, "size": size, "pieces": pieces}
	var task := WorkerThreadPool.add_task(_raster.bind(job))
	while not WorkerThreadPool.is_task_completed(task): await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(task)
	var texture := await _finish(ImageTexture.create_from_image(Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGBAF, (job.out as PackedFloat32Array).to_byte_array())), size, pieces.map(func(x): return x.base))
	# Hand each piece its own triangles back, now with places on the texture.
	var maps := []; for k in pieces.size(): maps.append({}); pieces[k].out = [PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedInt32Array()]
	for i: int in job.i:
		var k: int = roundi(job.c[i].r * 255.0); var o: Array = pieces[k].out
		if not maps[k].has(i): maps[k][i] = o[0].size(); o[0].append(job.p[i]); o[1].append(got[Mesh.ARRAY_NORMAL][i]); o[2].append(uv[i])
		o[3].append(maps[k][i])
	print("  texture ", size, " points ", job.p.size()); return texture

func _finish(where: Texture2D, size: Vector2i, bases: Array) -> Texture2D:
	var layers := []
	for what in [2, 3]:
		var full := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
		for base: Dictionary in bases:
			var img := await _pass(size, base.merged({"what": what, "points": where}, true)); img.convert(Image.FORMAT_RGBA8); full.blit_rect_mask(img, img, Rect2i(Vector2i.ZERO, size), Vector2i.ZERO)
		# Averaged with their coverage, so the empty space can borrow the nearest paint.
		full.generate_mipmaps(); layers.append(ImageTexture.create_from_image(full))
	var keep := _shader; _shader = load("res://fill.gdshader"); var done := await _pass(size, {"color": layers[0], "shade": layers[1], "who": bases[0].who}); _shader = keep
	done.convert(Image.FORMAT_RGBA8); done.generate_mipmaps(); done.compress(Image.COMPRESS_BPTC, Image.COMPRESS_SOURCE_GENERIC); return ImageTexture.create_from_image(done)

## Which spot on the body each texel shows, with a margin round every patch.
func _raster(job: Dictionary) -> void:
	var size: Vector2i = job.size; var out := PackedFloat32Array(); out.resize(size.x * size.y * 4); var sure := PackedByteArray(); sure.resize(size.x * size.y)
	var p: PackedVector3Array = job.p; var uv: PackedVector2Array = job.uv; var ix: PackedInt32Array = job.i; var s := Vector2(size)
	for t in range(0, ix.size(), 3):
		var a := uv[ix[t]] * s; var b := uv[ix[t + 1]] * s; var c := uv[ix[t + 2]] * s; var area := (b - a).cross(c - a)
		if absf(area) < 1e-5: continue
		var part: float = job.pieces[roundi(job.c[ix[t]].r * 255.0)].base.part + 1.0
		var lo := a.min(b).min(c) - Vector2(1.5, 1.5); var hi := a.max(b).max(c) + Vector2(1.5, 1.5); var pa := p[ix[t]]; var pb := p[ix[t + 1]]; var pc := p[ix[t + 2]]
		for y in range(maxi(int(lo.y), 0), mini(int(hi.y) + 1, size.y)):
			for x in range(maxi(int(lo.x), 0), mini(int(hi.x) + 1, size.x)):
				var q := Vector2(x + 0.5, y + 0.5); var v := (q - a).cross(c - a) / area; var w := (b - a).cross(q - a) / area; var u := 1.0 - v - w
				var k := y * size.x + x; var inside := u >= -0.001 and v >= -0.001 and w >= -0.001
				if not inside:
					if sure[k] > 0: continue
					u = clampf(u, 0.0, 1.0); v = clampf(v, 0.0, 1.0); w = clampf(w, 0.0, 1.0); var sum := u + v + w; u /= sum; v /= sum; w /= sum
					if (a * u + b * v + c * w).distance_to(q) > 1.6: continue
				sure[k] = 2 if inside else 1; var at := pa * u + pb * v + pc * w; k *= 4; out[k] = at.x; out[k + 1] = at.y; out[k + 2] = at.z; out[k + 3] = part
	job.out = out

## The surface of every part, simplified. boxes: [low, high, voxel, share of triangles kept].
func _shapes(count: int, who: int, boxes: Array) -> Array:
	var jobs := []; var out := []
	for part in count:
		var box: Array = boxes[part]; var lo: Vector3 = box[0]; var vox: float = box[2]; var dims := Vector3i(((box[1] - lo) / vox).ceil())
		var cols := int(ceil(sqrt(dims.z * dims.y / float(dims.x)))); var size := Vector2i(cols * dims.x, ceili(dims.z / float(cols)) * dims.y)
		var base := {"who": who, "part": part, "lo": lo, "vox": vox, "dims": dims, "cols": cols}
		var job := {"base": base, "lo": lo, "vox": vox, "dims": dims, "cols": cols, "w": size.x, "data": (await _pass(size, base.merged({"what": 0}))).get_data().to_float32_array()}
		job.task = WorkerThreadPool.add_task(_wrap.bind(job)); jobs.append(job)
	for job: Dictionary in jobs:
		while not WorkerThreadPool.is_task_completed(job.task): await get_tree().process_frame
		WorkerThreadPool.wait_for_task_completion(job.task)
		var points: PackedVector3Array = job.points; var w := 512; var h := ceili(points.size() / float(w)); var flat := PackedFloat32Array(); flat.resize(w * h * 4)
		for i in points.size(): flat[i * 4] = points[i].x; flat[i * 4 + 1] = points[i].y; flat[i * 4 + 2] = points[i].z
		var where := ImageTexture.create_from_image(Image.create_from_data(w, h, false, Image.FORMAT_RGBAF, flat.to_byte_array()))
		var got := (await _pass(Vector2i(w, h), job.base.merged({"what": 1, "points": where}))).get_data().to_float32_array(); var ns := PackedVector3Array(); var cs := PackedColorArray()
		for i in points.size(): ns.append((Vector3(got[i * 4], got[i * 4 + 1], got[i * 4 + 2]) * 2.0 - Vector3.ONE).normalized()); cs.append(Color.WHITE)
		var arrays := []; arrays.resize(Mesh.ARRAY_MAX); arrays[Mesh.ARRAY_VERTEX] = points; arrays[Mesh.ARRAY_NORMAL] = ns; arrays[Mesh.ARRAY_COLOR] = cs; arrays[Mesh.ARRAY_INDEX] = job.tris
		var im := ImporterMesh.new(); im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays); im.generate_lods(60.0, 25.0, [])
		for level in im.get_surface_lod_count(0):
			var fewer := im.get_surface_lod_indices(0, level)
			if fewer.size() < job.tris.size() * boxes[part_of(job)][3]: im = _only(arrays, fewer); break
		out.append({"base": job.base, "arrays": im.get_surface_arrays(0)})
	return out

func part_of(job: Dictionary) -> int: return job.base.part
