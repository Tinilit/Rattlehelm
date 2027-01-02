extends SceneTree
## Drive overlapping pointer gestures through the host's real command queue.
const Main := preload("res://game/Main.tscn")
const Pack := preload("res://game/guard_backpack.gd")
const Inventory := preload("res://game/guard_inventory.gd")
const SCREEN := Vector2(1280, 720)
var yard
var party
var host: Pack
var guest: Pack
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func _run() -> void:
	root.size = Vector2i(SCREEN)
	yard = Main.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_combat_effects(false)
	yard.start_coop()
	party = yard.party
	for slot in [2, 3, 4]:
		party.join(slot)
	host = yard.inventory.pack
	guest = party.guests[2].pack
	await process_frame
	_check_fresh_bag()
	_drags()
	_equipment()
	_host_menu()
	_ammo()
	_consumables()
	party.guests[4].rig.set_body_type(&"ember_guard")
	yard._new_run()
	_check_fresh_bag()
	party.guests[3].pack.collect(&"light", &"ammo", 7)
	_check(host.item_count(&"light") == 7 and guest.item_count(&"light") == 7,
		"The next run still uses one reserve")
	yard.queue_free()
	await process_frame
	await process_frame
	print("Shared party bag failures: %d" % failures)
	quit(int(failures > 0))


func _check_fresh_bag() -> void:
	for pack: Pack in [host, guest, party.guests[3].pack, party.guests[4].pack]:
		_check(pack.active_preset == 0 and pack.quick_slots == Pack.QUICK_DEFAULTS
			and pack.owned_count(&"dagger") == 1 and pack.items[pack.worn.near].id == &"dagger"
			and not pack.items.any(func(item): return item.available > 0),
			"Each player starts with a personal dagger and no loose inventory")


func _point(cell: Vector2i) -> Vector2:
	return Inventory.GRID_ORIGIN + (Vector2(cell) + Vector2.ONE * 0.5) * Inventory.CELL


func _pointer(slot: int, point: Vector2, button := 0, pressed := false) -> void:
	var uv := point / SCREEN
	party.command([slot, "action", "pointer", uv.x, uv.y, button, pressed, false])


func _grab(slot: int, cell: Vector2i) -> void:
	var point := _point(cell)
	_pointer(slot, point)
	_pointer(slot, point, MOUSE_BUTTON_LEFT, true)
	_pointer(slot, point + Vector2(10, 0))


func _drop(slot: int, point: Vector2) -> void:
	_pointer(slot, point)
	_pointer(slot, point, MOUSE_BUTTON_LEFT)


func _right_click(slot: int, cell: Vector2i) -> void:
	var point := _point(cell)
	_pointer(slot, point)
	_pointer(slot, point, MOUSE_BUTTON_RIGHT, true)
	_pointer(slot, point, MOUSE_BUTTON_RIGHT)


