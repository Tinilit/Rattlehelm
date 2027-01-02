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
	return shop._row(index).get_center()


func _bag_point(item: Dictionary) -> Vector2:
	var cell: Vector2i = item.cell
	_check(item.available > 0 and cell.y / Pack.GRID.y == shop._bag_page, "Visible copy of " + str(item.id))
	return _cell_point(cell)


func _cell_point(cell: Vector2i) -> Vector2:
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


func _right_click(point: Vector2) -> void:
	# Send through the viewport to catch the shared RMB/gamepad binding.
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_RIGHT
		event.position = shop.get_global_transform_with_canvas() * point
		event.global_position = event.position
		event.pressed = down
		root.push_input(event, true)


func _check_stack_sales() -> void:
	var gold := shop.gold
	var ruby := pack.entry(&"ruby")
	var quantity: int = ruby.available
	var point := _bag_point(ruby)
	shop._select_bag(pack.entry(Pack.POTION).index)
	_right_click(shop._row(0).get_center())
	_check(shop.gold == gold and shop._bag_index == pack.entry(Pack.POTION).index,
		"Right-clicking merchant goods neither buys nor switches sides")
	_right_click(point)
	gold += 30 * quantity
	_check(quantity >= 2 and ruby.available == 0 and yard._gold == gold and shop._bag_index == -1
		and shop._notice.contains("×%d" % quantity), "Right-click sells the pointed stack at the full price")
	_right_click(point)
	_check(shop.gold == gold, "Right-click on an empty cell cannot repeat a sale")
	var doses := pack.quick_count()
	_right_click(_bag_point(pack.entry(Pack.POTION)))
	gold += 6 * doses
	_check(yard._gold == gold and pack.quick_count() == 0 and pack.quick_slots[0] == Pack.POTION,
		"The whole potion stack sells without changing the quick slot")
	var ammo = yard.motion.ammunition()
	var magazine: Dictionary = ammo.snapshot(&"near", &"pistol")
	var rounds := pack.entry(&"light")
	var loose: int = rounds.available
	_check(not pack.sell(rounds.index, 0) and not pack.sell(rounds.index, loose + 1)
		and rounds.available == loose, "Reject invalid quantities without a partial sale")
	_right_click(_bag_point(rounds))
	var after: Dictionary = ammo.snapshot(&"near", &"pistol")
	_check(loose > 0 and yard._gold == gold + loose and rounds.available == 0
		and after.reserve == 0 and after.loaded == magazine.loaded, "RMB sells only loose rounds")
	var lot := shop._goods.items.back() as Dictionary
	_check(lot.available == loose and lot.buyback == loose, "Ammunition buyback uses loose rounds, not a fresh bundle")
	_drag(shop._row(lot.index).get_center(), Trade.RIGHT.get_center())
	_check(rounds.available == loose and yard._gold == gold and ammo.snapshot(&"near", &"pistol").loaded == magazine.loaded,
		"Buying back a whole stack restores the exact count and price")
	_right_click(_bag_point(rounds))
	ammo.reset()
	_check(rounds.available == 0, "Reset cannot recreate a sold stack of starting rounds")


func _drag(source: Vector2, target: Vector2, twice := false) -> void:
	_button(source, true, twice)
	var motion := InputEventMouseMotion.new()
	motion.position = target
	motion.relative = target - source
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	shop._gui_input(motion)
	_button(target, false)


func _check_buyback() -> void:
	var gold := shop.gold
	var staff := _spare(&"ruby_staff")
	var initial: Vector2i = staff.cell
	var hand := _cell_point(initial + Vector2i.RIGHT)
	var slot := Vector2i(4,4)
	var store := Trade.STORE + Vector2(slot + Vector2i.RIGHT) * Trade.Grid.CELL + Vector2.ONE * Trade.Grid.CELL / 2
	_drag(hand, store)
	var index := shop._goods.item_at(slot)
	_check(index >= shop._offers.size() and staff.available == 0 and shop.gold == gold + 18
		and shop._goods.items[index].cell == slot and shop._goods.items[index].buyback == 18,
		"Sell to an exact merchant cell, preserving the grab offset and paid amount")
	_drag(store, hand)
	_check(staff.available == 1 and staff.cell == initial and yard._gold == gold and shop._goods.item_at(slot) < 0,
		"Drag a sold staff back to its original position for the exact sale price")
	_drag(store, hand)
	_check(_count(&"ruby_staff") == 1 and yard._gold == gold and _offer(&"ruby_staff") < 0,
		"Buying back a unique item cannot turn it into an unlimited merchant offer")


