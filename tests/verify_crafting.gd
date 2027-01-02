extends SceneTree
## Exercise actual modal transitions and the authoritative arena clearance flag.
const MAIN := preload("res://game/Main.tscn")
const Pack := preload("res://game/guard_backpack.gd")
const Trade := preload("res://game/trade_screen.gd")
const Inventory := preload("res://game/guard_inventory.gd")
var _failures := 0
var yard
var pack: Pack
var shop: Trade


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failures += 1
		push_error(message)


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	root.push_input(event,true)
	event.pressed = false
	root.push_input(event,true)


func _click(control: Control, point: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = point
	event.pressed = true
	control._gui_input(event)
	event.pressed = false
	control._gui_input(event)


func _advance(frames: int) -> void:
	for frame in frames:
		yard.tick(1.0/60,Vector2.ZERO,false)


func _run() -> void:
	yard = MAIN.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_combat_effects(false)
	pack = yard.inventory.pack
	pack.collect(Pack.POTION, &"consumable", 2)
	shop = yard.trade
	var book: Inventory.Book = yard.inventory.book
	yard.set_training_target(&"opponent")
	_check(yard.crafting_allowed(), "Recipes are available while sparring")
	yard.set_training_target(&"straw")
	_key(KEY_TAB)
	var potion := pack.entry(Pack.POTION)
	_click(yard.inventory,Inventory.GRID_ORIGIN+(Vector2(potion.cell)+Vector2(0.5,0.5))*54)
	_key(KEY_1)
	_check(pack.quick_count() == 0 and potion.stock == 2, "Slot 1 clears the selected stack without drinking in inventory")
	_click(yard.inventory,yard.inventory._quick_rect(0).get_center())
	_check(pack.quick_count() == 2, "A potion can be assigned on the paper doll")
	_click(yard.inventory,Inventory.BOOK.get_center())
	_check(paused and book.is_visible_in_tree() and yard.inventory.visible and not shop.visible and book.product == Pack.POTION,
		"The book replaces only the paper doll without opening a shop")
	_check(not yard.inventory._preview.visible and yard.inventory._selected == potion.index,
		"Changing panels keeps the same selected potion")
	_check(not shop.transact() and not book.craft(), "No shopping in the book and no free potions")
	pack.add_resource(&"casings",6)
	_click(book,book.tab(2).get_center())
	_click(book,book.CRAFT.get_center())
	_check(book.product == &"light" and pack.item_count(&"casings") == 6 and not pack.item_count(&"light"),
		"Missing powder leaves all six casings intact")
	pack.add_resource(&"powder",1)
	_click(book,book.CRAFT.get_center())
	_check(pack.item_count(&"light") == 12 and not pack.item_count(&"powder") and not pack.item_count(&"casings"),
		"Clicking the recipe spends once and adds to the live reserve")
	_key(KEY_UP)
	_check(book.product == Pack.MANA_POTION, "Mana sits next to the healing potion")
	pack.add_resource(&"sage",1)
	_key(KEY_ENTER)
	_check(not pack.item_count(Pack.MANA_POTION) and pack.item_count(&"sage") == 1,
		"Missing mint preserves the sage")
	pack.add_resource(&"mint",1)
	_key(KEY_ENTER)
	_check(pack.item_count(Pack.MANA_POTION) == 1 and pack.item_count(&"sage") == 0
		and pack.item_count(&"mint") == 0, "A complete recipe adds one mana potion")
	_key(KEY_UP)
	pack.add_resource(&"yarrow",1)
	pack.add_resource(&"sage",1)
	_key(KEY_ENTER)
	_check(book.product == Pack.POTION and pack.quick_count() == 3, "Keyboard crafts the focused recipe")
	_key(KEY_J)
	_check(paused and not book.craft() and yard.inventory._preview.visible and yard.inventory._selected == potion.index,
		"J from the inventory returns to equipment without resetting the selection")
	_key(KEY_TAB)
	_check(not paused and yard.motion.combat_state() == &"craft", "Closing the inventory starts the craft animation")
	# Headless mouse starts left of the actor. The stance may turn after the
	# workpiece is put away, and both grips must then follow the new facing.
	yard.motion.aim_at(yard.guard.position+Vector2(-300,-50))
	_advance(120)
	_check(yard.motion.facing() == -1 and yard.motion.combat_state() == &"idle", "Return to live aim on the opposite side")
	yard.set_training_health(&"player",50)
	yard._quick_slots[0].pressed.emit()
	_advance(64)
	_check(pack.quick_count() == 2 and yard._health.player == yard.MAX_HEALTH, "The HUD button drinks the assigned potion")
	yard.set_autoplay(true)
	_key(KEY_G)
	_check(yard._autoplay != null, "An unbound G leaves autoplay running")
	yard.inventory.touch_mode = true
	yard._open_inventory()
	_click(yard.inventory,Inventory.TOUCH_BOOK.get_center())
	_check(book.is_visible_in_tree() and paused, "Touch opens the book")
	var slot: int = yard.inventory._touch_items().find(potion)
	_click(yard.inventory,yard.inventory._card(slot).get_center())
	_key(KEY_1)
	_check(pack.quick_count() == 0 and potion.stock == 2, "Book Slot 1 changes the quick slot without using it")
	_click(yard.inventory,yard.inventory._quick_rect(0).get_center())
	_check(pack.quick_count() == 2, "The recipe backpack can restore the slot")
	_click(yard.inventory,Inventory.TOUCH_BOOK.get_center())
	_check(paused and not book.visible and yard.inventory._selected == potion.index, "Touch returns to the same stack")
	_click(yard.inventory,Inventory.TOUCH_EXIT.get_center())
	_check(not paused and yard._autoplay != null, "Return to autoplay")
	yard.set_autoplay(false)
	yard._stage.plan = yard.Stage.Plan.new(yard.Stage.Plan.PORTAL_STREET,57)
	yard._set_room(true)
	_check(yard._in_crypt, "Reach the portal")
	pack.add_resource(&"yarrow",1)
	pack.add_resource(&"sage",1)
	_key(KEY_J)
	_check(book.is_visible_in_tree() and yard._encounter.living_count() > 0 and book.craft()
		and not book.craft() and pack.item_count(&"yarrow") == 0,
		"Crafting consumes ingredients once while enemies are alive")
	_key(KEY_J)
	for id in yard._encounter.live_positions():
		yard._encounter.spell_hit(id,{&"damage": 5000, &"reaction": &"hit_reaction"},Vector2.RIGHT)
	_advance(65)
	pack.add_resource(&"yarrow",1)
	pack.add_resource(&"sage",1)
	_key(KEY_J)
	_check(yard._encounter.living_count() == 0 and yard.crafting_allowed() and book.craft()
		and pack.item_count(&"yarrow") == 0, "Crafting stays available between portal waves")
	_key(KEY_J)
	yard.free()
	yard = MAIN.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_combat_effects(false)
	pack = yard.inventory.pack
	yard._choose_contract(1)
	for id in yard._encounter.live_positions():
		yard._encounter.spell_hit(id,{&"damage": 5000, &"reaction": &"hit_reaction"},Vector2.RIGHT)
	_advance(75)
	pack.add_resource(&"yarrow",1)
	pack.add_resource(&"sage",1)
	_key(KEY_J)
	_check(yard.crafting_allowed() and pack.quick_count() == 0 and yard.inventory.book.craft() and pack.quick_count() == 1,
		"Crafting the first potion on a cleared street fills slot 1")
	_key(KEY_J)
	_check(not paused, "Direct J shortcut toggles the window")
	_advance(120)
	_check(not pack.advanced_gear and yard._stage.plan.number == 1, "Test staff crafting on the first street")
	_check_staff_recipe(yard.inventory, &"ruby_staff", &"ruby", false)
	_check_staff_recipe(yard.inventory, &"emerald_staff", &"sage", false)
	_check_staff_recipe(yard.inventory, &"crystal_staff", &"crystal", true)
	_check_pages(yard.inventory)
	for touch in [false, true]:
		_check_filter(yard.inventory, touch)
	yard.free()
	print("Crafting interface failures: ",_failures)
	quit(int(_failures > 0))


func _check_tabs(book: Inventory.Book, touch: bool) -> void:
	var keys := Pack.Recipes.ALL.keys()
	_check(keys.size() == 16 and Pack.Recipes.ALL.has_all([&"grenade", &"fuel", &"bolt", &"emerald_staff",
		Pack.BOMB, Pack.MOLOTOV, Pack.HASTE_POTION, Pack.TITAN_POTION]) and Pack.HOLY_WATER not in keys,
		"The book includes both thrown explosives and both new potions, excluding holy water")
	for i in keys.size():
		var tab := book.tab(i)
		var overlaps := tab.intersects(book.FILTER)
		for previous in i:
			overlaps = overlaps or tab.intersects(book.tab(previous))
		var shortest := minf(tab.size.x, tab.size.y) * book.scale.x
		_check(book.TAB_AREA.encloses(tab) and Rect2(Vector2.ZERO, book.size).encloses(tab)
			and not overlaps and shortest >= (44 if touch else 40), "Visible and distinct recipe tab %s" % keys[i])
		_book_click(book, tab.get_center())
		_check(book.product == keys[i], "Select %s through the viewport" % keys[i])
		var recipe: Dictionary = Pack.Recipes.ALL[keys[i]]
		var lines: PackedStringArray = recipe.description.split("\n")
		_check(lines.size() <= 2 and recipe.ingredients.size() <= 3, "Recipe fits on one page")
		for line in lines:
			_check(Inventory.Book.SANS.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x <= 245,
				"Description fits the parchment for %s" % keys[i])


func _book_click(book: Inventory.Book, point: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = (book.get_global_transform_with_canvas() * point).round()
	event.global_position = event.position
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)


func _check_filter(inv: Inventory, touch: bool) -> void:
	inv.touch_mode = touch
	yard._open_inventory(true)
	var book := inv.book
	var first_tab := book.tab(0)
	var selected := inv._selected
	_check(not book.ingredients_only, "The book starts with all recipes enabled")
	_book_click(book, book.FILTER.get_center())
	_book_click(book, first_tab.get_center())
	_check(book.ingredients_only and book.product.is_empty() and not book.craft() and inv._selected == selected,
		"An empty filter disables every recipe and preserves the backpack selection")
	inv.close()
	pack.add_resource(&"sage", 1)
	pack.add_resource(&"yarrow", 1)
	pack.add_resource(&"ingot", 2)
	pack.add_resource(&"crystal", 1)
	yard._open_inventory(true)
	_book_click(book, first_tab.get_center())
	_book_click(book, book.tab(1).get_center())
	_check(book.product == Pack.POTION and book.tab(0) == first_tab, "A disabled tab ignores clicks without moving")
	_key(KEY_RIGHT)
	_check(book.product == &"bolt", "Iron alone enables the crossbow bolt recipe")
	_key(KEY_RIGHT)
	_check(book.product == &"crystal_staff", "Navigation skips missing recipes in both rows")
	_key(KEY_LEFT)
	_key(KEY_LEFT)
	_check(book.product == Pack.POTION and book.craft() and book.product == &"bolt",
		"Using the last sage switches to the next available recipe")
	_key(KEY_RIGHT)
	_check(book.product == &"crystal_staff", "Using the sage disables the emerald staff immediately")
	_book_click(book, book.CRAFT.get_center())
	_check(book.product.is_empty() and not book.craft(), "The last craft clears the detail pane")
	_book_click(book, book.FILTER.get_center())
	_book_click(book, book.tab(1).get_center())
	_check(not book.ingredients_only and book.product == Pack.MANA_POTION and not book.craft(),
		"Unchecking restores ingredient inspection without allowing a free craft")
	inv.close()
	_advance(120)


func _check_staff_recipe(inv: Inventory, id: StringName, gem: StringName, touch: bool) -> void:
	inv.touch_mode = touch
	_key(KEY_TAB)
	_click(inv, (Inventory.TOUCH_BOOK if touch else Inventory.BOOK).get_center())
	var book := inv.book
	_check_tabs(book, touch)
	_click(book, book.tab(Pack.Recipes.ALL.keys().find(id)).get_center())
	pack.add_resource(&"ingot", 2)
	_click(book, book.CRAFT.get_center())
	_check(book.product == id and pack.item_count(&"ingot") == 2
		and not pack.owned_count(id), "The staff tab requires a %s before it can spend ingots" % gem)
	pack.add_resource(gem, 1)
	_click(book, book.CRAFT.get_center())
	var staff := pack.recipe_product(id)
	_check(pack.owned_count(id) == 1 and staff.available == 1
		and not pack.item_count(&"ingot") and not pack.item_count(gem), "The book creates one physical staff")
	if touch:
		_click(inv, inv._card(inv._touch_items().find(staff)).get_center())
	else:
		_click(inv, Inventory.GRID_ORIGIN + (Vector2(staff.cell) + Vector2(0.5,0.5)) * 54)
	var main := (Inventory.TOUCH_MAIN if touch else Inventory.MAIN).get_center()
	_click(inv, main)
	_check(inv._offhand_only() and yard.guard.staff_hand().is_empty(), "No hidden main-hand button")
	_click(inv, (Inventory.TOUCH_OFF if touch else Inventory.OFF).get_center())
	_check(yard.guard.held_item(&"near") == &"dagger" and yard.guard.held_item(&"far") == id
		and yard._mana_meter.visible and yard._mana_meter._cost == (15 if id == EmberGuard.EMERALD_STAFF else 30), "Equip %s and show its spell cost" % id)
	_click(inv, main)
	_check(yard.guard.staff_hand().is_empty() and staff.available == 1, "Return the staff to the backpack")
	_key(KEY_TAB)
	_advance(120)


func _check_pages(inv: Inventory) -> void:
	pack.collect(&"greatsword",&"weapon",23)
	for touch in [false,true]:
		inv.touch_mode = touch
		yard._open_inventory()
		_click(inv,(Inventory.TOUCH_NEXT if touch else Inventory.NEXT).get_center())
		var button := (Inventory.TOUCH_BOOK if touch else Inventory.BOOK).get_center()
		var item: Dictionary = inv._touch_items()[Inventory.TOUCH_COUNT] if touch else pack.items[pack.item_at(Vector2i(0,Pack.GRID.y))]
		var point := inv._card(0).get_center() if touch else Inventory.GRID_ORIGIN+Vector2(27,27)
		_click(inv,point)
		_check(inv._page == 1 and inv._selected == item.index,"Select an item on the second backpack page")
		for recipes in [true,false]:
			_click(inv,button)
			_check(inv.visible and paused and inv.book.visible == recipes and inv._page == 1 and inv._selected == item.index,
				"Switching panels preserves the second backpack page and the selected physical copy")
			if recipes:
				_click(inv,(Inventory.TOUCH_SLOTS if touch else Inventory.SLOTS).near.get_center())
				_check(inv._slot.is_empty() and inv._selected == item.index, "Hidden equipment cannot capture recipe clicks")
			_click(inv,point)
			_check(inv._selected == item.index, "Identical pointer coordinates select the same physical copy")
		inv.close()
