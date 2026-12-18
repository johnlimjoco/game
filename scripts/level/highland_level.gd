extends Node3D
## The first level, at real scale. The start is a high bluff over open
## grassland; a river gorge divides that from a forest climbing in rocky steps to a mountain
## with two ways up to a ruined arena, only parts of which show from below. The west way winds up the flank in the open;
## the east way goes through a goblin warren inside the mountain. The peak itself stays out of
## reach, towering over everything.
##
## 1 unit = 1 meter. +x is east, -z is north. Everything is generated from code.

const Art = preload("res://scripts/core/art.gd")
const Solids = preload("res://scripts/level/solids.gd")

const CELL := 4.0
const ORIGIN := Vector2(-640.0, -800.0)
const COLS := 321
const ROWS := 381
const CHUNK := 40

## Mountain foot radius, height, and the middle of it.
const PEAK := Vector3(0.0, 520.0, -340.0)
const FOOT := 330.0
const PLATEAU_Y := 200.0
## How far the forest floor climbs before the mountain proper, and how high the bluff is.
const FOOTHILL := 46.0
const BLUFF := 34.0
const GORGE_DEPTH := 30.0
const PLATEAU_RADIUS := 34.0

const GOLD := Color(0.62, 0.57, 0.30)
const GREEN := Color(0.42, 0.50, 0.25)
const FOREST_FLOOR := Color(0.25, 0.32, 0.18)
const ROCK := Color(0.46, 0.46, 0.48)
const ROCK_DARK := Color(0.33, 0.33, 0.37)
const SNOW := Color(0.90, 0.93, 0.97)
const DIRT := Color(0.52, 0.43, 0.30)
const CAVE_ROCK := Color(0.47, 0.43, 0.42)
const WOOD := Color(0.42, 0.30, 0.19)
const WOOD_DARK := Color(0.27, 0.19, 0.13)
const FIRE := Color(1.0, 0.55, 0.22)

## Routes as points about 2 m apart, following the ground.
var field_trail := PackedVector3Array()   # Start to the fork in the forest.
var west_trail := PackedVector3Array()    # Fork to the foot of the winding path.
var climb := PackedVector3Array()         # The winding path, up to the plateau.
var east_trail := PackedVector3Array()    # Fork to the cave mouth.
var warren := PackedVector3Array()        # Cave mouth, up through the caves, to the plateau.
var secret_trail := PackedVector3Array()  # Overgrown: from the old tower, along the far bank, over a rope bridge.
var crack_spur := PackedVector3Array()    # A few steps off the winding path to a crack in the rock.
var crack_way := PackedVector3Array()     # From that crack through the mountain into the upper caves.
var river := PackedVector3Array()
var plateau := Vector3.ZERO
var cave_mouth := Vector3.ZERO
var cave_exit := Vector3.ZERO
var crack := Vector3.ZERO
## Every big tree: [spot, size, which model]; and the leaf masses of each model: [middle, radius].
var giants: Array = []
var small_trees: Array = []
var crowns: Array = [[], [], []]
## Goblin bands: [position, label, kinds]. They grow along the way.
var camps: Array = []

## Set before adding to the scene. `solid`: can be walked on. `in_steps`: build nothing yet;
## the owner works through steps() itself, so it can show progress.
var solid := true
var in_steps := false
var solids: Solids

var _low := FastNoiseLite.new()
var _mid := FastNoiseLite.new()
var _ridge := FastNoiseLite.new()
var _rng := RandomNumberGenerator.new()
var _h := PackedFloat32Array()
var _near := PackedFloat32Array()   # Distance to the closest trail.
var _trail_h := PackedFloat32Array()
var _trail_w := PackedFloat32Array()
var _worn := PackedFloat32Array()    # 1 for a beaten trail, less where it's overgrown.
var _river_d := PackedFloat32Array()
var _river_y := PackedFloat32Array()
var _cave := PackedFloat32Array()    # Below 0 is open air inside the mountain.
var _walls: Array = []               # Spots on the cave surface: [position, direction out of the rock].
var _vertex_mat: StandardMaterial3D
var _leaf_mat: StandardMaterial3D


func _ready() -> void:
	_rng.seed = 11
	_low.seed = 4
	_low.frequency = 0.0045
	_mid.seed = 9
	_mid.frequency = 0.018
	_ridge.seed = 21
	_ridge.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_ridge.fractal_octaves = 5
	_ridge.fractal_gain = 0.45
	_ridge.frequency = 0.0017
	_vertex_mat = Art.mat_vertex_color()
	_leaf_mat = Art.mat_vertex_color()
	# Leaves and trunks melt away right in front of the camera, instead of filling the view.
	_leaf_mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	_leaf_mat.distance_fade_min_distance = 1.5
	_leaf_mat.distance_fade_max_distance = 4.5
	if solid:
		solids = Solids.new()
		add_child(solids)
		solids.walls(Rect2(ORIGIN, Vector2(COLS - 1, ROWS - 1) * CELL).grow(-30.0))
	if not in_steps:
		for step in steps():
			step[1].call()


## Everything there is to build, in order: [what to tell the player, the work].
func steps() -> Array:
	return [
		["Raising the mountains", func() -> void:
			_lay_river()
			_lay_routes()
			_shape_ground()],
		["Hollowing out the caves", _carve_caves],
		["Laying the ground", _build_ground],
		["Building the goblin warren", _build_cave],
		["Planting the old forest", _build_giants],
		["Growing the grass", _build_plants],
		["Raising the ruins", _build_landmarks],
		["Drawing the horizon", _build_horizon],
	]


# --- Layout ------------------------------------------------------------------

## The river, west to east: [x, z]. It crosses the valley, then bends north past the cave mouth
## and slips away under the mountain.
const RIVER := [[-660, 222], [-520, 250], [-380, 226], [-250, 244], [-120, 226], [2, 236], [110, 240],
	[200, 222], [270, 182], [318, 118], [344, 45], [358, -30], [376, -95], [391, -155], [424, -222], [452, -292]]


func _lay_river() -> void:
	var pts: Array = []
	for p in RIVER:
		pts.append(Vector3(p[0], 0.0, p[1]))
	river = _curve(pts)
	_river_d.resize(COLS * ROWS)
	_river_d.fill(999.0)
	_river_y.resize(COLS * ROWS)
	for k in river.size():
		river[k].y = lerpf(-24.0, -38.0, float(k) / river.size())
		var p := river[k]
		var c0 := int((p.x - ORIGIN.x) / CELL)
		var r0 := int((p.z - ORIGIN.y) / CELL)
		for r in range(maxi(r0 - 6, 0), mini(r0 + 8, ROWS)):
			for c in range(maxi(c0 - 6, 0), mini(c0 + 8, COLS)):
				var d := Vector2(ORIGIN.x + c * CELL - p.x, ORIGIN.y + r * CELL - p.z).length()
				var i := r * COLS + c
				if d < _river_d[i]:
					_river_d[i] = d
					_river_y[i] = p.y


## 1 in the middle of the gorge, 0 away from it.
func gorge_at(x: float, z: float) -> float:
	var fx := (x - ORIGIN.x) / CELL
	var fz := (z - ORIGIN.y) / CELL
	if fx < 0.0 or fz < 0.0 or fx >= COLS - 1 or fz >= ROWS - 1:
		return 0.0
	var i := int(fz) * COLS + int(fx)
	var tx := fx - int(fx)
	var tz := fz - int(fz)
	return 1.0 - smoothstep(8.0, 19.0, lerpf(lerpf(_river_d[i], _river_d[i + 1], tx), lerpf(_river_d[i + COLS], _river_d[i + COLS + 1], tx), tz))


## 1 on the hidden trail's side of the river, 0 on the near side.
func far_bank_at(x: float, z: float) -> float:
	if x < 50.0:
		return 0.0
	var p := Vector2(x, z)
	var best := 1e9
	var side := 0.0
	for i in range(5, RIVER.size() - 1):
		var a := Vector2(RIVER[i][0], RIVER[i][1])
		var b := Vector2(RIVER[i + 1][0], RIVER[i + 1][1])
		var near := Geometry2D.get_closest_point_to_segment(p, a, b)
		var d := near.distance_to(p)
		if d < best:
			best = d
			side = signf((b - a).cross(p - a))
	return smoothstep(0.0, 30.0, best * side) * smoothstep(50.0, 110.0, x)


## Knolls and hollows along the hidden trail, easing off toward its two ends.
func _rolling(x: float, z: float) -> float:
	if x < 190.0 or z < -130.0 or z > 250.0:
		return 0.0
	return far_bank_at(x, z) * smoothstep(190.0, 250.0, x) * smoothstep(-130.0, -75.0, z) * smoothstep(250.0, 185.0, z) \
		* (8.5 * sin(z * 0.052 + x * 0.012) + 9.0 * _mid.get_noise_2d(x * 0.8 + 40.0, z * 0.8))


## The crest the arena's mountain belongs to, west to east: [x, z, height, foot radius].
## It dips and rises, then runs on into the ranges either side.
const CREST := [
	[-700.0, -560.0, 470.0, 330.0],
	[-430.0, -600.0, 560.0, 330.0],
	[-250.0, -500.0, 400.0, 290.0],
	[-95.0, -420.0, 455.0, 300.0],
	[0.0, -340.0, 520.0, 330.0],
	[125.0, -410.0, 430.0, 310.0],
	[270.0, -520.0, 520.0, 300.0],
	[470.0, -610.0, 620.0, 340.0],
	[740.0, -540.0, 480.0, 330.0],
]


