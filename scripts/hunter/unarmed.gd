extends "res://scripts/hunter/placeholder_hunter.gd"
## The hunter with nothing in hand: runs, jumps and rolls, but has no way to fight.


func _build_weapon() -> void:
	_sword = Node3D.new()
	_elbows[1].add_child(_sword)
	_sheathed_hilt = Node3D.new()
	_body.add_child(_sheathed_hilt)


func request_attack() -> void:
	pass


## Nothing to draw when something comes close.
func _enemy_near() -> bool:
	return false
