extends SceneTree
## Exercise the backpack through the live Yard and real modal input events.

const YARD := preload("res://game/Main.tscn")
const INVENTORY := preload("res://game/guard_inventory.gd")
const PACK := preload("res://game/guard_backpack.gd")
const PLAN := preload("res://game/depth_room.gd")
const DROP := preload("res://game/ammo_drop.gd")
const STEP := 1.0 / 120.0
const SHIELDS := [&"oak_buckler", &"griffin_shield", &"ram_shield"]

var _yard
var _inventory: INVENTORY
var _pack: PACK
var _guard: EmberGuard
var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_yard = YARD.instantiate()
	root.add_child(_yard)
	_yard.set_physics_process(false)
	_yard.set_combat_effects(false)
	await process_frame
	_inventory = _yard.inventory
	_pack = _inventory.pack
	_guard = _yard.guard
	_check_grades()
	_check_modal()
	_check_shields()
	_check_weapon_presets()
	_check_active_swaps()
	# Reserve room for the drag and chest tests by collecting only the outfit under test.
	_guard.set_body_type(&"ember_guard")
	var outfit := {&"helmet": &"leather_cap", &"armor": &"plate", &"legs": &"chainmail"}
	for item in _pack.items.duplicate():
		if item.slot == &"weapon" and item.id not in [&"greatsword", &"dagger"] and item.id not in EmberGuard.STAFFS:
			continue
		if item.slot not in [&"weapon", &"ammo"] and outfit.get(item.slot) != item.id:
			continue
		var pairs: bool = item.id == &"dagger"
		if item.stock == 0:
			_pack.collect(item.id, item.slot)
		if pairs:
			_pack.collect(item.id)
	_pack.arrange()
	_check_armor_slots()
	_check_amulet_slot()
	_check_hands()
	_check_grid_drag()
	_check_armor_upgrades()
	_check_chest_stock()
	_check_supplies()
	_check_preset_reset()
	_guard.set_body_type(&"ember_guard")
	_check_outfit_loot()
	await _check_smith_inventory()
	_yard.free()
	print("Inventory checks: %d passed, %d failed." % [_checks - _failures, _failures])
	quit(1 if _failures > 0 else 0)