func _check_shop_pages() -> void:
	var before := shop.gold
	var count := _count(&"greatsword")
	for copy in pack.items:
		if copy.id == &"greatsword" and copy.available:
			shop._select_bag(copy.index)
			_check(shop.transact(), "Sell a spare from the backpack")
	_check(shop._goods.pages() >= 2 and _count(&"greatsword") == 0, "Overflow sales are accessible on another shop page")
	var last := shop._goods.pages() - 1
	for i in last:
		_click(Trade.PREV.get_center())
	_check(shop._page == 0, "Browse back to the original offers")
	for i in last:
		_click(Trade.NEXT.get_center())
	_check(shop._page == last, "Browse to the last page of buyback lots")
	for i in count:
		var lot := shop._goods.items.back() as Dictionary
		_click(shop._row(lot.index).get_center(), true)
	_check(shop._page == 0 and _count(&"greatsword") == count and shop.gold == before,
		"Buying back every copy trims empty pages and conserves gold")
	_click(Trade.SORT.get_center())
	_check(shop._bag_page == 0 and _count(&"greatsword") == count and shop.gold == before,
		"Sorting the backpack starts on page one without trading")


func _check_selection(advanced: bool) -> Dictionary:
	pack.advanced_gear = advanced
	var seen := {}
	var amulet_seeds := {}
	var weapon_ids := {}
	var outfits := {}
	for room_seed in 256:
		var offers := Trade.stock(pack, room_seed)
		var armor := 0
		var weapons := 0
		var amulets := 0
		var supplies := {}
		var ids := {}
		for item in offers:
			_check(not Pack.is_base_outfit(item) and item.index < pack.catalog_size,
				"Only purchasable catalogue items")
			ids[item.id] = true
			seen[item.id] = true
			if item.slot == &"weapon":
				weapon_ids[item.id] = true
			if item.slot in Pack.OUTFIT:
				outfits[item.index] = true
			if item.slot in [&"armor", &"helmet", &"legs"] or item.get(&"shield", false):
				armor += 1
			elif item.slot == &"weapon" and item.id not in EmberGuard.STAFFS:
				weapons += 1
			elif item.slot == &"ammo":
				supplies[item.id] = true
			elif item.slot == &"amulet":
				amulets += 1
				amulet_seeds[item.id] = room_seed
		_check(amulets == 1 and offers.size() == 7 and armor == 1 and weapons == 1
			and supplies.size() == 2 and ids.has_all([Pack.POTION, Pack.MANA_POTION])
			and not ids.has(EmberGuard.RUBY_STAFF) and not ids.has(EmberGuard.CRYSTAL_STAFF)
			and not ids.has(EmberGuard.EMERALD_STAFF), "Each shop offers the full mix, seed %d" % room_seed)
	_check(amulet_seeds.has_all([EmberGuard.MANA_AMULET, EmberGuard.CRIT_MEDALLION]),
		"Both amulets appear across different trading houses")
	var families := [&"hauberk", &"scale", &"blacksteel"]
	if advanced:
		families.append(&"forge")
	for item in pack.items:
		if item.slot in Pack.OUTFIT:
			var family: StringName = item.id
			if item.slot == &"helmet":
				family = EmberGuard.HELMET_EQUIPMENT.ARMOR_MATCHES.find_key(item.id)
			_check(outfits.has(item.index) == (family in families), "Trader progression for %s" % item.label)
	if advanced:
		_check(seen.has_all(Pack.Supply.TYPES.keys()) and seen.has_all([&"falchion", &"rifle", &"grenade_launcher", &"flamethrower", &"hand_launcher",
			&"railgun", &"sawed_off", &"crossbow", &"oak_buckler", &"griffin_shield", &"ram_shield", &"forge_helmet"]),
			"Different houses can sell every ammo type, shields, armor, blades and firearms")
	else:
		_check(weapon_ids.size() == Pack.Loot.BASIC_REWARDS.size() and weapon_ids.has_all(Pack.Loot.BASIC_REWARDS)
			and seen.has_all([&"musket", &"rifle_round", &"crossbow", &"bolt"]) and not seen.has(&"rifle"),
			"The musket, crossbow and their ammunition are for sale before the portal")
	return amulet_seeds


