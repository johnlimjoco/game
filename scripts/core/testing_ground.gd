extends "res://scripts/core/main.gd"
## Testing ground: pick any mix of monsters and fight them in an empty, flat space. Open with F4 from the
## game, T or Enter from the Attack Lab, or
##   godot --path . res://scenes/testing_ground.tscn -- --mobs bear:1,bat:3 [--attack bear/charge]
## Tab opens the menu, R starts the fight over. The weapons lie on the ground: walk up and press F.

const Menu = preload("res://scripts/core/testing_menu.gd")
const MobReadout = preload("res://scripts/core/mob_readout.gd")
const HitZone = preload("res://scripts/combat/hit_zone.gd")
const Library = preload("res://scripts/combat/attack_library.gd")
const Mob = preload("res://scripts/enemies/mob.gd")

const START := Vector3(0, 0.6, 10.0)
const MOBS_AT := Vector3(0, 0, -3.0)
## Where each weapon lies: spread out either side of where the hunter starts, a few steps ahead.
const WEAPONS_AT := Vector3(0, 0, 7.4)
const WEAPONS_APART := 1.7

# Remembered when hopping to the Attack Lab and back.
static var lineup := {"bearer": 1, "mauler": 1, "greybeard": 1, "sneak": 1, "chopper": 1, "lancer": 1}
static var options := {"immortal": false, "peaceful": false, "zones": false, "slow": false, "returns": true}
## Opens straight into the fight instead of the menu: the first time, and when coming from the lab.
static var skip_menu := true
## Monsters hold off until the first weapon has been picked up.
static var _armed := false

var menu: Control
var _zones := ImmediateMesh.new()
var _since_hurt := 0.0
var _last_health := 0


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--mobs")
	if i >= 0:
		lineup = {}
		for part in args[i + 1].split(","):
			lineup[part.get_slice(":", 0)] = maxi(int(part.get_slice(":", 1)), 1)
		skip_menu = true
	i = args.find("--attack")
	if i >= 0:
		MobBand.only_attack = args[i + 1].get_slice("/", 1)
	if not _been_here and not "--bot" in args:
		Items.worn.main_hand = ""  # Opened on its own: start by choosing a weapon.
	super()
	_lay_out()
	add_child(HitZone.surface(_zones))
	var layer := CanvasLayer.new()
	layer.layer = 3
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	var readout := MobReadout.new()
	readout.band = _band
	layer.add_child(readout)
	menu = Menu.new()
	menu.ground = self
	layer.add_child(menu)
	apply_options()
	if "--menu" in args:
		menu.visible = true  # For pictures: doesn't stop the game.
	if not skip_menu and _screenshot_path == "":
		_wants_mouse = false
		menu.open()
	skip_menu = false
	if "--parade" in args:  # Test hook: everyone in a row by the hunter, facing the camera.
		_band.peaceful = true
		_band.process_mode = Node.PROCESS_MODE_DISABLED
		for k in _band.mobs.size():
			_band.mobs[k].global_position = START + Vector3((k - (_band.mobs.size() - 1) * 0.5) * 1.9, -0.6, -3.0 - (k % 2) * 1.2)
			_band.mobs[k].rotation.y = PI * 0.88
			_band.mobs[k].reset_physics_interpolation()


func _exit_tree() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0


## Nothing but level ground, with a line every 5 m to judge distances by.
func _make_world() -> void:
	_setup_light()
	const SIZE := 600.0
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()  # Goes on forever, so nobody can fall off.
	floor_body.add_child(shape)
	add_child(floor_body)
	var ground := Art.box(self, Vector3(SIZE, 0.2, SIZE), Vector3(0, -0.1, 0), Color(0.41, 0.43, 0.36))
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # It would shade itself far off.
	var lines := ImmediateMesh.new()
	lines.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in range(-20, 21):
		var at := k * 5.0
		var wide := 0.05 if k % 4 == 0 else 0.02
		for flip in [false, true]:
			for p: Vector2 in [Vector2(-wide, -100), Vector2(wide, -100), Vector2(wide, 100), Vector2(-wide, -100), Vector2(wide, 100), Vector2(-wide, 100)]:
				lines.surface_add_vertex(Vector3(p.y, 0.006, at + p.x) if flip else Vector3(at + p.x, 0.006, p.y))
	lines.surface_end()
	add_child(HitZone.surface(lines, Color(0.9, 0.93, 0.9, 0.28)))