func _check_grades() -> void:
	for item in _pack.items:
		var gear: bool = item.slot in PACK.OUTFIT or item.slot in [&"weapon", &"amulet"]
		_expect((item.grade > 0) == gear, "Grade only equipment · %s" % item.label)
		if gear:
			var hint := _inventory._description(item)
			_expect(not hint.is_empty() and hint == _yard.trade._hint(item)
				and INVENTORY.SANS.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x <= 238
				and INVENTORY.SANS.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x <= 344,
				"Matching equipment stats fit the shop and touch bag · %s" % item.label)
	# More than one strength now fits in each middle grade.
	var grade_by_family := {&"ember_guard": PACK.Grade.COMMON, &"leather": PACK.Grade.FINE,
		&"grove": PACK.Grade.FINE, &"bone": PACK.Grade.FINE, &"hauberk": PACK.Grade.FINE,
		&"chainmail": PACK.Grade.RARE, &"scale": PACK.Grade.RARE,
		&"frostfang": PACK.Grade.RARE, &"blacksteel": PACK.Grade.RARE, &"forge": PACK.Grade.RARE, &"plate": PACK.Grade.EPIC}
	for slot in PACK.OUTFIT:
		var prior := -1
		for family: StringName in grade_by_family:
			var id := EmberGuard.HELMET_EQUIPMENT.for_armor(family) if slot == &"helmet" else family
			var piece := _item(slot, id)
			var bonus := PACK.armor_bonus(piece)
			# Hauberk, Chainmail and Scale share the same 6% helmet and leg protection.
			var tied: bool = slot != &"armor" and family in [&"hauberk", &"chainmail", &"scale"]
			var grade: int = PACK.Grade.RARE if tied else grade_by_family[family]
			_expect(piece.grade == grade and (bonus == 6 if tied else bonus > prior),
				"%s has the expected grade and protection within the slot" % piece.label)
			_expect(INVENTORY.SERIF.get_string_size(piece.label, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x <= 344,
				"The touch inventory has room for %s" % piece.label)
			prior = bonus
	var previous := 0
	for id in [&"dagger", &"falchion", &"greatsword", &"battle_axe"]:
		var item := _item(&"weapon", id)
		_expect(item.grade > previous, "Rising melee grade for %s" % id)
		previous = item.grade
	_expect(_inventory._description(_item(&"weapon", &"dagger")).contains("3 dmg")
		and _inventory._description(_item(&"weapon", &"shotgun")).contains("7×7")
		and _inventory._description(_item(&"weapon", &"sawed_off")).contains("8×7")
		and _inventory._description(_item(&"weapon", &"railgun")).contains("300 dmg · ×3 boss · 1s · 50 cells")
		and _inventory._description(_item(&"weapon", &"greatsword")).contains("48 dmg")
		and _inventory._description(_item(&"weapon", &"battle_axe")).contains("56 dmg"),
		"Show pellet counts, Railgun charge and damage, and the actual opening heavy strikes")


func _starter_bag() -> bool:
	for id in EmberGuard.STAFFS:
		if _pack.owned_count(id):
			return false
	for item in _pack.items:
		if item.available != 0:
			return false
	return _valid_grid()


func _check_modal() -> void:
	_key(KEY_TAB)
	_expect(paused and _inventory.visible and not _yard.get_node(^"Overlay/Controls").visible,
		"Tab opens the live inventory and pauses the Yard")
	_expect(_starter_bag() and _guard.held_item(&"near") == &"dagger" and _guard.held_item(&"far").is_empty()
		and _copies(&"dagger") == 1 and _guard.armor_rating() == 0 and _guard.helmet_id().is_empty()
		and _guard.amulet_id().is_empty() and _pack.quick_count() == 0,
		"Start with one dagger, no armor and no spare gear, ammunition or potions")
	_click(INVENTORY.SORT.get_center())
	_expect(_starter_bag(), "Sorting creates no unearned items")
	var state: Dictionary = _yard.snapshot()
	var origin := _guard.position
	_key(KEY_SHIFT)
	_key(KEY_SPACE)
	_key(KEY_Q)
	_key(KEY_G)
	_expect(_pack.active_preset == 0 and _starter_bag(), "Q and G leave the open inventory's weapon set alone")
	_key(KEY_E)
	_expect(_pack.active_preset == 1 and _guard.held_item(&"near").is_empty()
		and _starter_bag() and _pack.owned_count(&"dagger") == 1,
		"Set II starts empty and the starter dagger stays in set I")
	_click(INVENTORY.PRESETS[0].get_center())
	_expect(_pack.active_preset == 0 and _starter_bag(), "Picking set I restores the actual starter dagger")
	_key(KEY_I)
	_key(KEY_F)
	_click(Vector2(554, 619))
	_yard.tick(.4, Vector2.RIGHT, true)
	var frozen: Dictionary = _yard.snapshot()
	_expect(_guard.position == origin and frozen.state == state.state and frozen.attack_id == state.attack_id
		and frozen.buffered_inputs == 0 and not frozen.equipment_open and frozen.room == state.room,
		"Movement, combat, passage and Workshop input stay out of the paused room")
	_key(KEY_TAB)
	_expect(not paused and not _inventory.visible and _yard.get_node(^"Overlay/Controls").visible,
		"Tab closes the inventory and restores controls")
	_expect(_yard.request_attack(), "The normal attack route works again after closing")
	_yard.tick(.12, Vector2.ZERO, false)
	var attack: Dictionary = _yard.snapshot()
	_key(KEY_TAB)
	var near_before := _guard.held_item(&"near")
	_drag(_slot_center(&"near"), _slot_center(&"helmet"))
	_yard.tick(.35, Vector2.RIGHT, true)
	var during: Dictionary = _yard.snapshot()
	_expect(paused and _inventory.visible and _guard.held_item(&"near") == near_before
		and during.attack_id == attack.attack_id and is_equal_approx(during.time, attack.time),
		"A rejected drop leaves the frozen swing intact")
	_click(_slot_center(&"near"), MOUSE_BUTTON_RIGHT)
	_expect(_guard.held_item(&"near").is_empty() and not _yard.snapshot().attacking,
		"Removing the blade during a swing ends the attack inside the inventory")
	_click(_item_point(_item(&"weapon", near_before)), MOUSE_BUTTON_RIGHT)
	_key(KEY_ESCAPE)
	_yard.tick(1.0, Vector2.ZERO, false)
	_expect(not paused and not _inventory.visible and not _yard.snapshot().attacking,
		"Re-equipping never resumes a cancelled swing")


func _check_active_swaps() -> void:
	var motion = _yard.motion
	var active_sword: int = _pack.worn.near
	_expect(_yard.request_attack(), "Start a swing before switching hands")
	_yard.tick(.08, Vector2.ZERO, false)
	_key(KEY_TAB)
	_drag(_slot_center(&"near"), _slot_center(&"far"))
	_expect(not _yard.snapshot().attacking and _guard.held_item(&"far") == &"falchion"
		and _pack.worn.far == active_sword, "Swapping hands cancels a live attack and keeps the same blade")
	_key(KEY_TAB)
	_yard.set_loadout(&"near")
	_expect(not _yard.request_attack(), "Re-equipping the same blade cannot skip its original cooldown")
	_yard.tick(.6, Vector2.ZERO, false)
	_expect(_yard.request_jump(Vector2.RIGHT, true), "Jump before swapping weapons")
	_yard.tick(.20, Vector2.RIGHT, true)
	_expect(_yard.request_attack(), "Start an aerial swing")
	var airborne: Dictionary = motion.snapshot()
	_key(KEY_E)
	var changed: Dictionary = motion.snapshot()
	_expect(airborne.airborne_attack and airborne.visual_height > 0.0 and not changed.attacking
		and changed.jump_count == 1 and changed.visual_height == airborne.visual_height
		and changed.vertical_speed == airborne.vertical_speed and _guard.two_handed_item() == &"shotgun",
		"E switches to a two-handed gun without changing jump height, speed or jump count")
	_yard.tick(.04, Vector2.RIGHT, true)
	_expect(_yard.request_jump() and motion.snapshot().jump_count == 2, "Can still use the second jump")
	_yard.tick(.1, Vector2.ZERO, false)
	_key(KEY_E)
	_expect(not _yard.request_jump() and motion.snapshot().jump_count == 2, "A second swap cannot grant a third jump")
	_yard.tick(1.0, Vector2.ZERO, false)
	_expect(not motion.is_jumping(), "Land naturally with the new gear")
	_key(KEY_E)
	_expect(motion.consume_round(&"near") and motion.request_reload(), "Start reloading with one shell missing")
	var before: Dictionary = motion.ammo(&"near")
	_yard.tick(.26, Vector2.ZERO, false)
	_key(KEY_TAB)
	_click(_item_point(_item(&"weapon", &"falchion")), MOUSE_BUTTON_RIGHT)
	_expect(not motion.is_reloading() and _guard.held_item(&"near") == &"falchion", "Tab equip interrupts a reload")
	_key(KEY_TAB)
	_yard.tick(1.5, Vector2.ZERO, false)
	_yard.set_loadout(&"shotgun")
	_expect(motion.ammo(&"near") == before, "Interrupted reload leaves the magazine and reserve unchanged")
	_yard.set_loadout(&"falchion_emerald_staff")
	var mana: int = _yard.mana
	_expect(_yard.request_spell(), "Start raising the staff")
	_yard.tick(.04, Vector2.ZERO, false)
	_key(KEY_TAB)
	_expect(not motion.cast_hand().is_empty(), "Opening the bag alone preserves the cast")
	_click(_slot_center(&"far"), MOUSE_BUTTON_RIGHT)
	_expect(motion.cast_hand().is_empty(), "Changing off-hand gear immediately stops the cast")
	_key(KEY_TAB)
	_yard.tick(.9, Vector2.ZERO, false)
	_expect(_yard.mana == mana, "An interrupted wind-up releases no spell")
	_key(KEY_E)
	_yard.set_loadout(&"dagger")
	_key(KEY_E)
	_expect(motion.request_dash(Vector2.RIGHT), "Dash before changing weapons")
	_yard.tick(.04, Vector2.RIGHT, true)
	_key(KEY_E)
	_expect(not motion.is_dashing() and not motion.request_dash(Vector2.RIGHT),
		"Switching ends the dash without resetting its cooldown")
	_yard.tick(.8, Vector2.ZERO, false)
	var impacts := []
	var record := func() -> void: impacts.append(true)
	motion.finisher_impact.connect(record)
	_expect(motion.request_finisher(1, .45), "Start a finisher with a pending lethal contact")
	_key(KEY_E)
	_yard.tick(.6, Vector2.ZERO, false)
	_expect(impacts.size() == 1 and not motion.execution_invulnerable,
		"Switching during a finisher settles its lethal contact once and ends invulnerability")
	motion.finisher_impact.disconnect(record)
	_yard.apply_training_hit(&"player")
	var hurt: Dictionary = motion.snapshot()
	_key(KEY_E)
	_expect(_guard.held_item(&"near") == &"dagger" and not hurt.reaction.is_empty()
		and motion.snapshot().reaction == hurt.reaction and not _yard.request_attack(),
		"Gear changes during hitstun cannot cancel incoming damage or recovery")
	_yard._new_run()
	_yard.set_loadout(&"near")


func _check_shields() -> void:
	_key(KEY_TAB)
	_expect(_guard.held_item(&"far").is_empty() and _starter_bag(), "Reopening the bag grants no staff or shields")
	_key(KEY_TAB)
	_key(KEY_1)
	_click(Vector2(905,430), MOUSE_BUTTON_WHEEL_DOWN)
	_expect(_yard.snapshot().loadout == &"dagger" and _starter_bag(), "Cycling cannot grant a sword or shield")
	_pack.collect(&"falchion")
	_key(KEY_E)
	_key(KEY_TAB)
	_click(_item_point(_item(&"weapon", &"falchion")), MOUSE_BUTTON_RIGHT)
	_key(KEY_TAB)
	_expect(_guard.held_item(&"near") == &"falchion" and not _pack.sell(_item(&"weapon", &"dagger").index),
		"Equipping a sword in set II keeps the starting dagger in set I off the market")
	_key(KEY_TAB)
	for id: StringName in SHIELDS:
		var item := _item(&"weapon", id)
		_expect(item.stock == 0 and not _pack.owns_weapons(id, &"falchion"), "Acquire %s before use" % id)
		_pack.collect(id)
		var before := _guard.held_item(&"near")
		_drag(_item_point(item), _slot_center(&"far"))
		_expect(not _guard.equip_hand(&"far", id) and not _pack.can_equip(item.index, &"far")
			and not _pack.owns_weapons(&"falchion", id) and _guard.held_item(&"far").is_empty()
			and _guard.held_item(&"near") == before, "%s rejects off-hand drops and loadouts" % id)
		_click(_item_point(item), MOUSE_BUTTON_RIGHT)
		_drag(_slot_center(&"near"), _slot_center(&"far"))
		var face := _guard.get_part(&"near_item")
		_expect(_guard.held_item(&"near") == id and _guard.held_item(&"far").is_empty()
			and not _pack.swap_hands() and item.available == 0 and _valid_grid(),
			"%s cannot swap into the off hand" % id)
		_expect(face.visible and face.texture == item.icon and face.get_index() > _guard.get_part(&"near_hand").get_index()
			and not _guard.get_part(&"near_fingers").visible and not _guard.get_part(&"near_thumb").visible
			and face.global_position.distance_to(_guard.get_grip_point(&"near").global_position) < 0.01
			and _guard.weapon_segment(&"near").is_empty() and not _yard.motion.attack_available(&"horizontal", &"near"),
			"%s covers the fist, follows its grip and has no damaging edge" % id)
	_drag(_item_point(_item(&"weapon", &"falchion")), _slot_center(&"far"))
	_key(KEY_TAB)
	_expect(_guard.held_item(&"far") == &"falchion" and _yard.request_selected_attack()
		and _yard.motion.snapshot().attack_side == &"far", "Default attack uses the sword beside the shield")
	_yard.tick(1.0, Vector2.ZERO, false)
	_key(KEY_E)
	_expect(_guard.held_item(&"near") == &"dagger" and _copies(&"falchion", true) == 0
		and _copies(SHIELDS[-1], true) == 0 and not _pack.owns_weapons(SHIELDS[-1], &"falchion")
		and _valid_grid(), "Both weapons in set II stay reserved when set I is active")


func _check_weapon_presets() -> void:
	var pointer := Vector2(905, 430)
	var first := _item(&"weapon", &"falchion")
	_pack.collect(&"falchion")
	var second: Dictionary = _pack.items.back()
	_key(KEY_TAB)
	_click(_item_point(second), MOUSE_BUTTON_RIGHT)
	_key(KEY_TAB)
	_expect(_pack.worn.near == second.index and _copies(&"falchion", true) == 0
		and _copies(&"dagger", true) == 1, "An identical second sword replaces only the starter dagger")
	_pack.collect(&"shotgun")
	for code: Key in [KEY_0, KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_X, KEY_G]:
		_key(code)
		_expect(_yard.snapshot().loadout == &"near", "Key %d cannot change weapons" % code)
	for button in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_UP]:
		_click(pointer, button)
		_expect(_yard.snapshot().loadout == &"near" and _yard.snapshot().buffered_inputs == 0,
			"The wheel leaves the active weapons intact")
	_key(KEY_E)
	_expect(_guard.held_item(&"near") == SHIELDS[-1] and _guard.held_item(&"far") == &"falchion"
		and _pack.worn.far == first.index and _pack.owned_count(&"falchion") == 2 and _valid_grid(),
		"Sets I and II keep distinct swords in different hands without duplication")
	_key(KEY_TAB)
	_click(_item_point(_item(&"weapon", &"shotgun")), MOUSE_BUTTON_RIGHT)
	_key(KEY_TAB)
	_expect(_guard.two_handed_item() == &"shotgun" and first.available == 1 and second.available == 0
		and _copies(SHIELDS[-1], true) == 1 and _valid_grid(),
		"Replacing set II with a two-handed gun releases its exact sword and shield")
	_key(KEY_E)
	_expect(_yard.snapshot().loadout == &"near" and _pack.worn.near == second.index
		and _copies(&"shotgun", true) == 0, "Set I survives changes to set II and the shotgun stays reserved")


