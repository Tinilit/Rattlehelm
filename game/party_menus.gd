extends RefCounted
## The opener controls their character and recipes. Everyone can rearrange
## items in the same bag while that panel is visible.

const Inventory := preload("res://game/guard_inventory.gd")
const Trade := preload("res://game/trade_screen.gd")
const STAND := preload("res://game/EquipmentStand.tscn")

var party
var owner := 0
var trade: Trade
var stand
var _crafted := false


func _init(group) -> void:
	party = group


func bind_guest(hero: Dictionary) -> void:
	var inventory := Inventory.new()
	inventory.name = "InventoryP%d" % hero.slot
	party.yard.get_node("Overlay").add_child(inventory)
	inventory.bind(hero.rig, hero.motion.ammunition(), party.yard.crafting_allowed.bind(hero),
		party.yard.inventory.pack, hero.slot)
	inventory.equipment_changed.connect(_changed)
	inventory.book.crafted.connect(_on_crafted)
	inventory.closed.connect(_closed)
	hero.inventory = inventory
	hero.pack = inventory.pack


func shared_inventory() -> Inventory:
	if party.yard.inventory.visible:
		return party.yard.inventory
	if owner and party.guests.has(owner) and party.guests[owner].inventory.visible:
		return party.guests[owner].inventory
	return null


func refresh_bag() -> void:
	var bag := shared_inventory()
	if bag:
		bag.refresh_items()
	elif is_instance_valid(trade):
		trade.queue_redraw()
	elif party.yard.trade.visible:
		party.yard.trade.queue_redraw()


func _available(hero: Dictionary) -> bool:
	var yard = party.yard
	return owner == 0 and not party.get_tree().paused \
		and not hero.motion.descent.active and not yard._menu_navigation and not yard.equipment_stand.is_open() \
		and not yard.inventory.visible and not yard.trade.visible and hero.health > 0


func _begin(hero: Dictionary) -> void:
	owner = hero.slot
	party.yard.get_node("Overlay/Controls").hide()
	# A button released while the world is paused must not keep firing.
	party.yard._inputs.clear()
	party.yard._encounter.grapple.release(party.yard.guard)
	party.yard.motion.set_blocking(false)
	party.yard.motion.cancel_triggers()
	party.yard._end_lightning()
	for guest in party.guests.values():
		party.reset_input(guest)


func request(slot: int, action: String) -> bool:
	if not party.guests.has(slot):
		return false
	var hero: Dictionary = party.guests[slot]
	var inventory: Inventory = hero.inventory
	if owner == slot:
		if inventory.visible:
			if action in ["inventory", "close"] or (action == "recipes" and inventory._direct_book):
				inventory.close()
			elif action == "recipes":
				inventory._toggle_book()
			else:
				return false
		elif is_instance_valid(trade) and trade.visible and action in ["inventory", "close"]:
			trade.close()
		elif is_instance_valid(stand) and stand.is_open() and action in ["workshop", "close"]:
			stand.close()
		else:
			return false
		return true
	if not _available(hero):
		return false
	match action:
		"inventory", "recipes":
			_begin(hero)
			inventory.open(hero.health, party.yard._gold, action == "recipes")
			return true
		"workshop":
			return _open_workshop(hero)
	return false


func _open_workshop(hero: Dictionary) -> bool:
	var yard = party.yard
	if yard._in_crypt or not hero.motion.can_switch_stance():
		return false
	# A guest's preview and selectors must never call P1's equipment handlers.
	# Only the panel in the CanvasLayer is needed. Keep the physical rack hidden.
	if not is_instance_valid(stand):
		stand = STAND.instantiate()
		stand.hide()
		stand.process_mode = Node.PROCESS_MODE_ALWAYS
		yard.equipment_stand.add_child(stand)
		stand.equipment_changed.connect(_changed)
		stand.closed.connect(_closed)
	stand.bind(hero.rig, hero.pack)
	stand.update_context(hero.rig.global_position, true, false)
	if not stand.try_open():
		return false
	_begin(hero)
	party.get_tree().paused = true
	return true


func open_shop(hero: Dictionary) -> bool:
	var yard = party.yard
	if not _available(hero) or not yard._in_crypt or not yard._stage.plan.merchant \
			or not yard._stage.merchant.in_reach(hero.rig.position) or not hero.motion.can_switch_stance():
		return false
	_begin(hero)
	trade = Trade.new()
	yard.get_node("Overlay").add_child(trade)
	trade.balance_changed.connect(_balance_changed)
	trade.closed.connect(_closed)
	trade.open(hero.pack, yard._gold, yard._stage.plan)
	return true


func _balance_changed(gold: int) -> void:
	party.yard._gold = gold


func _changed(_slot: StringName, _item: StringName) -> void:
	party.refresh_gear(party.guests[owner])


func _on_crafted(_id: StringName) -> void:
	_crafted = true


func _closed() -> void:
	var yard = party.yard
	if is_instance_valid(trade):
		trade.queue_free()
		trade = null
	if party.guests.has(owner):
		var hero: Dictionary = party.guests[owner]
		party.reset_input(hero)
		if _crafted and hero.motion.request_craft():
			yard.sound_event.emit(&"craft", hero.rig.global_position)
			if yard.effects_enabled:
				yard._craft_sound.global_position = hero.rig.global_position
				yard._craft_sound.play()
	owner = 0
	_crafted = false
	party.get_tree().paused = false
	yard.get_node("Overlay/Controls").show()
	yard._refresh_passage()
	yard._refresh_stand()
	yard._update_pointer()


func leave(slot: int) -> void:
	var bag := shared_inventory()
	if bag:
		bag.cancel_drag(slot)
	if owner == slot:
		# Closing after a disconnect should not start a new prop animation.
		_crafted = false
		request(slot, "close")
	if party.guests.has(slot):
		party.guests[slot].inventory.queue_free()
