extends "res://scripts/hunter/placeholder_hunter.gd"
## The hunter with a greatsword: long, heavy, and held in both hands. Swings are slow to start and
## can't be called back, but nothing small gets up from one in a hurry. At ease it lies
## on the back; on guard it hangs low behind the right hip, already wound up.

const Heavy = preload("res://scripts/hunter/greatsword_moves.gd")

const BLADE_FROM := -0.115  # Where the blade leaves the guard, below the right fist.
const LONG := 1.04
const POINT := 0.13
const WIDE := 0.072
const SECOND_HAND := 0.165  # How far up the hilt the left fist holds.
const WEIGHT := 40.0
const REACHED := 0.38  # How far through drawing it the hand has the hilt.

## The way the numbers of a pose are named in greatsword_moves.gd.
const TOP_QUICK := 7.5  # The sword catches up more slowly than the body that swings it.
const EARLY := 0.035    # Seconds the hips lead a swing by, and
const LATE := 0.030     # the blade trails it by.
const STOP_SHORT := 1.15  # Meters from an enemy at which a swing stops stepping closer.
const STEER := 4.5      # Radians per second a swing can still be turned while it's being raised.

var _times := PackedFloat32Array()
var _curves: Array[PackedFloat32Array] = []  # One per number of a pose.
var _start_speed := PackedFloat32Array()
var _edge := Vector3.RIGHT  # The way the cutting edge faces.
var _last_blade := Vector3.FORWARD
var _slammed := false
var _free_right := Vector3(0.27, 0.69, -0.04)  # The wrist of the right hand when it holds nothing.
var _held_grip := BACK_GRIP  # Where the sword really is, from the hunter's own spot on the ground.


func _init() -> void:
	weapon_weight = WEIGHT
	_moves = Heavy.MOVES
	_point_at = BLADE_FROM - LONG + 0.01
	_reach = 2.0
	_weight_felt = 0.085


func _build_weapon() -> void:
	_sheathed_hilt = Node3D.new()
	_body.add_child(_sheathed_hilt)
	stowed = _along_back(LONG + 0.115)
	_sword = Node3D.new()
	add_child(_sword)  # Not in either hand: the hands go to it.
	make_greatsword(_sword)


## A long, plain knightly sword: narrow blade, straight guard, room for two hands. Runs along -Y.
static func make_greatsword(parent: Node3D) -> void:
	Art.capsule(parent, Vector3(0, -0.07, 0), Vector3(0, 0.215, 0), 0.0165, LEATHER)
	for k in 3:
		Art.cylinder(parent, 0.0195, 0.0195, 0.014, Vector3(0, -0.055 + k * 0.125, 0), LEATHER_DARK, 8)
	Art.cylinder(parent, 0.036, 0.036, 0.026, Vector3(0, 0.248, 0), METAL, 10, Vector3(90, 0, 0))
	Art.cylinder(parent, 0.018, 0.018, 0.034, Vector3(0, 0.248, 0), BRASS, 8, Vector3(90, 0, 0))
	for side in [-1.0, 1.0]:
		Art.capsule(parent, Vector3(0, -0.095, 0), Vector3(side * 0.125, -0.103, 0), 0.0165, METAL)
		Art.sphere(parent, 0.022, Vector3(side * 0.132, -0.104, 0), BRASS, Vector3.ONE, 6)
	var blade := MeshInstance3D.new()
	blade.mesh = _blade_mesh()
	blade.material_override = Art.mat_vertex_color()
	parent.add_child(blade)


## Flat bevels to a sharp edge either side of a dark groove, narrowing all the way to the point.
static func _blade_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var groove := LONG * 0.62
	var rows := [0.0, groove, LONG - POINT, LONG]
	for face: float in [-1.0, 1.0]:
		for i in 3:
			var strips := [[-1.0, -0.26, BLADE], [-0.26, 0.26, METAL if i == 0 else BLADE.darkened(0.10)], [0.26, 1.0, BLADE.lightened(0.18)]]
			for strip: Array in strips:
				var quad: Array[Vector3] = []
				for corner: Array in [[i, 0], [i, 1], [i + 1, 1], [i + 1, 0]]:
					var y: float = rows[corner[0]]
					var share: float = strip[corner[1]]
					var wide := WIDE * 0.5 * (0.0 if corner[0] == 3 else lerpf(1.0, 0.62, y / (LONG - POINT)))
					var thick := 0.0 if absf(share) == 1.0 or corner[0] == 3 else 0.010
					quad.append(Vector3(share * wide, BLADE_FROM - y, thick * face))
				st.set_color(strip[2])
				st.set_normal(Vector3(signf(strip[0] + strip[1]) * 0.35, 0, face).normalized())
				# Clockwise from outside, on both faces.
				for k: int in ([0, 1, 2, 0, 2, 3] if face > 0.0 else [0, 2, 1, 0, 3, 2]):
					st.add_vertex(quad[k])
	return st.commit()


