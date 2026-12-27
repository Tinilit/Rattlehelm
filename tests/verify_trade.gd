extends SceneTree
## Keep street state, equipment ownership and the coin ledger in sync.
const MAIN := preload("res://game/Main.tscn")
const Pack := preload("res://game/guard_backpack.gd")
const Trade := preload("res://game/trade_screen.gd")
const Plan := preload("res://game/depth_room.gd")
var failures := 0
var yard
var pack: Pack
var shop: Trade


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _advance(frames: int) -> void:
	for frame in frames:
		yard.tick(1.0 / 60, Vector2.ZERO, false)


func _offer(id: StringName, slot := &"weapon") -> int:
	for index in shop._offers.size():
		var item := shop._offers[index]
		if item.id == id and item.slot == slot:
			shop._select(index)
			return item.index
	return -1


func _count(id: StringName) -> int:
	var count := 0
	for item in pack.items:
		if item.id == id:
			count += item.stock
	return count


func _click(rect: Rect2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = rect.get_center()
	event.pressed = true
	shop._gui_input(event)
	event.pressed = false
	shop._gui_input(event)


func _run() -> void:
	yard = MAIN.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_combat_effects(false)
	pack = yard.inventory.pack
	shop = yard.trade
	for depth in range(1, 15):
		var street := Plan.new(depth,42)
		_check(not street.merchant and street.merchant_house == (depth in [2,6,10,14]), "Trader schedule")
	yard._stage.plan = Plan.new(2,29)
	yard.guard.position = yard.YARD_DOOR
	_check(yard.request_interaction(), "Enter a street")
	yard.guard.position = yard._stage.plan.house
	_check(not yard.request_passage() and not yard._can_trade(), "Patrol locks the door")
	for id in yard._encounter.live_positions():
		yard._encounter.spell_hit(id,{&"damage": 5000, &"reaction": &"hit_reaction"},Vector2.RIGHT)
	_advance(70)
	_check(yard.request_interaction() and yard._stage.plan.merchant and yard._stage.merchant.visible,
		"The coin door opens the shop")
	_advance(75)
	_check(not yard._can_trade() and yard._encounter.living_count() == 0 and yard._encounter.cleared(),
		"Safe interior, approach to trade")
	var site := Vector2(yard._props.search._sites[1].x,491)
	yard.guard.position = site
	_advance(1)
	_check(yard._passage.text.contains("Search") and yard.request_interaction(), "Search a real painted object")
	_check(not yard.request_interaction() and yard._stage.plan.searches_taken == 2, "Search has a single reward")
	for id in Pack.MATERIALS:
		var prior := _count(id)
		pack.add_resource(id, 2)
		pack.add_resource(id, 3)
		_check(_count(id) == prior+5 and pack.items.filter(func(it): return it.id == id).size() == 1,
			"One stack for " + str(id))
	yard.guard.position = yard._stage.merchant.position + Vector2(-100,40)
	_advance(1)
	yard._passage.pressed.emit()
	_check(shop.visible and paused and not yard.inventory.visible, "Trade pauses play")
	_check(_offer(&"ruby_staff") >= 0 and not shop.transact() and _count(&"ruby_staff") == 1,
		"An unaffordable item stays with the merchant")
	_click(Trade.SELL)
	_check(_offer(&"falchion") == -1 and not pack.sell(pack.worn.near), "Worn items are protected")
	var ruby := _offer(&"ruby", &"resource")
	var before := _count(&"ruby")
	_click(Trade.DEAL)
	_check(_count(&"ruby") == before-1 and yard._gold == 30 and not pack.can_equip(ruby, &"near"),
		"One tap sells one material from the stack")
	_click(Trade.DEAL)
	_click(Trade.DEAL)
	_click(Trade.BUY)
	_check(_offer(&"ruby_staff") >= 0 and shop.transact() and _count(&"ruby_staff") == 2
		and yard._gold == 54, "Purchase a second staff")
	var ammunition := _count(&"battery")
	_check(_offer(&"battery", &"ammo") >= 0 and shop.transact() and shop.transact()
		and _count(&"battery") == ammunition+8 and yard._gold == 42, "Ammunition packs share the live reserve")
	_check(_offer(&"falchion") >= 0 and shop.transact() and shop.transact() and _count(&"falchion") == 3,
		"Buy two spare swords")
	shop._switch(true)
	var spare := _offer(&"falchion")
	_check(spare != pack.worn.near and shop.transact() and _count(&"falchion") == 2 and yard._gold == 18
		and pack.owns_weapons(&"falchion",&"falchion"), "Sell one physical copy, keep two")
	_check(not shop.transact() and yard._gold == 18, "A second tap cannot sell a different item")
	_check(_offer(&"falchion") >= 0 and shop.transact() and _count(&"falchion") == 1
		and not pack.owns_weapons(&"falchion",&"falchion"), "Selling the last spare disables dual wield")
	_click(Trade.EXIT)
	_check(not paused and not shop.visible and not shop.transact(), "Close resumes play and disables transactions")
	yard.guard.position = yard._stage.plan.exit
	_check(yard.request_passage() and yard.request_passage(), "A trader can be visited again")
	yard.guard.position = site
	_check(not yard._props.search.nearby(site) and _count(&"ruby_staff") == 2 and yard._gold == 26,
		"Return visits preserve searched sites and both sides of the trade")
	yard.set_autoplay(true)
	_advance(2)
	_check(yard.request_interaction() and shop.visible and paused, "Autoplay can pause to trade")
	shop.close()
	_check(yard._autoplay != null and not paused, "Autoplay resumes without spending")
	yard.set_autoplay(false)
	pack.collect(&"greatsword",&"weapon",22)
	var cells := {}
	for item in pack.items:
		if item.id == &"greatsword":
			cells[item.cell] = true
			_check(item.stock == 1 and pack.item_at(item.cell) == item.index, "Unique weapon cell")
	_check(pack.pages() > 1 and cells.size() == 22, "Overflow pages keep every copy accessible")
	yard.free()
	print("Trade failures: ", failures)
	quit(int(failures > 0))
