extends RefCounted
## The east passage can be used during combat. Only survivors can vote there.
## Repeated F, waiting at another door and joining mid-vote cannot count twice.

var party
var ready: Dictionary[int, StringName] = {}


func _init(group) -> void:
	party = group


func _alive(slot: int) -> bool:
	if slot == 1:
		return party.yard._health.player > 0
	return party.guests.has(slot) and party.guests[slot].health > 0


func _required(door: StringName) -> int:
	if door != &"next":
		return party.guests.size() + 1
	var count := int(_alive(1))
	for slot in party.guests:
		count += int(_alive(slot))
	return count


# When P1 has fallen, followers take their cue from a living human who
# requested the east passage. Without a human, they keep fighting.
func leader_slot() -> int:
	if _alive(1):
		return 1
	var first := 0
	for hero in party.guests.values():
		if hero.health <= 0 or hero.auto != null:
			continue
		if ready.get(hero.slot) == &"next":
			return hero.slot
		if first == 0 or hero.slot < first:
			first = hero.slot
	return first


func update() -> void:
	# Validate manual votes first so leaving a door immediately frees Auto.
	for slot in ready.keys():
		if not _alive(slot):
			ready.erase(slot)
			continue
		var rig = party.yard.guard if slot == 1 else party.guests[slot].rig
		if party.yard._door_at(rig) != ready[slot]:
			ready.erase(slot)
	var door: StringName = ready.get(leader_slot(), &"")
	for slot in ready.keys():
		if slot != 1 and party.guests[slot].auto != null and ready[slot] != door:
			ready.erase(slot)


func follow_host() -> void:
	if ready.is_empty():
		return
	var leader := leader_slot()
	var door: StringName = ready.get(leader, &"")
	if door.is_empty():
		return
	# A death can make an existing vote unanimous without another F press.
	if door == &"next" and ready.values().count(door) == _required(door):
		party.yard.request_passage({} if leader == 1 else party.guests[leader])
		return
	for hero in party.guests.values():
		if hero.auto == null or hero.health <= 0 or ready.has(hero.slot):
			continue
		if party.yard._door_at(hero.rig) == door:
			party.yard.request_passage(hero)
			if not ready.has(leader):
				return


func confirm(slot: int, door: StringName) -> bool:
	update()
	if door.is_empty() or not _alive(slot):
		return false
	ready[slot] = door
	if ready.values().count(door) != _required(door):
		return false
	ready.clear()
	return true


func label(slot: int) -> String:
	return "Ready %d/%d" % [ready.values().count(ready[slot]), _required(ready[slot])]