func _shop_plan(room_seed: int) -> Plan:
	var house := Plan.new(0, 17, -1, true)
	house.room_seed = room_seed
	return house


func _check_amulet_trade(seeds: Dictionary) -> void:
	for id: StringName in seeds:
		var item := pack.entry(id)
		var price := Trade.price(item, false)
		var house := _shop_plan(seeds[id])
		shop.open(pack, price - 1, house)
		_check(_offer(id, &"amulet") >= 0 and not shop.transact() and not house.amulet_sold
			and item.stock == 0 and shop.gold == price - 1, "A failed purchase leaves the amulet for sale")
		shop.close()
		shop.open(pack, price * 2, house)
		_check(_offer(id, &"amulet") >= 0 and shop.transact() and house.amulet_sold and item.available == 1,
			"Buy the house's only %s" % id)
		_check(not shop.transact() and shop.gold == price and item.stock == 1
			and _offer(id, &"amulet") < 0 and shop._goods.items.size() == 6,
			"A second purchase is impossible even with enough gold")
		shop.close()
		_check(pack.equip(item.index, &"amulet") and yard.guard.amulet_id() == id and not pack.sell(item.index),
			"A purchased amulet works in its slot and cannot be sold while worn")
		_check(pack.remove(&"amulet"), "Stow the purchased amulet")
		shop.open(pack, price, house)
		_check(shop._offers.size() == 6 and _offer(id, &"amulet") < 0, "Reopening cannot restock the amulet")
		shop._select_bag(item.index)
		_check(shop.transact() and item.stock == 0 and shop.gold == price + Trade.price(item, true),
			"Sell the spare %s at its normal resale value" % id)
		shop._select(shop._goods.items.size() - 1)
		_check(shop.transact() and not shop.transact() and shop.gold == price and item.stock == 1
			and house.amulet_sold and shop._goods.items.size() == 6, "Buyback returns only the sold copy")
		shop.close()
		shop.open(pack, price, _shop_plan(house.room_seed + 1))
		_check(shop._offers.size() == 7 and shop._offers.back().slot == &"amulet",
			"The next trading house has its own amulet")
		shop.close()