## How far up the crest's mountains a spot is: x = 0 at the foot to 1 on the crest, y = rise.
func _crest_at(x: float, z: float) -> Vector2:
	var p := Vector2(x, z)
	var best := Vector2.ZERO
	var bend := 1.0 + 0.16 * _low.get_noise_2d(x * 1.7 + 70.0, z * 1.7)
	for i in CREST.size() - 1:
		var a := Vector2(CREST[i][0], CREST[i][1])
		var b := Vector2(CREST[i + 1][0], CREST[i + 1][1])
		var t := clampf((p - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
		var foot := lerpf(CREST[i][3], CREST[i + 1][3], t) * bend
		var u := clampf(1.0 - p.distance_to(a.lerp(b, t)) / foot, 0.0, 1.0)
		var rise := lerpf(CREST[i][2], CREST[i + 1][2], t) * (0.35 * u + 0.65 * pow(u, 1.7))
		if rise > best.y:
			best = Vector2(u, rise)
	return best


## The wider ranges all around, highest to the north.
func _ranges(x: float, z: float) -> float:
	var amount := 760.0 * smoothstep(-560.0, -1150.0, z)
	amount = maxf(amount, 560.0 * smoothstep(400.0, 1050.0, absf(x)))
	amount = maxf(amount, 430.0 * smoothstep(720.0, 1400.0, z))
	if amount <= 0.0:
		return 0.0
	var sharp := clampf(_ridge.get_noise_2d(x, z) * 0.5 + 0.5, 0.0, 1.0)
	return amount * pow(sharp, 1.35) * 1.25


## Spurs and gullies running off the crest, rougher toward the top.
func _crags(x: float, z: float, u: float) -> float:
	var spur := _ridge.get_noise_2d(x * 3.1 + 500.0, z * 3.1) * 0.5 + 0.5
	return (spur - 0.62) * 170.0 * smoothstep(0.04, 0.6, u)


## The land before any trail is cut into it. Without crags it's smooth enough to lay trails on.
func base_height(x: float, z: float, crags := true) -> float:
	var n := _low.get_noise_2d(x, z)
	var m := _mid.get_noise_2d(x, z)
	var hills := n * 24.0 + m * 2.6
	# The bluff the hunters start on, high over the grass.
	hills += BLUFF * smoothstep(385.0, 500.0, z + n * 30.0)
	# Foothills: the forest climbs toward the mountain in broad steps with rocky faces.
	var climb_ := smoothstep(222.0, -30.0, z + n * 40.0) * FOOTHILL
	const STEP := 11.5
	var level_ := climb_ / STEP
	var stepped := (floorf(level_) + smoothstep(0.62, 1.0, level_ - floorf(level_))) * STEP
	hills = hills * lerpf(1.0, 0.45, climb_ / FOOTHILL) + (stepped if crags else climb_)
	# Long ridges close the valley in on both sides and behind the start.
	# On the river's far bank they stand well back, leaving broad wooded ground.
	var set_back := 190.0 * smoothstep(150.0, 330.0, x) * smoothstep(330.0, 210.0, z) * smoothstep(-330.0, -215.0, z)
	var side := smoothstep(290.0 + set_back, 560.0 + set_back, absf(x) + n * 70.0)
	var back := smoothstep(590.0, 700.0, z + n * 20.0)
	var walls := side * (95.0 + m * 26.0) + back * 45.0 + _ranges(x, z)
	walls += _rolling(x, z)
	var crest := _crest_at(x, z)
	var u := crest.x
	var out := lerpf(hills, FOOTHILL, smoothstep(0.0, 0.25, u)) + walls * (1.0 - u * 0.6) + crest.y
	if crags:
		out += _crags(x, z, u)
		var g := gorge_at(x, z)
		if g > 0.0:
			var i := clampi(roundi((z - ORIGIN.y) / CELL), 0, ROWS - 1) * COLS + clampi(roundi((x - ORIGIN.x) / CELL), 0, COLS - 1)
			out = minf(out, lerpf(out, _river_y[i] - 2.2, g))
	return out


func _on_mountain(angle_deg: float, height: float) -> Vector3:
	# Walk in from outside until the ground is this high. Angle: 0 = south, 90 = west.
	var a := deg_to_rad(angle_deg)
	var r := 360.0
	while r > 40.0:
		var p := Vector2(PEAK.x - sin(a) * r, PEAK.z + cos(a) * r)
		if base_height(p.x, p.y, false) >= height:
			return Vector3(p.x, height, p.y)
		r -= 1.0
	return Vector3(PEAK.x, height, PEAK.z)


## Smooth curve through points, resampled about every 2 m.
func _curve(points: Array) -> PackedVector3Array:
	var dense := PackedVector3Array()
	for i in points.size() - 1:
		var a: Vector3 = points[maxi(i - 1, 0)]
		var b: Vector3 = points[i]
		var c: Vector3 = points[i + 1]
		var d: Vector3 = points[mini(i + 2, points.size() - 1)]
		for k in 24:
			dense.append(b.cubic_interpolate(c, a, d, k / 24.0))
	dense.append(points[-1])
	var out := PackedVector3Array([dense[0]])
	for p in dense:
		if p.distance_to(out[-1]) >= 2.0:
			out.append(p)
	out.append(dense[-1])
	return out


func _ground_trail(flat: Array, end_height := NAN) -> PackedVector3Array:
	var pts: Array = []
	for p: Vector2 in flat:
		pts.append(Vector3(p.x, 0.0, p.y))
	var line := _curve(pts)
	var raw := PackedFloat32Array()
	for p in line:
		raw.append(base_height(p.x, p.z, false))
	for i in line.size():
		# Average along the trail, so it rolls gently instead of copying every bump.
		var sum := 0.0
		var n := 0
		for k in range(maxi(i - 12, 0), mini(i + 13, line.size())):
			sum += raw[k]
			n += 1
		line[i].y = sum / n
		if not is_nan(end_height):
			var left := (line.size() - 1 - i) * 2.0
			line[i].y = lerpf(end_height, line[i].y, smoothstep(0.0, 90.0, left))
	return line


## Spread the climbing out along a route, so no stretch is too steep to run up.
func _even_grade(line: PackedVector3Array) -> PackedVector3Array:
	for pass_ in 3:
		var old := line.duplicate()
		for i in line.size():
			var reach := mini(mini(i, line.size() - 1 - i), 12)
			var sum := 0.0
			for k in range(i - reach, i + reach + 1):
				sum += old[k].y
			line[i].y = sum / (reach * 2 + 1)
	return line


## Push the legs of a switchback apart wherever one runs close above another, so each gets a
## proper shelf instead of the cliff between them cutting into the path.
func _spread_legs(line: PackedVector3Array) -> PackedVector3Array:
	for pass_ in 30:
		var push := PackedVector3Array()
		push.resize(line.size())
		for i in line.size():
			for j in range(i + 8, line.size()):
				var apart := Vector3(line[i].x - line[j].x, 0, line[i].z - line[j].z)
				var want := minf(absf(line[i].y - line[j].y) * 2.2, 15.0)
				if apart.length() < want and apart.length() > 0.1:
					var shove := apart.normalized() * (want - apart.length()) * 0.12
					push[i] = push[i] if push[i].length() > shove.length() else shove
					push[j] = push[j] if push[j].length() > shove.length() else -shove
		for i in range(1, line.size() - 1):
			# The two ends stay put.
			var hold := smoothstep(0.0, 10.0, minf(i, line.size() - 1 - i))
			line[i] += (push[i - 1] + push[i] * 2.0 + push[i + 1]) / 4.0 * hold
	return line


func _lay_routes() -> void:
	var fork := Vector2(0, 110)
	field_trail = _ground_trail([Vector2(0, 522), Vector2(-34, 455), Vector2(24, 375), Vector2(-14, 290), Vector2(2, 236), Vector2(14, 180), fork])
	var fork_y := field_trail[-1].y

	# The winding path: back and forth across the west flank, always climbing.
	var turns := [[28.0, 50.0], [64.0, 96.0], [32.0, 140.0], [48.0, 160.0], [5.0, PLATEAU_Y]]
	var way: Array = []
	for i in turns.size() - 1:
		for k in 8:
			var t := k / 8.0
			way.append(_on_mountain(lerpf(turns[i][0], turns[i + 1][0], t), lerpf(turns[i][1], turns[i + 1][1], t)))
	way.append(_on_mountain(turns[-1][0], turns[-1][1]))
	for pass_ in 2:  # Smooth out the crags.
		for i in range(1, way.size() - 1):
			way[i] = Vector3((way[i - 1].x + way[i].x * 2.0 + way[i + 1].x) / 4.0, way[i].y, (way[i - 1].z + way[i].z * 2.0 + way[i + 1].z) / 4.0)
	plateau = _on_mountain(0.0, PLATEAU_Y) + Vector3(0, 0, 6)
	way.append(plateau + Vector3(-22, 0, 10))
	climb = _even_grade(_spread_legs(_curve(way)))
	west_trail = _ground_trail([fork, Vector2(-44, 58), Vector2(-74, 6), Vector2(-122, -30), Vector2(climb[0].x, climb[0].z)], climb[0].y)

	cave_mouth = _on_mountain(-62.0, 50.0)
	cave_exit = plateau + Vector3(18, 0, -46)
	var out_dir := Vector3(sin(deg_to_rad(62.0)), 0, cos(deg_to_rad(62.0)))
	var apron := cave_mouth + out_dir * 26.0
	east_trail = _ground_trail([fork, Vector2(70, 66), Vector2(140, 8), Vector2(214, -62), Vector2(apron.x + 8, apron.z + 22), Vector2(apron.x, apron.z), Vector2(cave_mouth.x, cave_mouth.z)], cave_mouth.y)
	for line in [west_trail, east_trail]:
		var rise: float = fork_y - line[0].y
		for i in mini(30, line.size()):
			line[i].y += rise * (1.0 - i / 30.0)

	# Inside: a short tunnel, then a crooked climb from chamber to chamber.
	var inside: Array = [cave_mouth, cave_mouth - out_dir * 32.0 + Vector3(0, 0.5, 0), Vector3(262, 50, -200),
		Vector3(238, 50, -212), Vector3(214, 54, -222), Vector3(196, 60, -226), Vector3(171, 66, -240), Vector3(177, 74, -264),
		Vector3(160, 84, -286), Vector3(138, 91, -297), Vector3(112, 98, -294), Vector3(84, 105, -280), Vector3(78, 113, -254),
		Vector3(101, 121, -242), Vector3(128, 129, -255), Vector3(122, 138, -284), Vector3(92, 146, -285), Vector3(66, 153, -264),
		Vector3(62, 163, -240), Vector3(47, 175, -225), cave_exit + Vector3(7, -7, -22), cave_exit]
	warren = _even_grade(_curve(inside))

	# The far bank: leaves the field behind the old tower and follows the gorge under the cliffs.
	var off := _along(field_trail, 0.40)
	var tower := tower_spot()
	secret_trail = _ground_trail([Vector2(off.x, off.z), Vector2(tower.x - 10, tower.z + 13), Vector2(130, 294), Vector2(215, 277), Vector2(288, 240),
		Vector2(362, 186), Vector2(412, 118), Vector2(424, 40), Vector2(446, -30), Vector2(440, -92), Vector2(430, -128), Vector2(410, -143),
		Vector2(364, -151), Vector2(apron.x, apron.z)], cave_mouth.y)
	var from := 0
	while secret_trail[from].z > 190.0:
		from += 1
	var rim := from
	while gorge_at(secret_trail[rim].x, secret_trail[rim].z) <= 0.0:
		rim += 1
	var far_rim := rim
	while gorge_at(secret_trail[far_rim].x, secret_trail[far_rim].z) > 0.0:
		far_rim += 1
	var high := secret_trail[rim].y
	for k in range(rim, secret_trail.size()):
		if k <= far_rim:
			var t := float(k - rim) / (far_rim - rim)
			secret_trail[k].y = lerpf(high, 50.5, t) - 4.0 * 4.0 * t * (1.0 - t)  # The bridge sags.
		else:
			secret_trail[k].y = lerpf(50.5, 50.0, float(k - far_rim) / (secret_trail.size() - far_rim))
	secret_trail = _join_start(secret_trail, off.y)

	# The crack beside the winding path, and the squeeze through to the upper caves.
	var turn_off := _along(climb, 0.41)
	var uphill := Vector3(PEAK.x - turn_off.x, 0, PEAK.z - turn_off.z).normalized()
	crack = turn_off + uphill * 13.0
	for k in 8:
		crack_spur.append(turn_off.lerp(crack, k / 7.0))
	var meet := warren[0]
	for q in warren:
		if q.distance_to(Vector3(66, 153, -264)) < meet.distance_to(Vector3(66, 153, -264)):
			meet = q
	crack_way = _even_grade(_curve([crack, crack + uphill * 14.0 + Vector3(0, 1, 0), Vector3(-160, 113, -226), Vector3(-130, 117, -222), Vector3(-95, 123, -232), Vector3(-60, 129, -240),
		Vector3(-20, 138, -246), Vector3(22, 145, -254), meet]))

	camps = [
		[_along(field_trail, 0.30) + Vector3(26, 0, 0), "Scouts", ["sneak", "bearer"]],
		[_along(field_trail, 0.52) + Vector3(-22, 0, 0), "Raiders", ["bearer", "chopper", "lancer"]],
		[_along(field_trail, 0.95) + Vector3(14, 0, 6), "Fork camp", ["mauler", "sneak", "chopper"]],
		[_along(west_trail, 0.62) + Vector3(-15, 0, -8), "Ambush", ["sneak", "lancer", "greybeard"]],
		[_along(climb, 0.47), "Switchback guard", ["mauler", "lancer", "bearer"]],
		[_along(east_trail, 0.55) + Vector3(16, 0, 8), "Wood cutters", ["chopper", "greybeard", "bearer"]],
		[_along(warren, 0.40), "Lower warren", ["sneak", "bearer", "mauler", "lancer"]],
		[_along(warren, 0.75), "Upper warren", ["bearer", "mauler", "greybeard", "sneak", "chopper", "lancer"]],
	]


## The old tower in the field; the overgrown trail starts behind it.
func tower_spot() -> Vector3:
	return _along(field_trail, 0.45) + Vector3(48, 0, 0)


func _join_start(line: PackedVector3Array, y: float) -> PackedVector3Array:
	var rise := y - line[0].y
	for i in mini(30, line.size()):
		line[i].y += rise * (1.0 - i / 30.0)
	return line


func _along(line: PackedVector3Array, t: float) -> Vector3:
	return line[clampi(int(t * (line.size() - 1)), 0, line.size() - 1)]


static func length_of(line: PackedVector3Array) -> float:
	var total := 0.0
	for i in line.size() - 1:
		total += line[i].distance_to(line[i + 1])
	return total


## Steepest stretch of a route in degrees, measured over about 10 m.
static func steepest(line: PackedVector3Array) -> float:
	var most := 0.0
	for i in line.size() - 5:
		var d := line[i + 5] - line[i]
		most = maxf(most, absf(rad_to_deg(atan2(d.y, Vector2(d.x, d.z).length()))))
	return most


# --- Ground ------------------------------------------------------------------

func _shape_ground() -> void:
	_h.resize(COLS * ROWS)
	_near.resize(COLS * ROWS)
	_near.fill(999.0)
	_trail_h.resize(COLS * ROWS)
	_trail_w.resize(COLS * ROWS)
	_worn.resize(COLS * ROWS)
	for r in ROWS:
		for c in COLS:
			_h[r * COLS + c] = base_height(ORIGIN.x + c * CELL, ORIGIN.y + r * CELL)
	var doorstep := PackedVector3Array()
	for k in 24:
		doorstep.append(plateau.lerp(cave_exit, k / 23.0))
	for line: PackedVector3Array in [field_trail, west_trail, climb, east_trail, doorstep, secret_trail, crack_spur]:
		var worn := 0.22 if line == secret_trail or line == crack_spur else 1.0
		for k in range(0, line.size()):
			var p := line[k]
			if gorge_at(p.x, p.z) < 0.04:  # A bridge carries the trail across.
				_stamp(p, worn)
	# Calmer slopes near the trails, so a path doesn't end up in a slot between spurs.
	for r in ROWS:
		for c in COLS:
			var i := r * COLS + c
			if _near[i] < 48.0:
				var x := ORIGIN.x + c * CELL
				var z := ORIGIN.y + r * CELL
				_h[i] -= _crags(x, z, _crest_at(x, z).x) * (1.0 - smoothstep(14.0, 48.0, _near[i]))
	for i in _h.size():
		if _near[i] < 16.0:
			_h[i] = lerpf(_trail_h[i] / _trail_w[i], _h[i], smoothstep(5.0, 16.0, _near[i]))
	# No bank poking up through the decks of the bridges.
	for line: PackedVector3Array in [field_trail, secret_trail]:
		for p in _over_gorge(line):
			if gorge_at(p.x, p.z) <= 0.0:
				continue
			for r in range(int((p.z - ORIGIN.y) / CELL) - 1, int((p.z - ORIGIN.y) / CELL) + 3):
				for c in range(int((p.x - ORIGIN.x) / CELL) - 1, int((p.x - ORIGIN.x) / CELL) + 3):
					if Vector2(ORIGIN.x + c * CELL - p.x, ORIGIN.y + r * CELL - p.z).length() < 5.0:
						_h[r * COLS + c] = minf(_h[r * COLS + c], p.y - 0.15)
	for r in ROWS:
		for c in COLS:
			var d := Vector2(ORIGIN.x + c * CELL - plateau.x, ORIGIN.y + r * CELL - plateau.z).length()
			if d < 50.0:
				var i := r * COLS + c
				# Leave the cave doorway, which is already level, alone.
				_h[i] = lerpf(PLATEAU_Y, _h[i], smoothstep(PLATEAU_RADIUS, 50.0, d))


func _stamp(p: Vector3, worn: float) -> void:
	var c0 := int((p.x - ORIGIN.x) / CELL)
	var r0 := int((p.z - ORIGIN.y) / CELL)
	for r in range(maxi(r0 - 12, 0), mini(r0 + 14, ROWS)):
		for c in range(maxi(c0 - 12, 0), mini(c0 + 14, COLS)):
			var d := Vector2(ORIGIN.x + c * CELL - p.x, ORIGIN.y + r * CELL - p.z).length()
			var i := r * COLS + c
			if d < _near[i]:
				_near[i] = d
				_worn[i] = worn
			# Mostly the closest point's height, but shared between both legs of a hairpin.
			var share := 1.0 / pow(d * d + 1.0, 2.0)
			_trail_h[i] += p.y * share
			_trail_w[i] += share


func height_at(x: float, z: float) -> float:
	var fx := clampf((x - ORIGIN.x) / CELL, 0.0, COLS - 1.001)
	var fz := clampf((z - ORIGIN.y) / CELL, 0.0, ROWS - 1.001)
	var i := int(fz) * COLS + int(fx)
	var tx := fx - int(fx)
	var tz := fz - int(fz)
	return lerpf(lerpf(_h[i], _h[i + 1], tx), lerpf(_h[i + COLS], _h[i + COLS + 1], tx), tz)


func trail_distance(x: float, z: float) -> float:
	var c := clampi(roundi((x - ORIGIN.x) / CELL), 0, COLS - 1)
	var r := clampi(roundi((z - ORIGIN.y) / CELL), 0, ROWS - 1)
	return _near[r * COLS + c]


## How beaten the closest trail is: 1 is bare dirt, low is overgrown.
func trail_worn(x: float, z: float) -> float:
	return _worn[clampi(roundi((z - ORIGIN.y) / CELL), 0, ROWS - 1) * COLS + clampi(roundi((x - ORIGIN.x) / CELL), 0, COLS - 1)]


## 1 deep in the woods, 0 in the open.
func forest_at(x: float, z: float) -> float:
	var edge := z + _low.get_noise_2d(x * 2.0, z * 2.0) * 60.0
	return smoothstep(250.0, 205.0, edge) * smoothstep(-470.0, -380.0, z)


## How level the slope is over about 25 m (1 = flat), so snow lies in broad fields
## instead of speckling every facet.
func _broad_slope(x: float, z: float) -> float:
	const R := 12.0
	return Vector3(height_at(x - R, z) - height_at(x + R, z), R * 2.0, height_at(x, z - R) - height_at(x, z + R)).normalized().y


func _ground_color(p: Vector3, normal: Vector3, broad: float) -> Color:
	var patch := _mid.get_noise_2d(p.x * 1.6, p.z * 1.6) * 0.9 + 0.5
	var c := GOLD.lerp(GREEN, clampf(patch, 0.0, 1.0))
	c = c.lerp(FOREST_FLOOR, forest_at(p.x, p.z) * lerpf(0.85, 0.35, far_bank_at(p.x, p.z)))
	var rocky := smoothstep(0.84, 0.70, normal.y)
	rocky = maxf(rocky, smoothstep(170.0, 250.0, p.y + patch * 30.0))
	c = c.lerp(ROCK.lerp(ROCK_DARK, clampf(patch, 0.0, 1.0)), rocky)
	c = c.lerp(SNOW, smoothstep(315.0, 355.0, p.y + patch * 50.0) * smoothstep(0.36, 0.50, lerpf(broad, normal.y, 0.25) + smoothstep(380.0, 620.0, p.y) * 0.10))
	c = c.lerp(DIRT, smoothstep(5.5, 2.5, trail_distance(p.x, p.z)) * 0.85 * trail_worn(p.x, p.z))
	return Art.shade(c, 0.93 + _mid.get_noise_2d(p.x * 5.0, p.z * 5.0) * 0.16).srgb_to_linear()


## Gap in the ground where a tunnel comes out.
func _is_doorway(p: Vector3) -> bool:
	for line in [[cave_mouth, warren[10]], [cave_exit, warren[warren.size() - 11]], [crack, crack_way[8]]]:
		var a: Vector3 = line[0]
		var b: Vector3 = line[1]
		var near := Geometry3D.get_closest_point_to_segment(Vector3(p.x, a.y, p.z), a, Vector3(b.x, a.y, b.z))
		if Vector2(near.x - p.x, near.z - p.z).length() < 4.4 and p.y > a.y + 0.6 and p.y < a.y + 7.0:
			return true
	return false


func _build_ground() -> void:
	for cz in range(0, ROWS - 1, CHUNK):
		for cx in range(0, COLS - 1, CHUNK):
			var mesh := Faces.new()
			for r in range(cz, mini(cz + CHUNK, ROWS - 1)):
				for c in range(cx, mini(cx + CHUNK, COLS - 1)):
					var a := _point(c, r)
					var b := _point(c + 1, r)
					var d := _point(c, r + 1)
					var e := _point(c + 1, r + 1)
					for tri in ([[a, b, d], [b, e, d]] if (r + c) % 2 == 0 else [[a, b, e], [a, e, d]]):
						var mid: Vector3 = (tri[0] + tri[1] + tri[2]) / 3.0
						if _is_doorway(mid):
							continue
						var n: Vector3 = (tri[0] - tri[2]).cross(tri[0] - tri[1]).normalized()
						mesh.add(tri[0], tri[1], tri[2], Vector3.UP, _ground_color(mid, n if n.y > 0.0 else -n, _broad_slope(mid.x, mid.z)))
			mesh.commit(self, _vertex_mat)
			if solid:
				solids.faces(mesh.verts)


func _point(c: int, r: int) -> Vector3:
	return Vector3(ORIGIN.x + c * CELL, _h[r * COLS + c], ORIGIN.y + r * CELL)


## Collects flat-shaded triangles.
class Faces:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()

	## Adds a triangle that faces roughly toward `out`.
	func add(a: Vector3, b: Vector3, c: Vector3, out: Vector3, color: Color) -> void:
		var n := (a - c).cross(a - b).normalized()
		if n.dot(out) < 0.0:
			n = -n
			verts.append_array([a, c, b])
		else:
			verts.append_array([a, b, c])
		for k in 3:
			normals.append(n)
			colors.append(color)

	func commit(parent: Node, material: Material) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		if not verts.is_empty():
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = verts
			arrays[Mesh.ARRAY_NORMAL] = normals
			arrays[Mesh.ARRAY_COLOR] = colors
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			mi.mesh = mesh
		mi.material_override = material
		parent.add_child(mi)
		return mi


# --- The warren --------------------------------------------------------------

## The caves are one solid block of "rock or air" samples, carved by chambers and tunnels, then
## skinned. Grid corner, sample spacing and size:
const CAVE_AT := Vector3(-232.0, -32.0, -336.0)
const GRAIN := 2.5
const CAVE_N := Vector3i(236, 100, 72)

## Chambers as [middle, radii]. They overlap into one crooked system; the deepest parts drop
## far below the entrance.
const CHAMBERS := [
	[Vector3(236, 38, -214), Vector3(30, 34, 25)],    # Gate hall, where the corridor ends.
	[Vector3(217, 58, -230), Vector3(33, 46, 26)],    # Keeps the two wide open to each other.
	[Vector3(194, 72, -246), Vector3(39, 92, 31)],    # The chasm: the corridor opens onto its full height.
	[Vector3(146, 122, -264), Vector3(27, 34, 25)],   # High opening from the chasm into the great hall.
	[Vector3(142, 44, -226), Vector3(30, 26, 21)],    # Low side gallery.
	[Vector3(152, 90, -300), Vector3(27, 28, 22)],    # Grotto.
	[Vector3(112, 92, -270), Vector3(38, 66, 33)],    # Great hall, lower part.
	[Vector3(88, 140, -260), Vector3(33, 40, 34)],    # Great hall, upper part.
	[Vector3(22, 147, -254), Vector3(27, 19, 19)],    # Hanging gallery, toward the crack.
	[Vector3(-58, 133, -240), Vector3(25, 16, 18)],   # Bone cave.
	[Vector3(-130, 121, -222), Vector3(15, 10, 11)],  # Squeeze behind the crack.
]
## Rock left standing: [x, z, radius, top]. The low ones carry goblin platforms.
const PILLARS := [
	[192.0, -246.0, 7.0, 54.0], [104.0, -266.0, 7.5, 97.0], [140.0, -268.0, 4.5, 400.0], [216.0, -240.0, 4.0, 400.0],
	[228.0, -197.0, 3.5, 400.0], [70.0, -274.0, 4.0, 400.0], [155.0, -226.0, 4.5, 400.0], [160.0, -306.0, 3.5, 400.0],
	[30.0, -262.0, 3.0, 400.0], [-66.0, -246.0, 3.0, 400.0],
]
## Stretches of the way through that run over natural rock bridges instead of planks.
const ROCK_WAYS := [[0.16, 0.22], [0.36, 0.44], [0.55, 0.60], [0.72, 0.79]]


func _cave_index(p: Vector3) -> int:
	var q := (p - CAVE_AT) / GRAIN
	var x := roundi(q.x)
	var y := roundi(q.y)
	var z := roundi(q.z)
	if x < 1 or y < 1 or z < 1 or x >= CAVE_N.x - 1 or y >= CAVE_N.y - 1 or z >= CAVE_N.z - 1:
		return -1
	return (y * CAVE_N.z + z) * CAVE_N.x + x


## Roughly how far into rock a spot is, in meters. Below 0 is open cave.
func cave_value(p: Vector3) -> float:
	var i := _cave_index(p)
	return 99.0 if i < 0 else _cave[i]


func is_chamber(p: Vector3) -> bool:
	for c in CHAMBERS:
		if ((p + Vector3(0, 2, 0) - c[0]) / c[1]).length() < 1.0:
			return true
	return false


func in_cave(p: Vector3) -> bool:
	return cave_value(p) < 0.5 and height_at(p.x, p.z) > p.y + 1.0


## Run `work` on every sample in a box: work.call(index, position).
func _each_sample(low: Vector3, high: Vector3, work: Callable) -> void:
	var a := Vector3i(((low - CAVE_AT) / GRAIN).floor()).clamp(Vector3i.ONE, CAVE_N - Vector3i.ONE * 2)
	var b := Vector3i(((high - CAVE_AT) / GRAIN).ceil()).clamp(Vector3i.ONE, CAVE_N - Vector3i.ONE * 2)
	for y in range(a.y, b.y + 1):
		for z in range(a.z, b.z + 1):
			var row := (y * CAVE_N.z + z) * CAVE_N.x
			for x in range(a.x, b.x + 1):
				work.call(row + x, CAVE_AT + Vector3(x, y, z) * GRAIN)


func _carve_caves() -> void:
	_cave.resize(CAVE_N.x * CAVE_N.y * CAVE_N.z)
	_cave.fill(99.0)
	for c in CHAMBERS:
		var mid: Vector3 = c[0]
		var size: Vector3 = c[1]
		var small := minf(size.x, minf(size.y, size.z))
		_each_sample(mid - size * 1.3, mid + size * 1.3, func(i: int, p: Vector3) -> void:
			# Big lumps, plus layered shelves that make ledges.
			var lumps := _mid.get_noise_3d(p.x * 1.3, p.y * 1.3, p.z * 1.3) * small * 0.42
			var shelves := _mid.get_noise_3d(p.x * 2.2, p.y * 6.5, p.z * 2.2) * 4.0
			var d := (((p - mid) / size).length() - 1.0) * small + lumps + shelves
			var old := _cave[i]
			var h := clampf(0.5 + 0.5 * (old - d) / 6.0, 0.0, 1.0)
			_cave[i] = lerpf(old, d, h) - 6.0 * h * (1.0 - h))
	for pillar in PILLARS:
		var r: float = pillar[2]
		var top: float = minf(pillar[3], 210.0)
		_each_sample(Vector3(pillar[0] - r * 2.4, CAVE_AT.y, pillar[1] - r * 2.4), Vector3(pillar[0] + r * 2.4, top + 4.0, pillar[1] + r * 2.4), func(i: int, p: Vector3) -> void:
			var lean := _mid.get_noise_2d(p.y * 1.5, pillar[0]) * 5.0
			var thick: float = r * (1.0 + _mid.get_noise_3d(p.x * 2.0, p.y * 3.0, p.z * 2.0) * 0.7)
			var rock := minf(thick - Vector2(p.x - pillar[0] - lean, p.z - pillar[1]).length(), top - p.y)
			_cave[i] = maxf(_cave[i], rock))
	for stretch in ROCK_WAYS:
		for k in range(int(stretch[0] * warren.size()), int(stretch[1] * warren.size())):
			var mid := warren[k] - Vector3(0, 5.0, 0)
			var r := 4.6 + _mid.get_noise_1d(k * 14.0) * 1.6
			_each_sample(mid - Vector3.ONE * 7.0, mid + Vector3.ONE * 7.0, func(i: int, p: Vector3) -> void:
				_cave[i] = maxf(_cave[i], r - p.distance_to(mid)))
	# Walking room along every way through, with a level floor wherever there is rock below.
	var closest := {}
	for line in [warren, crack_way]:
		var pts: PackedVector3Array = line.duplicate()
		# Run on out past the openings, so they cut cleanly through the mountainside.
		for end in [[0, 3], [pts.size() - 1, pts.size() - 4]]:
			if line == crack_way and end[0] > 0:
				continue
			var out := pts[end[0]] - pts[end[1]]
			out.y = 0.0
			for k in range(1, 5):
				pts.append(line[end[0]] + out.normalized() * 2.0 * k)
		for q: Vector3 in pts:
			_each_sample(q - Vector3(7, 3, 7), q + Vector3(7, 10, 7), func(i: int, p: Vector3) -> void:
				var d := Vector3(p.x - q.x, (p.y - q.y - 2.4) * 0.9, p.z - q.z).length()
				if not closest.has(i) or d < closest[i][0]:
					closest[i] = [d, q.y - 0.2 - p.y])
	for i: int in closest:
		_cave[i] = minf(_cave[i], maxf(closest[i][0] - 4.5, closest[i][1]))


func _cave_color(p: Vector3) -> Color:
	var t := _mid.get_noise_3d(p.x * 3.0, p.y * 3.0, p.z * 3.0)
	# Colder and darker toward the bottom.
	var c := CAVE_ROCK.lerp(Color(0.30, 0.33, 0.40), smoothstep(45.0, -10.0, p.y) * 0.7)
	return Art.shade(c, 0.85 + t * 0.5).srgb_to_linear()


func _build_cave() -> void:
	var skin := Faces.new()
	var corners := {}
	var row := CAVE_N.x
	var layer := CAVE_N.x * CAVE_N.z
	var mouths := [cave_mouth, cave_exit, crack]
	# Each step from air to rock gets a four-sided patch between the surrounding cells.
	var o := Vector3.ZERO
	var l := Vector3.LEFT
	var d := Vector3.DOWN
	var f := Vector3.FORWARD
	var sides := []
	for face in [[Vector3.RIGHT, o, f, f + d, d], [l, l, l + f, l + f + d, l + d], [Vector3.BACK, o, l, l + d, d],
			[f, f, f + l, f + l + d, f + d], [Vector3.UP, o, l, l + f, f], [d, d, d + l, d + l + f, d + f]]:
		var steps: Array = []
		for v: Vector3 in face:
			steps.append(roundi(v.x) + roundi(v.z) * row + roundi(v.y) * layer)
		# Which way round the corners run, seen from the air side.
		var turn := signf((face[1] - face[3]).cross(face[1] - face[2]).dot(-face[0]))
		sides.append([steps[0], face[0], steps.slice(1), turn])
	for i in _cave.size():
		if _cave[i] >= 0.0:
			continue
		for side in sides:
			if _cave[i + side[0]] < 0.0:
				continue
			var q: Array = []
			for cell: int in side[2]:
				if not corners.has(i + cell):
					corners[i + cell] = _cave_corner(i + cell)
				q.append(corners[i + cell])
			var mid: Vector3 = (q[0] + q[1] + q[2] + q[3]) / 4.0
			var outside := false
			for m: Vector3 in mouths:
				if mid.distance_to(m) < 18.0 and mid.y > height_at(mid.x, mid.z) - 0.1:
					outside = true
			if outside:
				continue
			var air: Vector3 = -side[1]
			var c := _cave_color(mid)
			for tri in [[q[0], q[1], q[2]], [q[0], q[2], q[3]]]:
				skin.add(tri[0], tri[1], tri[2], (tri[0] - tri[2]).cross(tri[0] - tri[1]) * side[3], c)
			_walls.append([mid, (q[2] - q[0]).cross(q[3] - q[1]).normalized() * signf((q[2] - q[0]).cross(q[3] - q[1]).dot(air))])
	skin.commit(self, _vertex_mat)
	if solid:
		solids.faces(skin.verts)
	# Black water at the bottom of the chasm.
	var pool := Faces.new()
	var c := Color(0.10, 0.17, 0.22).srgb_to_linear()
	pool.add(Vector3(150, -9, -285), Vector3(262, -9, -285), Vector3(150, -9, -195), Vector3.UP, c)
	pool.add(Vector3(262, -9, -285), Vector3(262, -9, -195), Vector3(150, -9, -195), Vector3.UP, c)
	pool.commit(self, _vertex_mat)

	var town := Node3D.new()
	add_child(town)
	_build_boardwalk(town, warren)
	_build_boardwalk(town, crack_way)
	_build_hanging_town(town)
	if solid:
		solids.parts(town, Solids.WORLD)
	Art.bake(town)
	for mouth in [[cave_mouth, warren[8]], [cave_exit, warren[warren.size() - 9]]]:
		_build_mouth(mouth[0], mouth[1])


## Where the rock face passes through one cell: the middle of its edge crossings.
func _cave_corner(i: int) -> Vector3:
	var row := CAVE_N.x
	var layer := CAVE_N.x * CAVE_N.z
	var at := CAVE_AT + Vector3(i % row, i / layer, (i % layer) / row) * GRAIN
	var sum := Vector3.ZERO
	var n := 0
	for edge in [[1, Vector3.RIGHT, row, Vector3.BACK, layer, Vector3.UP], [row, Vector3.BACK, 1, Vector3.RIGHT, layer, Vector3.UP], [layer, Vector3.UP, 1, Vector3.RIGHT, row, Vector3.BACK]]:
		for k in 4:
			var j: int = i + (edge[2] if k & 1 else 0) + (edge[4] if k & 2 else 0)
			var a := _cave[j]
			var b := _cave[j + edge[0]]
			if (a < 0.0) != (b < 0.0):
				var base: Vector3 = (edge[3] if k & 1 else Vector3.ZERO) + (edge[5] if k & 2 else Vector3.ZERO)
				sum += base + edge[1] * clampf(a / (a - b), 0.05, 0.95)
				n += 1
	return at + sum / maxi(n, 1) * GRAIN


## How far down from here to rock, up to a limit.
func _drop(p: Vector3, limit := 60.0) -> float:
	var d := 1.0
	while d < limit and cave_value(p - Vector3(0, d, 0)) < 0.0:
		d += 1.5
	return d


## Crooked planks wherever a way through has no rock under it. Posts where they reach the
## bottom; otherwise it hangs from ropes.
func _build_boardwalk(town: Node3D, line: PackedVector3Array) -> void:
	var boarded := PackedByteArray()
	boarded.resize(line.size())
	for i in range(3, line.size() - 1):
		var p := line[i]
		var ahead := (line[i + 1] - line[i - 1]).normalized()
		var basis_ := Basis.looking_at(ahead)
		var right := basis_.x
		if i % 13 == 0:
			_lantern(p + right * (2.0 if i % 2 == 0 else -2.0) + Vector3(0, 2.6, 0), true, 0.9)
		var deep := minf(_drop(p), minf(_drop(p + right * 1.5), _drop(p - right * 1.5)))
		if maxf(_drop(p), maxf(_drop(p + right * 1.5), _drop(p - right * 1.5))) < 2.0:
			continue
		boarded[i] = 1
		for k in 2:
			var plank := Art.box(town, Vector3(_rng.randf_range(3.2, 4.6), 0.14, 0.86), Vector3.ZERO,
				Art.shade(WOOD, snappedf(_rng.randf_range(0.65, 1.1), 0.1)))
			plank.transform = Transform3D(basis_ * Basis.from_euler(Vector3(0, _rng.randf_range(-0.09, 0.09), _rng.randf_range(-0.05, 0.05))),
				p + ahead * (k * 1.0) + Vector3(0, -0.07, 0))
			plank.set_meta("soft", true)
		if i % 3 != 0:
			continue
		for side in [-1.0, 1.0]:
			var foot: Vector3 = p + right * side * 1.9
			var rail := Art.cylinder(town, 0.07, 0.06, 1.0, Vector3.ZERO, WOOD_DARK, 4)
			Art.place_between(rail, foot, foot + Vector3(_rng.randf_range(-0.2, 0.2), 1.2, _rng.randf_range(-0.2, 0.2)))
			if _rng.randf() > 0.15:
				var rope := Art.cylinder(town, 0.035, 0.035, 1.0, Vector3.ZERO, Color(0.55, 0.47, 0.33), 4)
				Art.place_between(rope, foot + Vector3(0, 1.1, 0), foot + (line[mini(i + 3, line.size() - 1)] - p) + Vector3(0, 1.1, 0))
			if i % 6 == 0:
				if deep < 45.0:
					var post := Art.cylinder(town, _rng.randf_range(0.16, 0.28), 0.14, 1.0, Vector3.ZERO, WOOD_DARK, 5)
					Art.place_between(post, foot - Vector3(_rng.randf_range(-1.5, 1.5), _drop(foot) + 1.0, _rng.randf_range(-1.5, 1.5)), foot)
				else:
					var up := 2.0
					while up < 60.0 and cave_value(foot + Vector3(0, up, 0)) < 0.0:
						up += 2.0
					var rope := Art.cylinder(town, 0.06, 0.06, 1.0, Vector3.ZERO, Color(0.55, 0.47, 0.33), 4)
					Art.place_between(rope, foot, foot + Vector3(0, up + 1.0, 0))
		var brace := Art.cylinder(town, 0.09, 0.09, 1.0, Vector3.ZERO, WOOD_DARK, 4)
		Art.place_between(brace, p - right * 1.9 - Vector3(0, 0.3, 0), p + right * 1.9 - Vector3(0, 0.3, 0))
	# Smooth underfoot the whole way, over planks and bare rock alike.
	var ramp := _tucked(line)
	var from := 0
	for i in range(1, line.size()):
		if i == line.size() - 1 or boarded[i] != boarded[from]:
			_walkway(ramp, 1.9, 0.0, boarded[from] == 0, from, i)
			from = i


## The same line with both ends dipping into the ground, so there's no step onto it.
func _tucked(line: PackedVector3Array) -> PackedVector3Array:
	var out := line.duplicate()
	out[0].y -= 0.7
	out[-1].y -= 0.7
	return out


func _walkway(line: PackedVector3Array, half_width: float, lift := 0.0, banks := false, from := 0, to := -1) -> void:
	if solid and line.size() > 1:
		solids.strip(line, half_width, lift, banks, from, to)


func _way_distance(p: Vector3) -> float:
	var near := 999.0
	for line: PackedVector3Array in [warren, crack_way]:
		for k in range(0, line.size(), 2):
			near = minf(near, p.distance_to(line[k] + Vector3(0, 1.5, 0)))
	return near


## Platforms, huts, bridges and dripstone, scattered over whatever shape the rock took.
func _build_hanging_town(town: Node3D) -> void:
	for spot in [[Vector3(230, 37, -226), 8.0], [Vector3(192, 55, -246), 9.5], [Vector3(206, 22, -250), 7.0], [Vector3(140, 40, -224), 8.0], [Vector3(104, 98.5, -266), 11.5],
			[Vector3(92, 124, -262), 7.5], [Vector3(202, 92, -262), 7.0], [Vector3(180, 118, -244), 6.5], [Vector3(150, 112, -262), 6.0], [Vector3(150, 80, -303), 6.5], [Vector3(116, 62, -268), 10.0], [Vector3(22, 137, -256), 7.0]]:
		var mid: Vector3 = spot[0]
		var radius: float = spot[1]
		for ring in 2:
			for k in 14:
				var a := TAU * k / 14.0 + _rng.randf_range(-0.1, 0.1)
				var board := Art.box(town, Vector3(radius * _rng.randf_range(0.36, 0.5), 0.25, radius * _rng.randf_range(0.45, 0.7)), Vector3.ZERO, Art.shade(WOOD, snappedf(_rng.randf_range(0.6, 1.05), 0.1)))
				board.position = mid + Vector3(cos(a), 0, sin(a)) * radius * (0.26 + ring * 0.44) + Vector3(0, _rng.randf_range(-0.15, 0.15), 0)
				board.rotation.y = PI / 2.0 - a + _rng.randf_range(-0.2, 0.2)
		for k in 5:
			var a := TAU * k / 5.0 + radius
			var top := mid + Vector3(cos(a), 0, sin(a)) * radius * 0.8
			var post := Art.cylinder(town, 0.4, 0.26, 1.0, Vector3.ZERO, WOOD_DARK, 6)
			Art.place_between(post, top - Vector3(_rng.randf_range(-1.5, 1.5), _drop(top) + 1.0, _rng.randf_range(-1.5, 1.5)), top)
		for k in 2 + int(radius / 4.0):
			var a := TAU * k / (2 + int(radius / 4.0)) + _rng.randf_range(-0.4, 0.4)
			_hut(town, mid + Vector3(cos(a), 0, sin(a)) * radius * 0.6, a)
		_lantern(mid + Vector3(0, 4.5, 0), true, 1.8)
		# A rope bridge to the nearest bit of the way through at about this height.
		var link := Vector3.INF
		for p in warren:
			if absf(p.y - mid.y) < 9.0 and Vector2(p.x - mid.x, p.z - mid.z).length() > radius + 3.0 and p.distance_to(mid) < link.distance_to(mid):
				link = p
		if link != Vector3.INF and link.distance_to(mid) < 45.0:
			var flat := Vector3(link.x - mid.x, 0, link.z - mid.z).normalized()
			_bridge(town, link - flat * 2.0, mid + flat * radius * 0.95)  # From the edge of the way, not across it.
	# Fires hung high in the chasm, so its full height shows from the end of the corridor.
	for at in [Vector3(200, 128, -250), Vector3(188, 146, -240), Vector3(160, 128, -262)]:
		_lantern(at, true, 1.9)
	var picks := _walls.duplicate()
	var mixed := RandomNumberGenerator.new()
	mixed.seed = 5
	var huts: Array = []
	var bridges := 0
	for n in 9000:
		var pick: Array = picks[mixed.randi() % picks.size()]
		var at: Vector3 = pick[0]
		var face: Vector3 = pick[1]
		if not is_chamber(at * 0.9 + (at + face * 12.0) * 0.1) or _way_distance(at) < 7.5:
			continue
		if face.y < -0.75 and n % 5 == 0:
			_spike(town, at, -1.0, _rng.randf_range(3.0, 11.0))
		elif face.y > 0.8 and n % 5 == 0:
			_spike(town, at, 1.0, _rng.randf_range(1.5, 6.0))
		elif absf(face.y) < 0.35 and huts.size() < 70 and at.y > -2.0:
			var crowded := false
			for h: Vector3 in huts:
				crowded = crowded or h.distance_to(at) < 5.5
			if crowded:
				continue
			huts.append(at)
			var flat := Vector3(face.x, 0, face.z).normalized()
			var stand := at + flat * 1.7
			_hut(town, stand, atan2(flat.z, flat.x))
			var strut := Art.cylinder(town, 0.16, 0.16, 1.0, Vector3.ZERO, WOOD_DARK, 5)
			Art.place_between(strut, stand, stand - flat * 4.0 - Vector3(0, 5.0, 0))
			if huts.size() % 3 == 0:
				_lantern(stand + flat * 2.6 + Vector3(0, 1.6, 0), false)
			# Now and then, a rope bridge straight across to the facing wall.
			if bridges < 9:
				var reach := 4.0
				while reach < 50.0 and cave_value(stand + flat * reach) < 0.0:
					reach += 1.5
				var clear := reach > 14.0 and reach < 48.0
				for k in 8:
					clear = clear and _way_distance(stand + flat * reach * (k + 0.5) / 8.0) > 6.0
				if clear:
					bridges += 1
					_bridge(town, stand + flat * 1.6, stand + flat * reach)


func _spike(town: Node3D, at: Vector3, up: float, tall: float) -> void:
	var tip := at + Vector3(_rng.randf_range(-0.4, 0.4), up * tall, _rng.randf_range(-0.4, 0.4))
	var spike := Art.cylinder(town, tall * 0.16 + 0.3, 0.05, 1.0, Vector3.ZERO, Art.shade(CAVE_ROCK, _rng.randf_range(0.75, 1.0)), 5)
	Art.place_between(spike, at - Vector3(0, up * 1.0, 0), tip)


func _hut(town: Node3D, at: Vector3, facing: float) -> void:
	var hut := Node3D.new()
	hut.position = at
	hut.rotation = Vector3(_rng.randf_range(-0.06, 0.06), PI / 2.0 - facing, _rng.randf_range(-0.08, 0.08))
	hut.scale = Vector3.ONE * _rng.randf_range(0.85, 1.25)
	town.add_child(hut)
	Art.box(hut, Vector3(3.6, 0.2, 3.6), Vector3(0, 0, 0), WOOD_DARK)
	Art.box(hut, Vector3(2.5, 2.0, 2.3), Vector3(0, 1.1, 0), Art.shade(WOOD, _rng.randf_range(0.7, 1.0)))
	Art.box(hut, Vector3(0.8, 1.3, 0.1), Vector3(0.2, 0.8, 1.17), Color(0.09, 0.07, 0.07))
	Art.box(hut, Vector3(2.0, 0.14, 3.0), Vector3(-0.8, 2.45, 0), Color(0.45, 0.36, 0.22), Vector3(0, 0, 33))
	Art.box(hut, Vector3(2.0, 0.14, 3.0), Vector3(0.8, 2.45, 0), Color(0.39, 0.31, 0.20), Vector3(0, 0, -36))


func _bridge(town: Node3D, a: Vector3, b: Vector3) -> void:
	var n := maxi(int(a.distance_to(b) / 0.8), 2)
	var sag := a.distance_to(b) * 0.09
	var last := a
	var walk := PackedVector3Array()
	for i in n + 1:
		var t := float(i) / n
		var p := a.lerp(b, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0)
		var dir := (b - a).normalized()
		walk.append(p)
		if i > 0:
			var plank := Art.box(town, Vector3(2.0, 0.1, 0.6), Vector3.ZERO, Art.shade(WOOD, snappedf(_rng.randf_range(0.7, 1.1), 0.1)))
			plank.transform = Transform3D(Basis.looking_at((p - last).normalized()) * Basis(Vector3.UP, _rng.randf_range(-0.1, 0.1)), p)
			plank.set_meta("soft", true)
			for side in [-1.0, 1.0]:
				var off: Vector3 = Vector3(-dir.z, 0, dir.x).normalized() * side * 1.0 + Vector3(0, 1.0, 0)
				var rope := Art.cylinder(town, 0.03, 0.03, 1.0, Vector3.ZERO, Color(0.55, 0.47, 0.33), 4)
				Art.place_between(rope, last + off, p + off)
		last = p
	_walkway(walk, 1.0, 0.05)


func _lantern(at: Vector3, bright: bool, size := 1.0) -> void:
	var ball := Art.sphere(self, 0.24 * size, at, FIRE, Vector3(1, 1.3, 1), 6)
	ball.material_override = Art.glow(FIRE, 3.0)
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if bright:
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.74, 0.46)
		light.light_energy = 5.0 * size
		light.omni_range = 30.0 * size
		light.omni_attenuation = 0.8
		light.position = at
		add_child(light)


## Timber frame, skull totems and fires around a tunnel opening.
func _build_mouth(at: Vector3, inward: Vector3) -> void:
	var dir := inward - at
	dir.y = 0.0
	dir = dir.normalized()
	var frame := Node3D.new()
	add_child(frame)
	frame.transform = Transform3D(Basis.looking_at(dir), at)
	for side in [-1.0, 1.0]:
		for k in 5:
			var rock := Art.sphere(frame, _rng.randf_range(1.5, 2.5), Vector3(side * _rng.randf_range(4.6, 6.2), k * 1.7, -1.5 - k * 0.9), Art.shade(ROCK_DARK, _rng.randf_range(0.8, 1.15)), Vector3(1.1, 0.9, 1.3), 5)
			rock.rotation.y = _rng.randf() * TAU
		Art.box(frame, Vector3(0.6, 7.0, 0.6), Vector3(side * 3.6, 3.3, 0.6), WOOD_DARK, Vector3(0, 8, side * 5))
		Art.cylinder(frame, 0.1, 0.1, 3.4, Vector3(side * 5.4, 1.7, 3.6), WOOD, 5)
		Art.sphere(frame, 0.42, Vector3(side * 5.4, 3.7, 3.6), Color(0.85, 0.82, 0.72), Vector3(0.9, 1.1, 1.0), 6)
		for horn in [-1.0, 1.0]:
			Art.cylinder(frame, 0.12, 0.0, 0.9, Vector3(side * 5.4 + horn * 0.5, 4.1, 3.6), Color(0.75, 0.70, 0.58), 5, Vector3(0, 0, -horn * 40))
	for k in 4:
		var rock := Art.sphere(frame, 2.4, Vector3(-4.2 + k * 2.8, 8.0 + (0.8 if k in [1, 2] else 0.0), -3.4), Art.shade(ROCK_DARK, _rng.randf_range(0.85, 1.1)), Vector3(1.3, 0.85, 1.2), 5)
		rock.rotation.y = _rng.randf() * TAU
	Art.box(frame, Vector3(9.2, 0.7, 0.8), Vector3(0, 6.6, 0.6), WOOD_DARK, Vector3(0, 0, 3))
	Art.box(frame, Vector3(7.0, 0.4, 0.5), Vector3(0.3, 5.7, 0.8), WOOD, Vector3(0, 0, -5))
	if solid:
		solids.parts(frame)
	Art.bake(frame)
	for side in [-1.0, 1.0]:
		_lantern(at + frame.basis * Vector3(side * 3.0, 4.6, 1.2), side > 0.0, 1.3)


# --- Plants and rocks --------------------------------------------------------

## Build a small model from parts and keep just its merged mesh, for scattering.
func _model(build: Callable) -> Mesh:
	var holder := Node3D.new()
	build.call(holder)
	var mi := Art.bake(holder)
	var mesh := mi.mesh
	holder.free()
	return mesh


## Scatter copies in square blocks, so whatever is out of view isn't drawn.
func _scatter(mesh: Mesh, spots: Array, block: float, far := 0.0, shadows := true, material := _vertex_mat) -> void:
	var blocks := {}
	for t: Transform3D in spots:
		var key := Vector2i(floori(t.origin.x / block), floori(t.origin.z / block))
		if not blocks.has(key):
			blocks[key] = []
		blocks[key].append(t)
	for key: Vector2i in blocks:
		var list: Array = blocks[key]
		var mid := Vector3((key.x + 0.5) * block, 0, (key.y + 0.5) * block)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = list.size()
		for i in list.size():
			var t: Transform3D = list[i]
			t.origin -= mid
			mm.set_instance_transform(i, t)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = material
		mi.position = mid
		mi.visibility_range_end = far
		if not shadows:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


## 1 where the forest is ancient and closed overhead, fading out up the mountainsides.
func old_growth_at(x: float, z: float, y: float) -> float:
	return forest_at(x, z) * smoothstep(112.0, 78.0, y)


## Trees on the hidden trail's side thicken with the distance walked: x = 0 where it leaves the
## field to 1 after BUILD_UP meters; y = 1 beside the trail, fading to 0 well away from it.
const BUILD_UP := 360.0


func hidden_growth(x: float, z: float) -> Vector2:
	if x < -40.0 or z > 420.0:
		return Vector2.ZERO
	var near := 1e9
	var at := 0
	for i in range(0, secret_trail.size(), 4):
		var d := Vector2(secret_trail[i].x - x, secret_trail[i].z - z).length_squared()
		if d < near:
			near = d
			at = i
	return Vector2(minf(at * 2.0 / BUILD_UP, 1.0), smoothstep(95.0, 35.0, sqrt(near)))


## How far under the closed canopy a spot is: 0 outside, rising slowly to 1 well inside.
## Averaged over a wide circle, so walking in changes things little by little.
func forest_depth(x: float, z: float) -> float:
	var sum := 0.0
	var n := 0
	for ring: float in [0.0, 25.0, 50.0, 75.0]:
		for k in (1 if ring == 0.0 else 10):
			var a: float = TAU * k / 10.0 + ring
			var q := Vector2(x + cos(a) * ring, z + sin(a) * ring)
			sum += old_growth_at(q.x, q.y, height_at(q.x, q.y)) * (1.0 - far_bank_at(q.x, q.y))
			n += 1
	return smoothstep(0.12, 0.98, sum / n)


## The old forest: huge trunks whose crowns meet overhead, with ferns, roots and fallen logs below.
func _build_giants() -> void:
	var bark := Color(0.31, 0.24, 0.18)
	var moss := Color(0.27, 0.34, 0.17)
	# Leaf masses, shared by the models and by the check of how much sky shows through.
	crowns[0] = [[Vector3(0, 25, 0), 7.2], [Vector3(6.2, 21.5, 1.5), 5.4], [Vector3(-4.6, 22, 5.0), 5.6], [Vector3(-3.6, 21, -5.6), 5.5], [Vector3(3.4, 20.5, -5.8), 4.6]]
	crowns[1] = [[Vector3(1.5, 29, 0), 6.4], [Vector3(-5.4, 25, 2.6), 5.6], [Vector3(4.8, 24, 5.0), 5.0], [Vector3(1.8, 23.5, -6.0), 5.6], [Vector3(-5.2, 19.5, -3.6), 4.0]]
	crowns[2] = [[Vector3(0, 15, 0), 7.6], [Vector3(0, 20, 0), 6.6], [Vector3(0, 25, 0), 5.4], [Vector3(0, 30, 0), 4.0], [Vector3(0, 34.5, 0), 2.8]]
	var models: Array = []
	for kind in 3:
		models.append(_model(func(node: Node3D) -> void:
			var tall: float = [21.0, 24.0, 33.0][kind]
			Art.cylinder(node, 1.45, 0.62, tall, Vector3(0, tall / 2.0 - 0.5, 0), bark, 4)
			for k in 5:
				# Roots flare out over the ground.
				var a := TAU * k / 5.0 + kind
				var out := Vector3(cos(a), 0, sin(a))
				Art.place_between(Art.cylinder(node, 0.28, 0.75, 1.0, Vector3.ZERO, Art.shade(bark, 0.9), 3), out * (3.6 + (k % 2)) - Vector3(0, 0.7, 0), out * 0.5 + Vector3(0, 2.8, 0))
			Art.sphere(node, 1.5, Vector3(0.5, 1.0, 0.4), moss, Vector3(1, 0.8, 1), 3)
			if kind < 2:
				for leaf in crowns[kind]:
					Art.place_between(Art.cylinder(node, 0.5, 0.24, 1.0, Vector3.ZERO, bark, 3), Vector3(0, leaf[0].y * 0.62, 0), leaf[0])
					var shade_: float = 0.72 + 0.02 * (leaf[0].y - 19.0) + 0.05 * kind
					Art.sphere(node, leaf[1], leaf[0], Art.shade(Color(0.27, 0.39, 0.17), shade_), Vector3(1.08, 0.72, 1.08), 3)
			else:
				for k in 5:
					Art.place_between(Art.cylinder(node, 0.16, 0.04, 1.0, Vector3.ZERO, bark, 3), Vector3(0, 7.0 + k * 1.2, 0), Vector3(cos(k * 2.4) * 3.0, 7.4 + k * 1.2, sin(k * 2.4) * 3.0))
				for leaf in crowns[2]:
					Art.cylinder(node, leaf[1], leaf[1] * 0.18, 6.4, leaf[0] + Vector3(0, 0.6, 0), Art.shade(Color(0.15, 0.27, 0.19), 0.72 + 0.016 * leaf[0].y), 4, Vector3(0, leaf[0].y * 9.0, 0))))
	var spots := [[], [], []]
	const APART := 10.5
	var fork := Vector2(field_trail[-1].x, field_trail[-1].z)
	var x := -560.0
	while x < 600.0:
		var z := -400.0
		while z < 340.0:
			var p := Vector2(x + _rng.randf_range(-3.4, 3.4), z + _rng.randf_range(-3.4, 3.4))
			z += APART
			var y := height_at(p.x, p.y)
			# A few big ones stand out in the grass ahead of the woods on the hidden side.
			var growth := hidden_growth(p.x, p.y)
			var outlier := 0.12 * growth.x * growth.x * growth.y
			if _rng.randf() > maxf(outlier, smoothstep(0.25, 0.6, old_growth_at(p.x, p.y, y)) * lerpf(lerpf(0.40, 0.94, smoothstep(0.25, 0.8, forest_depth(p.x, p.y))), 0.12 * growth.x * growth.x, far_bank_at(p.x, p.y))):
				continue
			var slope := absf(height_at(p.x + 4.0, p.y) - height_at(p.x - 4.0, p.y)) + absf(height_at(p.x, p.y + 4.0) - height_at(p.x, p.y - 4.0))
			if slope > 11.0 or trail_distance(p.x, p.y) < 5.6 or gorge_at(p.x, p.y) > 0.02 or p.distance_to(Vector2(cave_mouth.x, cave_mouth.z)) < 27.0:
				continue
			# One window in the canopy, over the clearing where the trail forks.
			if Geometry2D.get_closest_point_to_segment(p, fork, fork + Vector2(0, -40)).distance_to(p) < 12.5:
				continue
			var crowded := false
			for camp in camps:
				crowded = crowded or Vector2(camp[0].x - p.x, camp[0].z - p.y).length() < 9.0
			if crowded:
				continue
			var size := _rng.randf_range(0.82, 1.28) * lerpf(0.7, 1.0, smoothstep(112.0, 80.0, y))
			var kind := 2 if _rng.randf() < lerpf(0.12, 0.5, smoothstep(150.0, -60.0, p.y)) else _rng.randi() % 2
			var t := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(size, size * _rng.randf_range(0.92, 1.12), size)), Vector3(p.x, y - 0.4, p.y))
			spots[kind].append(t)
			giants.append([t, kind])
		x += APART
	for kind in 3:
		_scatter(models[kind], spots[kind], 90.0, 0.0, true, _leaf_mat)
	if solid:
		for g in giants:
			var t: Transform3D = g[0]
			var size := t.basis.x.length()
			solids.cylinder(t.translated_local(Vector3(0, 8.0, 0)), 1.6 * size, 18.0 * size)

	# Ferns, thickest near the ways through.
	var fern := Faces.new()
	for k in 7:
		var a := TAU * k / 7.0
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-out.z, 0, out.x)
		var green := Art.shade(Color(0.24, 0.38, 0.17), 0.85 + 0.1 * (k % 3)).srgb_to_linear()
		var bend := out * 0.55 + Vector3(0, 0.62, 0)
		var tip := out * 1.15 + Vector3(0, 0.42, 0)
		for up in [1.0, -1.0]:
			fern.add(Vector3.ZERO, bend - side * 0.2, bend + side * 0.2, Vector3.UP * up, green)
			fern.add(bend - side * 0.2, tip, bend + side * 0.2, Vector3.UP * up, green)
	var fern_mesh := fern.commit(self, _vertex_mat)
	fern_mesh.visible = false
	var ferns: Array = []
	var logs: Array = []
	var ways: Array = []
	for line: PackedVector3Array in [field_trail, west_trail, east_trail, secret_trail]:
		for p in line:
			if forest_at(p.x, p.z) > 0.2:
				ways.append(p)
	for n in 42000:
		var near: Vector3 = ways[_rng.randi() % ways.size()]
		var p := Vector2(near.x + _rng.randfn(0.0, 22.0), near.z + _rng.randfn(0.0, 22.0))
		var bare := 2.6 if trail_worn(p.x, p.y) > 0.5 else 0.7
		if forest_at(p.x, p.y) < 0.35 or trail_distance(p.x, p.y) < bare or gorge_at(p.x, p.y) > 0.05 or _mid.get_noise_2d(p.x * 3.0, p.y * 3.0) < -0.12:
			continue
		if p.distance_to(Vector2(cave_mouth.x, cave_mouth.z)) < 13.0 or absf(height_at(p.x + 2.0, p.y) - height_at(p.x - 2.0, p.y)) + absf(height_at(p.x, p.y + 2.0) - height_at(p.x, p.y - 2.0)) > 3.6:
			continue
		var size := _rng.randf_range(0.6, 1.5)
		ferns.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * size), Vector3(p.x, height_at(p.x, p.y) - 0.04, p.y)))
		if n % 260 == 0 and trail_distance(p.x, p.y) > 7.0:
			logs.append(Transform3D(Basis.from_euler(Vector3(0, _rng.randf() * TAU, _rng.randf_range(-0.08, 0.08))).scaled(Vector3.ONE * _rng.randf_range(0.8, 1.3)), Vector3(p.x, height_at(p.x, p.y) + 0.5, p.y)))
	_scatter(fern_mesh.mesh, ferns, 40.0, 120.0, false, _leaf_mat)
	_scatter(_model(func(node: Node3D) -> void:
		Art.cylinder(node, 0.95, 0.7, 11.0, Vector3.ZERO, Art.shade(bark, 0.85), 4, Vector3(0, 0, 90))
		for k in 4:
			Art.sphere(node, 0.8, Vector3(-4.0 + k * 2.5, 0.45, 0.1), moss, Vector3(1.5, 0.6, 1.0), 3)), logs, 120.0)
	if solid:
		for t: Transform3D in logs:
			var size := t.basis.x.length()
			solids.cylinder(t.rotated_local(Vector3.BACK, PI / 2.0), 0.85 * size, 11.0 * size, Solids.WORLD)
	_build_sunbeams(ways)


