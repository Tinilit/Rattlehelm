extends SceneTree
## Interact through the same viewport as remote pointer events.

const MAIN := preload("res://game/Main.tscn")
const Plan := preload("res://game/depth_room.gd")
const Inventory := preload("res://game/guard_inventory.gd")
const Trade := preload("res://game/trade_screen.gd")

var yard
var party
var menus
var guest: Dictionary
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func _click(point: Vector2, button := MOUSE_BUTTON_LEFT, double := false, slot := 2) -> void:
	var uv := point / Vector2(1280, 720)
	party.command([slot, "action", "pointer", uv.x, uv.y, 0, false, false])
	for pressed in [true, false]:
		party.command([slot, "action", "pointer", uv.x, uv.y, button, pressed, double and pressed])


func _cell(origin: Vector2, item: Dictionary) -> Vector2:
	return origin + (Vector2(item.cell) + Vector2.ONE * 0.5) * Inventory.CELL


func _run() -> void:
	yard = MAIN.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_combat_effects(false)
	yard.start_coop()
	party = yard.party
	party.join(2)
	party.join(3)
	menus = party.menus
	guest = party.guests[2]
	await process_frame
	_inventory()
	await _workshop()
	_crafting()
	_shop()
	_disconnect()
	yard.queue_free()
	await process_frame
	await process_frame
	print("Guest menus failures: %d" % failures)
	quit(int(failures > 0))


func _inventory() -> void:
	var inventory: Inventory = guest.inventory
	var host_weapon: StringName = yard.guard.held_item(&"near")
	guest.axis = Vector2.RIGHT
	guest.held = party.ATTACK
	guest.pack.collect(&"falchion")
	var sword: Dictionary = guest.pack.items.filter(func(item): return item.id == &"falchion")[0]
	party.command([2, "action", "inventory"])
	_check(paused and menus.owner == 2 and inventory.visible
		and not yard.inventory.visible and guest.held == 0 and guest.axis.is_zero_approx(),
		"Open P2's own paper doll and release held actions")
	var origin: Vector2 = yard.guard.position
	party.command([2, "input", 1, 0, 0.8, 0.5, party.ATTACK])
	yard.tick(1.0 / 60, Vector2.RIGHT, true)
	_check(yard.guard.position == origin and guest.held == 0 and guest.axis.is_zero_approx(),
		"Movement and attacks stay paused even on the frame the guest opens Tab")
	party.command([3, "action", "close"])
	_click(Inventory.EXIT.get_center(), MOUSE_BUTTON_LEFT, false, 3)
	party.command([3, "exchange", "open", 0, 0, 0, 0])
	_check(not menus.request(3, "inventory") and not party.exchange.active() and menus.owner == 2,
		"P3 cannot take over an open menu")
	_click(_cell(Inventory.GRID_ORIGIN, sword), MOUSE_BUTTON_RIGHT)
	_check(guest.rig.held_item(&"near") == &"falchion" and guest.pack.worn.near == sword.index
		and yard.guard.held_item(&"near") == host_weapon, "Remote right-click equips the actual guest")
	_click(Inventory.BOOK.get_center())
	_check(inventory.book.visible, "Guest can switch from paper doll to recipe book by pointer")
	_click(Inventory.EXIT.get_center())
	_check(not paused and not inventory.visible and menus.owner == 0, "Pointer close resumes play")
	yard._open_inventory()
	_check(not menus.request(2, "inventory") and yard.inventory.visible, "P1's inventory remains exclusive")
	yard.inventory.close()
	party.command([1, "exchange", "open", 0, 0, 0, 0])
	_check(party.exchange.active() and not menus.request(2, "recipes"), "Peer trade and native menus are exclusive")
	party.command([1, "exchange", "cancel", 0, 0, party.exchange.session, 0])


func _workshop() -> void:
	guest.rig.position = yard.equipment_stand.global_position + Vector2(300, 0)
	_check(not menus.request(2, "workshop"), "Require the guest to reach the actual workshop")
	guest.rig.position = yard.equipment_stand.global_position + Vector2(0, 34)
	_check(menus.request(2, "workshop") and paused and menus.stand._panel.is_visible_in_tree(),
		"Guest sees the workshop and preview")
	if menus.owner == 2:
		# Give the newly instanced panel one layout pass before clicking it.
		await process_frame
		for family in [&"grove", &"frostfang", &"bone"]:
			for slot in guest.pack.OUTFIT:
				var id: StringName = EmberGuard.HELMET_EQUIPMENT.for_armor(family) if slot == &"helmet" else family
				_check(not menus.stand.select_item(slot, id), "Guest workshop rejects %s" % id)
				guest.pack.collect(id, slot)
				_check(not guest.pack.items.any(func(piece): return piece.slot == slot and piece.id == id and piece.stock > 0),
					"Guest bag cannot acquire %s" % id)
		var picker: OptionButton = menus.stand._main_hand
		_click(picker.get_global_rect().get_center())
		await process_frame
		var popup := picker.get_popup()
		_check(popup.visible, "A pointer opens the embedded workshop picker")
		for i in picker.item_count:
			if picker.get_item_metadata(i) == &"greatsword":
				var y := popup.size.y * (i + 0.5) / picker.item_count
				_click(Vector2(popup.position) + Vector2(60, y))
				break
		_check(guest.rig.held_item(&"near") == &"greatsword"
			and guest.pack.worn.has(&"near") and not guest.pack.worn.has(&"far")
			and yard.guard.held_item(&"near") != &"greatsword", "Workshop changes only guest equipment")
		party.command([2, "action", "key", "KeyI"])
		_check(not paused and not menus.stand.is_open(),
			"Workshop key toggles the guest panel")


