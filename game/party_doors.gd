extends RefCounted
## One vote per connected player, for a specific entrance in the current room.
## Repeated F, waiting at another door and joining mid-vote cannot count twice.

var party
var ready: Dictionary[int, StringName] = {}


func _init(group) -> void:
	party = group


func update() -> void:
	for slot in ready.keys():
		var hero: Dictionary = party.guests.get(slot, {})
		var actor: EmberGuard = party.yard.guard if slot == 1 else hero.get(&"rig")
		var health: int = party.yard._health.player if slot == 1 else hero.get(&"health", 0)
		if health <= 0 or not actor or party.yard._door_at(actor) != ready[slot]:
			ready.erase(slot)


func confirm(slot: int, door: StringName) -> bool:
	update()
	if door.is_empty() or (slot != 1 and not party.guests.has(slot)):
		return false
	ready[slot] = door
	if ready.size() != party.guests.size() + 1 or ready.values().count(door) != ready.size():
		return false
	ready.clear()
	return true


func label(slot: int) -> String:
	return "Ready %d/%d" % [ready.values().count(ready[slot]), party.guests.size() + 1]