## Faint slanting beams where light finds a gap.
func _build_sunbeams(ways: Array) -> void:
	var beam := StandardMaterial3D.new()
	beam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	beam.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam.vertex_color_use_as_albedo = true
	beam.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam.disable_fog = true
	var down := -(Basis.from_euler(Vector3(deg_to_rad(-42.0), deg_to_rad(38.0), 0)).z)
	var blocks := {}
	for n in 130:
		var near: Vector3 = ways[_rng.randi() % ways.size()]
		var foot := near + Vector3(_rng.randf_range(-16, 16), 0, _rng.randf_range(-16, 16))
		foot.y = height_at(foot.x, foot.z)
		if old_growth_at(foot.x, foot.z, foot.y) < 0.9 or forest_depth(foot.x, foot.z) < 0.6 or gorge_at(foot.x, foot.z) > 0.0 or sky_seen_from(foot + Vector3(0, 2, 0)) > 0.16:
			continue
		# Fades out at both ends: into the leaves above, and before it reaches the ground.
		var mid := foot - down * 13.0
		var top := foot - down * 27.0
		var key := Vector2i(floori(foot.x / 60.0), floori(foot.z / 60.0))
		if not blocks.has(key):
			blocks[key] = [PackedVector3Array(), PackedColorArray()]
		var verts: PackedVector3Array = blocks[key][0]
		var tints: PackedColorArray = blocks[key][1]
		var wide := _rng.randf_range(1.2, 3.2)
		for turn in 2:
			var side := down.cross(Vector3.UP).normalized().rotated(down, turn * PI / 2.0) * wide
			var bright := Color(1.0, 0.93, 0.66, _rng.randf_range(0.05, 0.10))
			var none := Color(1.0, 0.93, 0.66, 0.0)
			for half in [-1.0, 1.0]:
				verts.append_array([foot, mid, mid + side * half, mid, top, mid + side * half])
				tints.append_array([none, bright, none, bright, none, none])
		blocks[key] = [verts, tints]
	for key in blocks:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = blocks[key][0]
		arrays[Mesh.ARRAY_COLOR] = blocks[key][1]
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = beam
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 110.0
		add_child(mi)