func _check_armor_slots() -> void:
	_key(KEY_TAB)
	var cap := _item(&"helmet", &"leather_cap")
	var body := _item(&"armor", &"plate")
	var legs := _item(&"legs", &"chainmail")
	var base_body := _item(&"armor", &"ember_guard")
	var base_legs := _item(&"legs", &"ember_guard")
	_expect(_guard.armor_rating() == 39 and _pack.worn.helmet == cap.index and _pack.worn.armor == body.index
		and _pack.worn.legs == legs.index and _valid_grid(), "The first upgrades fit automatically in all three slots")
	for slot in [&"helmet", &"armor", &"legs"]:
		_click(_slot_center(slot), MOUSE_BUTTON_RIGHT)
	_expect(not _pack.remove(&"armor") and not _pack.remove(&"legs"), "Built-in garments stay on the paper doll")
	_click(_item_point(legs), MOUSE_BUTTON_RIGHT)
	_click(_item_point(body), MOUSE_BUTTON_RIGHT)
	_drag(_item_point(cap), _slot_center(&"helmet"))
	_expect(_guard.helmet_id() == &"leather_cap" and _guard.armor_id() == &"plate"
		and _guard.equipped_leg_set() == &"chainmail" and _pack.worn[&"helmet"] == cap.index
		and _pack.worn[&"armor"] == body.index and _pack.worn[&"legs"] == legs.index,
		"Head, body and leg gear equip independently through grid and paper-doll input")
	_expect(cap.available == 0 and body.available == 0 and legs.available == 0 and _valid_grid(),
		"Single-copy worn pieces leave their backpack cells available")
	_click(INVENTORY.SORT.get_center())
	_expect(base_body.stock == 0 and base_legs.stock == 0 and not _pack.sell(base_body.index)
		and not _pack.sell(base_legs.index) and not _inventory._touch_items().has(base_body)
		and not _inventory._touch_items().has(base_legs) and _valid_grid(),
		"Replacing body and legs leaves no basic garments in the desktop or touch backpack")
	_click(_slot_center(&"helmet"), MOUSE_BUTTON_RIGHT)
	_click(_slot_center(&"armor"), MOUSE_BUTTON_RIGHT)
	_expect(_guard.helmet_id().is_empty() and _guard.armor_id() == &"ember_guard"
		and _guard.equipped_leg_set() == &"chainmail" and cap.available == 1 and body.available == 1
		and _pack.worn.armor == base_body.index and base_body.available == 0 and base_legs.stock == 0,
		"Removing the cap and plate returns them to stock and restores base body clothing")
	_click(_slot_center(&"legs"), MOUSE_BUTTON_RIGHT)
	_expect(_guard.equipped_leg_set() == &"ember_guard" and legs.available == 1 and _valid_grid()
		and _pack.worn.legs == base_legs.index and base_legs.available == 0,
		"Removing legwear restores the base trousers and boots independently")
	_click(INVENTORY.EXIT.get_center())
	_expect(not paused and not _inventory.visible, "The inventory close button unpauses the room")


