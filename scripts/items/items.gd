extends RefCounted
## Everything that can be worn or wielded, and what the hunter has on. There are no classes: the
## weapon in the main hand decides how the hunter fights.

const Bare = preload("res://scripts/hunter/unarmed.gd")
const Sword = preload("res://scripts/hunter/placeholder_hunter.gd")
const Greatsword = preload("res://scripts/hunter/greatsword.gd")
const Staff = preload("res://scripts/hunter/mage.gd")

const SLOTS := {"helmet": "Helmet", "main_hand": "Main hand", "off_hand": "Off-hand", "body": "Body", "legs": "Legs"}

## Every weapon of a type attacks the same way (its "fights" script plays the hunter while it's
## held). What sets one apart is its skill and, later, its stats.
const TYPES := {
	"Greatsword": {"fights": Greatsword, "hint": "Click attack", "text": "Slow, heavy swings in both hands that hit hard and reach far. Once one starts there is no taking it back."},
	"Sword": {"fights": Sword, "hint": "Click attack", "text": "Swings chain into a combo. Attacking at a run leaps in."},
	"Staff": {"fights": Staff, "hint": "Hold click fireball", "text": "Hold to charge a fireball through three levels. Any hit breaks a spell."},
}

## Used with right-click. wait: seconds until it can be used again.
const SKILLS := {
	"whirl": {"name": "Whirlwind", "wait": 8.0, "color": Color(1.0, 0.88, 0.62), "text": "A quick spin that cuts everything around you. Fits anywhere in a combo."},
	"frost": {"name": "Frost mist", "wait": 8.0, "color": Color(0.55, 0.82, 1.0), "text": "Sweep out a mist that slows whatever is in it."},
}

## size: cells it takes up in the bag. skill: one of SKILLS, or "" for a plain weapon.
const ITEMS := {
	"greatsword": {"name": "Greatsword", "slot": "main_hand", "type": "Greatsword", "size": Vector2i(1, 4), "skill": ""},
	"sword": {"name": "Broad sword", "slot": "main_hand", "type": "Sword", "size": Vector2i(1, 3), "skill": ""},
	"whirl_sword": {"name": "Whirlwind sword", "slot": "main_hand", "type": "Sword", "size": Vector2i(1, 3), "skill": "whirl"},
	"staff": {"name": "Ember staff", "slot": "main_hand", "type": "Staff", "size": Vector2i(1, 4), "skill": ""},
	"frost_staff": {"name": "Frost staff", "slot": "main_hand", "type": "Staff", "size": Vector2i(1, 4), "skill": "frost"},
}

## Slot to item id, "" when empty. Kept when moving between scenes.
static var worn := {"helmet": "", "main_hand": "greatsword", "off_hand": "", "body": "", "legs": ""}

const BAG := Vector2i(10, 4)
## What is carried: {id, at (its top left cell)}. Also kept between scenes.
static var bag: Array[Dictionary] = []


## Everything in the bag that something laid at a cell would cover.
static func covered(id: String, at: Vector2i) -> Array:
	var area := Rect2i(at, ITEMS[id].size)
	return bag.filter(func(e: Dictionary) -> bool: return area.intersects(Rect2i(e.at, ITEMS[e.id].size)))


## Put something in the first free place. Returns false if there is no room.
static func stow(id: String) -> bool:
	var last: Vector2i = BAG - ITEMS[id].size
	for x in last.x + 1:
		for y in last.y + 1:
			if covered(id, Vector2i(x, y)).is_empty():
				bag.append({"id": id, "at": Vector2i(x, y)})
				return true
	return false


static func carried(id: String) -> bool:
	return bag.any(func(e: Dictionary) -> bool: return e.id == id)


static func in_slot(slot: String) -> Array:
	return ITEMS.keys().filter(func(id: String) -> bool: return ITEMS[id].slot == slot)


## The hunter, ready to fight with what is in the main hand.
static func make_hunter() -> CharacterBody3D:
	var id: String = worn.main_hand
	if id == "":
		return Bare.new()
	var item: Dictionary = ITEMS[id]
	var hunter: CharacterBody3D = TYPES[item.type].fights.new()
	hunter.weapon = id
	hunter.skill = item.skill
	if item.skill != "":
		hunter.skill_time = SKILLS[item.skill].wait
	return hunter


## Just the look of an item, running along -Y from where it's held.
static func model(id: String) -> Node3D:
	var root := Node3D.new()
	match ITEMS[id].type:
		"Greatsword":
			Greatsword.make_greatsword(root)
		"Sword":
			Sword.make_blade(root, id)
			root.scale = Vector3.ONE * 0.8
		"Staff":
			Staff.make_staff(root, id)
	return root
