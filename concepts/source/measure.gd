extends SceneTree
# Top of the outline and body width at shared heights, in metres (y_mid 1.12, zoom 2.5)
func _init() -> void:
	for f in OS.get_cmdline_user_args():
		var i := Image.load_from_file(f); var w := i.get_width(); var h := i.get_height(); var m := 2.5 / h
		var top := -1
		for y in h:
			for x in range(int(w * 0.36), int(w * 0.72)):
				if i.get_pixel(x, y).get_luminance() < 0.2: top = y; break
			if top >= 0: break
		var line := f.get_file() + " top %.2f" % (1.12 + (0.5 - float(top) / h) * 2.5)
		for yy: float in [1.45, 1.1, 0.7, 0.4]:
			var py := int((0.5 - (yy - 1.12) / 2.5) * h); var a := w; var b := 0
			for x in range(int(w * 0.02), int(w * 0.98)):
				if i.get_pixel(x, py).get_luminance() < 0.2: a = mini(a, x); b = maxi(b, x)
			line += "  w@%.2f %.2f" % [yy, (b - a) * m]
		print(line)
	quit()