func _run() -> void:
	yard = MAIN.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_combat_effects(false)
	pack = yard.inventory.pack
	shop = yard.trade
	_check(yard.guard.body_type() == &"smith", "A new shopper starts as Smith")
	for seed_id in 128:
		var offer: Dictionary = Trade.stock(pack, seed_id)[0]
		_check(offer.id not in [&"plate", &"leather", &"chainmail", &"plate_helmet", &"chainmail_coif", &"leather_cap"],
			"Smith can wear the merchant's offer")
	yard.guard.set_body_type(&"ember_guard")
	# Switching bodies does not bypass the armor unlocks.
	_check_selection(true)
	var amulet_seeds := _check_selection(false)
	_check(yard.set_loadout(&"near"), "Equip a falchion to test buying and selling spare swords")
	for depth in range(1, 15):
		var street := Plan.new(depth,42)
		_check(not street.merchant and street.merchant_house == (depth in [2,6,10,14]), "Trader schedule")
	# This house sells a buckler, falchion, grenades and bolts for the transaction tests.
	yard._stage.plan = Plan.new(6, 44294)
	yard._set_room(true)
	_check(yard._in_crypt, "Enter a street")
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
	# The second site in the scribe's house is within Havel's trading reach.
	var site := Vector2(yard._props.search._sites[0].x,491)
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
	_check(yard._stage.plan.searches_taken == 1 and not yard.request_interaction(),
		"Take the first site's reward once while kneeling")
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
	var selection := shop._offers.map(func(item): return item.index)
	_check(selection.size() == 7 and _offer(&"oak_buckler") >= 0 and _offer(&"falchion") >= 0
		and _offer(&"grenade", &"ammo") >= 0 and _offer(&"bolt", &"ammo") >= 0,
		"The house seed selects the displayed stock")
	for id in [&"oak_buckler", &"griffin_shield", &"ram_shield"]:
		_check(_count(id) == 0, "No free shield at spawn")
	for id: StringName in Pack.Supply.TYPES:
		var rounds := pack.entry(id)
		_check(rounds.count * Trade.price(rounds, true) <= Trade.price(rounds, false),
			"Selling the entire %s bundle cannot generate money" % id)
	for id: StringName in EmberGuard.STAFFS:
		_check(_offer(id) < 0 and Trade.Grid.name_color(id, Trade.GOLD) == Trade.Grid.STAFF_GREEN,
			"%s is a green item outside the shop's stock" % id)
	_check(_offer(&"oak_buckler") >= 0 and not shop.transact(), "An unaffordable shield stays with the merchant")
	_drag(_offer_point(&"oak_buckler"), Trade.RIGHT.get_center())
	_check(_count(&"oak_buckler") == 0 and yard._gold == 0, "Dragging cannot bypass the price")
	_check(pack.items[pack.worn.near].available == 0 and not pack.sell(pack.worn.near), "Worn items are protected")
	var ruby := pack.entry(&"ruby")
	var before := _count(&"ruby")
	var corner := Vector2i(9,5)
	_drag(_bag_point(ruby), _cell_point(corner), true)
	_check(ruby.cell == corner and _count(&"ruby") == before and yard._gold == 0,
		"Dragging on the second press moves the whole stack without selling")
	var crystal := pack.entry(&"crystal")
	var origin: Vector2i = crystal.cell
	_drag(_bag_point(crystal), _bag_point(ruby))
	_check(crystal.cell == corner and ruby.cell == origin and yard._gold == 0,
		"Matching footprints swap without a transaction")
	shop._select_bag(ruby.index)
	_click(Trade.DEAL.get_center())
	_check(_count(&"ruby") == before-1 and yard._gold == 30 and not pack.can_equip(ruby.index, &"near"),
		"One tap sells one material from the stack")
	_click(_bag_point(ruby), true)
	_check(_count(&"ruby") == before-2 and yard._gold == 60, "A double-click sells one ruby")
	_drag(_bag_point(ruby), Trade.LEFT.get_center())
	_check(_count(&"ruby") == before-3 and yard._gold == 90, "Dropping on the merchant sells one ruby")
	var potions := pack.quick_count()
	for i in 3:
		_click(_offer_point(Pack.POTION, &"consumable"), true)
	_check(pack.quick_count() == potions + 3 and yard._gold == 54, "Each double-click buys one potion")
	pack.collect(&"ruby_staff")
	var staff := _spare(&"ruby_staff")
	var spot := Vector2i(5,5)
	_drag(_cell_point(staff.cell + Vector2i.RIGHT), _cell_point(spot + Vector2i.RIGHT))
	_check(staff.cell == spot and pack.item_at(spot + Vector2i(2,0)) == staff.index,
		"Dragging the middle of a staff retains the grab offset")
	_drag(_bag_point(staff), _cell_point(Vector2i(8,4)))
	_drag(_bag_point(crystal), _bag_point(staff))
	_check(staff.cell == spot and crystal.cell == corner and yard._gold == 54,
		"Bad fits and incompatible swaps leave both items and gold untouched")
	var ammunition := _count(&"grenade")
	_drag(_offer_point(&"grenade", &"ammo"), Trade.RIGHT.get_center())
	_check(_count(&"grenade") == ammunition+8 and yard._gold == 44, "Drop a bundle into the backpack")
	_click(_offer_point(&"grenade", &"ammo"), true)
	_check(_count(&"grenade") == ammunition+16 and yard._gold == 34, "Ammunition packs share the live reserve")
	# Sell one of the larger packs back piece by piece to fund the swords.
	for i in 8:
		_click(_bag_point(pack.entry(&"grenade")), true)
	_check(_count(&"grenade") == ammunition+8 and yard._gold == 42, "One pack remains in reserve")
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
	_click(_bag_point(pack.entry(&"grenade")), true)
	_check(_count(&"grenade") == ammunition+7 and yard._gold == 27, "Selling a single grenade earns one coin")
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
	_check(selection == shop._offers.map(func(item): return item.index),
		"Reopening after purchases and sales keeps the same goods")
	_check(staff.cell == spot and crystal.cell == corner,
		"The shared backpack keeps custom placements across transactions and visits")
	var doses := pack.quick_count()
	_click(_offer_point(Pack.POTION, &"consumable"), true)
	_check(pack.quick_count() == doses + 1 and yard._gold == 15, "Purchased potions join the quick slot stack")
	_drag(_bag_point(pack.entry(Pack.POTION)), Trade.LEFT.get_center())
	_check(pack.quick_count() == doses and yard._gold == 21, "Selling one potion preserves the quick slot selection")
	_click(_offer_point(Pack.MANA_POTION, &"consumable"), true)
	_check(pack.item_count(Pack.MANA_POTION) == 1 and pack.quick_count() == doses
		and pack.quick_slots[0] == Pack.POTION and yard._gold == 9, "Mana potions have a separate stack")
	_drag(_bag_point(pack.entry(Pack.MANA_POTION)), Trade.LEFT.get_center())
	_check(pack.item_count(Pack.MANA_POTION) == 0 and pack.quick_count() == doses
		and yard._gold == 15, "Selling the mana potion leaves healing potions untouched")
	_click(_offer_point(&"oak_buckler"), true)
	_check(pack.owns_weapons(&"oak_buckler", &"falchion") and _count(&"oak_buckler") == 1
		and yard._gold == 3, "A bought shield unlocks the shield and sword loadout")
	var crystals := _count(&"crystal")
	_click(_bag_point(crystal), true)
	_drag(_bag_point(crystal), Trade.LEFT.get_center())
	_check(_count(&"crystal") == crystals - 2 and yard._gold == 63, "Crystals sell for 30 like rubies")
	pack.collect(&"crystal_staff")
	_drag(_bag_point(_spare(&"crystal_staff")), Trade.LEFT.get_center())
	_check(_count(&"crystal_staff") == 0 and _count(&"ruby_staff") == 1 and yard._gold == 81
		and _offer(&"crystal_staff") < 0 and shop._notice_color == Trade.Grid.STAFF_GREEN,
		"Selling a found staff earns 18 gold without adding it to the shop")
	_check_buyback()
	_check_stack_sales()
	shop.close()
	yard.set_autoplay(true)
	_advance(2)
	_check(yard.request_interaction() and shop.visible and paused, "Autoplay can pause to trade")
	_check(shop._goods.items.size() == shop._offers.size(), "Buyback lots are local to one visit")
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
	_check(selection == shop._offers.map(func(item): return item.index),
		"Duplicate equipment cannot change the merchant's selection")
	_click(Trade.BAG_NEXT.get_center())
	for item in pack.items:
		if item.id == &"greatsword" and item.cell.y / Pack.GRID.y == 1:
			_drag(_bag_point(item), Trade.LEFT.get_center())
			_check(item.stock == 0, "The dragged copy is sold")
			break
	_check(_count(&"greatsword") == 21, "Sell exactly one sword from page two")
	shop.close()
	# Purchases stay in the grid, including upgrades, until the shop closes.
	var plate_seed := -1
	for room_seed in 128:
		var first := Trade.stock(pack, room_seed)[0]
		if first.slot == &"armor" and first.id == &"blacksteel":
			plate_seed = room_seed
			break
	shop.open(pack, 100, _shop_plan(plate_seed))
	var plate := shop._offers[0]
	var old_chest: StringName = yard.guard.armor_id()
	_check(plate_seed >= 0 and shop.transact() and yard.guard.armor_id() == old_chest
		and plate.available == 1 and pack.item_at(plate.cell) == plate.index,
		"An armor upgrade appears in the backpack and leaves the current outfit alone during trade")
	_check(shop.transact() and plate.stock == 2 and plate.available == 2,
		"A second purchase joins the same loose stack")
	shop._select_bag(plate.index)
	_check(shop.transact() and plate.available == 1 and yard.guard.armor_id() == old_chest,
		"One of two purchased upgrades can be sold before closing")
	_click(Trade.SORT.get_center())
	_click(Trade.EXIT.get_center())
	_check(yard.guard.armor_id() == &"blacksteel" and pack.worn.armor == plate.index
		and plate.available == 0 and not pack.sell(plate.index), "Closing equips the retained upgrade after sorting")
	shop.open(pack, 100, _shop_plan(plate_seed))
	_check(shop.transact() and plate.available == 1, "A duplicate of a worn piece remains for sale")
	shop._select_bag(plate.index)
	_right_click(_bag_point(plate))
	_check(plate.stock == 1 and plate.available == 0 and pack.worn.armor == plate.index
		and yard.guard.armor_id() == &"blacksteel", "Selling the available armor stack leaves the worn copy equipped")
	_check_shop_pages()
	pack.collect(&"bone", &"armor", 1, true)
	for item in pack.items:
		if item.slot == &"armor" and item.id == &"bone":
			var before_bone_sale := shop.gold
			shop._select_bag(item.index)
			_check(shop.transact() and item.stock == 0, "A found Bone piece can be sold")
			shop._select(shop._goods.items.size() - 1)
			_check(shop.transact() and item.stock == 1 and shop.gold == before_bone_sale,
				"Buying back Bone restores the original without changing stock generation")
	shop.close()
	_check_armor_buybacks(plate_seed)
	pack.advanced_gear = false
	_check_amulet_trade(amulet_seeds)
	yard.free()
	print("Trade failures: ", failures)
	quit(int(failures > 0))


