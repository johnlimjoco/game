extends RefCounted
## The cut of the hunters' cloaks: where every point of the cloth hangs at rest, in the hunter's
## own space (facing -Z, soles at y = 0). Shared with the tool that bakes the models, so the
## cloth carries on from the sculpted shoulders without a seam. No dependencies on purpose.

## Meters per unit of the concept art.
const SIZE := 0.77
const COLS := 15
const ROWS := 14
## Rows fixed to the shoulders: the first lies hidden under the hood.
const HELD := 4


## outfit: "ranger" or "wizard". u: 0 to 1 across, from one front edge round the back to the
## other. v: 0 to 1 from the shoulders down to the longest rag of the hem.
static func at(outfit: String, u: float, v: float) -> Vector3:
	var y: float
	var rx: float
	var rz: float
	var open: float  # Angle from straight ahead to where the cloth begins.
	var back: float
	if outfit == "wizard":
		y = _height(v, 1.57, 0.06, 0.11)
		rx = _down(y, [1.58, 1.48, 1.32, 1.0, 0.10], [0.24, 0.46, 0.58, 0.60, 0.66])
		rz = _down(y, [1.58, 1.48, 1.32, 1.0, 0.10], [0.14, 0.225, 0.275, 0.31, 0.40])
		open = lerpf(1.75, 1.30, smoothstep(1.2, 1.5, y))
		back = -0.04
	else:
		y = _height(v, 1.68, 0.085, 0.15)
		var slope := pow(sin(clampf((1.72 - y) / 0.32, 0.0, 1.0) * PI * 0.5), 1.1)
		rx = 0.12 + 0.41 * slope + 0.135 * smoothstep(1.42, 1.08, y) + 0.065 * smoothstep(1.1, 0.1, y)
		rz = 0.12 + 0.125 * slope + 0.045 * smoothstep(1.42, 1.08, y) + 0.090 * smoothstep(1.1, 0.1, y)
		open = lerpf(1.24, 0.40, smoothstep(1.34, 1.61, y))
		back = -0.05
	var a := lerpf(-(PI - open), PI - open, u)
	return to_game(Vector3(sin(a) * rx, y, -cos(a) * rz + back))


## The first rows lie close together over the shoulders, the rest are spread down the fall.
static func _height(v: float, top: float, apart: float, bottom: float) -> float:
	var row := v * (ROWS - 1)
	var held := HELD - 1.0
	return top - apart * row if row < held else lerpf(top - apart * held, bottom, (row - held) / (ROWS - 1 - held))


## From the concept's space, where shoulders are drawn broader, to the game's.
static func to_game(p: Vector3) -> Vector3:
	var up := smoothstep(1.50, 1.70, p.y)
	return Vector3(-p.x * lerpf(0.78, 1.0, up), p.y, -p.z * lerpf(0.86, 1.0, up)) * SIZE


## How much of the raised arm the cloth and the sculpted shoulders follow.
static func arm_pull(p: Vector3) -> float:
	return 0.45 * smoothstep(0.10, 0.26, absf(p.x)) * smoothstep(1.24, 1.12, p.y)


## How far down the ragged hem reaches at each point across.
static func hem(u: float) -> float:
	var rag := 0.5 + 0.5 * sin(u * 23.0 + 1.3 * sin(u * 9.0))
	var tatter := absf(fposmod(u * 17.0 + 0.6 * sin(u * 31.0), 1.0) - 0.5) * 2.0
	return 1.0 - 0.055 * rag - 0.045 * tatter - 0.02 * (0.5 + 0.5 * sin(u * 171.0))


static func _down(y: float, heights: Array, values: Array) -> float:
	for i in heights.size() - 1:
		if y > heights[i + 1]:
			return lerpf(values[i + 1], values[i], smoothstep(heights[i + 1], heights[i], y))
	return values[-1]
