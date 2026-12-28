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


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func _send(slot: int, action: String, index := 0, delta := 0, revision := -1) -> void:
	party.command([slot, "exchange", action, index, delta, desk.session, desk.revision if revision < 0 else revision])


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
	_barter()
	_gift()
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
	_check(desk.state(1).players == [2, 3], "Only other living players appear in the picker")
	_send(1, "invite", 2)
	_send(1, "accept")
	_send(3, "accept")
	_check(desk.state(1).phase == "waiting" and desk.state(2).phase == "invite", "Only P2 may accept")
	_send(2, "accept")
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
	_check(desk.active() and not desk.state(1).ready and desk.state(1).theirs.size() == 2,
		"Changing the offer invalidates previous and delayed confirmations")
	_send(1, "confirm")
	_check(not desk.active() and guest.item_count(EmberGuard.CRIT_MEDALLION) == 1
		and host.item_count(EmberGuard.CRIT_MEDALLION) == 0 and host.owned_count(&"pistol") == 1
		and guest.owned_count(&"pistol") == 0, "Swap actual weapon and medallion ownership")
	_check(yard.motion.ammunition().reserve(&"light") == 7
		and party.guests[2].motion.ammunition().reserve(&"light") == rounds - 7,
		"Partial ammunition trade updates both real reserves")
	party.command([2, "input", 0, 0, 0.8, 0.5, party.SWAP])
	yard.tick(1.0 / 60, Vector2.ZERO, true)
	_check(party.guests[2].rig.held_item(&"near") == &"falchion" and not guest.owned_count(&"pistol"),
		"X cannot recreate a traded pistol")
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
	_send(2, "open")
	_send(2, "invite", 3)
	_send(3, "accept")
	_send(2, "change", guest.entry(Pack.POTION).index, 1)
	_send(3, "confirm")
	_send(2, "confirm")
	_check(other.item_count(Pack.POTION) == 3 and guest.item_count(Pack.POTION) == 1
		and host.item_count(Pack.POTION) == 2, "Guest-to-guest gift leaves host inventory untouched")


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
