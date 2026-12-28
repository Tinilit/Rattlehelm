extends SceneTree
## Exercise the actual cast event, painted ruby, mana clock and demon reactions.

const MAIN := preload("res://game/Main.tscn")
const CAST := preload("res://actors/ember_guard/guard_cast.gd")
const STAFF := &"ruby_staff"
var _thunder: Array[Vector2] = []
var _failed := 0
var _yard


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failed += 1
		push_error(message)


func _button(off_hand: bool, down: bool, gamepad := false, target := Vector2.INF) -> void:
	if gamepad:
		var pad := InputEventJoypadButton.new()
		pad.button_index = JOY_BUTTON_X if off_hand else JOY_BUTTON_A
		pad.pressed = down
		root.push_input(pad, true)
	else:
		var mouse := InputEventMouseButton.new()
		mouse.button_index = MOUSE_BUTTON_RIGHT if off_hand else MOUSE_BUTTON_LEFT
		if not target.is_finite():
			target = _yard.practice_target.contact_center() if _yard._training_target == &"straw" \
				else _yard.opponent.position - Vector2(0, 105)
		mouse.position = _yard.get_canvas_transform() * target
		mouse.pressed = down
		root.push_input(mouse, true)


func _run() -> void:
	_yard = MAIN.instantiate()
	root.add_child(_yard)
	_yard.set_physics_process(false)
	_yard.set_combat_effects(false)
	_yard.sound_event.connect(func(id: StringName, point: Vector2) -> void:
		if id == &"staff_thunder":
			_thunder.append(point))
	var pack = _yard.inventory.pack
	_check(_yard.guard.held_item(&"near") == &"falchion" and _yard.guard.held_item(&"far").is_empty()
		and not pack.owns_weapons(&"", STAFF) and not _yard._mana_meter.visible and _yard.mana == 90
		and _yard.snapshot().selected_spell.is_empty() and not _yard.request_spell(), "No staff or spell at spawn")
	pack.add_resource(&"ingot", 2)
	pack.add_resource(&"ruby", 1)
	_check(pack.craft(STAFF) and pack.owns_weapons(&"falchion", STAFF)
		and not _yard.lightning_available(), "Crafting the staff alone does not unlock lightning")
	var index: int = pack.recipe_product(STAFF).index
	_check(not pack.can_equip(index, &"near") and not pack.equip(index, &"near")
		and not _yard.guard.equip_hand(&"near", STAFF) and not pack.owns_weapons(STAFF, &""),
		"Neither inventory nor direct equipment accepts the staff in the main hand")
	_check(pack.equip(index, &"far") and not pack.swap_hands(), "Only the off hand holds a crafted staff")
	_yard.inventory.equipment_changed.emit(&"far", STAFF)
	_check(_yard.guard.held_item(&"near") == &"falchion" and _yard.guard.held_item(&"far") == STAFF
		and _yard._mana_meter.visible and _yard.snapshot().selected_spell == &"lightning",
		"Equipping the staff unlocks its bolt without displacing the sword")
	var press := InputEventKey.new()
	press.physical_keycode = KEY_E
	press.pressed = true
	root.push_input(press, true)
	press.pressed = false
	root.push_input(press, true)
	_check(_yard.motion.cast_hand().is_empty() and _yard._inputs.is_empty() and "RMB Chain Lightning" in _yard._actions.text,
		"E is inactive while carrying a staff and the HUD shows RMB")
	_button(true, true)
	_button(true, false)
	_yard.tick(CAST.RELEASE, Vector2.ZERO, false)
	_check(_yard.practice_target.hits == 1 and _yard.mana == 60 and not _yard.knows_lightning
		and _yard._magic._beams.size() == 1 and _yard._magic._beams[0].chained,
		"A quick right click hits the practice target with the crafted staff before learning the palm spell")
	_yard.tick(2.0, Vector2.ZERO, false)
	_check(_yard.set_loadout(&"near") and not _yard.request_spell() and not _yard._mana_meter.visible,
		"Stowing the staff leaves the unlearned palm spell locked")
	_check(_yard.set_loadout(&"falchion_staff") and _yard.lightning_available() and _yard._mana_meter.visible,
		"Re-equipping the pair restores staff casting")
	_yard.learn_lightning()
	_low_mana()
	for facing: int in [-1, 1]:
		_cast(facing)
	_practice()
	_shield()
	_chain()
	_yard.free()
	print("Ruby Staff failures: %d" % _failed)
	quit(int(_failed != 0))