## At ease with the sword on the back unless something is near, or was a moment ago.
func _on_guard() -> bool:
	return _drawn > 0.0


func _start_attack(name: String) -> void:
	super(name)
	if _attack != name:
		return
	_slammed = false
	var from_back := _out < 0.85
	if _out < 1.0:
		# The pose has only known where the sword was headed.
		Motion.put(_pose, Motion.GX, _held_grip - Vector3(0, _step_offset, 0))
		Motion.put(_pose, Motion.BX, _last_blade)
		_pose[Motion.LEFT_ON] = 0.0
		for i in range(Motion.GX, Motion.COUNT):
			_pose_speed[i] = 0.0
	_lay_out(_moves[name], from_back)


## Turn the key poses of a move into one curve per number, starting from wherever the body is now.
## from_back: the first key is pulling it off the back instead, up over the shoulder.
func _lay_out(move: Dictionary, from_back := false) -> void:
	_times = PackedFloat32Array([0.0])
	_curves.clear()
	for i in Motion.COUNT:
		_curves.append(PackedFloat32Array([_pose[i]]))
	_start_speed = _pose_speed.duplicate()
	var now := Heavy.GUARD.duplicate()
	for key: Array in move.keys:
		now.merge(key[1], true)
		if from_back and _times.size() == 1:
			now.merge(Heavy.DRAW, true)
		_times.append(key[0])
		var p := _numbers(now)
		for i in Motion.COUNT:
			_curves[i].append(p[i])


static func _numbers(key: Dictionary) -> PackedFloat32Array:
	var p := Motion.blank()
	Motion.put(p, Motion.HX, key.hips)
	Motion.put(p, Motion.H_PITCH, Vector3(key.lean, key.turn, key.roll))
	Motion.put(p, Motion.C_PITCH, Vector3(key.chest[0], key.chest[1], key.chest[2]))
	p[Motion.N_PITCH] = key.look[0]
	p[Motion.N_YAW] = key.look[1]
	Motion.put(p, Motion.GX, key.grip)
	Motion.put(p, Motion.BX, Motion.way(key.blade[0], key.blade[1]))
	p[Motion.LEFT_ON] = 1.0
	Motion.put(p, Motion.LHX, Vector3(-0.22, 0.85, -0.25))
	return p


## The swing under way, or how the sword is carried.
func _shape(goal: PackedFloat32Array, doing: String, delta: float) -> String:
	if not is_attacking():
		_carry_sword(goal, doing == "air", delta)
		return doing
	var t := _attack_t if _hit_stop > 0.0 else _attack_t + Engine.get_physics_interpolation_fraction() * get_physics_process_delta_time()
	# A swing starts at the ground: the hips are ahead of the shoulders, and the blade comes last.
	var ramp := smoothstep(0.0, 0.15, t)
	for i in Motion.COUNT:
		if i >= Motion.LFX and i <= Motion.RF_YAW:
			continue
		var at := t
		if i <= Motion.H_ROLL:
			at += EARLY * ramp
		elif i >= Motion.BX and i <= Motion.BZ:
			at -= LATE * ramp
		goal[i] = Motion.curve(_times, _curves[i], maxf(at, 0.0), _start_speed[i])
	# On a slope the hips still follow the feet.
	goal[Motion.HY] += minf(_gait._ground[0], _gait._ground[1])
	return "swing"


func _place_feet() -> void:
	super()
	if not is_attacking():
		return
	_gait.step_only = true
	_gait.step_time = 0.22
	for stance: Array in _moves[_attack].feet:
		if _attack_t >= stance[0]:
			_gait.stand_left = Vector3(stance[1][0], stance[1][1], stance[1][2])
			_gait.stand_right = Vector3(stance[2][0], stance[2][1], stance[2][2])