func _check_amulet_slot() -> void:
	_pack.collect(PACK.MANA_AMULET, &"amulet")
	var amulet := _pack.entry(PACK.MANA_AMULET)
	_key(KEY_TAB)
	_expect(amulet.available == 1 and _pack.can_equip(amulet.index, &"amulet")
		and not _pack.can_equip(amulet.index, &"helmet") and not _pack.can_equip(amulet.index, &"far"),
		"Only the accessory slot accepts a Mana Amulet")
	_drag(_item_point(amulet), _slot_center(&"amulet"))
	_expect(_guard.amulet_id() == PACK.MANA_AMULET and _pack.worn.get(&"amulet") == amulet.index
		and amulet.available == 0 and not _pack.sell(amulet.index) and _valid_grid(),
		"An equipped amulet has its own protected slot")
	_click(_slot_center(&"amulet"), MOUSE_BUTTON_RIGHT)
	_expect(_guard.amulet_id().is_empty() and amulet.available == 1 and _valid_grid(),
		"Removing the amulet puts it back in the backpack")
	_double_click(_item_point(amulet))
	_expect(_guard.amulet_id() == PACK.MANA_AMULET, "Double-click equips the amulet")
	_double_click(_slot_center(&"amulet"))
	_expect(_guard.amulet_id().is_empty() and _pack.sell(amulet.index), "Unequipped amulets can be sold")
	_key(KEY_TAB)


