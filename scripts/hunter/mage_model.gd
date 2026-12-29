extends "res://scripts/hunter/ranger_model.gd"
## The mage: silver hair under a wide, crooked hat, and a midnight blue robe with brass trim,
## bell sleeves and an ember-red sash. Same frame and joints as the ranger. Not worn for now: kept
## as a look for when there is equipment for the head and body.

const NIGHT := Color(0.20, 0.215, 0.40)
const NIGHT_DARK := Color(0.125, 0.13, 0.265)
const NIGHT_LIGHT := Color(0.31, 0.34, 0.56)
const GOLD := Color(0.80, 0.62, 0.32)
const EMBER := Color(0.66, 0.22, 0.13)
const EMBER_DARK := Color(0.45, 0.14, 0.10)
const SILVER := Color(0.62, 0.64, 0.70)
const SILVER_LIGHT := Color(0.90, 0.91, 0.94)
const AMBER := Color(0.72, 0.43, 0.12)

static var _mage: ArrayMesh


func _look() -> ArrayMesh:
	if _mage == null:
		_mage = _sculpt_mage()
	return _mage


func _cape_colors() -> Array[Color]:
	return [NIGHT, GOLD, EMBER_DARK.darkened(0.2)]


static func _sculpt_mage() -> ArrayMesh:
	var s := Sculpt.new()
	_legs(s, Color(0.30, 0.28, 0.34))
	_robe(s)
	_sleeves(s)
	_head(s, SILVER, SILVER_LIGHT, AMBER, SILVER.darkened(0.35))
	_long_hair(s)
	_hat(s)
	return s.mesh()


## The robe's skirt hangs to the knees and rides on the thighs.
static func _w_robe(p: Vector3) -> Dictionary:
	var down := smoothstep(0.70, 0.46, p.y) * 0.88
	var right := smoothstep(-0.11, 0.11, p.x)
	return {BODY: 1.0 - down, HIP_L: down * (1.0 - right), HIP_R: down * right}


