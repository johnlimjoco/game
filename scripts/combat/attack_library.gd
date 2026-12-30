extends RefCounted
## Monster attacks, loaded from data/*.json so they can be tuned without touching code.
## Everything is measured in frames (60 per second), degrees and meters.
##
## A monster: health, poise (stagger damage it takes before being knocked back) and
## weapon_weight (heavier weapons do more stagger damage; see stagger.gd), and optionally
## guard: its own resting pose, over GUARD below.
##
## An attack:
##   label, frames      display name and total length
##   range              [min, max] distance to the hunter at which it may start
##   track_until        frame at which the monster stops turning to follow the hunter
##   cooldown           optional: seconds before the same monster may use it again
##   lead               optional: seconds ahead of a moving hunter to aim
##   steer              optional: degrees per second a charge can bend once under way
##   shake_off          optional: a roll within this many meters makes a charge stop bending
##   past               optional: a charge pulls up once it is this many meters past the hunter
##   turn               optional: while tracking, turn at most this many degrees per second
##   chase              optional: spells (from/to frames) with their own turn, to swing round after
##                      the hunter between the blows of a combo, then commit to each one
##   stride             optional: leg swing per meter while running (radians, default 4.6)
##   rock               optional [from, to] frames a rock is held, for throws
##   armor              optional [from, to] extra frames in which hits don't interrupt it
##   lunge              forward moves: from/to frames and meters covered
##   press              optional: lunges stop short this many meters from the hunter's middle, so
##                      they close in on someone far off without overrunning someone near
##   hop                optional jump: from/to frames and height
##   hits               live windows: from/to frames, damage, reach (m), arc (degrees to
##                      each side of straight ahead), knockback (m/s), stagger (optional
##                      multiplier on stagger damage, default 1). mercy: optional seconds the
##                      hunter is safe after it lands without staggering them, if shorter than
##                      usual, so the next blow of a combo can land too. shake: jolts the view and kicks up
##                      dust; sweep: draws claw marks at the edge of the
##                      reach, towards the "left" or "right", or "both" paws closing in; thrown: launches a rock, and reach is the size of its impact
##   flow               optional: 1 = move through the "smooth" keys without stopping at each
##   keys               named key poses: frame, ease into it (smooth, in, out, linear), pose
##
## Pose angles (degrees; anything left out uses GUARD):
##   sx sy sz / lx ly lz   weapon arm / free arm: x raises forward, y swings to the left, z out
##   el wx / lel           elbow bend, wrist tilt / free elbow bend
##   lean twist            body pitch (negative = forward) and turn (positive = left)
##   squash                1 = normal, less = crouched, more = stretched
##   legl legr             legs, positive = forward
##   gape                  how open the mouth is;  chain: 1 = flail chain flung out straight
##   stand                 bear only: 0 on all fours, 1 reared up on its hind legs
##   run                   1 = legs run in step with the ground covered (for charges)

const Stagger = preload("res://scripts/combat/stagger.gd")

const FPS := 60.0
## Frames before the first hit at which the weapon glints.
const GLINT_LEAD := 16.0
const PATH := "res://data/mob_attacks.json"

const GUARD := {
	"sx": 26.0, "sy": 0.0, "sz": 17.0, "el": 46.0, "wx": 63.0,
	"lx": 12.0, "ly": 0.0, "lz": -20.0, "lel": 34.0,
	"lean": 0.0, "twist": 0.0, "squash": 1.0,
	"legl": 0.0, "legr": 0.0, "gape": 0.65, "chain": 0.0, "stand": 0.0, "run": 0.0,
}
const EASES := ["smooth", "in", "out", "linear"]

static var _data := {}


static func data() -> Dictionary:
	if _data.is_empty():
		reload()
	return _data


## Re-read the file. Keeps the previous data if the file is broken mid-edit.
static func reload() -> bool:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not parsed is Dictionary:
		push_warning("Couldn't read %s; keeping the attacks already loaded." % PATH)
		return false
	_data = parsed
	return true


static func monster(id: String) -> Dictionary:
	return data()[id]


## The monster's resting pose.
static func guard(id: String) -> Dictionary:
	return GUARD.merged(monster(id).get("guard", {}), true)


static func attack(monster_id: String, attack_id: String) -> Dictionary:
	return data()[monster_id].attacks[attack_id]