func _start_spot() -> Vector3:
	return START


func _start_facing() -> float:
	return 0.0


func _set_up_camera() -> void:
	super()


func _add_goblins() -> void:
	_band = MobBand.new()
	_band.camps = [MOBS_AT] as Array[Vector3]
	_band.target = _hunter
	_band.members = _members()
	add_child(_band)


func _members() -> Array:
	var out := []
	for id: String in lineup:
		for k: int in lineup[id]:
			out.append(id)
	return out if not out.is_empty() else ["nobody"]


func _hint() -> String:
	var text := "TESTING GROUND     Tab menu   R restart fight   F2 attack lab   G full game   O outline   F7 resolution   F3 stats     " + _fighting_hint()
	if MobBand.only_attack != "":
		text += "     only using: " + MobBand.only_attack
	return text


## One of every weapon on the ground, except what the hunter already has.
func _lay_out() -> void:
	for item in get_tree().get_nodes_in_group("pickups"):
		item.remove_from_group("pickups")
		item.queue_free()
	var all := Items.in_slot("main_hand")
	for i in all.size():
		if all[i] != Items.worn.main_hand and not Items.carried(all[i]):
			drop(all[i], WEAPONS_AT + Vector3((i - (all.size() - 1) * 0.5) * WEAPONS_APART, 0, 0))


## Everyone back to their places, with whoever is picked in the menu now.
func restart() -> void:
	for rock in _band.get_children():
		if not rock is CharacterBody3D:
			rock.queue_free()
	_band.members = _members()
	_band.muster()
	_hunter.revive(START)
	_lay_out()
	_hunter.rotation.y = 0.0
	_behind_cam.yaw = 0.0
	_behind_cam.snap()
	_hud.hide_death()
	_hint_label.text = _hint()


func _change_fighting() -> void:
	super()
	_last_health = _hunter.health
	apply_options()


func apply_options() -> void:
	_armed = _armed or Items.worn.main_hand != ""
	_band.peaceful = options.peaceful or not _armed
	_band.returns = options.returns
	_band.respawn_delay = 3.0
	_hunter.cannot_die = options.immortal
	Engine.time_scale = 0.5 if options.slow else 1.0


func _on_hunter_defeated() -> void:
	_hud.show_death()
	await get_tree().create_timer(2.2).timeout
	if _hunter.is_dead():  # Unless R was pressed already.
		restart()


func _physics_process(delta: float) -> void:
	_since_hurt = 0.0 if _hunter.health < _last_health else _since_hurt + delta
	_last_health = _hunter.health
	if options.immortal and _since_hurt > 2.0:
		_hunter.health = _hunter.max_health


func _process(delta: float) -> void:
	super(delta)
	_zones.clear_surfaces()
	if not options.zones:
		return
	for g in _band.mobs:
		if g.state != Mob.State.ATTACK or not g.visible:
			continue
		var f: float = g.frame()
		var live := Library.live_hit(g.attack, f)
		var hit: Dictionary = g.attack.hits[0]
		for h: Dictionary in g.attack.hits:
			if f <= h.to:
				hit = h
				break
		if f > g.attack.hits[-1].to or hit.has("thrown"):
			continue
		var at: Vector3 = g.get_global_transform_interpolated().origin
		HitZone.fan(_zones, Vector3(at.x, (_hunter.global_position.y if g.kind.flies else at.y) + 0.08, at.z), g.rotation.y, hit.reach, deg_to_rad(hit.arc), live >= 0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_R:
				restart()
				return
			KEY_G:
				get_tree().change_scene_to_file("res://scenes/hunt.tscn")
				return
			KEY_F4:
				return
	super(event)
