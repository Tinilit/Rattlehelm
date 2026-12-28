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


func _approach_merchant() -> void:
	yard.guard.position = yard._stage.merchant.position + Vector2(-100,40)
	_advance(1)


func _offer(id: StringName, slot := &"weapon") -> int:
	for index in shop._offers.size():
		var item := shop._offers[index]
		if item.id == id and item.slot == slot:
			shop._select(index)
			return index
	return -1


func _offer_point(id: StringName, slot := &"weapon") -> Vector2:
	var index := _offer(id, slot)
	_check(index >= 0, "Merchant offers " + str(id))
	return shop._row(index % Trade.COUNT).get_center()


func _bag_point(item: Dictionary) -> Vector2:
	var cell: Vector2i = item.cell
	_check(item.available > 0 and cell.y / Pack.GRID.y == shop._bag_page, "Visible copy of " + str(item.id))
	return Trade.ORIGIN + Vector2(cell.x + 0.5, (cell.y % Pack.GRID.y) + 0.5) * Trade.Grid.CELL


func _spare(id: StringName) -> Dictionary:
	for item in pack.items:
		if item.id == id and item.available > 0:
			return item
	_check(false, "Missing spare " + str(id))
	return {}


func _count(id: StringName) -> int:
	var count := 0
	for item in pack.items:
		if item.id == id:
			count += item.stock
	return count


func _button(point: Vector2, down: bool, twice := false) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = point
	event.pressed = down
	event.double_click = twice
	shop._gui_input(event)


func _click(point: Vector2, twice := false) -> void:
	_button(point, true)
	_button(point, false)
	if twice:
		_button(point, true, true)
		_button(point, false)


