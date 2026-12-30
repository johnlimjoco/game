extends RefCounted
## Swings of the greatsword. Heavy and slow: every one is a commitment, thrown from the feet up.
## Each is a list of key poses in seconds, that the hunter flows through without stopping.
##
## dur, cost, damage, force, stagger, arc, reach, next: as in sword_moves.gd.
## active and cancel: shares of dur in which the blade cuts, and from which the next swing can start.
## lunge, lunge_win: how the step carries the hunter forward. feet: when each stance is stepped into, as
## [seconds, left foot, right foot], each [across, along (forward is negative), turned out].
## slam: seconds in at which the blade strikes the ground.
##
## Keys only name what changes; the rest stays as in the key before:
##   hips    Vector3, off where they rest           turn, lean, roll    of the hips
##   chest   [pitch, yaw, roll] on top of that      look                [pitch, yaw] of the head
##   grip    where the right fist is                blade               [up, round to the left] in degrees
## Lengths in meters, angles in radians except the blade's.

const ORDER := ["slash1", "slash2", "slash3", "run"]

const GUARD := {
	"hips": Vector3(0.02, -0.10, 0.03), "turn": -0.52, "lean": -0.07, "roll": 0.0, "chest": [-0.10, -0.14, 0.0], "look": [0.02, 0.0],
	"grip": Vector3(0.21, 0.80, -0.15), "blade": [-16, -118],
}

## Pulled off the back, up over the right shoulder, with the blade still hanging behind.
const DRAW := {
	"chest": [0.04, -0.30, -0.06], "grip": Vector3(0.27, 1.40, 0.0), "blade": [-28, 176],
}

