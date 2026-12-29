extends Node
# args: out.png width height scene(0 paper, 1 rain) x y zoom who(0 ranger, 1 wizard, 2 both)
func _render(size: Vector2i, shader: String, params: Dictionary) -> Image:
	var sum: Image
	for go in 3:  # Now and then a block of pixels is dropped; the next one fills it in.
		var v := SubViewport.new()
		v.size = size; v.transparent_bg = true; v.disable_3d = true
		v.render_target_update_mode = SubViewport.UPDATE_ONCE
		var r := ColorRect.new(); r.size = size
		var m := ShaderMaterial.new(); m.shader = load("res://" + shader)
		for k in params: m.set_shader_parameter(k, params[k])
		r.material = m; v.add_child(r); add_child(v)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var i := v.get_texture().get_image(); i.convert(Image.FORMAT_RGBA8); v.queue_free()
		if sum == null: sum = i
		else:
			i.blend_rect(sum, Rect2i(Vector2i.ZERO, size), Vector2i.ZERO); sum = i
	return sum
func _ready() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	var a := OS.get_cmdline_user_args(); var size := Vector2i(int(a[1]), int(a[2]))
	var figure := "gob.gdshader" if int(a[7]) > 2 else "sdf.gdshader"
	var base := {"res": Vector2(size), "view": Vector3(float(a[4]), float(a[5]), float(a[6])), "mode": int(a[3]), "who": int(a[7]), "turn": float(a[8]) if a.size() > 8 else 0.0}
	var color := ImageTexture.create_from_image(await _render(size, figure, base.merged({"what": 0})))
	var geo := ImageTexture.create_from_image(await _render(size, figure, base.merged({"what": 1})))
	var painted := ImageTexture.create_from_image(await _render(size, "paint.gdshader", {"src": color, "geo": geo, "res": Vector2(size)}))
	var out: Image = await _render(size, "finish.gdshader", base.merged({"src": painted, "geo": geo}))
	out.convert(Image.FORMAT_RGB8); out.save_png(a[0]); print("SAVED"); get_tree().quit()
