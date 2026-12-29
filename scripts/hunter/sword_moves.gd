extends RefCounted
## Sword moves for the hunter: a leaping running attack and a four-hit ground combo.
## Each move is a timeline of key poses (joint angles in radians) that the hunter
## blends into, plus the timing data that drives the physics: lunge, hop, the window
## where the blade is live, and when the next press may cut in.
##
## Pose keys (any missing key falls back to READY):
##   lean/twist   body pitch (negative = forward) and yaw (positive = turn left)
##   drop         body height offset (crouch)
##   sx sy sz     sword (right) shoulder: x raises forward, y sweeps (positive = to the left), z out to the side
##   el           sword elbow bend
##   wx wz        wrist: x tilts the blade forward from the forearm line
##   lx lz lel    free (left) arm
##   legl legr    hips (positive = leg forward); kneel kneer (negative = bend)
##   cloak        cloak swing (negative = lifts behind)
##   lift, pivot  dive roll only: height the body is raised, and the height of the point it somersaults around
##   squash       dive roll only: vertical squash while curled into a ball (1 = normal)

## Sword drawn, standing on guard: left foot forward, blade angled up in front.
const READY := {
	"lean": -0.08, "twist": 0.0, "drop": -0.04,
	"sx": 0.35, "sy": 0.0, "sz": 0.25, "el": 0.7, "wx": 1.3, "wz": 0.0,
	"lx": 0.25, "lz": -0.3, "lel": 0.5,
	"legl": 0.3, "legr": -0.25, "kneel": -0.3, "kneer": -0.35,
	"cloak": -0.1,
	"lift": 0.0, "pivot": 0.6, "squash": 1.0,
}

## Right arm while running with the sword drawn: held low, blade trailing behind.
const RUN_HOLD := {"sx": -0.3, "sy": 0.0, "sz": 0.2, "el": 0.3, "wx": -1.5, "wz": 0.0}

