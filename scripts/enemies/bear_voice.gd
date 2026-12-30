extends Node3D
## What the bear sounds like. It is meant to be heard long before it's seen: growls carry through
## the trees, then its breath, its weight on the ground and the twigs it breaks.
## The sounds are made by concepts/source/bear_voice.py.

const FOLDER := "res://assets/audio/bear/"
## How near the hunter has to be for it to growl at them, and to hear it breathe.
const HEARD_FROM := 75.0
const BREATH_FROM := 24.0

var _sounds := {}

var _throat: AudioStreamPlayer3D
var _feet: Array[AudioStreamPlayer3D] = []
var _next_foot := 0
var _wait := 1.5  # Seconds until it next makes itself heard.
var _breath_wait := 2.0
var _warned := false
var _rushed := false
var _was := -1
var _attack := {}
var _last := ""


func _ready() -> void:
	_beast_bus()
	_throat = _player(9.0, 130.0)
	for k in 4:
		_feet.append(_player(4.0, 60.0))


## A little echo, as between trunks and rock.
static func _beast_bus() -> void:
	if AudioServer.get_bus_index("Beasts") >= 0:
		return
	AudioServer.add_bus()
	var at := AudioServer.bus_count - 1
	AudioServer.set_bus_name(at, "Beasts")
	var echo := AudioEffectReverb.new()
	echo.room_size = 0.7
	echo.damping = 0.8
	echo.wet = 0.14
	AudioServer.add_bus_effect(at, echo)
	var limit := AudioEffectHardLimiter.new()  # A roar in your face stays clean.
	limit.ceiling_db = -1.0
	AudioServer.add_bus_effect(at, limit)


func _player(size: float, reach: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.unit_size = size
	p.max_distance = reach
	p.max_db = 3.0
	p.attenuation_filter_cutoff_hz = 2600.0  # Far off, only the low rumble gets through.
	p.attenuation_filter_db = -18.0
	p.bus = "Beasts"
	add_child(p)
	return p


## One of the takes of a sound, not the same one twice running.
func _take(what: String, takes: int) -> AudioStream:
	var name_of := what + (str(randi_range(1, takes)) if takes > 1 else "")
	if takes > 1 and name_of == _last:
		name_of = what + str(int(name_of.right(1)) % takes + 1)
	_last = name_of
	if not _sounds.has(name_of):
		_sounds[name_of] = load(FOLDER + name_of + ".wav")
	return _sounds[name_of]


## from: seconds into the sound to start at.
func _say(what: String, takes: int, loud := 0.0, from := 0.0) -> void:
	# A roar it has only just begun isn't cut off by another.
	if what == "roar" and _throat.playing and _throat.stream.resource_path.contains("roar") and _throat.get_playback_position() < 1.2:
		return
	_throat.stream = _take(what, takes)
	_throat.volume_db = loud
	_throat.pitch_scale = randf_range(0.93, 1.05)
	_throat.play(from)


## Once a frame, with the monster it belongs to.
func update(mob: CharacterBody3D, delta: float) -> void:
	var far: float = mob.global_position.distance_to(mob.target.global_position)
	var changed: bool = mob.state != _was
	var before := _was
	_was = mob.state
	match mob.state:
		mob.State.IDLE:
			_wait -= delta
			_breath_wait -= delta
			# Losing patience: one growl, close by, is the warning.
			var nerve: float = mob.haunt.nerve if mob.haunt else 0.0
			var edge: bool = mob.haunt and mob.haunt.is_at_edge()
			var rushing: bool = mob.haunt and mob.haunt.is_rushing()
			if rushing and not _rushed:
				_say("roar", 3, 4.0)
			_rushed = rushing
			if mob.haunt and mob.haunt.is_still():
				_throat.volume_db -= 45.0 * delta  # Not a sound. That's the last warning.
				return
			if nerve > 0.4 and not _warned:
				_wait = 0.0
			_warned = nerve > 0.4 or (_warned and nerve > 0.2)
			if mob.target.is_dead() or far > HEARD_FROM:
				_wait = maxf(_wait, 0.8)
			elif _wait <= 0.0:
				# The nearer they come, the less it lets up.
				_wait = lerpf(4.5, 10.0, clampf(far / HEARD_FROM, 0.0, 1.0)) * randf_range(0.8, 1.25)
				if edge:
					_wait = randf_range(5.4, 6.6)  # A growl, then a couple of seconds of only breath.
				_breath_wait = 3.0
				_say("growl", 1, 4.0)
			elif far < BREATH_FROM and _breath_wait <= 0.0 and not _throat.playing:
				_breath_wait = randf_range(1.0, 1.5) if edge else randf_range(1.9, 2.8)
				_say("huff", 1, -5.0)
		mob.State.CHASE:
			if changed and before == mob.State.IDLE:
				_say("roar", 3, 5.0)
			_wait -= delta
			if _wait <= 0.0 and not _throat.playing:
				_wait = randf_range(2.2, 4.0)
				_say("huff", 1, -2.0)
		mob.State.ATTACK:
			if changed or not is_same(_attack, mob.attack):
				_attack = mob.attack
				if mob._last == "charge" or mob.attack.has("bluff"):
					_say("roar", 3, 4.0)
				elif mob._last == "swipes":
					_say("bark", 3, 1.0)
				else:
					_say("growl", 1, 4.0, 0.9)  # Already swollen: it warns of the blow at once.
		mob.State.HURT:
			if changed:
				_say("hurt", 2, 2.0)
		mob.State.DEAD:
			if changed:
				_say("dying", 1, 2.0)


## A paw comes down. hard: 0 for a careful step to 1 for a gallop.
func step(at: Vector3, hard: float) -> void:
	_on_ground(at, "step", 6, lerpf(-7.0, 3.0, hard))
	if randf() < 0.10:
		_on_ground(at, "snap", 4, -7.0)


func _on_ground(at: Vector3, what: String, takes: int, loud: float) -> void:
	var foot := _feet[_next_foot]
	_next_foot = (_next_foot + 1) % _feet.size()
	foot.global_position = at
	foot.stream = _take(what, takes)
	foot.volume_db = loud
	foot.pitch_scale = randf_range(0.88, 1.08)
	foot.play()


func _exit_tree() -> void:
	_throat.stop()
	for foot in _feet:
		foot.stop()
