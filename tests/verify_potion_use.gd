extends SceneTree
## Quick-use input, animated sip and the same decision in a live patrol.

const MAIN := preload("res://game/Main.tscn")
const STEP := 1.0 / 60.0
var _yard
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failed += 1
		push_error(message)


func _press(key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)


func _advance(frames: int) -> void:
	for frame in frames:
		_yard.tick(STEP, Vector2.ZERO, false)


func _run() -> void:
	for scenario in [_manual, _mana, _amulet, _autoplay, _auto_mana]:
		_yard = MAIN.instantiate()
		root.add_child(_yard)
		_yard.set_physics_process(false)
		_yard.set_combat_effects(false)
		var pack = _yard.inventory.pack
		_check(pack.quick_count() == 0 and pack.item_count(pack.POTION) == 0,
			"Fresh guards have no healing potions")
		pack.collect(pack.POTION, &"consumable", 2)
		scenario.call()
		_yard.free()
	print("Potion use failures: %d" % _failed)
	quit(int(_failed != 0))


func _manual() -> void:
	var pack = _yard.inventory.pack
	var impulse: Vector2 = _yard._debug_direction
	_press(KEY_Q)
	_check(_yard.motion.combat_state() != &"drink" and pack.quick_count() == 2
		and _yard._debug_direction == impulse, "Q at full HP wastes nothing and never flips the training impulse")
	_press(KEY_U)
	_check(_yard._debug_direction.x == -impulse.x, "U still changes training impulse")
	_yard.set_training_health(&"player", 40)
	pack.select_consumable(-1)
	_check(not _yard.request_consumable(), "An empty quick slot cannot use a potion in the backpack")
	pack.select_consumable(pack.entry(pack.POTION).index)
	_press(KEY_Q)
	_advance(10)
	_check(_yard.motion.combat_state() == &"drink" and not _yard.request_consumable()
		and _yard.snapshot().player_health == 40 and pack.quick_count() == 2, "Q starts one drink without spending early")
	_check(_yard.apply_training_hit(&"player", &"stagger"), "Interrupt the windup with a real hit")
	var after_hit: int = _yard.snapshot().player_health
	_advance(90)
	_check(_yard.snapshot().player_health == after_hit and pack.quick_count() == 2, "Interrupted sips cost nothing")
	_yard.reset_training()
	_yard.set_training_health(&"player", 40)
	_press(KEY_Q)
	pack.select_consumable(-1)
	_advance(75)
	_check(_yard.snapshot().player_health == 40 and pack.entry(pack.POTION).stock == 2,
		"Clearing the slot before the sip prevents both the cost and the effect")
	pack.select_consumable(pack.entry(pack.POTION).index)
	_check(_yard.apply_training_hit(&"player", &"death") and not _yard.request_consumable(),
		"A fatal hit cannot be reversed with a potion")
	_yard.reset_training()
	_yard.set_training_health(&"player", 40)
	_press(KEY_Q)
	_advance(42)
	_check(_yard.motion.combat_state() == &"drink" and pack.quick_count() == 1
		and _yard.snapshot().player_health == 80, "Sip applies 40 HP before the animation ends")
	_advance(45)
	_check(_yard.request_consumable(), "The next potion is available after recovery")
	_advance(90)
	_check(_yard.snapshot().player_health == 100 and pack.quick_count() == 0, "Cap the last sip at maximum HP")
	_yard.set_training_health(&"player", 40)
	_check(not _yard.request_consumable(), "An exhausted stack cannot start a drink")


func _autoplay() -> void:
	var pack = _yard.inventory.pack
	_yard.set_training_health(&"player", 61)
	_yard.set_autoplay(true)
	_advance(10)
	_check(_yard.motion.combat_state() != &"drink", "Wait until the whole potion is useful")
	_yard.set_autoplay(false)
	_yard.guard.position = _yard.YARD_DOOR
	_check(_yard.request_passage(), "Enter a street")
	var origin := Vector2(800, 550)
	_yard.guard.position = origin
	_yard._encounter.start_room(_yard._stage.plan.bounds, PackedVector2Array([origin + Vector2(660, 0)]))
	_yard.set_training_health(&"player", 60)
	_yard.set_autoplay(true)
	_advance(42)
	_check(_yard.snapshot().player_health == 100 and _yard._encounter._player_health == 100
		and pack.quick_count() == 1, "A safe opening heals the hero and the encounter together")
	_advance(45)
	_check(_yard._autoplay != null and _yard.motion.combat_state() != &"drink", "Resume play after healing")
	_yard._encounter.start_room(_yard._stage.plan.bounds, PackedVector2Array([_yard.guard.position + Vector2(90, 0)]))
	_yard.set_training_health(&"player", 30)
	_advance(10)
	_check(_yard.motion.combat_state() != &"drink" and pack.quick_count() == 1, "Do not drink within melee reach")


