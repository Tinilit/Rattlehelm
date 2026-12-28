extends RefCounted
## One vote per connected player, for a specific entrance in the current room.
## Repeated F, waiting at another door and joining mid-vote cannot count twice.

var party
var ready: Dictionary[int, StringName] = {}


func _init(group) -> void:
	party = group


func update() -> void:
	# Validate P1 first, so leaving the door releases followers in the same tick.
	if ready.has(1) and (party.yard._health.player <= 0 or party.yard._door_at(party.yard.guard) != ready[1]):
		ready.erase(1)
	for slot in ready.keys():
		if slot == 1:
			continue
		var hero: Dictionary = party.guests.get(slot, {})
		if hero.is_empty() or hero.health <= 0 or party.yard._door_at(hero.rig) != ready[slot] \
				or (hero.auto != null and ready[slot] != ready.get(1)):
			ready.erase(slot)


func follow_host() -> void:
	if not ready.has(1):
		return
	for hero in party.guests.values():
		if hero.auto == null or hero.health <= 0 or ready.has(hero.slot):
			continue
		if party.yard._door_at(hero.rig) == ready[1]:
			party.yard.request_passage(hero)
			if not ready.has(1):
				return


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
