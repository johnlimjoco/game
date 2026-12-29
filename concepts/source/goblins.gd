extends "res://atlas.gd"
## Bakes the goblins for the game: one MeshLibrary per goblin, a mesh for each moving part, all
## painted on one texture (meta "paint"). args: out_folder scale [kinds...]
func _ready() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	_shader = load("res://gobpaint.gdshader")
	var a := OS.get_cmdline_user_args(); var f := float(a[1])
	for kind in NAMES.size():
		if a.size() > 2 and not NAMES[kind] in a.slice(2): continue
		var pieces := await _shapes(PARTS.size(), kind + 3, BOXES.map(func(b): return b + [0.27]))
		var texture := await _paint_all(pieces, 0.0042)
		var library := MeshLibrary.new(); library.set_meta("paint", texture)
		for piece: Dictionary in pieces:
			var part: int = piece.base.part; var pivot := _pivot(part, kind); var o: Array = piece.out; var arrays := []; arrays.resize(Mesh.ARRAY_MAX)
			var ps := PackedVector3Array(); var ns := PackedVector3Array()
			for p: Vector3 in o[0]: p = (p - pivot) * f; ps.append(Vector3(-p.x, p.y, -p.z))
			for n: Vector3 in o[1]: ns.append(Vector3(-n.x, n.y, -n.z))
			arrays[Mesh.ARRAY_VERTEX] = ps; arrays[Mesh.ARRAY_NORMAL] = ns; arrays[Mesh.ARRAY_TEX_UV] = o[2]; arrays[Mesh.ARRAY_INDEX] = o[3]
			var im := ImporterMesh.new(); im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays); im.generate_lods(60.0, 25.0, [])
			library.create_item(part); library.set_item_name(part, PARTS[part]); library.set_item_mesh(part, im.get_mesh())
		print(NAMES[kind], " ", ResourceSaver.save(library, "%s/%s.res" % [a[0], NAMES[kind]], ResourceSaver.FLAG_COMPRESS))
	print("SAVED"); get_tree().quit()