## Where the sword is when it's in hand but not swinging: low behind, on guard. At a run it
## trails, and rides the motion of the body.
func _carry_sword(p: PackedFloat32Array, airborne: bool, delta: float) -> void:
	var moving: float = _gait.pace if _gait.striding or airborne else 0.0
	var running: float = _gait.amount if _gait.striding or airborne else 0.0
	var beat := TAU * (_gait.phase - _gait._duty() * 0.5)
	var bounce := cos(beat * 2.0 - 0.9) * lerpf(0.010, 0.026, running) * moving  # Late: it's heavy.
	var breath := sin(_t * 1.75 - 0.5) * 0.008 * (1.0 - moving)
	var hips := Motion.get3(p, Motion.HX)

	var guard_grip := Vector3(0.21, 0.88, -0.17).lerp(Vector3(0.34, 0.70, 0.05), moving)
	var guard_blade := Motion.way(lerpf(-17, -12, moving) + bounce * 190.0 + breath * 160.0, lerpf(-118, -164, moving) + sin(beat - 0.5) * 5.0 * moving)
	# Carried by the shoulders: it goes up, down and round with them.
	var turn := Basis(Vector3.UP, (p[Motion.C_YAW] + p[Motion.H_YAW]) * 0.55 * moving)
	Motion.put(p, Motion.GX, turn * guard_grip + hips * Vector3(0.8, 1.0, 0.8) + Vector3(0, bounce + breath, 0))
	Motion.put(p, Motion.BX, (turn * guard_blade).normalized())
	p[Motion.LEFT_ON] = (1.0 - smoothstep(0.15, 0.6, moving)) * (0.0 if airborne else 1.0)
	# Free arms swing against the legs, or hang.
	var s := sin(beat - 0.35)
	var hung := hips * Vector3(0.8, 1.0, 0.8) + Vector3(0, breath, 0)
	var free := Vector3(-0.27, 0.69, -0.04).lerp(Vector3(-0.27, 0.80, -0.10), running)
	var right := free * Vector3(-1, 1, 1)
	right += Vector3(-0.05 * maxf(-s, 0.0) * running, 0.10 * absf(s) * running, s * lerpf(0.16, 0.27, running) * moving)
	free += Vector3(0.05 * maxf(s, 0.0) * running, 0.10 * absf(s) * running, 0.0)
	free.z += s * lerpf(0.16, 0.27, running) * moving * -1.0
	if airborne:
		free = Vector3(-0.42, 0.98, -0.14)
		right = Vector3(0.40, 0.92, -0.02)
	Motion.put(p, Motion.LHX, free + hung)
	_free_right = _free_right.lerp(right + hung, 1.0 - exp(-16.0 * delta))


func _quick(channel: int) -> float:
	if channel >= Motion.GX:
		return TOP_QUICK
	return super(channel) if channel >= Motion.LFX and channel <= Motion.RF_YAW else 9.5


