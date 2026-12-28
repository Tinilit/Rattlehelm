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
	var book := shop.book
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
	_check(paused and book.is_visible_in_tree() and not yard.inventory.visible and book.product == Pack.POTION,
		"The inventory hands the paused game to the book")
	_check(not shop.transact() and not book.craft(), "No shopping in the book and no free potions")
	pack.add_resource(&"casings",6)
	_click(shop,book.row(1).get_center())
	_click(shop,book.CRAFT.get_center())
	_check(book.product == &"light" and pack.item_count(&"casings") == 6 and not pack.item_count(&"light"),
		"Missing powder leaves all six casings intact")
	pack.add_resource(&"powder",1)
	_click(shop,book.CRAFT.get_center())
	_check(pack.item_count(&"light") == 6 and not pack.item_count(&"powder") and not pack.item_count(&"casings"),
		"Clicking the recipe spends once and adds to the live reserve")
	_key(KEY_UP)
	pack.add_resource(&"yarrow",1)
	pack.add_resource(&"sage",1)
	_key(KEY_ENTER)
	_check(book.product == Pack.POTION and pack.quick_count() == 3, "Keyboard crafts the focused recipe")
	_key(KEY_J)
	_check(not paused and not book.craft() and yard.motion.combat_state() == &"craft",
		"J closes the book and returns to the crafting animation")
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
	yard._open_inventory()
	yard.inventory.touch_mode = true
	_click(yard.inventory,Inventory.TOUCH_BOOK.get_center())
	_check(book.is_visible_in_tree() and paused, "Touch opens the book")
	_click(shop,Trade.ORIGIN+(Vector2(potion.cell)+Vector2(0.5,0.5))*54)
	_key(KEY_Q)
	_check(pack.quick_count() == 0 and potion.stock == 2, "Book Q changes the quick slot without using it")
	_click(shop,Trade.DEAL.get_center())
	_check(pack.quick_count() == 2, "The recipe backpack can restore the slot")
	_click(shop,Trade.EXIT.get_center())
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
	_check(yard.crafting_allowed() and yard.trade.book.craft() and pack.quick_count() == 3, "Clearing the street unlocks the book")
	_key(KEY_J)
	yard.free()
	print("Crafting interface failures: ",_failures)
	quit(int(_failures > 0))