func _drags() -> void:
	host.add_resource(&"ingot", 2)
	guest.add_resource(&"ingot", 3)
	party.guests[3].pack.add_resource(&"sage", 2)
	party.guests[4].pack.collect(&"falchion")
	var iron := host.entry(&"ingot")
	var sage := host.entry(&"sage")
	var blade: Dictionary = host.items.filter(func(item): return item.id == &"falchion")[0]
	party.command([2, "action", "inventory"])
	_check(paused and party.menus.owner == 2 and party.guests[2].inventory.visible
		and iron.available == 5 and sage.available == 2 and blade.available == 1,
		"P2 opens the bag with contributions from all four players")
	_grab(1, iron.cell)
	_grab(3, sage.cell)
	_grab(2, blade.cell + Vector2i.RIGHT)
	_grab(4, blade.cell)
	var menu: Inventory = party.guests[2].inventory
	_check(menu._dragging and menu._drags.size() == 2 and not menu._drags.has(4)
		and menu._drags[1].point == _point(iron.cell) + Vector2(10, 0),
		"The opener and two peers have distinct live previews, and the blade is reserved")
	_drop(3, _point(Vector2i(2, 4)))
	_drop(2, _point(Vector2i(6, 3)))
	_drop(1, _point(Vector2i(1, 2)))
	for pack: Pack in [host, guest, party.guests[3].pack, party.guests[4].pack]:
		_check(pack.item_at(Vector2i(1, 2)) == iron.index and pack.item_at(Vector2i(2, 4)) == sage.index
			and pack.item_at(Vector2i(5, 3)) == blade.index and pack.item_at(Vector2i(7, 3)) == blade.index,
			"Three independent drags preserve each item and the sword's grab offset")

	_grab(1, iron.cell)
	_grab(3, iron.cell)
	_drop(3, _point(Vector2i(8, 5)))
	_check(iron.cell == Vector2i(1, 2), "The second player cannot move an already held stack")
	_drop(1, _point(Vector2i(1, 4)))
	_check(iron.cell == Vector2i(1, 4) and iron.available == 5, "Only the first grab moves the stack")

	var destination := _point(Vector2i(4, 5))
	_grab(2, iron.cell)
	_grab(3, sage.cell)
	_drop(3, destination)
	_drop(2, destination)
	_check(sage.cell == Vector2i(4, 5) and iron.cell == Vector2i(1, 4),
		"The later drop cannot overwrite a newly occupied cell")
	_grab(4, sage.cell)
	party.command([4, "action", "cancel_drag"])
	_drop(4, _point(Vector2i(7, 5)))
	_check(sage.cell == Vector2i(4, 5), "A stale release after cancellation has no effect")
	_grab(3, sage.cell)
	party.leave(3)
	_grab(4, sage.cell)
	_drop(4, _point(Vector2i(8, 4)))
	_drop(3, _point(Vector2i(9, 5)))
	_check(sage.cell == Vector2i(8, 4) and sage.available == 2 and party.menus.owner == 2,
		"Cancelled and disconnected pointers release their claims immediately")
	party.join(3)


func _equipment() -> void:
	var cell := Vector2i(5, 3)
	_grab(1, cell)
	_drop(1, Inventory.SLOTS.near.get_center())
	_right_click(3, cell)
	party.command([3, "action", "close"])
	_pointer(1, Inventory.EXIT.get_center(), MOUSE_BUTTON_LEFT, true)
	_pointer(1, Inventory.EXIT.get_center(), MOUSE_BUTTON_LEFT)
	_check(paused and party.menus.owner == 2 and host.item_at(cell) >= 0
		and party.guests[2].rig.held_item(&"near") == &"dagger",
		"Other players can sort but cannot equip or close P2's menu")
	_right_click(2, cell)
	party.command([2, "action", "close"])
	_check(not paused and guest.owned_count(&"falchion") == 1 and host.owned_count(&"falchion") == 0
		and not party.equip(party.guests[3], &"near"), "Only P2 can use the equipped sword")
	var sword: int = guest.worn.near
	party.command([2, "action", "preset"])
	host.arrange()
	_check(guest.active_preset == 1 and host.active_preset == 0 and host.owned_count(&"falchion") == 0
		and guest.owned_count(&"falchion") == 1 and not guest.equip(sword, &"far")
		and not host.sell(sword) and not party.equip(party.guests[3], &"near"),
		"Sorting leaves P2's inactive sword unavailable to every bag and merchant")
	party.command([2, "action", "preset"])
	_check(guest.worn.near == sword and guest.remove(&"near") and party.equip(party.guests[3], &"near")
		and party.guests[3].pack.worn.near == sword and guest.owned_count(&"falchion") == 0,
		"Removing the sword from P2's active set releases exactly that copy for P3")
	party.command([3, "action", "preset"])
	_check(host.owned_count(&"falchion") == 0, "P3's inactive sword is also reserved")
	for attempt in 2:
		party.leave(3)
		party.join(3)
		_check(host.owned_count(&"falchion") == 1 and host.owned_count(&"dagger") == 2
			and party.guests[3].rig.held_item(&"near") == &"dagger",
			"Rejoining releases the sword once and leaves only P2's spare dagger")