static func _robe(s: Sculpt) -> void:
	# Fitted top, crossed over in front like a wrapped coat, with linen showing at the throat.
	s.sweep([
		_ring(0.64, 0.156, 0.124), _ring(0.71, 0.144, 0.112), _ring(0.79, 0.152, 0.116), _ring(0.88, 0.169, 0.127, 0, 0, 1.03),
		_ring(0.96, 0.176, 0.122, 0, 0, 1.02), _ring(1.015, 0.148, 0.102), _ring(1.05, 0.092, 0.076), _ring(1.075, 0.066, 0.064),
	], 52, func(p: Vector3, _t: float, _a: float) -> Color:
		if p.z < 0.0:
			var seam := (p.y - 0.80) * 0.42  # The edge of the wrap, from the left hip to the right shoulder.
			var open := (p.y - 0.93) * 0.55
			if p.y > 0.93 and absf(p.x) < open:
				return LINEN if p.y < 1.03 else SKIN.darkened(0.08)
			if p.y > 0.93 and absf(p.x) < open + 0.015:
				return GOLD
			if p.y > 0.72 and p.y <= 0.93 and absf(p.x - 0.055 + seam * 0.9) < 0.008:
				return GOLD
		return NIGHT.lerp(NIGHT_DARK, 0.6 * smoothstep(0.82, 0.70, p.y)),
		_w_body, {"steps": 7, "square": 0.86})
	# Skirt: gathered under the sash, open down the front, lined with gold at the hem.
	s.sweep([
		_ring(0.715, 0.148, 0.118), _ring(0.64, 0.186, 0.158, 0, 0.004), _ring(0.53, 0.222, 0.198, 0, 0.012), _ring(0.43, 0.246, 0.226, 0, 0.018), _ring(0.365, 0.258, 0.238, 0, 0.022),
	], 72, func(p: Vector3, t: float, a: float) -> Color:
		if p.y < 0.408 and p.y > 0.385:
			return GOLD
		if p.z < 0.0 and absf(p.x) < 0.010 + 0.05 * t:
			return EMBER_DARK if absf(p.x) < 0.002 + 0.05 * t else GOLD
		return NIGHT.lerp(NIGHT_DARK, 0.55 * smoothstep(0.35, 1.0, sin(a * 12.0 + 1.0)) + 0.25 * smoothstep(0.25, 0.0, t)),
		_w_robe, {"steps": 8, "bump": func(a: float, t: float) -> float: return 1.0 + 0.050 * sin(a * 12.0) * t})
	# Sash wound twice round the waist, knotted at the left, its ends hanging free.
	s.sweep([_ring(0.668, 0.158, 0.126), _ring(0.676, 0.176, 0.143), _ring(0.705, 0.170, 0.138), _ring(0.712, 0.164, 0.132), _ring(0.722, 0.172, 0.139), _ring(0.750, 0.167, 0.134), _ring(0.760, 0.150, 0.117)],
		44, func(p: Vector3, _t: float, _a: float) -> Color: return EMBER_DARK if absf(p.y - 0.713) < 0.006 else EMBER, _w_body, {"square": 0.92})
	s.sweep([
		[Vector3(-0.100, 0.675, -0.140), Vector3(0.022, 0, 0), Vector3(0, 0, 0.016)], [Vector3(-0.100, 0.712, -0.152), Vector3(0.034, 0, 0), Vector3(0, 0, 0.026)],
		[Vector3(-0.100, 0.748, -0.140), Vector3(0.022, 0, 0), Vector3(0, 0, 0.016)],
	], 12, EMBER, _w_body, {"caps": true})
	for tail: Array in [[-0.112, -0.150, 0.43], [-0.082, -0.120, 0.48]]:
		s.sweep([
			[Vector3(tail[0], 0.700, -0.152), Vector3(0.016, 0, 0), Vector3(0, 0, 0.007)], [Vector3(lerpf(tail[0], tail[1], 0.5), 0.59, -0.196), Vector3(0.022, 0, 0), Vector3(0, 0, 0.007)],
			[Vector3(tail[1], tail[2], -0.226), Vector3(0.026, 0, 0), Vector3(0, 0, 0.006)],
		], 10, func(p: Vector3, _t: float, _a: float) -> Color: return GOLD if p.y < tail[2] + 0.022 else EMBER, _w_robe, {"caps": true})
	# Satchel strap and a book of spells on the right hip.
	s.sweep([
		[Vector3(0.196, 0.520, 0.010), Vector3(0.024, 0, 0), Vector3(0, 0, 0.064)], [Vector3(0.200, 0.528, 0.010), Vector3(0.030, 0, 0), Vector3(0, 0, 0.072)],
		[Vector3(0.186, 0.655, 0.008), Vector3(0.030, 0, 0), Vector3(0, 0, 0.072)], [Vector3(0.184, 0.663, 0.008), Vector3(0.024, 0, 0), Vector3(0, 0, 0.064)],
	], 16, func(p: Vector3, _t: float, _a: float) -> Color:
		if absf(p.z - 0.01) < 0.012:
			return GOLD
		return LEATHER_DARK if p.x > 0.185 else LINEN_SHADE, _w_robe, {"caps": true, "square": 0.35, "steps": 4})
	# Short shoulder cape with a standing collar and a gold edge.
	s.sweep([
		_ring(1.120, 0.104, 0.100, 0, 0.014, 0.82), _ring(1.085, 0.106, 0.104, 0, 0.014, 0.88), _ring(1.052, 0.196, 0.144, 0, 0.012, 0.92),
		_ring(1.000, 0.288, 0.168, 0, 0.010, 0.94), _ring(0.945, 0.322, 0.182, 0, 0.010, 0.94), _ring(0.905, 0.332, 0.188, 0, 0.012, 0.94), _ring(0.900, 0.316, 0.176, 0, 0.012, 0.94),
	], 64, func(p: Vector3, t: float, a: float) -> Color:
		if p.y < 0.930 and p.y > 0.912 or p.y > 1.108:
			return GOLD
		return NIGHT_LIGHT.lerp(NIGHT, 0.35 + 0.5 * smoothstep(0.3, 1.0, sin(a * 7.0 - 1.0)) * t),
		_w_mantle, {"steps": 5, "bump": func(a: float, t: float) -> float: return 1.0 + 0.03 * sin(a * 7.0 + 0.6) * t})
	# Clasp: a small ember set in brass.
	s.sweep([
		[Vector3(0, 0.992, -0.160), Vector3(0.010, 0, 0), Vector3(0, 0, 0.006)], [Vector3(0, 1.014, -0.163), Vector3(0.026, 0, 0), Vector3(0, 0, 0.014)], [Vector3(0, 1.036, -0.156), Vector3(0.010, 0, 0), Vector3(0, 0, 0.006)],
	], 14, func(p: Vector3, _t: float, _a: float) -> Color: return Color(0.95, 0.42, 0.14) if Vector2(p.x, p.y - 1.014).length() < 0.012 else GOLD, _w_body, {"caps": true, "steps": 5})


