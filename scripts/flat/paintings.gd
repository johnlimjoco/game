extends RefCounted
## The small dabs the vivid look is built from. Red is how high up or how lit a spot is; the
## shaders turn that into color.

const Brush = preload("res://scripts/flat/brush.gd")


static func _tone(v: float) -> Color:
	return Color(v, v, v)


## A clump of broad, pointed leaves, 24 x 24: dark ones behind, lit ones on top.
static func leaves(seed_: int) -> ImageTexture:
	var b := Brush.new(24, 24, seed_)
	for ring: Array in [[10, 9.5, 0.15], [8, 7.5, 0.5], [6, 5.0, 0.95]]:
		for i in int(ring[0]):
			var a := TAU * (i + b.rng.randf() * 0.7) / float(ring[0])
			var d := Vector2(cos(a), sin(a))
			var from := Vector2(12, 12.5 - (float(ring[2]) - 0.15) * 3.0)
			b.stroke(from + d * 1.0, from + d * float(ring[1]) * b.rng.randf_range(0.75, 1.1), 4.4, 1.0, _tone(ring[2]))
	return ImageTexture.create_from_image(b.image)


## A drooping spray of needles, 24 x 24.
static func needles(seed_: int) -> ImageTexture:
	var b := Brush.new(24, 24, seed_)
	for row: Array in [[5.0, 23.0, 0.15], [4.0, 18.0, 0.5], [3.0, 12.0, 0.95]]:
		for i in 7:
			var u := i / 3.0 - 1.0
			b.stroke(Vector2(12 + u * 2.5, float(row[0])), Vector2(12 + u * 10.5, float(row[1]) - absf(u) * 4.0 + b.rng.randf_range(-1.5, 1.0)), 3.6, 1.4, _tone(row[2]))
	return ImageTexture.create_from_image(b.image)
