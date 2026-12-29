extends RefCounted
## Builds one continuous, skinned character mesh out of smooth shapes: tubes swept through
## rings, flat patches, and tapering locks. Each face gets its own flat color, so painted
## details (trim, straps, seams) stay crisp while the surface under them stays smooth.

var positions := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var bones := PackedInt32Array()
var weights := PackedFloat32Array()


## Smooth a list of rings [center, side, forward, front scale] into many more.
static func spline(rings: Array, steps: int) -> Array:
	var out := []
	for i in rings.size() - 1:
		var a: Array = rings[maxi(i - 1, 0)]
		var b: Array = rings[i]
		var c: Array = rings[i + 1]
		var d: Array = rings[mini(i + 2, rings.size() - 1)]
		for s in steps:
			var u := s / float(steps)
			var ring := []
			for k in 3:
				var v: Vector3 = b[k].cubic_interpolate(c[k], a[k], d[k], u)
				ring.append(v)
			ring.append(lerpf(b[3] if b.size() > 3 else 1.0, c[3] if c.size() > 3 else 1.0, u))
			out.append(ring)
	var last: Array = rings[-1].duplicate()
	if last.size() < 4:
		last.append(1.0)
	out.append(last)
	return out


## Sweep a surface through rings.
## paint: a Color, or a function (position, along 0-1, angle) -> Color.
## weigh: a function (position) -> {bone: weight}.
## opts: steps (between rings), caps (close the ends), square (below 1 = boxier),
##       bump (function (angle, along) -> size multiplier), floor (lowest height), loop.
func sweep(rings: Array, sides: int, paint: Variant, weigh: Callable, opts := {}) -> void:
	var list := spline(rings, opts.get("steps", 4))
	if opts.get("caps", false):
		for end in [0, list.size() - 1]:
			var r: Array = list[end]
			var closed := [r[0], r[1] * 0.02, r[2] * 0.02, r[3]]
			if end == 0:
				list.push_front(closed)
			else:
				list.push_back(closed)
	var square: float = opts.get("square", 1.0)
	var bump: Callable = opts.get("bump", Callable())
	var lowest: float = opts.get("floor", -INF)
	var rows := list.size()
	var points := PackedVector3Array()
	for i in rows:
		var r: Array = list[i]
		for k in sides:
			var a := TAU * k / sides
			var x := signf(cos(a)) * pow(absf(cos(a)), square)
			var z := signf(sin(a)) * pow(absf(sin(a)), square)
			if z < 0.0:
				z *= r[3]
			var size: float = bump.call(a, i / float(rows - 1)) if bump.is_valid() else 1.0
			var p: Vector3 = r[0] + (r[1] * x + r[2] * z) * size
			p.y = maxf(p.y, lowest)
			points.append(p)
	var tris := PackedInt32Array()
	for i in rows - 1:
		for k in sides:
			var n := (k + 1) % sides
			var q := [i * sides + k, i * sides + n, (i + 1) * sides + n, (i + 1) * sides + k]
			for t in [q[0], q[1], q[2], q[0], q[2], q[3]]:
				tris.append(t)
	# Which way is out: away from the middle of the ring.
	var outward := PackedVector3Array()
	for i in points.size():
		outward.append(points[i] - list[i / sides][0])
	_emit(points, tris, outward, paint, weigh, func(i: int) -> Vector2: return Vector2(float(i / sides) / (rows - 1), TAU * (i % sides) / sides))


## A flat patch fanned around its middle, for eyes and other things drawn on a surface.
func patch(middle: Vector3, outline: PackedVector3Array, out: Vector3, paint: Color, weigh: Callable) -> void:
	var points := PackedVector3Array([middle])
	points.append_array(outline)
	var tris := PackedInt32Array()
	var outward := PackedVector3Array()
	for i in points.size():
		outward.append(out)
	for i in outline.size():
		for t in [0, 1 + i, 1 + (i + 1) % outline.size()]:
			tris.append(t)
	_emit(points, tris, outward, paint, weigh, func(_i: int) -> Vector2: return Vector2.ZERO)


## A lock of hair through four points: widest a third of the way along, ending in a point.
func lock(path: Array, width: float, thick: float, middle: Vector3, root: Color, tip: Color, weigh: Callable) -> void:
	var rings := []
	for i in path.size():
		var u := i / float(path.size() - 1)
		var along: Vector3 = (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		var out: Vector3 = path[i] - middle
		out = (out - along * out.dot(along)).normalized()
		var fat: float = [0.75, 1.0, 0.7, 0.04][i] if path.size() == 4 else lerpf(1.0, 0.04, u)
		rings.append([path[i], along.cross(out) * width * fat, out * thick * fat])
	sweep(rings, 8, func(_p: Vector3, along: float, _a: float) -> Color: return root.lerp(tip, smoothstep(0.35, 0.9, along)), weigh, {"caps": true, "steps": 5})


func _emit(points: PackedVector3Array, tris: PackedInt32Array, outward: PackedVector3Array, paint: Variant, weigh: Callable, where: Callable) -> void:
	var smooth := PackedVector3Array()
	smooth.resize(points.size())
	for t in range(0, tris.size(), 3):
		var a := tris[t]
		var b := tris[t + 1]
		var c := tris[t + 2]
		var n := (points[c] - points[a]).cross(points[b] - points[a])  # Clockwise is the front.
		if n.dot(outward[a] + outward[b] + outward[c]) < 0.0:
			tris[t + 1] = c
			tris[t + 2] = b
			n = -n
		smooth[a] += n
		smooth[b] += n
		smooth[c] += n
	var pulls := []
	for i in points.size():
		smooth[i] = smooth[i].normalized() if smooth[i].length() > 1e-12 else outward[i].normalized()
		var by: Dictionary = weigh.call(points[i])
		var ids := by.keys()
		ids.sort_custom(func(a: int, b: int) -> bool: return by[a] > by[b])
		var total := 0.0
		for k in mini(ids.size(), 4):
			total += by[ids[k]]
		var entry := [PackedInt32Array([0, 0, 0, 0]), PackedFloat32Array([0, 0, 0, 0])]
		for k in mini(ids.size(), 4):
			entry[0][k] = ids[k]
			entry[1][k] = by[ids[k]] / total
		pulls.append(entry)
	for t in range(0, tris.size(), 3):
		var color: Color
		if paint is Color:
			color = paint
		else:
			# Both halves of a square share one color, or painted edges come out as saw teeth.
			var q := t - t % 6
			var corners := [tris[q], tris[q + 1], tris[q + 2], tris[q + 3], tris[q + 4], tris[q + 5]]
			var mid := Vector3.ZERO
			for c: int in corners:
				mid += points[c] / 6.0
			var w: Vector2 = where.call(corners.min())
			color = paint.call(mid, w.x, w.y)
		color = color.srgb_to_linear()  # Vertex colors are read as linear.
		for k in 3:
			var i := tris[t + k]
			positions.append(points[i])
			normals.append(smooth[i])
			colors.append(color)
			bones.append_array(pulls[i][0])
			weights.append_array(pulls[i][1])


func mesh() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	var st := SurfaceTool.new()
	var raw := ArrayMesh.new()
	raw.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	st.create_from(raw, 0)
	st.index()  # Share identical corners, so the graphics card works on far fewer.
	return st.commit()
