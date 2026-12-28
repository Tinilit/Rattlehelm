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
	shop = yard.trade
	var book: Inventory.Book = yard.inventory.book
	yard.set_training_target(&"opponent")
	_check(not yard.crafting_allowed(), "A live sparring opponent blocks crafting")
	yard.set_training_target(&"straw")
	_key(KEY_TAB)
	var potion := pack.entry(Pack.POTION)
	_click(yard.inventory,Inventory.GRID_ORIGIN+(Vector2(potion.cell)+Vector2(0.5,0.5))*54)
	_key(KEY_Q)
	_check(pack.quick_count() == 0 and potion.stock == 2, "Q clears the selected stack without drinking in inventory")
	_click(yard.inventory,Inventory.MAIN.get_center())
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
	_check(pack.item_count(&"light") == 6 and not pack.item_count(&"powder") and not pack.item_count(&"casings"),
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
	yard._quick_slot.pressed.emit()
	_advance(64)
	_check(pack.quick_count() == 2 and yard._health.player == 90, "The HUD button drinks the assigned potion")
	yard.set_autoplay(true)
	yard.inventory.touch_mode = true
	yard._open_inventory()
	_click(yard.inventory,Inventory.TOUCH_BOOK.get_center())
	_check(book.is_visible_in_tree() and paused, "Touch opens the book")
	var slot: int = yard.inventory._touch_items().find(potion)
	_click(yard.inventory,yard.inventory._card(slot).get_center())
	_key(KEY_Q)
	_check(pack.quick_count() == 0 and potion.stock == 2, "Book Q changes the quick slot without using it")
	_click(yard.inventory,Inventory.TOUCH_MAIN.get_center())
	_check(pack.quick_count() == 2, "The recipe backpack can restore the slot")
	_click(yard.inventory,Inventory.TOUCH_BOOK.get_center())
	_check(paused and not book.visible and yard.inventory._selected == potion.index, "Touch returns to the same stack")
	_click(yard.inventory,Inventory.TOUCH_EXIT.get_center())
	_check(not paused and yard._autoplay != null, "Return to autoplay")
	yard.set_autoplay(false)
	yard._stage.plan = yard.Stage.Plan.new(yard.Stage.Plan.PORTAL_STREET,57)
	yard.guard.position = yard.YARD_DOOR
	_check(yard.request_passage(), "Reach the portal")
	pack.add_resource(&"yarrow",1)
	pack.add_resource(&"sage",1)
	_key(KEY_J)
	_check(book.is_visible_in_tree() and pack.can_craft(Pack.POTION) and not book.craft() and not yard.request_craft(),
		"An occupied room allows recipe inspection only")
	_key(KEY_J)
	for id in yard._encounter.live_positions():
		yard._encounter.spell_hit(id,{&"damage": 5000, &"reaction": &"hit_reaction"},Vector2.RIGHT)
	_advance(65)
	_key(KEY_J)
	_check(yard._encounter.living_count() == 0 and not yard.crafting_allowed() and not book.craft()
		and pack.item_count(&"yarrow") == 1, "A wave gap does not unlock crafting")
	_key(KEY_J)
	yard.free()
	yard = MAIN.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_combat_effects(false)
	pack = yard.inventory.pack
	yard.guard.position = yard.YARD_DOOR
	yard.request_passage()
	for id in yard._encounter.live_positions():
		yard._encounter.spell_hit(id,{&"damage": 5000, &"reaction": &"hit_reaction"},Vector2.RIGHT)
	_advance(75)
	pack.add_resource(&"yarrow",1)
	pack.add_resource(&"sage",1)
	_key(KEY_J)
	_check(yard.crafting_allowed() and yard.inventory.book.craft() and pack.quick_count() == 3, "Clearing the street unlocks the book")
	_key(KEY_J)
	_check(not paused, "Direct J shortcut toggles the window")
	_advance(120)
	_check_staff_recipe(yard.inventory)
	_check_pages(yard.inventory)
	yard.free()
	print("Crafting interface failures: ",_failures)
	quit(int(_failures > 0))


func _check_staff_recipe(inv: Inventory) -> void:
	_key(KEY_TAB)
	_click(inv, Inventory.BOOK.get_center())
	var book := inv.book
	_click(book, book.tab(6).get_center())
	pack.add_resource(&"ingot", 2)
	_click(book, book.CRAFT.get_center())
	_check(book.product == &"ruby_staff" and pack.item_count(&"ingot") == 2
		and not pack.owned_count(book.product), "The staff tab requires a ruby before it can spend ingots")
	pack.add_resource(&"ruby", 1)
	_click(book, book.CRAFT.get_center())
	var staff := pack.recipe_product(book.product)
	_check(pack.owned_count(book.product) == 1 and staff.available == 1
		and not pack.item_count(&"ingot") and not pack.item_count(&"ruby"), "The book creates one physical staff")
	_click(inv, Inventory.GRID_ORIGIN + (Vector2(staff.cell) + Vector2(0.5,0.5)) * 54)
	_click(inv, Inventory.MAIN.get_center())
	_check(inv._offhand_only() and yard.guard.ruby_staff_hand().is_empty(), "No hidden main-hand button")
	_click(inv, Inventory.OFF.get_center())
	_check(yard.guard.held_item(&"near") == &"falchion" and yard.guard.ruby_staff_hand() == &"far"
		and yard._mana_meter.visible and yard._mana_meter._cost == 30, "Equip the crafted staff and show its bolt cost")
	_key(KEY_TAB)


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
