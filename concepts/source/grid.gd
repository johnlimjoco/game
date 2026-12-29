extends SceneTree
# out.png columns y_mid zoom files...: a grid, with dashed lines at shared heights
func _init() -> void:
	var a := OS.get_cmdline_user_args(); var cols := int(a[1]); var im := []
	for f in a.slice(2): var i := Image.load_from_file(f); i.convert(Image.FORMAT_RGB8); im.append(i)
	var w: int = im[0].get_width(); var h: int = im[0].get_height(); var rows: int = im.size() / cols
	var o := Image.create(w * cols, h * rows, false, Image.FORMAT_RGB8)
	for k in im.size(): o.blit_rect(im[k], Rect2i(0, 0, w, h), Vector2i(k % cols * w, k / cols * h))
	o.save_png(a[0]); quit()
