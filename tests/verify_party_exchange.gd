extends SceneTree
## Send the same commands as the browser through the host's party controller.
const Main := preload("res://game/Main.tscn")
const Pack := preload("res://game/guard_backpack.gd")
var yard
var party
var desk
var host: Pack
var guest: Pack
var failures := 0


class Bridge:
	var packets := {}

	func exchange(slot: int, data: String) -> void:
		packets[slot] = JSON.parse_string(data)

	func trading(_first: int, _second: int) -> void:
		pass


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func _send(slot: int, action: String, index := 0, delta := 0, revision := -1) -> void:
	party.command([slot, "exchange", action, index, delta, desk.session, desk.revision if revision < 0 else revision])


func _row(rows: Array, index: int) -> Array:
	for row in rows:
		if row[0] == index:
			return row
	return []


func _run() -> void:
	yard = Main.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.start_coop()
	party = yard.party
	desk = party.exchange
	party.join(2)
	party.join(3)
	host = yard.inventory.pack
	guest = party.guests[2].pack
	# Stock the example transaction explicitly. New players own only a dagger.
	for pack: Pack in [host, guest, party.guests[3].pack]:
		pack.collect(Pack.POTION, &"consumable", 2)
	guest.collect(&"falchion")
	guest.collect(&"pistol")
	guest.collect(&"light", &"ammo", 20)
	_check(party.equip(party.guests[2], &"near"), "Carry a falchion and offer the spare pistol")
	party.command([2, "action", "preset"])
	_check(party.equip(party.guests[2], &"pistol"), "Use the pistol in set II before trading it")
	party.command([2, "action", "preset"])
	_barter()
	_gift()
	_proposals()
	_interrupted()
	yard.queue_free()
	await process_frame
	await process_frame
	print("Party exchange failures: %d" % failures)
	quit(int(failures > 0))


func _barter() -> void:
	host.collect(EmberGuard.CRIT_MEDALLION, &"amulet")
	var medal: int = host.entry(EmberGuard.CRIT_MEDALLION).index
	var pistol := guest.items.find_custom(func(item): return item.id == &"pistol")
	var ammo := guest.entry(&"light")
	var rounds: int = ammo.available
	_send(1, "open")
	_check(desk.state(1).players == [2, 3] and not desk.state(1).mine.is_empty() and not desk.state(1).has("theirs"),
		"The picker shows only the caller's backpack and other living players")
	_send(1, "invite", 2)
	_send(1, "accept")
	_send(3, "accept")
	_check(desk.state(1).phase == "waiting" and desk.state(2).phase == "invite", "Only P2 may accept")
	for slot in [1, 2]:
		_check(not desk.state(slot).has("mine") and not desk.state(slot).has("theirs"),
			"Pending invitations disclose no inventory rows")
	_send(2, "accept")
	_check(desk.state(1).mine == desk.state(2).theirs and desk.state(2).mine == desk.state(1).theirs
		and _row(desk.state(1).theirs, guest.worn.near).is_empty()
		and _row(desk.state(1).theirs, ammo.index)[2] == rounds,
		"Both views mirror the full available bags, excluding worn equipment")
	_send(3, "cancel")
	_send(3, "change", pistol, 1)
	_send(2, "change", guest.worn.near, 1)
	_send(2, "change", ammo.index, rounds + 1)
	_check(desk.opened and desk.revision == 0 and not desk.state(3).has("mine"),
		"Reject an outsider, equipped items and quantities exceeding the stack")
	_send(1, "change", medal, 1)
	_send(2, "change", pistol, 1)
	var old: int = desk.revision
	_send(1, "confirm")
	_check(desk.state(2).accepted and host.item_count(EmberGuard.CRIT_MEDALLION) == 1,
		"One confirmation does not move goods")
	_send(2, "change", ammo.index, 7)
	_send(1, "confirm", 0, 0, old)
	_send(2, "confirm")
	_check(desk.active() and not desk.state(1).ready and _row(desk.state(1).theirs, ammo.index)[3] == 7
		and _row(desk.state(1).theirs, pistol)[3] == 1,
		"Changing the offer invalidates previous and delayed confirmations")
	_send(1, "confirm")
	_check(not desk.active() and guest.item_count(EmberGuard.CRIT_MEDALLION) == 1
		and host.item_count(EmberGuard.CRIT_MEDALLION) == 0 and host.owned_count(&"pistol") == 1
		and guest.owned_count(&"pistol") == 0, "Swap actual weapon and medallion ownership")
	_check(yard.motion.ammunition().reserve(&"light") == 7
		and party.guests[2].motion.ammunition().reserve(&"light") == rounds - 7,
		"Partial ammunition trade updates both real reserves")
	party.command([2, "action", "preset"])
	yard.tick(1.0 / 60, Vector2.ZERO, true)
	_check(guest.active_preset == 1 and party.guests[2].rig.held_item(&"near").is_empty()
		and not guest.owned_count(&"pistol"), "Set II cannot recreate a traded pistol")
	party.command([2, "action", "preset"])
	# An older guest page must not bypass the normal inventory or drink action.
	var hero: Dictionary = party.guests[2]
	hero.health = yard.MAX_HEALTH - 20
	_send(2, "open")
	_send(2, "equip", medal)
	_send(2, "remove", guest.worn.near)
	_send(2, "equip", guest.entry(Pack.POTION).index)
	_check(not desk.state(2).has("worn") and guest.items[medal].available == 1
		and hero.rig.held_item(&"near") == &"falchion" and hero.health == yard.MAX_HEALTH - 20
		and guest.item_count(Pack.POTION) == 2, "Trade picker is read-only for equipment and potions")
	_send(2, "cancel")
	party.command([2, "action", "inventory"])
	hero.inventory._selected = medal
	hero.inventory._apply()
	party.command([2, "action", "close"])
	_check(hero.rig.critical_rate() == EmberGuard.MEDALLION_CRIT and guest.items[medal].available == 0,
		"The guest equips the traded medallion through the native backpack")


