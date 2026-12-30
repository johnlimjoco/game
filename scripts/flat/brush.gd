extends RefCounted
## Paints cut-outs in flat colors: filled shapes and round-ended brush strokes, no blending.
## With `inside` set, paint only sticks where there is some already, for shading a shape.

var image: Image
var wide: int
var tall: int
var inside := false
var rng := RandomNumberGenerator.new()


func _init(w: int, h: int, seed_ := 1) -> void:
	wide = w
	tall = h
	image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	rng.seed = seed_


func dot(x: int, y: int, c: Color) -> void:
	if x < 0 or y < 0 or x >= wide or y >= tall or (inside and image.get_pixel(x, y).a < 0.5):
		return
	image.set_pixel(x, y, c)


func shape(points: Array, c: Color) -> void:
	for y in tall:
		var cuts: Array[float] = []
		var at := y + 0.5
		for i in points.size():
			var a: Vector2 = points[i]
			var b: Vector2 = points[(i + 1) % points.size()]
			if (a.y <= at) != (b.y <= at):
				cuts.append(a.x + (at - a.y) / (b.y - a.y) * (b.x - a.x))
		cuts.sort()
		for k in range(0, cuts.size() - 1, 2):
			for x in range(roundi(cuts[k]), roundi(cuts[k + 1])):
				dot(x, y, c)


func stroke(a: Vector2, b: Vector2, from: float, to: float, c: Color) -> void:
	var steps := maxi(ceili(a.distance_to(b) * 1.5), 1)
	for i in steps + 1:
		var u := float(i) / steps
		var at := a.lerp(b, u)
		var r := lerpf(from, to, u) * 0.5
		for y in range(floori(at.y - r), ceili(at.y + r) + 1):
			for x in range(floori(at.x - r), ceili(at.x + r) + 1):
				if Vector2(x + 0.5, y + 0.5).distance_to(at) <= maxf(r, 0.5):
					dot(x, y, c)


## A mass of brush strokes: filled, with fingers sticking out of its edge the way they were painted.
func tuft(at: Vector2, size: Vector2, c: Color, finger := 4.0, thick := 3.0, way := Vector2(0, -1), all_round := 0.35) -> void:
	var n := int((size.x + size.y) * 2.6 / thick)
	var points := []
	for i in n:
		var a := TAU * i / n
		var d := Vector2(cos(a), sin(a))
		points.append(at + d * size * rng.randf_range(0.86, 1.0))
	shape(points, c)
	for i in n:
		var a := TAU * (i + rng.randf() * 0.6) / n
		var d := Vector2(cos(a), sin(a))
		var much := maxf(d.dot(way), all_round)
		var from := at + d * size * 0.84
		stroke(from, from + (d * 0.55 + way * 0.6).normalized() * finger * much * rng.randf_range(0.6, 1.7), thick, thick * 0.55, c)


func texture() -> ImageTexture:
	image.fix_alpha_edges()
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