const MOVES := {
	# Down across the body from over the right shoulder, on a long passing step.
	"slash1": {
		"dur": 1.30, "active": [0.455, 0.61], "cancel": 0.72, "next": "slash2", "cost": 26.0,
		"lunge": 3.8, "lunge_win": [0.28, 0.56], "damage": 42, "stagger": 1.0, "force": 6.0, "arc": 0.1,
		"feet": [[0.0, [-0.13, -0.24, 0.08], [0.16, 0.22, -0.85]], [0.36, [-0.15, 0.24, 0.65], [0.12, -0.36, -0.05]]],
		"keys": [
			[0.22, {"hips": Vector3(0.05, -0.17, 0.10), "turn": -0.80, "lean": -0.06, "chest": [-0.14, -0.30, -0.06], "grip": Vector3(0.29, 0.84, 0.02), "blade": [-4, -146]}],
			[0.46, {"hips": Vector3(0.03, -0.06, 0.03), "turn": -0.70, "lean": 0.03, "chest": [0.10, -0.42, -0.12], "grip": Vector3(0.23, 1.27, -0.02), "blade": [52, -168]}],
			[0.56, {"hips": Vector3(0.0, -0.08, -0.04), "turn": -0.38, "lean": -0.08, "chest": [0.02, -0.30, -0.06], "grip": Vector3(0.18, 1.30, -0.22), "blade": [104, 16]}],
			[0.655, {"hips": Vector3(-0.02, -0.15, -0.10), "turn": 0.14, "lean": -0.22, "chest": [-0.22, 0.10, 0.05], "grip": Vector3(0.03, 1.05, -0.45), "blade": [22, 10]}],
			[0.75, {"hips": Vector3(-0.03, -0.19, -0.11), "turn": 0.46, "lean": -0.28, "chest": [-0.26, 0.32, 0.10], "grip": Vector3(-0.18, 0.76, -0.36), "blade": [-24, 62]}],
			[0.90, {"hips": Vector3(-0.03, -0.17, -0.09), "turn": 0.64, "lean": -0.22, "chest": [-0.20, 0.42, 0.10], "grip": Vector3(-0.30, 0.76, -0.12), "blade": [-16, 122]}],
			[1.10, {"hips": Vector3(-0.03, -0.14, -0.06), "turn": 0.62, "lean": -0.16, "chest": [-0.16, 0.40, 0.06], "grip": Vector3(-0.29, 0.80, -0.10), "blade": [-8, 134]}],
			[1.30, {"hips": Vector3(-0.02, -0.12, -0.04), "turn": 0.52, "lean": -0.12, "chest": [-0.13, 0.32, 0.04], "grip": Vector3(-0.27, 0.82, -0.11), "blade": [-8, 130]}],
		],
	},
	# A wide, flat cut back the other way, the whole body unwinding behind it.
	"slash2": {
		"dur": 1.25, "active": [0.43, 0.62], "cancel": 0.74, "next": "slash3", "cost": 26.0,
		"lunge": 3.4, "lunge_win": [0.24, 0.54], "damage": 42, "stagger": 1.0, "force": 6.0, "arc": -0.2,
		"feet": [[0.0, [-0.15, 0.20, 0.65], [0.12, -0.26, -0.05]], [0.30, [-0.13, -0.36, 0.05], [0.16, 0.24, -0.80]]],
		"keys": [
			[0.20, {"hips": Vector3(-0.05, -0.16, 0.05), "turn": 0.74, "lean": -0.10, "chest": [-0.12, 0.46, 0.04], "grip": Vector3(-0.31, 0.92, -0.05), "blade": [2, 150]}],
			[0.42, {"hips": Vector3(-0.04, -0.12, 0.03), "turn": 0.72, "lean": -0.04, "chest": [-0.04, 0.54, 0.06], "grip": Vector3(-0.27, 1.10, -0.06), "blade": [16, 166]}],
			[0.52, {"hips": Vector3(-0.01, -0.13, -0.03), "turn": 0.36, "lean": -0.10, "chest": [-0.08, 0.36, 0.02], "grip": Vector3(-0.18, 1.08, -0.28), "blade": [10, 112]}],
			[0.62, {"hips": Vector3(0.02, -0.16, -0.08), "turn": -0.16, "lean": -0.16, "chest": [-0.14, -0.06, -0.05], "grip": Vector3(0.06, 1.03, -0.45), "blade": [2, 14]}],
			[0.72, {"hips": Vector3(0.03, -0.17, -0.08), "turn": -0.56, "lean": -0.16, "chest": [-0.12, -0.34, -0.08], "grip": Vector3(0.30, 1.01, -0.28), "blade": [3, -72]}],
			[0.88, {"hips": Vector3(0.04, -0.15, -0.05), "turn": -0.76, "lean": -0.12, "chest": [-0.08, -0.48, -0.06], "grip": Vector3(0.37, 0.99, -0.05), "blade": [10, -138]}],
			[1.06, {"hips": Vector3(0.04, -0.12, -0.02), "turn": -0.74, "lean": -0.10, "chest": [-0.06, -0.46, -0.04], "grip": Vector3(0.35, 0.98, -0.02), "blade": [14, -152]}],
			[1.25, {"hips": Vector3(0.03, -0.10, 0.0), "turn": -0.66, "lean": -0.08, "chest": [-0.07, -0.36, -0.03], "grip": Vector3(0.31, 0.92, -0.04), "blade": [6, -146]}],
		],
	},
	# Up over the head with everything there is, held for a breath, and brought down into the ground.
	"slash3": {
		"dur": 1.80, "active": [0.445, 0.545], "cancel": 0.80, "next": "slash1", "cost": 38.0,
		"lunge": 3.8, "lunge_win": [0.34, 0.52], "damage": 78, "stagger": 1.35, "force": 8.0, "arc": 0.45, "reach": 2.35, "slam": 0.94,
		"feet": [[0.0, [-0.13, -0.28, 0.05], [0.16, 0.20, -0.80]], [0.62, [-0.15, 0.24, 0.55], [0.13, -0.38, -0.05]]],
		"keys": [
			[0.26, {"hips": Vector3(0.04, -0.17, 0.09), "turn": -0.62, "lean": -0.12, "chest": [-0.16, -0.36, 0.0], "grip": Vector3(0.28, 0.86, 0.0), "blade": [10, -164]}],
			[0.58, {"hips": Vector3(0.02, -0.02, 0.06), "turn": -0.30, "lean": 0.06, "chest": [0.16, -0.16, 0.0], "look": [0.06, 0.0], "grip": Vector3(0.09, 1.45, -0.06), "blade": [132, 8]}],
			[0.76, {"hips": Vector3(0.01, 0.0, 0.03), "turn": -0.22, "lean": 0.08, "chest": [0.20, -0.10, 0.0], "grip": Vector3(0.06, 1.50, -0.04), "blade": [146, 5]}],
			[0.84, {"hips": Vector3(0.0, -0.07, -0.05), "turn": -0.06, "lean": -0.10, "chest": [-0.02, -0.02, 0.0], "grip": Vector3(0.03, 1.38, -0.34), "blade": [92, 2]}],
			[0.90, {"hips": Vector3(0.0, -0.17, -0.12), "turn": 0.06, "lean": -0.30, "chest": [-0.28, 0.02, 0.0], "look": [-0.10, 0.0], "grip": Vector3(0.01, 0.98, -0.50), "blade": [18, 0]}],
			[0.96, {"hips": Vector3(0.0, -0.25, -0.14), "turn": 0.10, "lean": -0.42, "chest": [-0.36, 0.04, 0.0], "grip": Vector3(0.0, 0.62, -0.46), "blade": [-27, 0]}],
			[1.04, {"hips": Vector3(0.0, -0.27, -0.13), "turn": 0.11, "lean": -0.44, "chest": [-0.38, 0.05, 0.0], "grip": Vector3(0.0, 0.62, -0.45), "blade": [-26, 1]}],
			[1.24, {"hips": Vector3(0.0, -0.25, -0.11), "turn": 0.08, "lean": -0.40, "chest": [-0.33, 0.02, 0.0], "grip": Vector3(0.0, 0.63, -0.43), "blade": [-28, 0]}],
			[1.52, {"hips": Vector3(0.01, -0.16, -0.04), "turn": -0.16, "lean": -0.20, "chest": [-0.16, -0.10, 0.0], "look": [0.0, 0.0], "grip": Vector3(0.12, 0.76, -0.32), "blade": [-24, -40]}],
			[1.80, {"hips": Vector3(0.02, -0.11, 0.02), "turn": -0.44, "lean": -0.08, "chest": [-0.10, -0.14, 0.0], "grip": Vector3(0.20, 0.80, -0.17), "blade": [-18, -104]}],
		],
	},
	# At a run: the blade comes round off the shoulder with all that speed behind it, and carries on past.
	"run": {
		"dur": 1.45, "active": [0.29, 0.46], "cancel": 0.72, "next": "slash2", "cost": 34.0,
		"lunge": 6.5, "lunge_win": [0.0, 0.60], "carry": true, "damage": 58, "stagger": 1.5, "force": 7.5, "arc": 0.0, "reach": 2.2,
		"feet": [[0.0, [-0.12, -0.34, 0.05], [0.13, 0.26, -0.4]], [0.26, [-0.15, 0.30, 0.55], [0.12, -0.42, -0.05]], [0.62, [-0.17, 0.22, 0.60], [0.14, -0.34, -0.05]]],
		"keys": [
			[0.17, {"hips": Vector3(0.04, -0.13, -0.02), "turn": -0.74, "lean": -0.20, "chest": [-0.08, -0.40, -0.08], "grip": Vector3(0.31, 0.95, 0.04), "blade": [8, -160]}],
			[0.33, {"hips": Vector3(0.03, -0.05, -0.02), "turn": -0.70, "lean": -0.10, "chest": [0.06, -0.44, -0.12], "grip": Vector3(0.25, 1.24, -0.06), "blade": [48, -172]}],
			[0.42, {"hips": Vector3(0.0, -0.09, -0.06), "turn": -0.34, "lean": -0.18, "chest": [-0.04, -0.28, -0.06], "grip": Vector3(0.19, 1.27, -0.26), "blade": [100, 24]}],
			[0.50, {"hips": Vector3(-0.02, -0.19, -0.12), "turn": 0.20, "lean": -0.34, "chest": [-0.28, 0.14, 0.05], "grip": Vector3(0.02, 0.98, -0.48), "blade": [14, 12]}],
			[0.59, {"hips": Vector3(-0.04, -0.27, -0.12), "turn": 0.56, "lean": -0.40, "chest": [-0.32, 0.36, 0.12], "grip": Vector3(-0.20, 0.68, -0.38), "blade": [-22, 70]}],
			[0.76, {"hips": Vector3(-0.05, -0.28, -0.08), "turn": 0.80, "lean": -0.32, "chest": [-0.26, 0.50, 0.14], "grip": Vector3(-0.33, 0.70, -0.08), "blade": [-10, 136]}],
			[1.02, {"hips": Vector3(-0.05, -0.22, -0.04), "turn": 0.76, "lean": -0.22, "chest": [-0.20, 0.46, 0.08], "grip": Vector3(-0.32, 0.78, -0.06), "blade": [-4, 146]}],
			[1.45, {"hips": Vector3(-0.03, -0.13, -0.02), "turn": 0.52, "lean": -0.12, "chest": [-0.13, 0.30, 0.04], "grip": Vector3(-0.27, 0.82, -0.11), "blade": [-8, 130]}],
		],
	},
}