func _low_mana() -> void:
	_yard.mana = 29
	_button(true, true)
	_button(true, false)
	_check(_yard.knows_lightning and _yard._inputs.is_empty() and _yard.motion.cast_hand().is_empty()
		and not _yard.request_spell() and _yard.mana == 29, "A learned spell never bypasses a staff's 30 mana cost")
	_check(_yard.set_loadout(&"near"), "Free the palm")
	_yard.set_training_target(&"opponent")
	_yard.opponent.position = _yard.guard.position + Vector2(210, 0)
	_yard.motion.aim_at(_yard.opponent.position - Vector2(0, 105))
	_yard._cast(&"lightning", true)
	_yard.tick(CAST.RELEASE, Vector2.ZERO, false)
	_check(_yard.motion.channel_active() and _yard.mana == 23 and _yard.snapshot().opponent_health == 84,
		"The ordinary palm channel still costs six and deals 16 on release")
	_yard.tick(_yard.ARC_INTERVAL, Vector2.ZERO, false)
	_check(_yard.mana == 17 and _yard.motion.channel_active() and _yard.snapshot().opponent_health == 76,
		"The next pulse costs six more and deals eight")


func _cast(facing: int) -> void:
	_yard.reset_training()
	_check(_yard.set_loadout(&"falchion_staff"), "Return to the crafted staff and sword")
	_yard.set_training_target(&"opponent")
	var rig: EmberGuard = _yard.guard
	rig.position = Vector2(600, 548)
	_yard.opponent.position = rig.position + Vector2(210 * facing, 0)
	_yard.motion.reset(facing)
	_check(rig.ruby_staff_hand() == &"far" and rig.weapon_segment(&"far").is_empty()
		and not _yard.request_attack(&"horizontal", &"far"), "There is no staff melee attack or damage sweep")
	var grip := rig.get_grip_point(&"far")
	var resting := grip.global_position
	var mana: int = _yard.mana
	var away := rig.position - Vector2(210 * facing, 105)
	_button(true, true, false, away)
	var staff := rig.get_part(&"far_item")
	var ruby := staff.offset + Vector2(988, 120)
	_yard.tick(CAST.RELEASE * 0.5, Vector2.ZERO, false)
	_check(_yard._magic._palm.distance_to(staff.to_global(ruby)) < 0.1 and _yard.mana == mana,
		"The charge tracks the painted ruby without spending before release")
	_yard.tick(CAST.RELEASE * 0.5, Vector2.ZERO, false)
	var beams: Array = _yard._magic._beams
	var tip := staff.to_global(ruby)
	var hands: Dictionary = rig.diagnostics().hands
	_check(_yard.motion.cast_hand() == &"far" and hands.far.pose == &"weapon_grip" and hands.near.pose == &"weapon_grip"
		and staff.visible and grip.global_position.y < resting.y - 30.0,
		"Raise the staff without dropping either weapon (facing %d)" % facing)
	_check(beams.size() == 1 and beams[0].chained and beams[0].start.distance_to(tip) < 0.1
		and beams[0].end.distance_to(_yard.opponent.global_position - Vector2(0, 105)) < 45
		and _yard.snapshot().opponent_health == 0 and not _yard.motion.channel_active(),
		"One bolt from the ruby hits the sparring guard despite aiming the other way")
	_check(_yard._magic._bursts.any(func(b): return b.flash and b.position.distance_to(tip) < 0.1),
		"The release flash shares the painted tip")
	_yard.tick(1.99 - CAST.RELEASE, Vector2.ZERO, false)
	_check(_yard.mana == mana - 30 and not _yard.request_spell(),
		"The bolt pays once and cannot repeat before two seconds")
	_yard.tick(0.01, Vector2.ZERO, false)
	_button(true, false, false, away)
	_check(_yard.mana == mana - 30 and _yard.request_selected_attack(&"far"),
		"The cooldown expires at two seconds without auto-repeating the held button")


func _practice() -> void:
	_yard.reset_training()
	_yard.set_training_target(&"straw")
	_yard.set_loadout(STAFF)
	_yard.guard.position = _yard.practice_target.global_position - Vector2(180, 0)
	_yard.motion.aim_at(_yard.practice_target.contact_center())
	_yard.mana = 30
	_button(false, true)
	_button(false, false)
	_check(_yard.motion.cast_hand().is_empty(), "An empty main hand never fires the staff on left click")
	_button(true, true)
	_button(true, false)
	_yard.tick(CAST.RELEASE, Vector2.ZERO, false)
	_check(_yard.practice_target.hits == 1 and _yard.mana == 0, "The last bolt reaches the low practice target")


func _shield() -> void:
	_yard.reset_training()
	_yard.set_loadout(&"oak_buckler")
	var pack = _yard.inventory.pack
	_check(pack.equip(pack.recipe_product(STAFF).index, &"far") and _yard.guard.has_shield(), "Equip shield and staff")
	_yard.inventory.equipment_changed.emit(&"far", STAFF)
	for pad in [false, true]:
		_yard.reset_training()
		_button(false, true, pad)
		_button(true, true, pad)
		_button(true, false, pad)
		_check(_yard.motion.is_blocking() and _yard.motion.cast_hand().is_empty(),
			"Off-hand release never drops the main-hand shield or bypasses it")
		_button(false, false, pad)
		_button(true, true, pad)
		_button(true, false, pad)
		_yard.tick(CAST.RELEASE, Vector2.ZERO, false)
		var hint := "Hold A Block   X Chain Lightning" if pad else "Hold LMB Block   RMB Chain Lightning"
		_check(hint in _yard._actions.text and not _yard.motion.is_blocking() and _yard.mana == 60,
			"Shield and staff use separate inputs on mouse and gamepad: " + hint)