## dur: seconds. active: normalized window where the blade is live (trail shows).
## cancel: from this point a buffered press starts `next`. lunge: peak forward speed
## (m/s) over lunge_win; carry: speed starts at the peak and falls (keeps run momentum).
## hop: upward velocity at the start.
## stagger: multiplier on stagger damage (default 1), see scripts/combat/stagger.gd.
## poise: stagger damage as a fixed number instead, whatever the weapon's weight and the wind-up.
## cost: stamina spent. damage and force (knockback, m/s); arc: how far off the facing direction
## the swing still hits, as a cosine (-1 = all around). reach: if longer than the blade's own.
const MOVES := {
	# Running attack: leap forward, sword rises overhead, then a big downward arc.
	"run": {
		"dur": 0.78, "active": [0.35, 0.68], "cancel": 0.82, "next": "slash2", "cost": 28.0,
		"lunge": 6.4, "lunge_win": [0.0, 0.75], "carry": true, "hop": 4.2, "damage": 30, "stagger": 1.45, "force": 5.5,
		"keys": [
			[0.0, {"lean": -0.4, "sx": -0.3, "el": 0.3, "wx": -1.5, "legl": 0.4, "legr": -0.4}],
			[0.3, {"lean": 0.15, "twist": -0.2, "sx": 2.9, "sz": 0.2, "el": 0.6, "wx": 1.2,
				"lx": 0.9, "lz": -0.5, "legl": 1.0, "kneel": -1.5, "legr": -0.4, "kneer": -0.9, "cloak": -0.5}],
			[0.55, {"lean": -0.55, "twist": 0.1, "sx": 0.8, "sy": 0.1, "el": 0.1, "wx": 0.95,
				"lx": -0.6, "legl": 0.5, "kneel": -0.8, "legr": -0.5, "kneer": -0.6, "cloak": -0.7}],
			[0.75, {"lean": -0.45, "drop": -0.2, "sx": 0.6, "el": 0.35, "wx": 1.2,
				"legl": 0.6, "legr": -0.4, "kneel": -1.0, "kneer": -1.0, "cloak": -0.3}],
			[1.0, {}],
		],
	},
	# Combo 1: horizontal slash from right to left.
	"slash1": {
		"dur": 0.54, "active": [0.3, 0.62], "cancel": 0.72, "next": "slash2", "cost": 18.0,
		"lunge": 2.4, "lunge_win": [0.15, 0.55], "damage": 18,
		"keys": [
			[0.0, {"twist": -0.2}],
			[0.22, {"twist": -0.75, "lean": -0.05, "sx": 1.25, "sy": -1.1, "sz": 0.35, "el": 0.5, "wx": 0.5,
				"lx": 0.6, "lz": -0.6}],
			[0.45, {"twist": 0.55, "lean": -0.22, "drop": -0.08, "sx": 1.3, "sy": 0.9, "sz": 0.1, "el": 0.05, "wx": 0.25,
				"lx": -0.3, "lz": -0.9, "legl": 0.45, "kneel": -0.5, "cloak": -0.35}],
			[0.7, {"twist": 0.75, "lean": -0.18, "sx": 1.3, "sy": 1.4, "el": 0.4, "wx": 0.5, "lz": -0.7, "cloak": -0.25}],
			[1.0, {"twist": 0.4}],
		],
	},
	# Combo 2: backhand slash from left to right.
	"slash2": {
		"dur": 0.54, "active": [0.3, 0.62], "cancel": 0.72, "next": "slash3", "cost": 18.0,
		"lunge": 2.4, "lunge_win": [0.15, 0.55], "damage": 18,
		"keys": [
			[0.0, {"twist": 0.6, "sx": 1.3, "sy": 1.4, "el": 0.5, "wx": 0.5}],
			[0.22, {"twist": 0.85, "lean": -0.08, "sx": 1.0, "sy": 1.6, "el": 0.8, "wx": 0.7}],
			[0.45, {"twist": -0.6, "lean": -0.24, "drop": -0.10, "sx": 1.15, "sy": -1.0, "sz": 0.4, "el": 0.05, "wx": 0.2,
				"lx": 0.5, "lz": -0.4, "legl": 0.45, "kneel": -0.5, "cloak": -0.35}],
			[0.7, {"twist": -0.8, "lean": -0.18, "sx": 1.3, "sy": -1.4, "el": 0.4, "wx": 0.4, "cloak": -0.25}],
			[1.0, {"twist": -0.3}],
		],
	},
	# Combo 3: rising diagonal slash from low left to high right.
	"slash3": {
		"dur": 0.62, "active": [0.32, 0.65], "cancel": 0.78, "next": "spin", "cost": 22.0,
		"lunge": 2.6, "lunge_win": [0.2, 0.6], "damage": 24, "stagger": 1.25,
		"keys": [
			[0.0, {"twist": -0.4, "sx": 1.2, "sy": -0.8}],
			[0.25, {"twist": 0.45, "lean": -0.35, "drop": -0.16, "sx": 0.4, "sy": 0.8, "sz": 0.0, "el": 0.3, "wx": 0.95,
				"legl": 0.55, "kneel": -0.8, "kneer": -0.6}],
			[0.5, {"twist": -0.35, "lean": 0.08, "drop": 0.04, "sx": 2.7, "sy": -0.4, "sz": 0.3, "el": 0.05, "wx": 0.15,
				"lx": -0.4, "lz": -0.8, "cloak": -0.4}],
			[0.72, {"twist": -0.4, "lean": 0.1, "sx": 2.9, "sy": -0.5, "el": 0.3, "wx": 0.3, "cloak": -0.3}],
			[1.0, {}],
		],
	},
	# Combo 4 (finisher): a full spinning slash with a small hop.
	"spin": {
		"dur": 0.9, "active": [0.22, 0.62], "cancel": 1.1, "next": "", "cost": 32.0,
		"lunge": 2.9, "lunge_win": [0.1, 0.6], "hop": 3.0, "damage": 40, "stagger": 2.1, "force": 6.5, "arc": -1.0,
		"keys": [
			[0.0, {}],
			[0.2, {"twist": 0.9, "lean": -0.2, "drop": -0.14, "sx": 1.4, "sy": 1.3, "el": 0.6, "wx": 0.5,
				"kneel": -0.7, "kneer": -0.7}],
			[0.6, {"twist": 0.9 - TAU - 0.4, "lean": -0.1, "sx": 1.38, "sy": -0.3, "sz": 0.6, "el": 0.0, "wx": 0.15,
				"lx": 0.0, "lz": -1.2, "legl": 0.2, "legr": -0.1, "cloak": -1.0}],
			[0.8, {"twist": -TAU + 0.3, "lean": -0.25, "drop": -0.12, "sx": 1.2, "sy": -0.9, "el": 0.3, "wx": 0.4,
				"kneel": -0.6, "kneer": -0.6, "cloak": -0.4}],
			[1.0, {"twist": -TAU}],
		],
	},
	# Whirlwind, a skill: one wide, flat turn, almost without a wind-up. It picks up the combo
	# where it cut in, so its own `next` is only used from standing.
	"whirl": {
		"dur": 0.6, "active": [0.1, 0.62], "cancel": 0.7, "next": "slash1", "cost": 24.0, "reach": 4.5,
		"lunge": 3.0, "lunge_win": [0.05, 0.7], "damage": 36, "poise": 25.0, "force": 4.0, "arc": -1.0,
		"keys": [
			[0.0, {"twist": 0.7, "lean": -0.16, "drop": -0.08, "sx": 1.4, "sy": 0.9, "sz": 0.2, "el": 0.4, "wx": 0.4,
				"kneel": -0.5, "kneer": -0.5}],
			[0.1, {"twist": 0.6, "lean": -0.2, "drop": -0.12, "sx": 1.45, "sy": 0.6, "sz": 0.4, "el": 0.15, "wx": 0.2,
				"lz": -0.8, "legl": 0.4, "legr": -0.3, "kneel": -0.6, "kneer": -0.6, "cloak": -0.5}],
			[0.62, {"twist": -0.3 - TAU, "lean": -0.14, "drop": -0.10, "sx": 1.5, "sy": -0.4, "sz": 0.6, "el": 0.0, "wx": 0.12,
				"lx": 0.0, "lz": -1.3, "legl": 0.4, "legr": -0.3, "kneel": -0.5, "kneer": -0.5, "cloak": -1.0}],
			[0.78, {"twist": -0.3 - TAU, "lean": -0.22, "drop": -0.12, "sx": 1.2, "sy": -0.9, "el": 0.3, "wx": 0.4,
				"legl": 0.5, "kneel": -0.7, "kneer": -0.6, "cloak": -0.4}],
			[1.0, {"twist": -TAU}],
		],
	},
}