func _check_armor_buybacks(room_seed: int) -> void:
	# Selling the bought copy must not auto-equip the previously stowed one.
	_check(pack.remove(&"armor"), "Stow the worn armor")
	shop.open(pack, 100, _shop_plan(room_seed))
	var plate := shop._offers[0]
	_check(shop.transact() and plate.available == 2, "An upgrade can join older loose stock")
	shop._select_bag(plate.index)
	_check(shop.transact() and plate.available == 1, "Sell the newly purchased copy")
	shop.close()
	_check(yard.guard.armor_id() == &"ember_guard" and plate.available == 1, "Old stock is never auto-equipped")
	# A merchant's buyback shelf can hold several different upgrades at once.
	var lots: Array[Dictionary] = []
	for pair in [[&"scale", &"armor"], [&"hauberk", &"legs"], [&"blacksteel_helmet", &"helmet"]]:
		pack.collect(pair[0], pair[1])
		_check(pack.remove(pair[1]), "Stow field loot for buyback")
	shop.open(pack, 200, _shop_plan(room_seed))
	for piece in pack.items:
		if piece.available and piece.slot in Pack.OUTFIT and piece.id in [&"scale", &"hauberk", &"blacksteel_helmet"]:
			shop._select_bag(piece.index)
			_check(shop.transact(), "Sell armor to build the buyback selection")
			lots.append(piece)
	shop._select(0)
	_check(shop.transact(), "Buy the stronger chest piece first")
	for piece in lots:
		shop._select(shop._offers.size())
		_check(shop.transact() and piece.available == 1, "Bought-back equipment stays in the bag")
	_check(lots.size() == 3 and yard.guard.outfit_rating() == 0, "No upgrades before leaving the merchant")
	shop.close()
	_check(yard.guard.armor_id() == &"blacksteel" and yard.guard.equipped_leg_set() == &"hauberk"
		and yard.guard.helmet_id() == &"blacksteel_helmet" and plate.available == 1,
		"Closing picks the strongest retained purchase per slot and keeps spares")
