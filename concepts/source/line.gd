extends SceneTree
# in out y_mid zoom height: a dashed line at that height
func _init() -> void:
	var a := OS.get_cmdline_user_args(); var i := Image.load_from_file(a[0]); i.convert(Image.FORMAT_RGB8)
	var py := int(i.get_height() * (0.5 - (float(a[4]) - float(a[2])) / float(a[3])))
	for x in range(0, i.get_width(), 36): for dx in 20: for dy in 4:
		var q := Vector2i(mini(x + dx, i.get_width() - 1), py - 1 + dy)
		if i.get_pixelv(q).get_luminance() > 0.72: i.set_pixelv(q, Color(0.62, 0.20, 0.15))
	i.save_png(a[1]); quit()