func _check_armor_upgrades() -> void:
	var hands := [_guard.held_item(&"near"), _guard.held_item(&"far")]
	_pack.collect(&"chainmail", &"armor")
	_pack.collect(&"plate", &"armor")
	_pack.collect(&"plate", &"armor")
	_pack.collect(&"leather", &"armor")
	_expect(_guard.armor_id() == &"plate" and _guard.equipped_leg_set() == &"ember_guard"
		and _guard.helmet_id().is_empty() and _item(&"armor", &"chainmail").available == 1
		and _item(&"armor", &"plate").available == 2 and _item(&"armor", &"leather").available == 1,
		"Higher protection replaces only its own slot, returning the old item and keeping all duplicate and worse drops")
	_pack.collect(&"leather", &"legs")
	_pack.collect(&"chainmail", &"legs")
	_pack.collect(&"plate_helmet", &"helmet")
	_pack.collect(&"leather_cap", &"helmet")
	_expect(_guard.armor_rating() == 46 and _item(&"legs", &"leather").available == 1
		and _guard.equipped_leg_set() == &"chainmail" and _guard.helmet_id() == &"plate_helmet"
		and [_guard.held_item(&"near"), _guard.held_item(&"far")] == hands and _valid_grid(),
		"Legwear and helmets compare per slot without changing hands or other armor")


func _check_hands() -> void:
	_key(KEY_TAB)
	for id in EmberGuard.STAFFS:
		var staff := _item(&"weapon", id)
		_drag(_item_point(staff), _slot_center(&"near"))
		_expect(_guard.held_item(&"near") == &"falchion" and staff.available == 1,
			"Dropping a staff on the main hand leaves the equipped sword in place")
		_click(_item_point(staff), MOUSE_BUTTON_RIGHT)
		_drag(_slot_center(&"far"), _slot_center(&"near"))
		_expect(_guard.held_item(&"near") == &"falchion" and _guard.held_item(&"far") == id
			and staff.available == 0, "A quick equip uses the off hand and a drag cannot swap the staff")
		_click(_slot_center(&"far"), MOUSE_BUTTON_RIGHT)
		_expect(_guard.held_item(&"far").is_empty() and staff.available == 1 and _valid_grid(),
			"Stowing a staff restores its own backpack cell")
	var dagger := _item(&"weapon", &"dagger")
	var greatsword := _item(&"weapon", &"greatsword")
	var spare := _pack.items.filter(func(i): return i.id == &"dagger" and i.index != dagger.index)[0] as Dictionary
	var sword := _item(&"weapon", &"falchion")
	_double_click(_item_point(dagger))
	_expect(_guard.held_item(&"near") == &"falchion" and _guard.held_item(&"far") == &"dagger"
		and _pack.worn.far == dagger.index and _valid_grid(), "Double-click fills the free off hand and keeps the sword")
	_double_click(_slot_center(&"near"))
	_double_click(_item_point(sword))
	_expect(_guard.held_item(&"near") == &"falchion" and _guard.held_item(&"far") == &"dagger"
		and _pack.worn.near == sword.index and _valid_grid(), "Double-click fills the free main hand and keeps the dagger")
	_double_click(_slot_center(&"far"))
	_click(_item_point(dagger), MOUSE_BUTTON_RIGHT)
	_drag(_item_point(spare), _slot_center(&"far"))
	_expect(_guard.held_item(&"near") == &"dagger" and _guard.held_item(&"far") == &"dagger"
		and dagger.stock == 1 and spare.stock == 1 and dagger.available + spare.available == 0
		and _pack.worn.near != _pack.worn.far,
		"Two copies of a one-handed item can occupy both hands")
	_click(_item_point(greatsword), MOUSE_BUTTON_RIGHT)
	_expect(_guard.two_handed_item() == &"greatsword" and not _pack.worn.has(&"far")
		and greatsword.available == 0 and dagger.available == 1 and spare.available == 1,
		"A two-handed weapon reserves both hands and returns the two daggers")
	_double_click(_item_point(dagger))
	_expect(_guard.held_item(&"near") == &"dagger" and _guard.held_item(&"far").is_empty()
		and greatsword.available == 1, "A two-handed grip has no free off hand")
	_double_click(_item_point(greatsword))
	_drag(_item_point(dagger), _slot_center(&"far"))
	_expect(_guard.held_item(&"near").is_empty() and _guard.held_item(&"far") == &"dagger"
		and greatsword.available == 1 and dagger.available == 0 and spare.available == 1,
		"An off-hand drop replaces the two-handed grip and puts the shared weapon back")
	_drag(_slot_center(&"far"), _slot_center(&"near"))
	_expect(_guard.held_item(&"near") == &"dagger" and _guard.held_item(&"far").is_empty(),
		"Dragging between hand slots swaps a one-handed grip")
	_drag(_slot_center(&"near"), _item_point(greatsword))
	_expect(_guard.held_item(&"near") == &"dagger", "A blocked drop keeps the equipped weapon in hand")
	_drag(_slot_center(&"near"), _slot_center(&"far"))
	_click(_slot_center(&"far"), MOUSE_BUTTON_RIGHT)
	_expect(_guard.held_item(&"far").is_empty() and dagger.available == 1 and spare.available == 1 and _valid_grid(),
		"Removing the off-hand item restores its available copy")
	_key(KEY_TAB)


