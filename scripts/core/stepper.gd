extends RefCounted
## Ledge climbing shared by everything that walks.


## If a low ledge blocks `motion`, lift the body onto it (floor snapping then settles it).
## Returns how far it rose, so the model can ease up instead of popping.
static func step_up(body: CharacterBody3D, motion: Vector3, max_step: float) -> float:
	# Not while rising from a jump; but do work while perched on a tile corner,
	# which the rounded capsule doesn't count as floor.
	if body.velocity.y > 0.5 or motion.length() < 0.0001:
		return 0.0
	# Look a little further ahead than one frame, so slow walking still detects the ledge.
	var probe := motion.normalized() * maxf(motion.length(), 0.08)
	var from := body.global_transform
	if not body.test_move(from, probe):
		return 0.0  # Nothing in the way.
	var lift := Vector3.UP * max_step
	if body.test_move(from, lift):
		return 0.0  # No headroom.
	var raised := from.translated(lift)
	if body.test_move(raised, probe):
		return 0.0  # Still blocked higher up: a real wall.
	# Drop back down onto the ledge from above it.
	var ahead := raised.translated(probe)
	var hit := KinematicCollision3D.new()
	if body.test_move(ahead, -lift, hit):
		var rise := lift.y + hit.get_travel().y
		if rise > 0.01 and hit.get_normal().y > cos(body.floor_max_angle):
			body.global_position.y += rise + 0.01
			return rise + 0.01
	return 0.0