## Full pose (degrees) at a frame, eased between the key poses around it.
static func sample(move: Dictionary, frame: float, rest := GUARD) -> Dictionary:
	var keys: Array = move.keys
	var at := keys.size() - 1
	for i in range(1, keys.size()):
		if frame <= keys[i].frame:
			at = i
			break
	var a: Dictionary = keys[at - 1]
	var b: Dictionary = keys[at]
	var flows: bool = move.has("flow") and b.get("ease", "smooth") == "smooth"
	var u := clampf((frame - a.frame) / maxf(b.frame - a.frame, 0.001), 0.0, 1.0)
	match b.get("ease", "smooth"):
		"in": u = u * u
		"out": u = 1.0 - (1.0 - u) * (1.0 - u)
		"smooth": u = smoothstep(0.0, 1.0, u)
	var out := {}
	for k in GUARD:
		var from := _value(move, a, k, rest)
		var to := _value(move, b, k, rest)
		out[k] = _through(move, at, k, rest, from, to, clampf((frame - a.frame) / maxf(b.frame - a.frame, 0.001), 0.0, 1.0)) if flows else lerpf(from, to, u)
	var stride: float = sin(travel(move, frame).x * move.get("stride", 4.6)) * 58.0 * out.run
	out.legl += stride
	out.legr -= stride
	out.step = strike(move, frame)
	return out


## Between two keys on a curve that keeps its speed through them wherever the pose is still going
## the same way, and only comes to rest where it turns back.
static func _through(move: Dictionary, at: int, k: String, rest: Dictionary, from: float, to: float, u: float) -> float:
	var span: float = move.keys[at].frame - move.keys[at - 1].frame
	var u2 := u * u
	var u3 := u2 * u
	return (2.0 * u3 - 3.0 * u2 + 1.0) * from + (u3 - 2.0 * u2 + u) * span * _slope(move, at - 1, k, rest) \
		+ (3.0 * u2 - 2.0 * u3) * to + (u3 - u2) * span * _slope(move, at, k, rest)


static func _slope(move: Dictionary, at: int, k: String, rest: Dictionary) -> float:
	var keys: Array = move.keys
	if at == 0 or at == keys.size() - 1 or keys[at].get("ease", "smooth") != "smooth" or keys[at + 1].get("ease", "smooth") != "smooth":
		return 0.0
	var here := _value(move, keys[at], k, rest)
	var before: float = (here - _value(move, keys[at - 1], k, rest)) / (keys[at].frame - keys[at - 1].frame)
	var after: float = (_value(move, keys[at + 1], k, rest) - here) / (keys[at + 1].frame - keys[at].frame)
	return 2.0 * before * after / (before + after) if before * after > 0.0 else 0.0


## 0 to 1: how far into a blow it is, rising just before each one lands and easing off after.
static func strike(move: Dictionary, frame: float) -> float:
	var out := 0.0
	for hit: Dictionary in move.hits:
		out = maxf(out, smoothstep(hit.from - 9.0, hit.from, frame) * smoothstep(hit.to + 14.0, hit.to, frame))
	return out


static func _value(move: Dictionary, key: Dictionary, k: String, rest: Dictionary) -> float:
	# Spinning attacks finish a whole number of turns round, rather than unwinding.
	if k == "twist" and key.frame >= move.frames:
		return move.get("end_twist", 0.0)
	return key.pose.get(k, rest[k])


## Forward speed (m/s) at a frame.
static func lunge_speed(move: Dictionary, frame: float) -> float:
	for l in move.get("lunge", []):
		if frame >= l.from and frame < l.to:
			return l.meters / (l.to - l.from) * FPS
	return 0.0


## Where the attack has carried the monster by a frame: x = meters forward, y = height.
static func travel(move: Dictionary, frame: float) -> Vector2:
	var out := Vector2.ZERO
	for l in move.get("lunge", []):
		out.x += l.meters * clampf((frame - l.from) / (l.to - l.from), 0.0, 1.0)
	if move.has("hop"):
		var u := clampf((frame - move.hop.from) / (move.hop.to - move.hop.from), 0.0, 1.0)
		out.y = move.hop.height * 4.0 * u * (1.0 - u)
	return out


## Index of the hit window that is live at a frame, or -1.
static func live_hit(move: Dictionary, frame: float) -> int:
	for i in move.hits.size():
		if frame >= move.hits[i].from and frame <= move.hits[i].to:
			return i
	return -1