func _check_grid_drag() -> void:
	_key(KEY_TAB)
	_click(INVENTORY.SORT.get_center())
	var stock_layout := _layout()
	var item := {}
	var destination := Vector2i(-1, -1)
	for candidate: Dictionary in _pack.items:
		if candidate.available <= 0 or candidate.size.x < 2:
			continue
		destination = _free_cell(candidate)
		if destination.x >= 0:
			item = candidate
			break
	_expect(not item.is_empty(), "A multi-cell item has a different legal grid destination")
	if item.is_empty():
		_key(KEY_TAB)
		return
	var grab := Vector2i.RIGHT
	_drag(_grid_point(item.cell + grab), _grid_point(destination + grab))
	_expect(item.cell == destination and _valid_grid(),
		"Dragging a multi-cell item from its second cell preserves its grab offset")
	_drag(_grid_point(destination + grab), _grid_point(Vector2i(PACK.GRID.x, 0)))
	_expect(item.cell == destination and _valid_grid(), "A drop beyond the backpack keeps the prior placement")
	# Put the dragged tile's first cell over an occupied tile.
	var occupied := Vector2i(-1, -1)
	for other: Dictionary in _pack.items:
		if (other.index != item.index and other.available > 0 and other.cell.x + item.size.x <= PACK.GRID.x
				and other.cell.y + item.size.y <= PACK.GRID.y):
			occupied = other.cell
			break
	_expect(occupied.x >= 0, "The fixture has a reachable occupied cell")
	if occupied.x >= 0:
		_drag(_grid_point(destination + grab), _grid_point(occupied + grab))
		_expect(item.cell == destination and _valid_grid(), "An overlapping drop keeps the prior placement")
	_key(KEY_TAB)
	_key(KEY_TAB)
	_expect(item.cell == destination and _valid_grid(), "Closing and reopening preserves a custom grid position")
	_click(INVENTORY.SORT.get_center())
	_expect(_layout() == stock_layout and _valid_grid(), "Sort restores the registered layout without overlapping items")
	_key(KEY_TAB)


func _copies(id: StringName, only_spares := false) -> int:
	var count := 0
	for item in _pack.items:
		if item.slot == &"weapon" and item.id == id:
			count += item.available if only_spares else item.stock
	return count


func _check_chest_stock() -> void:
	_yard.reset_training()
	_yard.set_loadout(&"near")
	var plan := PLAN.new(1, 42)
	plan.enemies.clear()
	_yard._stage.plan = plan
	_guard.position = _yard.Contracts.BOARD
	_key(KEY_ENTER)
	_expect(not _yard._in_crypt and not _yard.contracts.visible, "Enter does not open the board")
	_yard._set_room(true)
	var chest: Node2D = _yard._active_chest()
	var reward: StringName = chest.reward()
	var prior_stock := _copies(reward)
	var prior_spares := _copies(reward, true)
	var sword: int = _pack.worn.near
	_guard.position = chest.global_position + Vector2(-66, 4)
	_key(KEY_ENTER)
	_expect(_yard.motion.combat_state() != &"loot" and chest.has_loot(), "Enter does not start a chest interaction")
	_key(KEY_F)
	for frame in 210:
		_yard.tick(STEP, Vector2.ZERO, false)
	_expect(not chest.has_loot() and _guard.held_item(&"near") == &"falchion" and _guard.held_item(&"far").is_empty()
		and _copies(reward) == prior_stock + 1, "An occupied main hand sends the chest reward directly to the backpack")
	_key(KEY_F)
	_yard.tick(.2, Vector2.ZERO, false)
	_key(KEY_TAB)
	_expect(_copies(reward) == prior_stock + 1 and _copies(reward,true) == prior_spares + 1
		and _pack.worn.near == sword and _valid_grid(),
		"Reopening preserves the same equipped sword and grants exactly one spare reward")
	_click(_slot_center(&"near"), MOUSE_BUTTON_RIGHT)
	_expect(_guard.held_item(&"near").is_empty() and _copies(reward,true) == prior_stock + 1,
		"Putting away the original weapon leaves all copies in the backpack")
	_key(KEY_TAB)
	_guard.position = plan.entry
	_key(KEY_F)
	_expect(not _yard._in_crypt and _yard._active_chest() == null, "Returning to the square leaves the chest in the street")
	_key(KEY_F)
	_expect(_yard.contracts.visible, "The board offers to resume the parked street")
	_key(KEY_F)
	var arrival: Dictionary = _yard.snapshot()
	_key(KEY_TAB)
	_yard.tick(.5, Vector2.RIGHT, true)
	var frozen: Dictionary = _yard.snapshot()
	_expect(arrival.room == &"watch_crypt" and paused and _inventory.visible and _valid_grid()
		and frozen.encounter == arrival.encounter and _copies(reward,true) == prior_stock + 1 and not chest.has_loot(),
		"The backpack keeps collected copies across rooms and pauses the live Crypt encounter")
	_key(KEY_TAB)