func _drag(source: Vector2, target: Vector2) -> void:
	_button(source, true)
	var motion := InputEventMouseMotion.new()
	motion.position = target
	motion.relative = target - source
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	shop._gui_input(motion)
	_button(target, false)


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
	var havel := yard._stage.merchant.get_node("Havel") as MeshInstance2D
	_check(havel.is_processing() and is_equal_approx(havel.scale.y * havel.mesh.size.y, 176.0),
		"Havel animates at the height of a town resident, independent of texture import size")
	var skin := havel.material as ShaderMaterial
	havel._process(0.88)
	var expression: Vector4 = skin.get_shader_parameter(&"expression")
	_check(expression.w > 0.95, "Havel blinks as he raises his hand")
	havel._process(0.65)
	expression = skin.get_shader_parameter(&"expression")
	var pose: Vector4 = skin.get_shader_parameter(&"stance")
	_check(expression.x > 0.9 and expression.w < 0.01 and pose.z > 0.9,
		"Havel opens his eyes and looks down at the raised scales")
	_advance(75)
	_check(not yard._can_trade() and yard._encounter.living_count() == 0 and yard._encounter.cleared(),
		"Safe interior, approach to trade")
	var site := Vector2(yard._props.search._sites[1].x,491)
	yard.guard.position = site
	_advance(1)
	_check(yard._passage.text.contains("Search") and yard.request_interaction(), "Search a real painted object")
	_advance(44)
	_check(yard.motion.combat_state() == &"loot" and yard._stage.plan.searches_taken == 0
		and yard.restart_encounter(), "Restart just before taking the item")
	_advance(75)
	_check(yard._stage.plan.searches_taken == 0 and yard._props.search.nearby(site),
		"Restart leaves the interrupted shop search available")
	yard.guard.position = site
	_check(yard.request_interaction(), "Search the shop site again")
	_advance(45)
	_check(yard._stage.plan.searches_taken == 2 and not yard.request_interaction(),
		"Take the second site's reward once while kneeling")
	_advance(32)
	_check(not yard.request_interaction() and not shop.visible, "No duplicate reward after standing")
	for id in Pack.MATERIALS:
		var prior := _count(id)
		pack.add_resource(id, 2)
		pack.add_resource(id, 3)
		_check(_count(id) == prior+5 and pack.items.filter(func(it): return it.id == id).size() == 1,
			"One stack for " + str(id))
	_approach_merchant()
	yard._passage.pressed.emit()
	_check(shop.visible and paused and not yard.inventory.visible, "Trade pauses play")
	var portrait := shop.get_node("Portrait/Havel")
	_check(portrait.can_process() and portrait.is_processing(), "Shop portrait moves during trade")
	_check(_offer(&"ember_guard", &"armor") < 0 and _offer(&"ember_guard", &"legs") < 0,
		"The built-in outfit is never for sale")
	for id in [&"oak_buckler", &"griffin_shield", &"ram_shield"]:
		_check(_count(id) == 0 and _offer(id) >= 0, "Buy %s instead of receiving it at spawn" % id)
	for id: StringName in Pack.Supply.TYPES:
		var rounds := pack.entry(id)
		_check(rounds.count * Trade.price(rounds, true) <= Trade.price(rounds, false),
			"Selling the entire %s bundle cannot generate money" % id)
	for id in [&"ruby_staff", &"crystal_staff"]:
		_check(_offer(id) >= 0 and not shop.transact() and _count(id) == 0,
			"An unaffordable %s stays with the merchant" % id)
		_drag(_offer_point(id), Trade.RIGHT.get_center())
		_check(_count(id) == 0 and yard._gold == 0, "Dragging cannot bypass the price")
	_check(pack.items[pack.worn.near].available == 0 and not pack.sell(pack.worn.near), "Worn items are protected")
	var ruby := pack.entry(&"ruby")
	var before := _count(&"ruby")
	_drag(_bag_point(ruby), Trade.RIGHT.get_center())
	_check(_count(&"ruby") == before and yard._gold == 0, "A same-panel drag makes no trade")
	shop._select_bag(ruby.index)
	_click(Trade.DEAL.get_center())
	_check(_count(&"ruby") == before-1 and yard._gold == 30 and not pack.can_equip(ruby.index, &"near"),
		"One tap sells one material from the stack")
	_click(_bag_point(ruby), true)
	_check(_count(&"ruby") == before-2 and yard._gold == 60, "A double-click sells one ruby")
	_drag(_bag_point(ruby), Trade.LEFT.get_center())
	_check(_count(&"ruby") == before-3 and yard._gold == 90, "Dropping on the merchant sells one ruby")
	_click(_offer_point(&"ruby_staff"), true)
	_check(_count(&"ruby_staff") == 1 and yard._gold == 54, "A double-click buys the first staff")
	var ammunition := _count(&"battery")
	_drag(_offer_point(&"battery", &"ammo"), Trade.RIGHT.get_center())
	_check(_count(&"battery") == ammunition+4 and yard._gold == 48, "Drop a bundle into the backpack")
	_click(_offer_point(&"battery", &"ammo"), true)
	_check(_count(&"battery") == ammunition+8 and yard._gold == 42, "Ammunition packs share the live reserve")
	_check(_offer(&"falchion") >= 0 and shop.transact() and shop.transact() and _count(&"falchion") == 3,
		"Buy two spare swords")
	var spare := _spare(&"falchion")
	_drag(_bag_point(spare), Trade.LEFT.get_center())
	_check(spare.index != pack.worn.near and spare.stock == 0 and _count(&"falchion") == 2 and yard._gold == 18
		and pack.owns_weapons(&"falchion",&"falchion"), "Sell one physical copy, keep two")
	_check(not shop.transact() and yard._gold == 18, "A second tap cannot sell a different item")
	_click(_bag_point(_spare(&"falchion")), true)
	_check(_count(&"falchion") == 1 and yard._gold == 26
		and not pack.owns_weapons(&"falchion",&"falchion"), "Selling the last spare disables dual wield")
	_click(_bag_point(pack.entry(&"battery")), true)
	_check(_count(&"battery") == ammunition+7 and yard._gold == 27, "Selling a single Tesla cell earns one coin")
	_click(Trade.EXIT.get_center())
	_check(not paused and not shop.visible and not shop.transact(), "Close resumes play and disables transactions")
	_check(not portrait.is_processing(), "Hidden portrait stops animating")
	yard.guard.position = yard._stage.plan.exit
	_check(yard.request_passage() and yard.request_passage(), "A trader can be visited again")
	yard.guard.position = site
	_check(not yard._props.search.nearby(site) and _count(&"ruby_staff") == 1 and yard._gold == 27,
		"Return visits preserve searched sites and both sides of the trade")
	_approach_merchant()
	_check(yard.request_interaction() and shop.visible, "Reopen the merchant after a return visit")
	var doses := pack.quick_count()
	_click(_offer_point(Pack.POTION, &"consumable"), true)
	_check(pack.quick_count() == doses + 1 and yard._gold == 15, "Purchased potions join the Q stack")
	_drag(_bag_point(pack.entry(Pack.POTION)), Trade.LEFT.get_center())
	_check(pack.quick_count() == doses and yard._gold == 21, "Selling one potion preserves the Q selection")
	_click(_offer_point(Pack.MANA_POTION, &"consumable"), true)
	_check(pack.item_count(Pack.MANA_POTION) == 1 and pack.quick_count() == doses
		and pack.quick_item == Pack.POTION and yard._gold == 9, "Mana potions have a separate stack")
	_drag(_bag_point(pack.entry(Pack.MANA_POTION)), Trade.LEFT.get_center())
	_check(pack.item_count(Pack.MANA_POTION) == 0 and pack.quick_count() == doses
		and yard._gold == 15, "Selling the mana potion leaves healing potions untouched")
	_click(_offer_point(&"oak_buckler"), true)
	_check(pack.owns_weapons(&"oak_buckler", &"falchion") and _count(&"oak_buckler") == 1
		and yard._gold == 3, "A bought shield unlocks the shield and sword loadout")
	var crystal := pack.entry(&"crystal")
	var crystals := _count(&"crystal")
	_click(_bag_point(crystal), true)
	_drag(_bag_point(crystal), Trade.LEFT.get_center())
	_check(_count(&"crystal") == crystals - 2 and yard._gold == 63, "Crystals sell for 30 like rubies")
	_click(_offer_point(&"crystal_staff"), true)
	_check(_count(&"crystal_staff") == 1 and yard._gold == 27, "A Crystal Staff also costs 36")
	_drag(_bag_point(_spare(&"crystal_staff")), Trade.LEFT.get_center())
	_check(_count(&"crystal_staff") == 0 and _count(&"ruby_staff") == 1 and yard._gold == 45,
		"Selling the Crystal Staff leaves the Ruby Staff in the bag")
	shop.close()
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
	_approach_merchant()
	_check(yard.request_interaction() and shop.visible, "Trade with a multi-page backpack")
	_click(Trade.BAG_NEXT.get_center())
	for item in pack.items:
		if item.id == &"greatsword" and item.cell.y / Pack.GRID.y == 1:
			_drag(_bag_point(item), Trade.LEFT.get_center())
			_check(item.stock == 0, "The dragged copy is sold")
			break
	_check(_count(&"greatsword") == 21, "Sell exactly one sword from page two")
	shop.close()
	yard.free()
	print("Trade failures: ", failures)
	quit(int(failures > 0))