## Whether the monster is committed and shrugs off most stagger damage. Always true from the
## glint until the last hit has passed: by then, dodging is nearly always the answer.
static func armored(move: Dictionary, frame: float) -> bool:
	if frame >= windup(move) - GLINT_LEAD and frame <= move.hits[-1].to:
		return true
	return move.has("armor") and frame >= move.armor[0] and frame <= move.armor[1]


## Frames from the start of the attack until its first hit can land.
static func windup(move: Dictionary) -> float:
	return move.hits[0].from


## Poise a hit wears away: from the weapon's weight and the length of the wind-up.
static func stagger(monster_id: String, move: Dictionary, hit_index := 0) -> float:
	return Stagger.damage(monster(monster_id).get("weapon_weight", 20.0), windup(move) / FPS,
		move.hits[hit_index].get("stagger", 1.0))


## Stretch or shrink the wind-up. The strike itself keeps its speed and slides along,
## together with everything after it.
static func set_windup(move: Dictionary, frames: float) -> void:
	var shift := frames - windup(move)
	var hold := 1.0  # The last pose before the strike begins.
	for i in range(1, move.keys.size()):
		if move.keys[i].get("ease", "smooth") in ["in", "out"]:
			hold = move.keys[i - 1].frame
			break
	shift = maxf(shift, 6.0 - hold)
	_retime(move, func(f: float) -> float:
		return roundf(f * (hold + shift) / hold) if f <= hold else f + shift)


## Frames after the last hit during which the monster is open to attack.
static func recovery(move: Dictionary) -> float:
	return move.frames - move.hits[-1].to


static func set_recovery(move: Dictionary, frames: float) -> void:
	var last: float = move.hits[-1].to
	var ratio := maxf(frames, 10.0) / recovery(move)
	_retime(move, func(f: float) -> float:
		return f if f <= last else roundf(last + (f - last) * ratio))


## Pass every frame number in the attack through a function.
static func _retime(move: Dictionary, to: Callable) -> void:
	move.frames = to.call(float(move.frames))
	move.track_until = to.call(float(move.track_until))
	if move.has("rock"):
		move.rock = move.rock.map(func(f: float) -> float: return to.call(f))
	if move.has("armor"):
		move.armor = move.armor.map(func(f: float) -> float: return to.call(f))
	for key in move.keys:
		key.frame = to.call(float(key.frame))
	for span in move.hits + move.get("lunge", []) + ([move.hop] if move.has("hop") else []):
		span.from = to.call(float(span.from))
		span.to = to.call(float(span.to))


## The weapon glints just before each hit: 0 = dark, 1 = brightest.
static func glint(move: Dictionary, frame: float) -> float:
	var due := windup(move) - frame
	return maxf(1.0 - absf(due - GLINT_LEAD) / 6.0, 0.0)


## Write everything back, one key pose or hit per line so it stays readable.
static func save() -> void:
	var out := PackedStringArray(["{"])
	var monsters: Array = _data.keys()
	for m in monsters:
		var v: Dictionary = _data[m]
		out.append('  "%s": {' % m)
		out.append('    "health": %s, "poise": %s, "weapon_weight": %s,' % [
			_json(v.health), _json(v.poise), _json(v.get("weapon_weight", 20.0))])
		if v.has("guard"):
			out.append('    "guard": %s,' % _json(v.guard))
		out.append('    "attacks": {')
		var ids: Array = v.attacks.keys()
		for id in ids:
			out.append('      "%s": {' % id)
			var fields: Array = v.attacks[id].keys()
			for f in fields:
				var value: Variant = v.attacks[id][f]
				var comma := "" if f == fields[-1] else ","
				if f in ["keys", "hits", "lunge"]:
					out.append('        "%s": [' % f)
					for i in value.size():
						out.append("          " + _json(value[i]) + ("," if i < value.size() - 1 else ""))
					out.append("        ]" + comma)
				else:
					out.append('        "%s": %s%s' % [f, _json(value), comma])
			out.append("      }" + ("" if id == ids[-1] else ","))
		out.append("    }")
		out.append("  }" + ("" if m == monsters[-1] else ","))
	out.append("}")
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string("\n".join(out) + "\n")


static func _json(v: Variant) -> String:
	if v is float:
		return str(int(v)) if is_equal_approx(v, roundf(v)) else str(snappedf(v, 0.01))
	if v is Array:
		return "[" + ", ".join(v.map(_json)) + "]"
	if v is Dictionary:
		var parts := PackedStringArray()
		for k in v:
			parts.append('"%s": %s' % [k, _json(v[k])])
		return "{" + ", ".join(parts) + "}"
	return JSON.stringify(v)