## Share of the sky that shows from a spot, looking up at anything from 15 degrees to overhead.
func sky_seen_from(eye: Vector3) -> float:
	var leaves: Array = []
	for g in giants:
		var t: Transform3D = g[0]
		if Vector2(t.origin.x - eye.x, t.origin.z - eye.z).length() < 130.0:
			for leaf in crowns[g[1]]:
				leaves.append([t * leaf[0], leaf[1] * t.basis.x.length() * 0.92])
	var open := 0
	const RAYS := 240
	for k in RAYS:
		var up := lerpf(sin(deg_to_rad(15.0)), 1.0, (k + 0.5) / RAYS)
		var a := k * 2.399963
		var ray := Vector3(cos(a) * sqrt(1.0 - up * up), up, sin(a) * sqrt(1.0 - up * up))
		var clear := true
		for leaf in leaves:
			var to: Vector3 = leaf[0] - eye
			var along := to.dot(ray)
			if along > 0.0 and to.length_squared() - along * along < leaf[1] * leaf[1]:
				clear = false
				break
		var d := 12.0
		while clear and d < 500.0:
			var q := eye + ray * d
			clear = height_at(q.x, q.z) < q.y
			d += 12.0
		open += 1 if clear else 0
	return float(open) / RAYS


func _build_plants() -> void:
	var pine := func(shade: float, node: Node3D) -> void:
		Art.cylinder(node, 0.32, 0.2, 2.6, Vector3(0, 1.3, 0), Color(0.30, 0.22, 0.16), 3)
		for k in 3:
			Art.cylinder(node, 2.2 - k * 0.55, 0.0, 2.9, Vector3(0, 3.0 + k * 1.65, 0), Art.shade(Color(0.17, 0.29, 0.21), shade + k * 0.1), 5, Vector3(0, k * 40.0, 0))
	var leafy := func(node: Node3D) -> void:
		Art.cylinder(node, 0.36, 0.22, 3.2, Vector3(0, 1.6, 0), Color(0.36, 0.27, 0.19), 3)
		for k in 4:
			var a := k * 2.2
			Art.sphere(node, 1.7 - k * 0.18, Vector3(cos(a) * 0.9, 3.9 + k * 0.75, sin(a) * 0.9), Art.shade(Color(0.36, 0.46, 0.20), 0.85 + k * 0.09), Vector3(1, 0.85, 1), 4)
	var kinds := [[], [], []]
	var x := -560.0
	while x < 560.0:
		var z := -560.0
		while z < 620.0:
			var p := Vector2(x + _rng.randf_range(-3.2, 3.2), z + _rng.randf_range(-3.2, 3.2))
			var y := height_at(p.x, p.y)
			var wood := forest_at(p.x, p.y) * smoothstep(215.0, 150.0, y)
			var growth := hidden_growth(p.x, p.y)
			# A few lone trees out in the grass, and woods on the valley sides.
			var chance := maxf(wood * lerpf(lerpf(0.62, 0.10, old_growth_at(p.x, p.y, y)), 0.12 * growth.x, far_bank_at(p.x, p.y)), 0.004 + 0.12 * smoothstep(300.0, 420.0, absf(p.x)))
			chance = maxf(chance, 0.12 * growth.x * growth.y)
			if _rng.randf() < chance and trail_distance(p.x, p.y) > (6.5 if trail_worn(p.x, p.y) > 0.5 else 8.0) and Vector2(p.x - plateau.x, p.y - plateau.z).length() > 46.0 \
					and Vector2(p.x - field_trail[-1].x, p.y - field_trail[-1].z).length() > 27.0 and gorge_at(p.x, p.y) < 0.05 \
					and Vector2(p.x - cave_mouth.x, p.y - cave_mouth.z).length() > 26.0 and Vector2(p.x - crack.x, p.y - crack.z).length() > 12.0 \
					and absf(height_at(p.x + 3.0, p.y) - height_at(p.x - 3.0, p.y)) + absf(height_at(p.x, p.y + 3.0) - height_at(p.x, p.y - 3.0)) < 10.0:
				var size := _rng.randf_range(1.3, 2.7) * lerpf(1.0, 0.65, smoothstep(80.0, 200.0, y))
				var t := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(size, size * _rng.randf_range(0.9, 1.15), size)), Vector3(p.x, y - 0.3, p.y))
				var leaf_chance := 0.6 if p.y > 150.0 else 0.12
				kinds[2 if _rng.randf() < leaf_chance else _rng.randi() % 2].append(t)
			z += 7.0
		x += 7.0
	small_trees = kinds[0] + kinds[1] + kinds[2]
	_scatter(_model(func(n: Node3D) -> void: pine.call(0.85, n)), kinds[0], 90.0, 0.0, true, _leaf_mat)
	_scatter(_model(func(n: Node3D) -> void: pine.call(1.1, n)), kinds[1], 90.0, 0.0, true, _leaf_mat)
	_scatter(_model(leafy), kinds[2], 90.0, 0.0, true, _leaf_mat)
	if solid:
		for t: Transform3D in small_trees:
			var size := t.basis.x.length()
			solids.cylinder(t.translated_local(Vector3(0, 1.4, 0)), 0.34 * size, 3.4 * size, Solids.WORLD)

	# Tall grass in drifts across the open field.
	var tuft := Faces.new()
	for k in 5:
		var a := TAU * k / 5.0
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-out.z, 0, out.x) * 0.07
		var tip := out * 0.42 + Vector3(0, 0.75 + 0.12 * (k % 2), 0)
		var c := GOLD.lerp(GREEN, 0.15 * (k % 3)).srgb_to_linear()
		for flip in [1.0, -1.0]:
			tuft.add(out * 0.08 - side, out * 0.08 + side, tip, (Vector3.UP * 0.3 + out) * flip, c)
	var grass_mesh := tuft.commit(self, _vertex_mat)
	grass_mesh.visible = false
	var grass: Array = []
	while grass.size() < 85000:
		var p := Vector2(_rng.randf_range(-300, 300), _rng.randf_range(170, 640))
		if forest_at(p.x, p.y) > 0.4 or (trail_distance(p.x, p.y) < 2.5 and trail_worn(p.x, p.y) > 0.5) or gorge_at(p.x, p.y) > 0.0:
			continue
		# Half of it hugs the trail, where players will see it up close.
		if grass.size() % 2 == 0:
			var near := field_trail[_rng.randi() % field_trail.size()]
			p = Vector2(near.x + _rng.randfn(0.0, 26.0), near.z + _rng.randfn(0.0, 10.0))
			if (trail_distance(p.x, p.y) < 2.5 and trail_worn(p.x, p.y) > 0.5) or forest_at(p.x, p.y) > 0.6 or gorge_at(p.x, p.y) > 0.0:
				p = Vector2(_rng.randf_range(-300, 300), _rng.randf_range(260, 640))
		var size := _rng.randf_range(0.8, 1.7)
		grass.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(size, size, size)), Vector3(p.x, height_at(p.x, p.y) - 0.03, p.y)))
	_scatter(grass_mesh.mesh, grass, 48.0, 210.0, false, _leaf_mat)

	var boulder := _model(func(n: Node3D) -> void: Art.sphere(n, 1.0, Vector3.ZERO, ROCK, Vector3(1.15, 0.75, 0.95), 4))
	var rocks: Array = []
	while rocks.size() < 900:
		var p := Vector2(_rng.randf_range(-380, 380), _rng.randf_range(-480, 620))
		if trail_distance(p.x, p.y) < 7.0 or gorge_at(p.x, p.y) > 0.3 or Vector2(p.x - plateau.x, p.y - plateau.z).length() < 40.0:
			continue
		var size := _rng.randf_range(0.5, 2.2) * (2.2 if _rng.randf() < 0.12 else 1.0)
		rocks.append(Transform3D(Basis.from_euler(Vector3(_rng.randf_range(-0.3, 0.3), _rng.randf() * TAU, _rng.randf_range(-0.3, 0.3))).scaled(Vector3.ONE * size), Vector3(p.x, height_at(p.x, p.y), p.y)))
	_scatter(boulder, rocks, 120.0)
	if solid:
		var lump := SphereMesh.new()
		lump.radial_segments = 8
		lump.rings = 4
		lump.radius = 1.0
		lump.height = 2.0
		var points: PackedVector3Array = Transform3D(Basis.from_scale(Vector3(1.15, 0.75, 0.95)), Vector3.ZERO) * (lump.get_mesh_arrays()[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		for t: Transform3D in rocks:
			solids.hull(t, points, Solids.WORLD)


# --- Landmarks ---------------------------------------------------------------

func _build_landmarks() -> void:
	# The plateau: a broken ring of tall columns, readable from the very start.
	var ring := Node3D.new()
	add_child(ring)
	for k in 12:
		var a := TAU * k / 12.0 + 0.2
		var at := plateau + Vector3(cos(a), 0, sin(a)) * 25.0
		var in_the_way := at.distance_to(cave_exit) < 14.0
		for p in climb.slice(-40):
			in_the_way = in_the_way or Vector2(p.x - at.x, p.z - at.z).length() < 4.5
		if in_the_way:
			continue
		var tall: float = [17.0, 10.0, 17.0, 5.0][k % 4]
		Art.box(ring, Vector3(3.4, 1.0, 3.4), at + Vector3(0, 0.4, 0), ROCK_DARK)
		Art.cylinder(ring, 1.2, 1.05, tall, at + Vector3(0, 0.8 + tall / 2.0, 0), Color(0.66, 0.64, 0.58), 5)
		if tall > 12.0:
			Art.box(ring, Vector3(3.2, 1.0, 3.2), at + Vector3(0, 1.2 + tall, 0), ROCK)
	# A huge broken arch by the edge: the first thing seen from far below.
	for side in [-1.0, 1.0]:
		var foot := plateau + Vector3(side * 8.0, 0, 27.0)
		var tall := 27.0 if side < 0.0 else 22.0
		Art.box(ring, Vector3(5.0, 2.0, 5.0), foot + Vector3(0, 0.8, 0), ROCK_DARK)
		Art.box(ring, Vector3(3.4, tall, 3.4), foot + Vector3(0, tall / 2.0, 0), Color(0.66, 0.64, 0.58), Vector3(0, 0, side * 1.5))
	Art.box(ring, Vector3(11.0, 3.0, 3.8), plateau + Vector3(-5.5, 27.5, 27.0), Color(0.60, 0.58, 0.53), Vector3(0, 0, -4))
	for gx in range(-6, 7):
		for gz in range(-6, 7):
			var p := Vector3(gx, 0, gz) * 3.0
			if p.length() < 19.0 and _rng.randf() > 0.18:
				Art.box(ring, Vector3(2.8, 0.4, 2.8), plateau + p + Vector3(0, _rng.randf_range(-0.12, 0.02), 0), Art.shade(Color(0.62, 0.60, 0.55), snappedf(_rng.randf_range(0.8, 1.02), 0.04)), Vector3(_rng.randf_range(-2, 2), _rng.randf_range(-4, 4), _rng.randf_range(-2, 2)))
	if solid:
		solids.parts(ring)
	Art.bake(ring)
	for side in [-1.0, 1.0]:
		_campfire(plateau + Vector3(side * 12.0, 0, 20.0), 2.4)

	_build_bridge_and_river()
	_build_rope_bridge()
	_hide_crack()

	# A fallen watchtower in the field, and standing stones beside the trail.
	var ruin := Node3D.new()
	add_child(ruin)
	var spot := tower_spot()
	spot.y = height_at(spot.x, spot.z)
	for k in 14:
		var a := TAU * k / 14.0
		var tall := 5.0 + 7.0 * maxf(sin(a * 0.5 + 0.4), 0.0) + _rng.randf_range(-0.8, 0.8)
		Art.box(ruin, Vector3(2.5, tall, 1.2), spot + Vector3(cos(a) * 5.2, tall / 2.0 - 0.6, sin(a) * 5.2), Art.shade(Color(0.60, 0.58, 0.53), _rng.randf_range(0.85, 1.0)), Vector3(0, 90.0 - rad_to_deg(a), 0))
	for k in 6:
		var p := _along(field_trail, 0.12 + k * 0.13)
		p.x += 7.0 if k % 2 == 0 else -7.0
		p.y = height_at(p.x, p.z)
		Art.box(ruin, Vector3(1.1, 3.6, 0.7), p + Vector3(0, 1.4, 0), ROCK, Vector3(_rng.randf_range(-8, 8), _rng.randf() * 90.0, _rng.randf_range(-8, 8)))
	if solid:
		solids.parts(ruin)
	Art.bake(ruin)

	# Goblin camps: hide tents round a fire, at the suggested fights.
	var tents := Node3D.new()
	add_child(tents)
	for camp in camps:
		var at: Vector3 = camp[0]
		if camp[1] in ["Lower warren", "Upper warren", "Switchback guard"]:
			continue
		at.y = height_at(at.x, at.z)
		camp[0] = at
		_campfire(at, 1.0)
		for k in 4:
			var a := TAU * k / 4.0 + 0.6
			var p := at + Vector3(cos(a), 0, sin(a)) * 5.5
			p.y = height_at(p.x, p.z)
			Art.cylinder(tents, 1.9, 0.12, 2.6, p + Vector3(0, 1.2, 0), Art.shade(Color(0.50, 0.37, 0.24), _rng.randf_range(0.8, 1.1)), 4)
	if solid:
		solids.parts(tents, Solids.WORLD)
	Art.bake(tents)


## The part of a trail that crosses the gorge, plus a few meters of bank at each end.
func _over_gorge(line: PackedVector3Array) -> PackedVector3Array:
	var first := 0
	while gorge_at(line[first].x, line[first].z) <= 0.0:
		first += 1
	var last := first
	while gorge_at(line[last].x, line[last].z) > 0.0:
		last += 1
	return line.slice(first - 2, last + 3)


func _build_bridge_and_river() -> void:
	var bridge := Node3D.new()
	add_child(bridge)
	for i in range(1, field_trail.size() - 1):
		var p := field_trail[i]
		var g := gorge_at(p.x, p.z)
		if g <= 0.0:
			continue
		var dir := (field_trail[i + 1] - field_trail[i - 1]).normalized()
		var deck := Basis.looking_at(dir)
		var slab := Art.box(bridge, Vector3(5.6, 0.7, 2.2), Vector3.ZERO, Art.shade(Color(0.60, 0.58, 0.53), _rng.randf_range(0.88, 1.0)))
		slab.transform = Transform3D(deck, p + Vector3(0, -0.3, 0))
		slab.set_meta("soft", true)
		for side in [-1.0, 1.0]:
			if _rng.randf() > 0.15:
				var wall := Art.box(bridge, Vector3(0.5, 1.0, 2.1), Vector3.ZERO, ROCK)
				wall.transform = Transform3D(deck, p + deck.x * side * 2.7 + Vector3(0, 0.5, 0))
		if i % 6 == 0 and g > 0.2:
			Art.box(bridge, Vector3(4.2, GORGE_DEPTH + 4.0, 2.6), p - Vector3(0, GORGE_DEPTH / 2.0 + 2.4, 0), ROCK_DARK)
	_walkway(_tucked(_over_gorge(field_trail)), 2.5, 0.07)
	if solid:
		solids.parts(bridge)
	Art.bake(bridge)
	var water := Faces.new()
	for i in range(0, river.size() - 4, 4):
		var a := river[i]
		var b := river[i + 4]
		var ahead := river[mini(i + 5, river.size() - 1)] - river[maxi(i - 1, 0)]
		var wide := Vector3(-ahead.z, 0, ahead.x).normalized() * 12.0
		var c := Art.shade(Color(0.34, 0.52, 0.62), _rng.randf_range(0.9, 1.1)).srgb_to_linear()
		water.add(a - wide, b - wide, a + wide, Vector3.UP, c)
		water.add(b - wide, b + wide, a + wide, Vector3.UP, c)
	water.commit(self, _vertex_mat)


## A long, patched-up rope bridge over the gorge, slung from crooked posts.
func _build_rope_bridge() -> void:
	var bridge := Node3D.new()
	add_child(bridge)
	var span: Array = []
	for p in secret_trail:
		if gorge_at(p.x, p.z) > 0.0:
			span.append(p)
	var first: Vector3 = span[0]
	var last: Vector3 = span[-1]
	var rope_color := Color(0.50, 0.42, 0.29)
	var across := Vector3(-(last.z - first.z), 0, last.x - first.x).normalized()
	for side in [-1.0, 1.0]:
		for end in [first, last]:
			var foot: Vector3 = end + across * side * 1.7
			var post := Art.cylinder(bridge, 0.26, 0.18, 1.0, Vector3.ZERO, WOOD_DARK, 5)
			Art.place_between(post, foot - Vector3(0, 2.0, 0), foot + Vector3(_rng.randf_range(-0.4, 0.4), 5.2, _rng.randf_range(-0.4, 0.4)))
			Art.sphere(bridge, 0.34, foot + Vector3(0, 5.3, 0), Color(0.80, 0.76, 0.65), Vector3(0.9, 1.1, 1.0), 6)
		var prev: Vector3 = first + across * side * 1.7 + Vector3(0, 5.0, 0)
		const PARTS := 18
		for k in range(1, PARTS + 1):
			var t := float(k) / PARTS
			var deck: Vector3 = span[clampi(int(t * (span.size() - 1)), 0, span.size() - 1)]
			var at: Vector3 = Vector3(lerpf(first.x, last.x, t), deck.y + 1.1 + 3.9 * pow(absf(t * 2.0 - 1.0), 2.0), lerpf(first.z, last.z, t)) + across * side * 1.7
			var cable := Art.cylinder(bridge, 0.06, 0.06, 1.0, Vector3.ZERO, rope_color, 4)
			Art.place_between(cable, prev, at)
			if k < PARTS and _rng.randf() > 0.12:
				var hanger := Art.cylinder(bridge, 0.03, 0.03, 1.0, Vector3.ZERO, rope_color, 4)
				Art.place_between(hanger, at, Vector3(deck.x, deck.y, deck.z) + across * side * 1.2)
			prev = at
	_walkway(_tucked(_over_gorge(secret_trail)), 1.2, 0.06)
	var gap := false
	for i in span.size() - 1:
		for k in 3:
			# Some planks are gone, never two in a row.
			gap = not gap and _rng.randf() < 0.16
			if gap:
				continue
			var ahead: Vector3 = (span[i + 1] - span[i]).normalized()
			var plank := Art.box(bridge, Vector3(_rng.randf_range(2.1, 2.9), 0.12, 0.55), Vector3.ZERO, Art.shade(WOOD, snappedf(_rng.randf_range(0.5, 0.95), 0.1)))
			plank.transform = Transform3D(Basis.looking_at(ahead) * Basis.from_euler(Vector3(0, _rng.randf_range(-0.14, 0.14), _rng.randf_range(-0.10, 0.10))), span[i].lerp(span[i + 1], k / 3.0))
			plank.set_meta("soft", true)
	if solid:
		solids.parts(bridge)
	Art.bake(bridge)


## Boulders, a dead tree and scrub that all but cover the crack in the rock.
func _hide_crack() -> void:
	var cover := Node3D.new()
	add_child(cover)
	var dir := crack_way[8] - crack
	dir.y = 0.0
	cover.transform = Transform3D(Basis.looking_at(dir.normalized()), crack)
	for spot in [[-4.6, 1.4, -0.5, 2.6], [4.9, 1.2, -0.8, 2.8], [-4.4, 4.6, -2.2, 2.5], [4.5, 4.8, -2.4, 2.4], [-1.8, 7.0, -3.2, 2.5], [1.9, 7.2, -3.4, 2.6], [-3.2, 0.5, 3.4, 1.7], [3.9, 0.3, 4.8, 1.3]]:
		var rock := Art.sphere(cover, spot[3], Vector3(spot[0], spot[1], spot[2]), Art.shade(ROCK, _rng.randf_range(0.82, 1.0)), Vector3(1.1, 0.95, 1.2), 5)
		rock.rotation = Vector3(_rng.randf_range(-0.3, 0.3), _rng.randf() * TAU, 0)
	var trunk := Art.cylinder(cover, 0.36, 0.16, 1.0, Vector3.ZERO, Color(0.33, 0.28, 0.24), 5)
	Art.place_between(trunk, Vector3(-4.2, 0.0, 2.6), Vector3(3.6, 5.8, 1.2))
	for k in 5:
		var branch := Art.cylinder(cover, 0.10, 0.03, 1.0, Vector3.ZERO, Color(0.33, 0.28, 0.24), 4)
		var root := Vector3(-4.2, 0.0, 2.6).lerp(Vector3(3.6, 5.8, 1.2), 0.35 + k * 0.14)
		Art.place_between(branch, root, root + Vector3(_rng.randf_range(-1.2, 1.2), _rng.randf_range(0.8, 2.0), _rng.randf_range(-0.6, 1.2)))
	for k in 9:
		var bush := Art.sphere(cover, _rng.randf_range(0.5, 1.0), Vector3([-3.4, 3.2][k % 2] + _rng.randf_range(-1.2, 1.2), 0.4, _rng.randf_range(0.8, 5.2)), Art.shade(Color(0.28, 0.37, 0.18), _rng.randf_range(0.8, 1.1)), Vector3(1.2, 0.8, 1.1), 4)
		bush.set_meta("soft", true)
	# Creepers hanging over the opening.
	for k in 9:
		var top := Vector3(-3.0 + k * 0.75, 5.6, -0.6)
		var vine := Art.cylinder(cover, 0.07, 0.03, 1.0, Vector3.ZERO, Color(0.25, 0.34, 0.17), 4)
		Art.place_between(vine, top, top - Vector3(_rng.randf_range(-0.2, 0.2), _rng.randf_range(1.6, 3.4), 0))
	if solid:
		solids.parts(cover, Solids.WORLD)
	Art.bake(cover)


## Where the goblins of a camp stand: round the fire, or strung out along the way they guard.
func camp_posts(camp: Array) -> Array[Vector3]:
	var mid: Vector3 = camp[0]
	var posts: Array[Vector3] = []
	var line := climb if camp[1] == "Switchback guard" else warren
	if camp[1] in ["Lower warren", "Upper warren", "Switchback guard"]:
		var at := 0
		for i in line.size():
			if line[i].distance_to(mid) < line[at].distance_to(mid):
				at = i
		for k: int in camp[2].size():
			posts.append(line[clampi(at + k * 2 - camp[2].size() + 1, 0, line.size() - 1)])
	else:
		for k: int in camp[2].size():
			var a: float = TAU * k / camp[2].size()
			var p := mid + Vector3(cos(a), 0, sin(a)) * 2.6
			posts.append(Vector3(p.x, height_at(p.x, p.z), p.z))
	return posts


## Roosts for bats: deep in the old forest, far enough off every trail that only a hunter who
## strays meets them, and close enough together that cutting through the woods is a bad idea.
const ROOST_FROM := 34.0  # Meters from the nearest trail.
const ROOST_GAP := 78.0   # Meters between roosts.


func roosts() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for z in range(-380, 250, 14):
		for x in range(-420, 420, 14):
			if trail_distance(x, z) < ROOST_FROM or far_bank_at(x, z) > 0.05 or gorge_at(x, z) > 0.05:
				continue
			var y := height_at(x, z)
			if old_growth_at(x, z, y) < 0.8 or _broad_slope(x, z) < 0.82:
				continue
			var at := Vector3(x, y, z)
			if out.all(func(r): return r.distance_to(at) > ROOST_GAP):
				out.append(at)
	return out


## True for a spot nobody can walk away from: the water, the bottom of the caves, or inside rock.
func is_lost(p: Vector3) -> bool:
	var i := clampi(roundi((p.z - ORIGIN.y) / CELL), 0, ROWS - 1) * COLS + clampi(roundi((p.x - ORIGIN.x) / CELL), 0, COLS - 1)
	if _river_d[i] < 20.0 and p.y < _river_y[i] - 0.4:
		return true
	var under := height_at(p.x, p.z) - p.y
	if under < 3.0:
		return false
	if cave_value(p + Vector3(0, 1, 0)) > 3.0:
		return true
	# No way back up from far below every path through the caves.
	var near := Vector3.INF
	for line: PackedVector3Array in [warren, crack_way]:
		for k in range(0, line.size(), 3):
			if Vector2(line[k].x - p.x, line[k].z - p.z).length_squared() + pow((line[k].y - p.y) * 0.5, 2.0) < Vector2(near.x - p.x, near.z - p.z).length_squared() + pow((near.y - p.y) * 0.5, 2.0):
				near = line[k]
	return near.y - p.y > 13.0


## Share of the arena that can be seen from a point on the ground, by kind of feature.
func arena_seen_from(eye: Vector3) -> Dictionary:
	var kinds := {"arch and column tops": [], "column bases": [], "floor": []}
	for side in [-8.0, 8.0]:
		kinds["arch and column tops"].append(plateau + Vector3(side, 24, 27))
	for k in 12:
		var out := Vector3(cos(TAU * k / 12.0 + 0.2), 0, sin(TAU * k / 12.0 + 0.2))
		if k % 2 == 0:
			kinds["arch and column tops"].append(plateau + out * 25.0 + Vector3(0, 16, 0))
		kinds["column bases"].append(plateau + out * 25.0 + Vector3(0, 1.0, 0))
		kinds["floor"].append(plateau + out * 14.0 + Vector3(0, 0.3, 0))
	var seen := {}
	for kind in kinds:
		var n := 0
		for p: Vector3 in kinds[kind]:
			var clear := true
			for i in range(2, 200):
				var q := eye.lerp(p, i / 201.0)
				if height_at(q.x, q.z) > q.y:
					clear = false
					break
			n += 1 if clear else 0
		seen[kind] = "%d of %d" % [n, kinds[kind].size()]
	return seen


func _campfire(at: Vector3, size: float) -> void:
	var fire := Art.sphere(self, 0.45 * size, at + Vector3(0, 0.6 * size, 0), FIRE, Vector3(1, 1.6, 1), 6)
	fire.material_override = Art.glow(FIRE, 3.0)
	var light := OmniLight3D.new()
	light.light_color = FIRE
	light.light_energy = 2.0
	light.omni_range = 12.0 * size
	light.position = at + Vector3(0, 1.6, 0)
	add_child(light)


## The same range carried on to the horizon: finer facets close by, bigger ones far off.
func _build_horizon() -> void:
	var detailed := Rect2(ORIGIN, Vector2(COLS - 1, ROWS - 1) * CELL)
	var middle := Rect2(-1440, -1620, 2880, 3040)
	_far_ground(detailed, middle, 16.0)
	_far_ground(middle, Rect2(-2880, -3060, 5760, 5920), 40.0)


func _far_ground(hole: Rect2, area: Rect2, step: float) -> void:
	var far := Faces.new()
	var cols := int(area.size.x / step) + 1
	var rows := int(area.size.y / step) + 1
	var pts := PackedVector3Array()
	var inner := hole.grow(-step)
	var core := hole.grow(-step * 3.0)
	for r in rows:
		for c in cols:
			var at := area.position + Vector2(c, r) * step
			if core.has_point(at):
				pts.append(Vector3(at.x, 0, at.y))
				continue
			# Tuck under the finer ground where the two overlap.
			pts.append(Vector3(at.x, base_height(at.x, at.y) - (step * 0.8 if hole.has_point(at) else 0.0), at.y))
	for r in rows - 1:
		for c in cols - 1:
			var i := r * cols + c
			var a := pts[i]
			var b := pts[i + 1]
			var d := pts[i + cols]
			var e := pts[i + cols + 1]
			if inner.has_point(Vector2(a.x, a.z)) and inner.has_point(Vector2(e.x, e.z)):
				continue
			for tri in ([[a, b, d], [b, e, d]] if (r + c) % 2 == 0 else [[a, b, e], [a, e, d]]):
				var mid: Vector3 = (tri[0] + tri[1] + tri[2]) / 3.0
				var n: Vector3 = (tri[0] - tri[2]).cross(tri[0] - tri[1]).normalized()
				n = n if n.y > 0.0 else -n
				far.add(tri[0], tri[1], tri[2], Vector3.UP, _ground_color(mid, n, n.y))
	var mi := far.commit(self, _vertex_mat)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