func _crafting() -> void:
	var book = guest.inventory.book
	var initial: int = guest.pack.item_count(&"healing_potion")
	var host: int = yard.inventory.pack.item_count(&"healing_potion")
	guest.pack.add_resource(&"sage", 1)
	guest.pack.add_resource(&"yarrow", 1)
	party.command([2, "action", "recipes"])
	_check(book.visible, "J opens the guest recipe book directly")
	_click(book.position + book.CRAFT.get_center())
	_check(guest.pack.item_count(&"healing_potion") == initial + 1 and guest.pack.item_count(&"sage") == 0
		and yard.inventory.pack.item_count(&"healing_potion") == host, "Craft from P2 ingredients into P2's bag")
	party.command([2, "action", "key", "KeyJ"])
	_check(not paused and guest.motion.combat_state() == &"craft",
		"Close J and animate the correct character")


func _shop() -> void:
	yard._stage.plan = Plan.new(2, 52)
	yard._set_room(true)
	yard._enter_house()
	guest.gold = 0
	var host_gold: int = yard._gold
	guest.pack.add_resource(&"ruby", 3)
	guest.rig.position = yard._stage.merchant.position + Vector2(400, 0)
	_check(not menus.open_shop(guest), "Remote shop cannot be opened from across the house")
	guest.rig.position = yard._stage.merchant.position + Vector2(-80, 20)
	party.command([2, "action", "interact"])
	_check(paused and menus.trade.visible, "Guest opens the merchant screen")
	if menus.owner == 2:
		_click(_cell(Trade.ORIGIN, guest.pack.entry(&"ruby")), MOUSE_BUTTON_RIGHT)
		_check(guest.gold == 90 and guest.pack.item_count(&"ruby") == 0 and yard._gold == host_gold,
			"Sell the guest's stack without crediting P1")
		var initial: int = guest.pack.item_count(&"healing_potion")
		_click(menus.trade._row(4).get_center(), MOUSE_BUTTON_LEFT, true)
		_check(guest.gold < 90 and guest.pack.item_count(&"healing_potion") == initial + 1 and yard._gold == host_gold,
			"Double click buys directly into the guest's backpack")
		var amulet: Dictionary = menus.trade._offers.back()
		var before: int = guest.gold
		_click(menus.trade._row(menus.trade._offers.size() - 1).get_center(), MOUSE_BUTTON_LEFT, true)
		_check(amulet.slot == &"amulet" and guest.pack.item_count(amulet.id) == 1
			and guest.gold == before - Trade.price(amulet, false) and yard._gold == host_gold,
			"P2 buys the only amulet with their own gold")
		_check(menus.trade._goods.items[menus.trade._offers.size()].id == &"ruby",
			"The guest's buyback lot still follows the remaining offers")
		_click(Trade.EXIT.get_center())
		_check(not paused and menus.owner == 0, "Merchant close resumes play")
		yard._leave_house()
		yard._enter_house()
		yard.guard.position = yard._stage.merchant.position + Vector2(-80, 20)
		_check(yard.request_interaction() and yard.trade.visible and yard.trade._offers.size() == 6
			and yard.trade._offers.all(func(item): return item.slot != &"amulet"),
			"P1 cannot buy a second copy after leaving and returning to the house")
		yard.trade.close()


func _disconnect() -> void:
	var inventory: Inventory = guest.inventory
	_check(menus.request(2, "inventory"), "Open before disconnect")
	var point: Vector2 = Inventory.SLOTS.near.get_center() / Vector2(1280, 720)
	party.command([2, "action", "pointer", point.x, point.y, MOUSE_BUTTON_LEFT, true, false])
	party.command([2, "leave"])
	_check(menus.owner == 0 and not paused and inventory.is_queued_for_deletion(),
		"Disconnect releases the modal and discards the former player's UI")
	party.command([3, "action", "inventory"])
	party.command([2, "action", "pointer", point.x, point.y, MOUSE_BUTTON_LEFT, false, false])
	_click(Inventory.BOOK.get_center(), MOUSE_BUTTON_LEFT, false, 3)
	_check(menus.owner == 3 and party.guests[3].inventory.book.visible,
		"A prior owner's interrupted drag does not capture input from the next owner")
	party.command([3, "action", "key", "Escape"])
	_check(not paused and menus.owner == 0, "Escape restores the world after menu handoff")