## Dive roll: push off, fly forward almost flat with arms reaching ahead, somersault
## over the shoulder tucked tight, then come up on one knee and rise.
## Here "lean" is the full body pitch: it goes once around (-TAU) for the somersault.
const ROLL := {
	"keys": [
		[0.0, {"lean": -0.25, "drop": -0.1, "sx": 0.5, "el": 0.4, "lx": 0.5,
			"legl": 0.3, "kneel": -0.6, "legr": -0.4, "kneer": -0.6}],
		# Flying dive, nearly flat.
		[0.18, {"lean": -1.35, "lift": 0.28, "squash": 0.95, "sx": 2.7, "sz": 0.15, "el": 0.1, "wx": 0.3,
			"lx": 2.7, "lz": -0.15, "lel": 0.1, "legl": -0.2, "kneel": -0.3, "legr": -0.35, "kneer": -0.5, "cloak": -0.4}],
		# Curling into a ball and rolling over: the body squashes and spins around
		# its own middle, so the head stays above the ground while upside down.
		[0.3, {"lean": -2.4, "lift": 0.05, "pivot": 0.55, "squash": 0.7, "sx": 1.6, "el": 0.9, "wx": 0.6,
			"lx": 1.6, "lel": 0.9, "legl": 1.0, "kneel": -1.6, "legr": 1.0, "kneer": -1.6, "cloak": -0.8}],
		[0.45, {"lean": -4.4, "pivot": 0.47, "squash": 0.6, "sx": 0.9, "el": 1.4, "wx": 0.8, "lx": 0.9, "lel": 1.4,
			"legl": 1.7, "kneel": -2.3, "legr": 1.7, "kneer": -2.3, "cloak": -1.0}],
		[0.6, {"lean": -6.0, "pivot": 0.5, "squash": 0.75, "drop": -0.08, "sx": 0.6, "el": 0.6, "lx": 0.8, "lel": 0.4,
			"legl": 1.4, "kneel": -1.8, "legr": 0.4, "kneer": -1.9, "cloak": -0.5}],
		# Up on one knee: front foot planted, back knee down, sword arm out behind.
		[0.74, {"lean": -TAU - 0.35, "drop": -0.24, "sx": -0.3, "sz": 0.7, "el": 0.3, "wx": 0.6,
			"lx": 0.7, "lz": -0.2, "lel": 0.3, "legl": 1.25, "kneel": -1.45, "legr": -0.05, "kneer": -1.6, "cloak": -0.3}],
		[1.0, {"lean": -TAU - 0.12, "drop": -0.06, "sx": 0.1, "sz": 0.35, "el": 0.5,
			"legl": 0.35, "kneel": -0.4, "legr": -0.2, "kneer": -0.5}],
	],
}


static func value(pose: Dictionary, key: String) -> float:
	return pose.get(key, READY[key])


## The pose of a move at normalized time k (0..1), eased between key poses.
static func sample(move: Dictionary, k: float) -> Dictionary:
	var keys: Array = move.keys
	var out := {}
	for i in keys.size() - 1:
		var a: Array = keys[i]
		var b: Array = keys[i + 1]
		if k <= b[0] or i == keys.size() - 2:
			var u: float = smoothstep(0.0, 1.0, clampf((k - a[0]) / (b[0] - a[0]), 0.0, 1.0))
			for key in READY:
				out[key] = lerpf(value(a[1], key), value(b[1], key), u)
			return out
	return out


## Forward speed of a move's lunge at normalized time k.
static func lunge_speed(move: Dictionary, k: float) -> float:
	var win: Array = move.lunge_win
	if k < win[0] or k > win[1]:
		return 0.0
	var u: float = (k - win[0]) / (win[1] - win[0])
	if move.get("carry", false):
		return move.lunge * (1.0 - u * u)
	return move.lunge * sin(PI * u)