## Both arms reach for the hilt; there is nothing left for them to swing by themselves.
func _swing_arms(delta: float, _grounded: bool) -> void:
	var blade := Motion.get3(_pose, Motion.BX).normalized()
	var grip := Motion.get3(_pose, Motion.GX) + Vector3(0, _step_offset, 0)
	var chest := _body.transform * _chest.transform
	var rests: Array[Vector3] = []
	for i in 2:
		rests.append(chest * (Vector3((2.0 * i - 1.0) * SHOULDER.x, SHOULDER.y, SHOULDER.z) - WAIST))
	# A hilt out of reach comes nearer, sooner than the hands let go of it.
	var most := UPPER_ARM + FOREARM + 0.085
	var hold: float = clampf(_pose[Motion.LEFT_ON], 0.0, 1.0)
	# The hand goes to the hilt first; only then does the sword leave the back.
	_out = 1.0 if is_attacking() else move_toward(_out, 1.0 if _drawn > 0.0 else 0.0, delta / (0.62 if _drawn > 0.0 else 0.95))
	var grasp := 1.0 if is_attacking() else smoothstep(0.0, REACHED, _out)
	if _out < 1.0:
		hold *= smoothstep(0.85, 1.0, _out)
		var back := chest * on_back()
		var u := smoothstep(REACHED * 0.9, 1.0, _out)
		grip = _over_shoulder([back.origin, chest * (Vector3(0.27, 1.44, 0.02) - WAIST), chest * (Vector3(0.35, 1.25, -0.12) - WAIST), grip], u)
		blade = _over_shoulder([-back.basis.y, chest.basis * Vector3(-0.05, -0.50, 0.87), chest.basis * Vector3(0.55, 0.45, 0.70), blade], u).normalized()
	for k in 3 if _out >= 1.0 else 0:
		for i in 2:
			var at := grip - blade * (SECOND_HAND if i == 0 else 0.0)
			var gap := at - rests[i]
			if gap.length() > most:
				grip -= gap.normalized() * (gap.length() - most) * (hold if i == 0 else 1.0)
	_turn_edge(blade, delta)
	if _out < 1.0:
		# Flat against the back by the time it gets there.
		var flat := chest.basis * on_back().basis.x
		_edge = _edge.lerp(flat * (1.0 if flat.dot(_edge) >= 0.0 else -1.0), 1.0 - smoothstep(REACHED, 0.75, _out))
		_edge = (_edge - blade * _edge.dot(blade)).normalized()
	_held_grip = grip
	_sword.transform = Transform3D(Basis(_edge, -blade, _edge.cross(-blade)), grip)
	_reach_for(1, rests[1], grip, blade, grasp, _free_right + Vector3(0, _step_offset, 0))
	_reach_for(0, rests[0], grip - blade * SECOND_HAND, blade, hold, Motion.get3(_pose, Motion.LHX) + Vector3(0, _step_offset, 0))


## A path through four places, without stopping on the way.
static func _over_shoulder(by: Array[Vector3], u: float) -> Vector3:
	var x := u * 3.0
	var i := mini(int(x), 2)
	return by[i].cubic_interpolate(by[i + 1], by[maxi(i - 1, 0)], by[mini(i + 2, 3)], x - i)


## The edge leads the way the blade is moving, and stays put when it isn't.
func _turn_edge(blade: Vector3, delta: float) -> void:
	var moved := (blade - _last_blade) / maxf(delta, 0.001)
	_last_blade = blade
	_edge = (_edge - blade * _edge.dot(blade)).normalized()
	moved -= blade * moved.dot(blade)
	if moved.length() > 2.0:
		var to := moved.normalized() * (1.0 if moved.dot(_edge) >= 0.0 else -1.0)
		_edge = _edge.lerp(to, 1.0 - exp(-minf(moved.length() * 2.2, 24.0) * delta))
	elif not is_attacking():
		# At rest it settles with an edge to the ground.
		var to := Vector3.UP
		_edge = _edge.lerp(to * (1.0 if to.dot(_edge) >= 0.0 else -1.0), 1.0 - exp(-4.0 * delta))
	_edge = (_edge - blade * _edge.dot(blade)).normalized()


## Put a fist round the hilt. hold: how much it does; the rest of the way it is at `free`.
func _reach_for(i: int, shoulder: Vector3, hilt: Vector3, blade: Vector3, hold: float, free: Vector3) -> void:
	var side := 2.0 * i - 1.0
	var upper := (_body.transform * _chest.transform).basis
	# The shoulder itself comes along a little.
	var at := hilt.lerp(free, 1.0 - hold)
	shoulder += (at - shoulder).limit_length(0.5) * 0.10
	_arms[i].position = (_body.transform * _chest.transform).affine_inverse() * shoulder
	# The forearm meets the hilt as squarely as it can.
	var along := hilt - shoulder
	along = (along - blade * along.dot(blade) * 0.92).normalized()
	along = (along - blade * along.dot(blade)).normalized()
	var fist := Basis((-along).cross(-blade), -along, -blade)
	var wrist := hilt - fist * Vector3(FIST.x * side, FIST.y, FIST.z)
	wrist = free.lerp(wrist, hold)
	# Elbows down and out, and behind.
	var pole := upper * Vector3(side * 0.75, -0.75, 0.55)
	var elbow := Motion.bend(shoulder, wrist, UPPER_ARM, FOREARM, pole)
	var ends := elbow + (wrist - elbow).normalized() * FOREARM
	var across := pole.cross(wrist - shoulder)
	var upper_arm := Motion.hang(elbow - shoulder, across)
	var forearm := Motion.hang(ends - elbow, across)
	_arms[i].basis = upper.inverse() * upper_arm
	_elbows[i].basis = upper_arm.inverse() * forearm
	var turn := (forearm.inverse() * fist).get_rotation_quaternion()
	turn = Quaternion.IDENTITY.slerp(turn, minf(1.0, MOST_WRIST / maxf(turn.get_angle(), 0.01)) * hold)
	_wrists[i].quaternion = turn