func _chain() -> void:
	_yard.reset_training()
	_yard.set_loadout(STAFF)
	_yard.guard.position = Vector2(600, 548)
	var arena = _yard._encounter
	arena.critical_chance = 0.0
	arena.demon_types = 1
	arena.setup(_yard.guard, _yard.motion, _yard._floor.world_rect())
	_yard._in_crypt = true
	for side: int in [-1, 1]:
		# Fiends with 162 HP survive a 160 damage bolt to test the knockdown.
		arena.health_multiplier = 3.0
		var origin: Vector2 = _yard.guard.position
		# The hovered enemy is closer in screen pixels, but farther on the
		# projected ground. All jumps exceed the old 300 px reach.
		var positions := PackedVector2Array([
			origin + Vector2(-396 * side, -117), origin + Vector2(1360 * side, 30),
			origin + Vector2(880 * side, -75), origin + Vector2(420 * side, 25)])
		_patrol(positions)
		var cursor: Vector2 = arena.aim_point(0)
		var targets := [arena.aim_point(3), arena.aim_point(2), arena.aim_point(1)]
		_yard.motion.reset(-side)
		_button(true, true, false, cursor)
		_button(true, false, false, cursor)
		_check(_thunder.is_empty(), "The charge never plays thunder before contact")
		# Freeze decisions so no demon moves between the measured contacts.
		_yard.motion.advance_2d(CAST.RELEASE, Vector2.ZERO, false, _yard._floor)
		var beams: Array = _yard._magic._beams
		_check(beams.size() == 3 and _yard.mana == 60, "One payment covers three distant enemies on side %d" % side)
		_check(_thunder.size() == 1 and _thunder[0].is_equal_approx(targets[0]),
			"Thunder sounds once at the first impact on side %d" % side)
		for i in mini(3, beams.size()):
			var demon = arena._enemies[3 - i]
			_check(beams[i].chained and beams[i].end.is_equal_approx(targets[i])
				and (i == 0 or beams[i].start == beams[i - 1].end)
				and demon.health == demon.health_max - 160 and demon.motion.snapshot().state == &"airborne_knockback",
				"Jump %d on side %d deals 160 damage to the next closest distinct enemy" % [i, side])
		var last = arena._enemies[0]
		_check(last.health == last.health_max, "The fourth enemy under the cursor remains untouched")

	_patrol(PackedVector2Array([Vector2(1220, 535), Vector2(140, 515)]))
	_check(_yard.request_spell(), "Cast against two surviving enemies")
	_yard.motion.advance_2d(CAST.RELEASE, Vector2.ZERO, false, _yard._floor)
	_check(_yard._magic._beams.size() == 2 and _thunder.size() == 1 and _yard.mana == 60
		and arena._enemies[0].health == 2 and arena._enemies[1].health == 2,
		"With two targets the chain ends after one jump, even when both survive")

	# A ward absorbs its own hit. The bolt must still jump twice, including
	# past a lethal contact, without trying to target a defeated enemy again.
	arena.health_multiplier = 1.0
	_patrol(PackedVector2Array([Vector2(1320, 472), Vector2(840, 588), Vector2(1900, 534)]), true)
	_check(_yard.request_spell(), "A pointer-free bolt starts in a group with a summoner")
	_yard.motion.advance_2d(CAST.RELEASE, Vector2.ZERO, false, _yard._floor)
	var mage = arena._enemies[1]
	_check(_yard._magic._beams.size() == 3 and _thunder.size() == 1 and _yard.mana == 60
		and mage.health == mage.health_max and mage.mana == mage.mana_max - arena.WARD_COST
		and arena.live_positions().keys() == [1], "A ward and a lethal hit both allow the next jump")

	_patrol(PackedVector2Array())
	_yard.request_spell()
	_yard.motion.advance_2d(CAST.RELEASE, Vector2.ZERO, false, _yard._floor)
	_check(_thunder.is_empty(), "No thunder when the staff misses in an empty room")


func _patrol(positions: PackedVector2Array, summoner := false) -> void:
	var arena = _yard._encounter
	_yard.motion.reset(1)
	_yard.motion.clear_aim()
	_yard.refill_mana()
	_yard._magic.clear()
	_thunder.clear()
	var pits: Array[Rect2] = []
	arena.start_room(Rect2(-1000, 350, 3200, 450), positions, pits, summoner)
	arena.set_active(true, 100)
	_check(arena.live_positions().size() == positions.size(), "Spawn the full patrol")