static func _sleeves(s: Sculpt) -> void:
	for side: float in [-1.0, 1.0]:
		var x := side
		# Bell sleeve: narrow at the shoulder, wide and hanging at the wrist.
		s.sweep([
			[Vector3(x * 0.130, 0.970, 0), Vector3(x * 0.030, 0.045, 0), Vector3(0, 0, 0.060)],
			[Vector3(x * 0.190, 0.965, 0), Vector3(x * 0.046, 0.034, 0), Vector3(0, 0, 0.066)],
			[Vector3(x * 0.242, 0.920, 0), Vector3(x * 0.056, 0.014, 0), Vector3(0, 0, 0.066)],
			[Vector3(x * 0.262, 0.840, 0), Vector3(x * 0.056, 0, 0), Vector3(0, 0, 0.062)],
			[Vector3(x * 0.270, 0.770, 0), Vector3(x * 0.062, 0, 0), Vector3(0, 0, 0.070)],
			[Vector3(x * 0.274, 0.690, 0.010), Vector3(x * 0.076, 0, 0), Vector3(0, 0, 0.092)],
			[Vector3(x * 0.276, 0.630, 0.018), Vector3(x * 0.088, 0, 0), Vector3(0, 0, 0.114)],
		], 30, func(p: Vector3, t: float, a: float) -> Color:
			if p.y < 0.655:
				return GOLD
			return NIGHT.lerp(NIGHT_DARK, 0.5 * smoothstep(0.5, 1.0, sin(a * 6.0 + p.y * 20.0)) * t),
			_w_arm, {"steps": 7, "bump": func(a: float, t: float) -> float: return 1.0 + 0.04 * sin(a * 6.0) * smoothstep(0.5, 1.0, t)})
		# Linen undersleeve and a wrapped hand with bare fingers.
		s.sweep([_ring(0.76, 0.046, 0.048, x * 0.271), _ring(0.68, 0.043, 0.046, x * 0.274), _ring(0.60, 0.036, 0.040, x * 0.279), _ring(0.575, 0.038, 0.041, x * 0.280)],
			16, func(p: Vector3, _t: float, _a: float) -> Color: return LINEN_SHADE if fmod(p.y * 100.0, 3.0) < 0.9 else LINEN, _w_arm, {"steps": 8})
		var hand := _w_hand(side)
		s.sweep([
			_ring(0.592, 0.033, 0.037, x * 0.280), _ring(0.565, 0.040, 0.045, x * 0.280, -0.004), _ring(0.540, 0.040, 0.046, x * 0.279, -0.008), _ring(0.516, 0.028, 0.032, x * 0.276, -0.010),
		], 14, func(p: Vector3, _t: float, _a: float) -> Color: return LINEN_SHADE if p.y > 0.552 else SKIN, hand, {"caps": true, "steps": 5})
		for k in 4:
			var y := 0.574 - k * 0.0165
			var out := x * 0.280
			s.sweep([
				[Vector3(out + x * 0.036, y, -0.026), Vector3(0, 0.0090, 0), Vector3(x * 0.010, 0, 0)],
				[Vector3(out + x * 0.026, y - 0.002, -0.054), Vector3(0, 0.0095, 0), Vector3(x * 0.007, 0, 0.007)],
				[Vector3(out - x * 0.006, y - 0.003, -0.060), Vector3(0, 0.0090, 0), Vector3(0, 0, 0.010)],
				[Vector3(out - x * 0.030, y - 0.002, -0.044), Vector3(0, 0.0075, 0), Vector3(x * 0.007, 0, 0.006)],
			], 8, SKIN, hand, {"caps": true, "steps": 3})
		s.sweep([
			[Vector3(x * 0.250, 0.585, -0.018), Vector3(0.011, 0, 0), Vector3(0, 0.005, 0.011)], [Vector3(x * 0.240, 0.572, -0.046), Vector3(0.012, 0, 0), Vector3(0, 0.008, 0.008)],
			[Vector3(x * 0.252, 0.566, -0.070), Vector3(0.009, 0, 0), Vector3(0, 0.009, 0.004)],
		], 8, SKIN, hand, {"caps": true})