func _host_menu() -> void:
	party.command([1, "action", "inventory"])
	var iron := host.entry(&"ingot")
	var sage := host.entry(&"sage")
	_grab(3, iron.cell)
	_grab(1, sage.cell)
	_grab(4, sage.cell)
	_drop(4, _point(Vector2i(0, 5)))
	_drop(1, _point(Vector2i(3, 5)))
	_drop(3, _point(Vector2i(6, 5)))
	_check(yard.inventory.visible and guest.item_at(Vector2i(3, 5)) == sage.index
		and guest.item_at(Vector2i(6, 5)) == iron.index, "Guests and host sort together in P1's panel")
	_grab(2, sage.cell)
	party.command([1, "action", "close"])
	party.command([1, "action", "inventory"])
	_drop(2, _point(Vector2i(0, 5)))
	_check(sage.cell == Vector2i(3, 5), "Closing the panel cancels all unfinished drags")
	party.command([1, "action", "close"])


func _ammo() -> void:
	host.collect(&"pistol", &"weapon", 2)
	var other: Dictionary = party.guests[4]
	_check(yard.set_loadout(&"pistol") and party.equip(other, &"pistol")
		and host.worn.near != other.pack.worn.near and guest.owned_count(&"pistol") == 0,
		"P1 and P4 can carry separate copies of the same pistol")
	_check(yard.motion.ammo(&"near").reserve == 112 and other.motion.ammo(&"near").reserve == 112
		and guest.item_count(&"light") == 112, "Only the first pistol grants loose rounds")
	_check(guest.sell(guest.entry(&"light").index, 111) and yard.motion.consume_round(&"near")
		and other.motion.consume_round(&"near"), "Both players fire with one round left in the shared reserve")
	other.motion.ammunition().refill(&"near", &"pistol")
	yard.motion.ammunition().refill(&"near", &"pistol")
	_check(other.motion.ammo(&"near").loaded == 6 and yard.motion.ammo(&"near").loaded == 5
		and host.item_count(&"light") == 0 and guest.item_count(&"light") == 0,
		"Only one player spends the last round and magazines remain personal")
	guest.collect(&"light", &"ammo", 9)
	party.leave(4)
	party.join(4)
	_check(party.equip(party.guests[4], &"pistol") and party.guests[4].motion.ammo(&"near").reserve == 9
		and yard.motion.ammo(&"near").reserve == 9, "Rejoining neither clears the reserve nor grants free ammo")


func _consumables() -> void:
	host.collect(Pack.POTION, &"consumable")
	guest.collect(Pack.MANA_POTION, &"consumable")
	var third: Pack = party.guests[3].pack
	_check(third.select_consumable(third.entry(Pack.MANA_POTION).index)
		and third.quick_slots[0] == Pack.MANA_POTION and third.quick_slots[1] == Pack.POTION
		and guest.quick_slots == Pack.QUICK_DEFAULTS and host.quick_slots == Pack.QUICK_DEFAULTS,
		"Swapping shortcuts changes only P3's quick slots")
	yard.set_training_health(&"player", 40)
	party.guests[2].health = 40
	_check(yard.request_consumable() and party.use_potion(party.guests[2]), "Both players reach for the last bottle")
	for frame in 75:
		yard.tick(1.0 / 60, Vector2.ZERO, false)
	_check(yard._health.player + party.guests[2].health == yard.MAX_HEALTH + 40
		and host.quick_count() == 0 and guest.quick_count() == 0 and third.quick_count() == 1,
		"One bottle heals exactly one player and leaves P3's mana potion intact")