func _brew_mana(count: int) -> void:
	var pack = _yard.inventory.pack
	pack.add_resource(&"mint", count)
	pack.add_resource(&"sage", count)
	for i in count:
		_check(pack.craft(pack.MANA_POTION), "Brew a bottle from mint and sage")
	_check(pack.select_consumable(pack.entry(pack.MANA_POTION).index), "Assign the new stack to Q")


func _mana() -> void:
	var pack = _yard.inventory.pack
	_brew_mana(2)
	_yard.learn_lightning()
	_yard.set_training_health(&"player", 52)
	_check(not _yard.request_consumable() and pack.quick_count() == 2,
		"A wounded guard with full mana keeps both blue bottles")
	_yard.mana = 14
	_press(KEY_Q)
	_advance(10)
	_check(_yard.motion.drink_item() == pack.MANA_POTION and _yard.mana == 14 and pack.quick_count() == 2,
		"The mana bottle is in hand and unspent before the sip")
	_yard._open_inventory()
	pack.select_consumable(pack.entry(pack.POTION).index)
	_yard.inventory.close()
	_advance(70)
	_check(_yard.mana == 14 and _yard.snapshot().player_health == 52 and pack.quick_count() == 2
		and pack.item_count(pack.MANA_POTION) == 2, "Switching Q during a drink never spends the wrong potion")
	pack.select_consumable(pack.entry(pack.MANA_POTION).index)
	_press(KEY_Q)
	_advance(42)
	_check(_yard.mana == 44 and _yard._mana_meter._amount == 44 and _yard._health_meter._amount == 52
		and pack.quick_count() == 1 and pack.item_count(pack.POTION) == 2, "Mana and HP update independently")
	_advance(40)
	_yard.mana = 87
	_yard._quick_slot.pressed.emit()
	_advance(65)
	_check(_yard.mana == 90 and pack.quick_count() == 0 and _yard._health_meter._amount == 52,
		"Tapping the flask caps a partial dose at full mana and frees the last cell")


func _amulet() -> void:
	var pack = _yard.inventory.pack
	_brew_mana(3)
	var amulet: Dictionary = pack.entry(pack.MANA_AMULET)
	pack.collect(amulet.id, amulet.slot)
	_yard.mana = 25
	_check(pack.equip(amulet.index, &"amulet") and _yard.mana == 50 and _yard.snapshot().mana_max == 180
		and _yard._mana_meter.visible and _yard._mana_meter._capacity == 180 and not _yard.request_spell(),
		"A Mana Amulet doubles capacity and held mana without teaching lightning")
	_press(KEY_Q)
	_advance(75)
	_check(_yard.mana == 110 and pack.quick_count() == 2 and _yard._quick_slot.tooltip_text.contains("60 mana"),
		"The quick slot shows and restores 60 mana with the amulet")
	_yard.mana = 155
	_press(KEY_Q)
	_advance(75)
	_check(_yard.mana == 180 and pack.quick_count() == 1, "A boosted potion respects the larger cap")
	_yard.mana = 59
	_check(pack.remove(&"amulet") and _yard.mana == 29 and _yard.max_mana() == 90
		and not _yard._mana_meter.visible, "Removing the amulet rounds down the filled fraction")
	_check(pack.equip(amulet.index, &"amulet") and _yard.mana == 58 and pack.remove(&"amulet"),
		"Repeated swaps never generate mana")
	_press(KEY_Q)
	_advance(75)
	_check(_yard.mana == 59 and pack.quick_count() == 0, "Unequipping restores the normal 30 mana dose")
	pack.equip(amulet.index, &"amulet")
	_yard.refill_mana()
	_check(_yard.set_loadout(&"crystal_staff") and _yard.request_spell(), "Cast with staff plus amulet")
	_advance(75)
	_check(_yard.mana == 150, "A staff cast still costs 30 from the doubled pool")


func _auto_mana() -> void:
	_brew_mana(1)
	_yard.learn_lightning()
	_yard.mana = 61
	_yard.set_autoplay(true)
	_advance(10)
	_check(_yard.motion.combat_state() != &"drink", "Autoplay holds the flask until a full dose fits")
	_yard.mana = 60
	_advance(46)
	_check(_yard.mana == 90 and _yard.inventory.pack.quick_count() == 0 and _yard.snapshot().player_health == 100,
		"Autoplay drinks the selected mana potion safely at full HP")