func _check_supplies() -> void:
	_yard.set_loadout(&"tesla")
	var cells := _item(&"ammo", &"battery")
	var ammo := _yard.motion.ammunition() as PACK.Ammo
	var initial := ammo.reserve(&"battery")
	var props = _yard._props
	var plan: PLAN
	# Use a real seeded barrel drop, including rooms without any rounds.
	var empty := false
	var found := false
	for seed_value in 128:
		plan = PLAN.new(1, seed_value)
		props.reset(true, plan, [&"tesla"])
		props.break_object(0, Vector2.RIGHT)
		var drop: DROP = props._drops[0]
		if not drop.visible:
			empty = true
		elif empty and drop.kind == &"battery":
			found = true
			break
	_expect(found, "Some barrels are empty and others hold batteries")
	if not found:
		return
	var spot: Vector2 = props._drops[0].position
	props.advance_loot(STEP, spot, false)
	props.advance_loot(STEP, spot + Vector2(80, 0))
	_expect(cells.available == initial, "A distant or airborne guard cannot take a supply")
	props.advance_loot(STEP, spot)
	props.advance_loot(STEP, spot)
	var total: int = initial + DROP.TYPES.battery.count
	_expect(cells.available == total and _yard.motion.ammo(&"near").reserve == total and _valid_grid(),
		"Running over the battery pickup adds one stack to the same reserve used by the gun")
	props.reset(false, plan, [])
	props.reset(true, plan, [&"tesla"])
	props.break_object(0, Vector2.LEFT)
	props.advance_loot(STEP, spot)
	_expect(not props._drops[0].visible and cells.available == total, "Returning from the Yard cannot duplicate a collected barrel drop")
	_key(KEY_TAB)
	var cell := _free_cell(cells)
	_drag(_item_point(cells), _grid_point(cell))
	_click(_item_point(cells), MOUSE_BUTTON_RIGHT)
	_expect(cells.cell == cell and not _pack.can_equip(cells.index, &"near") and _guard.held_item(&"near") == &"tesla",
		"An ammo stack is movable and cannot be equipped")
	_key(KEY_TAB)
	_yard.motion.consume_round(&"near")
	_yard.motion.consume_round(&"near")
	_expect(_yard.motion.request_reload(), "Tesla accepts a reload using bag cells")
	_yard.motion.advance(1.2, -1, true)
	_expect(cells.available == total - 2 and cells.cell == cell and _yard.motion.ammo(&"near").loaded == 10,
		"Reload consumes exactly the missing cells and preserves the custom stack position")
	_yard.set_loadout(&"pistol")
	_yard.motion.consume_round(&"near")
	_yard.set_loadout(&"far_pistol")
	_expect(_yard.motion.ammo(&"far").loaded == 5, "Moving one pistol between hands cannot refill its magazine")
	_yard.set_loadout(&"dual_pistols")
	_expect(_yard.motion.ammo(&"near").loaded == 6 and _yard.motion.ammo(&"far").loaded == 5,
		"A second pistol has its own loaded magazine")
	var copies := [_pack.worn.near, _pack.worn.far]
	var armor := _guard.armor_rating()
	_key(KEY_E)
	_pack.arrange()
	_key(KEY_E)
	_expect(_pack.worn.near == copies[0] and _pack.worn.far == copies[1] and _guard.armor_rating() == armor
		and _yard.motion.ammo(&"near").loaded == 6 and _yard.motion.ammo(&"far").loaded == 5,
		"Switching and sorting keeps both pistol copies, individual magazines and armor")
	_yard.set_loadout(&"far_pistol")
	_expect(_yard.motion.ammo(&"far").loaded == 5, "Stowing the other gun keeps the off-hand magazine")
	_key(KEY_E)
	_key(KEY_TAB)
	_click(_item_point(_pack.items[copies[0]]), MOUSE_BUTTON_RIGHT)
	_key(KEY_TAB)
	_expect(_pack.worn.near == copies[0] and _yard.motion.ammo(&"near").loaded == 6
		and _yard.motion.consume_round(&"near") and _yard.motion.consume_round(&"near"),
		"Set II loads the exact loose pistol with its full magazine")
	_key(KEY_E)
	_expect(_pack.worn.far == copies[1] and _yard.motion.ammo(&"far").loaded == 5
		and _copies(&"pistol", true) == 0, "The matching pistol in set I keeps its own rounds")
	_key(KEY_E)
	_expect(_yard.motion.ammo(&"near").loaded == 4 and _valid_grid(), "Set II retains its four rounds")
	_key(KEY_E)
	var light := _item(&"ammo", &"light")
	var prior: int = light.available
	_yard.set_loadout(&"smg")
	_yard.set_loadout(&"pistol")
	_expect(light.available == prior and prior == _yard.motion.ammo(&"near").reserve,
		"Changing light weapons never grants another reserve")
	_expect(_valid_grid(), "All stacks and equipment still fit the grid")


func _check_preset_reset() -> void:
	_yard._new_run()
	_inventory.touch_mode = true
	_key(KEY_TAB)
	_inventory._touch(INVENTORY.TOUCH_PRESETS[1].get_center())
	_expect(_pack.active_preset == 1 and _guard.held_item(&"near").is_empty() and _guard.held_item(&"far").is_empty()
		and _pack.owned_count(&"pistol") == 0, "Touch selects a fresh set II with no gear from the old run")
	_inventory._touch(INVENTORY.TOUCH_PRESETS[0].get_center())
	_expect(_pack.active_preset == 0 and _starter_bag() and _guard.held_item(&"near") == &"dagger",
		"Touch restores the new run's only dagger")
	_key(KEY_TAB)
	_key(KEY_E)
	_yard.set_autoplay(true)
	_yard._autoplay._prepare_weapon()
	_expect(_pack.active_preset == 0 and _starter_bag() and _guard.held_item(&"near") == &"dagger",
		"Autoplay can draw a reserved dagger without returning it to the bag")
	_yard.set_autoplay(false)


func _check_outfit_loot() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 890
	var allowed := []
	for advanced: bool in [false, true]:
		_pack.advanced_gear = advanced
		var unlocked := [&"forge"] if advanced else [&"hauberk", &"scale", &"blacksteel"]
		for family in unlocked:
			for slot in PACK.OUTFIT:
				var id: StringName = EmberGuard.HELMET_EQUIPMENT.for_armor(family) if slot == &"helmet" else family
				allowed.append(_item(slot, id).index)
		# Exhaust missing pieces, then check repeat drops while the other families are still missing.
		var missing := unlocked.size() * PACK.OUTFIT.size()
		for i in missing + 24:
			var piece := _pack.roll_armor(rng)
			_expect(piece.index in allowed and (i >= missing or piece.stock == 0),
				"%s receives only unlocked chest gear, prioritizing missing pieces · %s" % [_guard.body_type(), piece.label])
			var before := _guard.outfit_rating()
			_pack.collect(piece.id, piece.slot)
			_expect(_guard.outfit_rating() >= before, "Auto-equipping %s never loses protection" % piece.label)
		_expect(_guard.armor_rating() == (50 if advanced else 47) and _valid_grid(),
			"Chests equip Blacksteel before the portal and Forge afterwards")