func _gift() -> void:
	var other: Pack = party.guests[3].pack
	guest.collect(&"forge", &"armor", 2)
	var coat := guest.items[guest.worn.armor]
	_send(2, "open")
	_send(2, "invite", 3)
	_send(3, "accept")
	var row := _row(desk.state(3).theirs, coat.index)
	_check(row.size() == 12 and row[2] == 1 and row[4] == "trade-icons/armor-forge.png"
		and row[5] == Pack.Grade.RARE and row[10] == "Body · 27% armor",
		"The browser sees the spare Forge coat with its icon, grade and protection")
	_send(3, "request", coat.index, 1)
	_send(3, "request", guest.entry(Pack.POTION).index, 1)
	_send(3, "confirm")
	_check(guest.item_count(Pack.POTION) == 2, "A requester cannot approve the owner's debit")
	_send(2, "confirm")
	_check(other.item_count(Pack.POTION) == 3 and guest.item_count(Pack.POTION) == 1
		and host.item_count(Pack.POTION) == 2, "Guest-to-guest gift leaves host inventory untouched")
	_check(coat.stock == 1 and coat.available == 0 and party.guests[2].rig.armor_id() == &"forge"
		and party.guests[3].rig.armor_id() == &"forge", "The recipient equips the spare and the giver keeps the worn coat")


func _proposals() -> void:
	var bridge := Bridge.new()
	party.bridge = bridge
	var other: Pack = party.guests[3].pack
	other.collect(&"greatsword", &"weapon", 2)
	var blade: Dictionary = other.items.back()
	_check(other.move(blade.index, Vector2i(4, 9)), "Place the second sword on page two")
	_send(2, "open")
	_send(2, "invite", 3)
	_send(3, "accept")
	var row := _row(desk.state(2).theirs, blade.index)
	_check(row == [blade.index, blade.label, 1, 0, "trade-icons/weapon-greatsword.png",
		blade.grade, 4, 9, blade.size.x, blade.size.y, Pack.equipment_stats(blade), false],
		"Each physical copy retains its grade, stats, footprint and global page coordinates")
	_send(1, "request", blade.index, 1)
	_send(2, "request", other.worn.near, 1)
	_send(2, "request", blade.index, 2)
	_send(2, "request", -1, 1)
	_check(desk.revision == 0 and not bridge.packets.has(1) and not desk.state(1).has("theirs"),
		"Even the host cannot view or modify a guest pair's offers")
	_send(2, "request", blade.index, 1)
	_send(3, "confirm")
	bridge.packets.clear()
	_send(2, "request", blade.index, -1, 0)
	_send(3, "change", blade.index, -1, 0)
	_check(desk.revision == 1 and desk.state(3).ready and bridge.packets[2].revision == 1
		and bridge.packets[3].revision == 1 and _row(bridge.packets[2].theirs, blade.index)[3] == 1,
		"Stale edits in either direction return the latest state without changing it")
	_send(2, "request", blade.index, -1)
	_send(2, "confirm")
	_check(desk.revision == 2 and not desk.state(3).ready and not desk.state(2).ready
		and _row(desk.state(3).mine, blade.index)[3] == 0 and other.owned_count(&"greatsword") == 2,
		"Dragging a proposed item back clears approvals and cannot commit an empty offer")
	_send(2, "request", blade.index, 1)
	_send(2, "confirm")
	_send(3, "confirm")
	_check(not desk.active() and other.owned_count(&"greatsword") == 1 and blade.stock == 0
		and guest.owned_count(&"greatsword") == 1, "Only the chosen copy transfers on mutual approval")
	party.bridge = null


func _interrupted() -> void:
	var potion: int = host.entry(Pack.POTION).index
	_send(3, "open")
	_send(3, "invite", 2)
	yard.tick(desk.INVITE_SECONDS + 1, Vector2.ZERO, true)
	_check(not desk.active(), "Unanswered invitations expire")
	for reason in ["cancel", "timeout", "stock changed", "disconnect"]:
		_send(1, "open")
		_send(1, "invite", 3)
		_send(3, "accept")
		_send(1, "change", potion, 1)
		if reason == "stock changed":
			_send(3, "change", potion, 3)
		_send(1, "confirm")
		match reason:
			"cancel": _send(3, "cancel")
			"timeout": yard.tick(desk.MENU_SECONDS + 1, Vector2.ZERO, true)
			"stock changed":
				party.guests[3].pack.sell(potion)
				_send(3, "confirm")
				_check(party.guests[3].pack.item_count(Pack.POTION) == 2, "Revalidate both offers before debit")
			"disconnect": party.leave(3)
		_check(not desk.active() and host.item_count(Pack.POTION) == 2, "Keep items after " + reason)