## Hair down to the shoulders, all the way round behind.
static func _long_hair(s: Sculpt) -> void:
	for row: Array in [[13, 1.36, 1.060, 0.030, 0.0], [12, 1.34, 1.100, 0.032, 0.5]]:
		for k: int in row[0]:
			var a := lerpf(-1.95, 1.95, (k + row[4]) / (row[0] - 1.0 + row[4]))  # 0 is straight back.
			var out := Vector3(sin(a), 0, cos(a))
			var skull := HEAD_MIDDLE + Vector3(out.x * 0.150, 0, out.z * 0.155)
			var drop: float = row[2] + 0.022 * sin(k * 2.7) + 0.03 * absf(sin(a))
			var top := Vector3(skull.x, row[1], skull.z)
			var end := Vector3(skull.x * 1.02, drop, skull.z + 0.020 * cos(a))
			s.lock([top, top.lerp(end, 0.33) + out * 0.026, top.lerp(end, 0.70) + out * 0.022, end + out * 0.012],
				row[3], 0.013, HEAD_MIDDLE + Vector3(0, -0.1, 0), SILVER, SILVER_LIGHT, _w_head)


static func _hat(s: Sculpt) -> void:
	# Brim: a flat ring sagging at the sides, a touch lower at the back.
	var brim := []
	for k in 41:
		var a := TAU * k / 40.0
		var out := Vector3(cos(a), 0, sin(a))
		var sag := -0.030 * absf(out.x) - 0.012 * out.z + 0.010 * sin(a * 3.0 + 0.7)
		var slope := Vector3(out.x, -0.16 - 0.10 * absf(out.x), out.z).normalized()
		brim.append([Vector3(out.x * 0.255, 1.402 + sag, HEAD_MIDDLE.z + out.z * 0.265), slope * 0.118, slope.cross(Vector3(-out.z, 0, out.x)).normalized() * 0.011])
	s.sweep(brim, 14, func(p: Vector3, _t: float, _a: float) -> Color:
		var far := Vector2(p.x / 0.255, (p.z - HEAD_MIDDLE.z) / 0.265).length()
		return GOLD if far > 1.38 else NIGHT.darkened(0.10), _w_head, {"steps": 2})
	# Crown: tall and crooked, slumping over backward to a limp point.
	s.sweep([
		_ring(1.375, 0.172, 0.180, 0, -0.015), _ring(1.440, 0.160, 0.166, 0, -0.012), _ring(1.520, 0.128, 0.130, 0.004, 0.000), _ring(1.600, 0.092, 0.092, 0.014, 0.026),
		[Vector3(0.026, 1.672, 0.070), Vector3(0.062, 0, 0), Vector3(0, -0.026, 0.056)], [Vector3(0.036, 1.712, 0.132), Vector3(0.042, 0, 0), Vector3(0, -0.036, 0.022)],
		[Vector3(0.044, 1.708, 0.200), Vector3(0.026, 0, 0), Vector3(0, -0.026, -0.004)], [Vector3(0.050, 1.670, 0.250), Vector3(0.006, 0, 0), Vector3(0, -0.005, -0.004)],
	], 36, func(p: Vector3, t: float, a: float) -> Color:
		return NIGHT.lerp(NIGHT_DARK, 0.6 * smoothstep(0.3, 1.0, sin(t * 26.0 + a)) * smoothstep(0.3, 0.6, t)) if p.y > 1.0 else NIGHT,
		_w_head, {"steps": 6, "caps": true, "bump": func(a: float, t: float) -> float: return 1.0 + 0.05 * sin(t * 26.0 + a) * smoothstep(0.25, 0.55, t)})
	# Band with a brass buckle, and a feather tucked in at the side.
	s.sweep([_ring(1.412, 0.168, 0.174, 0, -0.013), _ring(1.418, 0.176, 0.182, 0, -0.013), _ring(1.452, 0.168, 0.173, 0, -0.011), _ring(1.458, 0.152, 0.158, 0, -0.011)], 40, EMBER, _w_head)
	s.sweep([
		[Vector3(0, 1.408, -0.196), Vector3(0.022, 0, 0), Vector3(0, 0, 0.006)], [Vector3(0, 1.413, -0.197), Vector3(0.030, 0, 0), Vector3(0, 0, 0.010)],
		[Vector3(0, 1.457, -0.188), Vector3(0.030, 0, 0), Vector3(0, 0, 0.010)], [Vector3(0, 1.462, -0.186), Vector3(0.022, 0, 0), Vector3(0, 0, 0.006)],
	], 12, func(p: Vector3, _t: float, _a: float) -> Color: return EMBER_DARK if absf(p.x) < 0.014 and absf(p.y - 1.435) < 0.012 else GOLD, _w_head, {"caps": true, "square": 0.4, "steps": 5})
	s.lock([Vector3(0.166, 1.420, 0.020), Vector3(0.200, 1.500, 0.060), Vector3(0.214, 1.585, 0.125), Vector3(0.196, 1.640, 0.215)], 0.024, 0.006, Vector3(0, 1.45, 0), EMBER, GOLD, _w_head)