## The sword is placed already, except while the body is thrown about.
func _hold_weapon() -> void:
	if not (is_rolling() or _stagger > 0.0 or _dead):
		return
	_free_right = _within(_wrists[1]).origin
	if _out < 0.7:
		# Still on the back, and stays there.
		_out = 0.0
		var back := _within(_chest) * on_back()
		_held_grip = back.origin
		_last_blade = -back.basis.y.normalized()
		_edge = back.basis.x.normalized()
		_sword.transform = back.orthonormalized()
		return
	_out = 1.0
	# Held out flat to the side in a roll, along the line the body turns about, so it clears the ground.
	var fist := _within(_wrists[1]) * FIST
	fist.y = maxf(fist.y, 0.13)
	var way := Vector3(0.93, 0.22, 0.35).normalized() if is_rolling() else (_body.basis.orthonormalized() * Vector3(0.75, -0.25, 0.6)).normalized()
	var u := smoothstep(0.0, 1.0, _ease * 0.5)
	var blade := Motion.get3(_pose, Motion.BX).slerp(way, u).normalized()
	var grip := Motion.get3(_pose, Motion.GX).lerp(fist, u)
	if _ease * 0.5 >= 1.0:
		Motion.put(_pose, Motion.GX, grip)
		Motion.put(_pose, Motion.BX, blade)
	_edge = (_edge - blade * _edge.dot(blade)).normalized()
	_last_blade = blade
	_sword.transform = Transform3D(Basis(_edge, -blade, _edge.cross(-blade)), grip)
	_pose[Motion.LEFT_ON] = 0.0


## Out of a roll the body flows on by itself; there is no pose to hand over.
func _end_roll() -> void:
	_roll_left = 0.0
	invulnerable = false


func _animate_sword(delta: float) -> void:
	if not is_attacking():
		_drawn = maxf(_drawn - delta, 0.5 if _enemy_near() else 0.0)
	_attack_w = 0.0
	if is_attacking() and _moves[_attack].has("slam") and not _slammed and _attack_t >= _moves[_attack].slam:
		_slammed = true
		get_tree().call_group("view", "shake", 0.38, global_position)
		if is_on_floor():
			var at := global_position - global_basis.z * 1.45
			at.y = _ground_under(at)
			Art.puff(get_parent(), at + Vector3(0, 0.05, 0), Color(0.46, 0.42, 0.34), 9, 0.09, 1.1)


func _steer_attack(move: Dictionary, k: float, delta: float) -> void:
	if k < move.active[0] - 0.10:
		var off := _attack_dir.signed_angle_to(_aim, Vector3.UP)
		_attack_dir = _attack_dir.rotated(Vector3.UP, clampf(off, -STEER * delta, STEER * delta))


func _on_strike(_enemy: Node3D) -> void:
	get_tree().call_group("view", "shake", 0.20, global_position)


## Not a swing's own hop, but its weight: a greatsword isn't called back once it's moving.
func _may_roll() -> bool:
	return not is_attacking() or _attack_t / _moves[_attack].dur > _moves[_attack].cancel


## The step into a swing stops short of whoever is in front, instead of carrying the hunter past them.
func _attack_velocity(dir: Vector3, delta: float) -> Vector3:
	var go := super(dir, delta)
	for enemy: Node3D in get_tree().get_nodes_in_group("enemies"):
		if not enemy.is_alive():
			continue
		var to: Vector3 = enemy.nearest(global_position) - global_position
		if absf(to.y) > 1.5:
			continue
		to.y = 0.0
		var along := to.dot(_attack_dir)
		if along > 0.0 and (to - _attack_dir * along).length() < 0.8:
			go = go.limit_length(maxf(to.length() - enemy.kind.girth - STOP_SHORT, 0.0) * 7.0)
	return go