func _check_smith_inventory() -> void:
	_yard._new_run()
	_inventory.touch_mode = false
	_key(KEY_TAB)
	await process_frame
	var buttons := _inventory._bodies.buttons
	_expect(_guard.body_type() == &"smith" and buttons.smith.button_pressed, "A new run restores Smith in the inventory")
	_click(buttons.ember_guard.get_global_rect().get_center())
	_key(KEY_TAB)
	var legacy := [_item(&"helmet", &"leather_cap"), _item(&"armor", &"plate"), _item(&"legs", &"chainmail")]
	for piece: Dictionary in legacy:
		_pack.collect(piece.id, piece.slot)
		_expect(_pack.worn.get(piece.slot) == piece.index, "Ember Guard starts with %s equipped" % piece.label)
	_key(KEY_TAB)
	await process_frame
	_click(buttons.smith.get_global_rect().get_center())
	_expect(_guard.body_type() == &"smith" and _guard.armor_rating() == 0 and _guard.helmet_id().is_empty()
		and _guard.held_item(&"near") == &"dagger" and _valid_grid(), "Tab restores Smith's clothes and keeps the dagger")
	for piece: Dictionary in legacy:
		_expect(piece.stock == 1 and piece.available == 1 and not _pack.can_equip(piece.index, piece.slot),
			"Switching to Smith returns %s to the bag" % piece.label)
		_double_click(_item_point(piece))
		_pack.collect(piece.id, piece.slot)
		_expect(piece.stock == 2 and piece.available == 2 and _guard.armor_rating() == 0 and _valid_grid(),
			"Neither double-click nor picking up another %s equips it on Smith" % piece.label)
	_click(buttons.ember_guard.get_global_rect().get_center())
	for piece: Dictionary in legacy:
		_double_click(_item_point(piece))
		_expect(_pack.worn.get(piece.slot) == piece.index and piece.available == 1 and piece.stock == 2,
			"Ember Guard can wear the stored %s again" % piece.label)
	_click(buttons.smith.get_global_rect().get_center())
	_key(KEY_TAB)

	_check_outfit_loot()


func _item(kind: StringName, id: StringName) -> Dictionary:
	for item: Dictionary in _pack.items:
		if item.slot == kind and item.id == id:
			return item
	return {}


func _item_point(item: Dictionary) -> Vector2:
	return _grid_point(item.cell)


func _grid_point(cell: Vector2i) -> Vector2:
	return INVENTORY.GRID_ORIGIN + (Vector2(cell) + Vector2.ONE * .5) * INVENTORY.CELL


func _slot_center(slot: StringName) -> Vector2:
	return INVENTORY.SLOTS[slot].get_center()


func _layout() -> Array[Vector2i]:
	var positions: Array[Vector2i] = []
	for item: Dictionary in _pack.items:
		positions.append(item.cell)
	return positions


func _valid_grid() -> bool:
	var used: Array[Rect2i] = []
	var bounds := Rect2i(Vector2i.ZERO, PACK.GRID)
	for item: Dictionary in _pack.items:
		var reserved := _pack.worn.values().count(item.index) + _pack._spare_hands.values().count(item.index)
		if item.available < 0 or item.available != item.stock - reserved:
			return false
		if item.available == 0:
			continue
		var area := Rect2i(item.cell, item.size)
		bounds.position.y = (item.cell.y / PACK.GRID.y) * PACK.GRID.y
		if not bounds.encloses(area):
			return false
		for occupied: Rect2i in used:
			if area.intersects(occupied):
				return false
		used.append(area)
	return true


func _free_cell(item: Dictionary) -> Vector2i:
	for y in PACK.GRID.y - item.size.y + 1:
		for x in PACK.GRID.x - item.size.x + 1:
			var cell := Vector2i(x, y)
			if cell == item.cell:
				continue
			var destination := Rect2i(cell, item.size)
			var clear := true
			for other: Dictionary in _pack.items:
				if (other.index != item.index and other.available > 0
						and destination.intersects(Rect2i(other.cell, other.size))):
					clear = false
					break
			if clear:
				return cell
	return Vector2i(-1, -1)


func _key(code: Key) -> void:
	var pressed := InputEventKey.new()
	pressed.physical_keycode = code
	pressed.keycode = code
	pressed.pressed = true
	root.push_input(pressed, true)
	var released := pressed.duplicate() as InputEventKey
	released.pressed = false
	root.push_input(released, true)


func _click(at: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	_pointer(at)
	_mouse(at, button, true)
	_mouse(at, button, false)


func _double_click(at: Vector2) -> void:
	_click(at)
	_mouse(at, MOUSE_BUTTON_LEFT, true, true)
	_mouse(at, MOUSE_BUTTON_LEFT, false)


func _drag(from: Vector2, to: Vector2) -> void:
	_pointer(from)
	_mouse(from, MOUSE_BUTTON_LEFT, true)
	_pointer(to, MOUSE_BUTTON_MASK_LEFT)
	_mouse(to, MOUSE_BUTTON_LEFT, false)


func _pointer(at: Vector2, buttons: int = 0) -> void:
	var point := _inventory.get_global_transform_with_canvas() * at
	var event := InputEventMouseMotion.new()
	event.position = point
	event.global_position = point
	event.button_mask = buttons
	root.push_input(event, true)


func _mouse(at: Vector2, button: MouseButton, pressed: bool, double_click := false) -> void:
	var point := _inventory.get_global_transform_with_canvas() * at
	var event := InputEventMouseButton.new()
	event.position = point
	event.global_position = point
	event.button_index = button
	event.pressed = pressed
	event.double_click = double_click
	root.push_input(event, true)


func _expect(value: bool, title: String) -> void:
	_checks += 1
	if value:
		print("PASS ", title)
	else:
		_failures += 1
		push_error(title)
