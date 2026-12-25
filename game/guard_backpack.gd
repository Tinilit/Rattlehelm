extends RefCounted
## Session inventory. The yard supplies every training loadout, including
## matched pairs. Chest rewards add copies to the same stock in either room.

const GRID := Vector2i(10, 6)
const HANDS := [&"near", &"far"]
const SLOTS := [&"helmet", &"armor", &"legs", &"near", &"far"]

var items: Array[Dictionary] = []
var worn: Dictionary = {}
var _actor: EmberGuard


func bind(actor: EmberGuard) -> void:
	_actor = actor
	# Long pieces occupy four consecutive cells. Default layout keeps each
	# weapon family together and a row of helmets above the armour.
	for id: StringName in [&"greatsword", &"battle_axe", &"dagger", &"halberd", &"rifle",
			&"pistol", &"falchion", &"smg", &"tesla"]:
		var info := actor.held_item_info(id)
		var width := 4 if info.two_handed else (3 if id == &"falchion" else 2)
		_add(&"weapon", id, info, Vector2i(width, 1), 1 if info.two_handed else 2)
	for id in actor.helmet_ids():
		_add(&"helmet", id, actor.helmet_info(id))
	for id in actor.leg_set_ids():
		_add(&"legs", id, actor.leg_set_info(id))
	for id in actor.armor_ids():
		_add(&"armor", id, actor.armor_info(id), Vector2i(2, 2))
	arrange()


func _add(slot: StringName, id: StringName, info: Dictionary, size := Vector2i.ONE, count := 1) -> void:
	items.append(info.merged({slot = slot, id = id, size = size, stock = count, available = count,
		index = items.size(), cell = Vector2i(-1, -1)}))


func collect(weapon: StringName) -> void:
	for item in items:
		if item.slot == &"weapon" and item.id == weapon:
			item.stock += 1
			break


func sync() -> void:
	worn.clear()
	var equipped := {
		&"near": _actor.held_item(&"near"), &"far": _actor.held_item(&"far"),
		&"armor": _actor.armor_id(), &"legs": _actor.equipped_leg_set(), &"helmet": _actor.helmet_id(),
	}
	for item in items:
		item.available = item.stock
		for slot: StringName in SLOTS:
			var kind: StringName = &"weapon" if slot in HANDS else slot
			if item.slot == kind and item.id == equipped[slot]:
				worn[slot] = item.index
				item.available -= 1


func can_equip(index: int, slot: StringName) -> bool:
	if index < 0 or index >= items.size():
		return false
	var item := items[index]
	if item.available < 1:
		return false
	if item.slot == &"weapon":
		return slot == &"near" or (slot == &"far" and not item.two_handed)
	return item.slot == slot


func equip(index: int, slot: StringName) -> bool:
	if not can_equip(index, slot):
		return false
	var id: StringName = items[index].id
	var changed := false
	match slot:
		&"near", &"far":
			if slot == &"far" and not _actor.two_handed_item().is_empty():
				_actor.equip_hand(&"near", &"")
			changed = _actor.equip_hand(slot, id)
		&"helmet": changed = _actor.equip_helmet(id)
		&"armor": changed = _actor.equip_armor(id)
		&"legs": changed = _actor.equip_leg_set(id)
	sync()
	return changed


func remove(slot: StringName) -> bool:
	if not worn.has(slot):
		return false
	if slot in HANDS:
		_actor.equip_hand(slot, &"")
	elif slot == &"helmet":
		_actor.equip_helmet(&"")
	else:
		# Torso and leg sprites always need an outfit.
		var base: StringName = _actor.armor_ids()[0] if slot == &"armor" else _actor.leg_set_ids()[0]
		for item in items:
			if item.slot == slot and item.id == base:
				return equip(item.index, slot)
		return false
	sync()
	return true


func swap_hands() -> bool:
	if not _actor.two_handed_item().is_empty():
		return false
	var main := _actor.held_item(&"near")
	_actor.equip_hand(&"near", _actor.held_item(&"far"))
	_actor.equip_hand(&"far", main)
	sync()
	return true


func item_at(cell: Vector2i) -> int:
	for item in items:
		if item.available > 0 and Rect2i(item.cell, item.size).has_point(cell):
			return item.index
	return -1


func fits(index: int, cell: Vector2i) -> bool:
	var destination := Rect2i(cell, items[index].size)
	if not Rect2i(Vector2i.ZERO, GRID).encloses(destination):
		return false
	for item in items:
		if item.index != index and item.available > 0 and item.cell.x >= 0 \
				and destination.intersects(Rect2i(item.cell, item.size)):
			return false
	return true


func move(index: int, cell: Vector2i) -> bool:
	if not fits(index, cell):
		return false
	items[index].cell = cell
	return true


func _place(index: int, first_row := 0) -> bool:
	for y in range(first_row, GRID.y):
		for x in GRID.x:
			if move(index, Vector2i(x, y)):
				return true
	return false


func arrange() -> void:
	# Place the complete stock to guarantee space even when all hands are empty.
	for item in items:
		item.cell = Vector2i(-1, -1)
		item.available = item.stock
	for item in items:
		var start := 0 if item.slot == &"weapon" else (4 if item.slot == &"armor" else 3)
		_place(item.index, start)
	sync()


func reconcile() -> void:
	# Preserve custom positions as gear returns from a slot or the Workshop.
	sync()
	for item in items:
		if item.available > 0 and not move(item.index, item.cell) and not _place(item.index):
			arrange()
			return
