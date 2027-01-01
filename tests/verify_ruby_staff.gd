extends SceneTree
## Exercise the off-hand staff spells, their painted origins and combat clocks.

const MAIN := preload("res://game/Main.tscn")
const CAST := preload("res://actors/ember_guard/guard_cast.gd")
const CRYSTAL := &"crystal_staff"
const RUBY := &"ruby_staff"
const EMERALD := &"emerald_staff"
var _exhales: Array[Vector2] = []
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


func _switch_preset() -> void:
	var press := InputEventKey.new()
	press.physical_keycode = KEY_G
	press.pressed = true
	root.push_input(press, true)
	press.pressed = false
	root.push_input(press, true)


func _run() -> void:
	_yard = MAIN.instantiate()
	root.add_child(_yard)
	_yard.set_physics_process(false)
	_yard.set_combat_effects(false)
	_yard.sound_event.connect(func(id: StringName, point: Vector2) -> void:
		if id == &"staff_thunder":
			_thunder.append(point)
		elif id == &"ruby_breath":
			_exhales.append(point))
	var pack = _yard.inventory.pack
	_check(_yard.guard.held_item(&"near") == &"dagger" and _yard.guard.held_item(&"far").is_empty()
		and not pack.owns_weapons(&"", CRYSTAL) and not pack.owns_weapons(&"", RUBY) and not pack.owns_weapons(&"", EMERALD)
		and _yard.guard.staff_spell().is_empty() and not _yard._mana_meter.visible and _yard.mana == 90
		and _yard.snapshot().selected_spell.is_empty() and not _yard.request_spell(), "No staff or spell at spawn")
	_craft(CRYSTAL, &"crystal", &"lightning")
	_switch_preset()
	_check(pack.active_preset == 1 and _yard.guard.staff_hand().is_empty() and _yard.motion.cast_hand().is_empty()
		and _yard._inputs.is_empty() and not _yard._mana_meter.visible, "G stows the staff without casting")
	_switch_preset()
	_check(pack.active_preset == 0 and _yard.guard.held_item(&"near") == &"dagger"
		and _yard.guard.held_item(&"far") == CRYSTAL and "RMB Chain Lightning" in _yard._actions.text
		and _yard._mana_meter.visible, "G restores the crafted staff with its dagger, mana bar and RMB hint")
	_button(true, true)
	_button(true, false)
	_yard.tick(CAST.RELEASE, Vector2.ZERO, false)
	_check(_yard.practice_target.hits == 1 and _yard.mana == 60 and not _yard.knows_lightning
		and is_equal_approx(_yard.motion.snapshot().lightning_sprint_left, 4.0)
		and _yard._magic._beams.size() == 1 and _yard._magic._beams[0].chained,
		"A quick right click hits the practice target with the crafted staff before learning the palm spell")
	_yard.tick(2.0, Vector2.ZERO, false)
	_check(is_equal_approx(_yard.motion.snapshot().lightning_sprint_left, 2.0),
		"The boost clock starts at impact and keeps ticking while idle")
	_check(_yard.request_spell(), "Cast another bolt during the boost")
	_yard.tick(CAST.RELEASE + 0.25, Vector2.ZERO, false)
	_check(is_equal_approx(_yard.motion.snapshot().lightning_sprint_left, 3.75),
		"A second hit refreshes four seconds without stacking or counting the windup")
	_yard.tick(0.4, Vector2.ZERO, false)
	_check(_yard.set_loadout(&"near") and not _yard.request_spell() and not _yard._mana_meter.visible,
		"Stowing the staff leaves the unlearned palm spell locked")
	_check(is_zero_approx(_yard.motion.snapshot().lightning_sprint_left),
		"Removing the crystal immediately discards the charge")
	_craft(EMERALD, &"sage", &"renewal")
	_renewal()
	_craft(RUBY, &"ruby", &"fire_breath")
	_breath()
	_yard.learn_lightning()
	for staff in [CRYSTAL, RUBY, EMERALD]:
		_low_mana(staff)
		_shield(staff)
	for facing: int in [-1, 1]:
		_bolt(facing)
	_practice()
	_interrupted_breath()
	_chain()
	_cone()
	_retarget_breath()
	_renewal_patrol()
	_yard.free()
	print("Staff spell failures: %d" % _failed)
	quit(int(_failed != 0))


func _craft(staff: StringName, stone: StringName, spell: StringName) -> void:
	var pack = _yard.inventory.pack
	var main: StringName = _yard.guard.held_item(&"near")
	pack.add_resource(&"ingot", 2)
	pack.add_resource(stone, 1)
	_check(pack.craft(staff) and pack.owns_weapons(main, staff)
		and not _yard.lightning_available(), "Crafting %s alone does not unlock lightning" % staff)
	var index: int = pack.recipe_product(staff).index
	_check(not pack.can_equip(index, &"near") and not pack.equip(index, &"near")
		and not _yard.guard.equip_hand(&"near", staff) and not pack.owns_weapons(staff, &""),
		"Neither inventory nor direct equipment accepts %s in the main hand" % staff)
	_check(pack.equip(index, &"far") and not pack.swap_hands(), "Only the off hand holds %s" % staff)
	_yard.inventory.equipment_changed.emit(&"far", staff)
	_check(_yard.guard.held_item(&"near") == main and _yard.guard.held_item(&"far") == staff
		and _yard.guard.staff_hand() == &"far" and _yard.guard.staff_spell() == spell
		and _yard._mana_meter.visible and _yard.snapshot().selected_spell == spell,
		"Equipping %s grants %s without displacing the main-hand weapon" % [staff, spell])


func _low_mana(staff: StringName) -> void:
	_yard.reset_training()
	_check(_yard.set_loadout(staff) and _yard._mana_meter.visible, "Re-equip " + staff)
	var low := 14 if staff == EMERALD else 29
	_yard.mana = low
	_button(true, true)
	_button(true, false)
	_check(_yard.knows_lightning and _yard._inputs.is_empty() and _yard.motion.cast_hand().is_empty()
		and not _yard.request_spell() and _yard.mana == low, "A learned spell never bypasses the staff mana cost")
	_check(_yard.set_loadout(&"near"), "Free the palm")
	_yard.mana = 29
	_yard.set_training_target(&"opponent")
	_yard.opponent.position = _yard.guard.position + Vector2(210, 0)
	_yard.motion.aim_at(_yard.opponent.position - Vector2(0, 105))
	_yard._cast(&"lightning", true)
	_yard.tick(CAST.RELEASE, Vector2.ZERO, false)
	_check(_yard.motion.channel_active() and _yard.mana == 23 and _yard.snapshot().opponent_health == 84,
		"The ordinary palm channel still costs six and deals 16 on release")
	_check(is_zero_approx(_yard.motion.snapshot().lightning_sprint_left), "Palm lightning grants no sprint")
	_yard.tick(_yard.ARC_INTERVAL, Vector2.ZERO, false)
	_check(_yard.mana == 17 and _yard.motion.channel_active() and _yard.snapshot().opponent_health == 76,
		"The next pulse costs six more and deals eight")


func _bolt(facing: int) -> void:
	_yard.reset_training()
	_check(_yard.set_loadout(&"falchion_crystal_staff"), "Return to the crafted staff and sword")
	_yard.set_training_target(&"opponent")
	var rig: EmberGuard = _yard.guard
	rig.position = Vector2(600, 548)
	_yard.opponent.position = rig.position + Vector2(210 * facing, 0)
	_yard.motion.reset(facing)
	_check(rig.staff_hand() == &"far" and rig.weapon_segment(&"far").is_empty()
		and not _yard.request_attack(&"horizontal", &"far"), "There is no staff melee attack or damage sweep")
	var grip := rig.get_grip_point(&"far")
	var resting := grip.global_position
	var mana: int = _yard.mana
	var away := rig.position - Vector2(210 * facing, 105)
	_button(true, true, false, away)
	var staff := rig.get_part(&"far_item")
	var crystal := staff.offset + Vector2(988, 120)
	_yard.tick(CAST.RELEASE * 0.5, Vector2.ZERO, false)
	_check(_yard._magic._palm.distance_to(staff.to_global(crystal)) < 0.1 and _yard.mana == mana,
		"The charge tracks the painted crystal without spending before release")
	_check(is_zero_approx(_yard.motion.snapshot().lightning_sprint_left), "Windup grants no sprint")
	_yard.tick(CAST.RELEASE * 0.5, Vector2.ZERO, false)
	var beams: Array = _yard._magic._beams
	var tip := staff.to_global(crystal)
	var hands: Dictionary = rig.diagnostics().hands
	_check(_yard.motion.cast_hand() == &"far" and hands.far.pose == &"weapon_grip" and hands.near.pose == &"weapon_grip"
		and staff.visible and grip.global_position.y < resting.y - 30.0,
		"Raise the staff without dropping either weapon (facing %d)" % facing)
	_check(beams.size() == 1 and beams[0].chained and beams[0].start.distance_to(tip) < 0.1
		and beams[0].end.distance_to(_yard.opponent.global_position - Vector2(0, 105)) < 45
		and _yard.snapshot().opponent_health == 0 and not _yard.motion.channel_active(),
		"One bolt from the crystal hits the sparring guard despite aiming the other way")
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
	_yard.set_loadout(CRYSTAL)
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


func _breath() -> void:
	var rig: EmberGuard = _yard.guard
	_yard.reset_training()
	_yard.set_training_target(&"straw")
	rig.position = _yard.practice_target.global_position - Vector2(180, 0)
	_exhales.clear()
	_thunder.clear()
	_check("RMB Fire Breath" in _yard._actions.text and not _yard.knows_lightning
		and rig.weapon_segment(&"far").is_empty() and not _yard.request_attack(&"horizontal", &"far"),
		"The crafted ruby grants fire before learning lightning and cannot strike as a club")
	_button(true, true)
	_yard.tick(CAST.RELEASE - 0.005, Vector2.ZERO, false)
	_check(_yard.motion.cast_hand() == &"far" and _yard.mana == 90 and _exhales.is_empty()
		and _yard.practice_target.hits == 0, "No breath, damage or payment during the windup")
	_yard.tick(0.005, Vector2.ZERO, false)
	_check(is_zero_approx(_yard.motion.snapshot().lightning_sprint_left), "Ruby fire grants no sprint")
	var staff := rig.get_part(&"far_item")
	var head := rig.get_part(&"head")
	for pulse in range(1, 5):
		var flame = _yard._breath
		_check(flame.visible and flame.mouth.distance_to(rig.breath_origin()) < 0.1
			and head.get_rect().has_point(head.to_local(flame.mouth))
			and flame.gem.distance_to(rig.ruby_center()) < 0.1
			and flame.gem.distance_to(staff.to_global(staff.offset + Vector2(888, 120))) < 0.1
			and flame.mouth.distance_to(flame.gem) > 20,
			"Pulse %d follows the mouth while the raised ruby glows separately" % pulse)
		_check(_yard.mana == 60 and _exhales.size() == 1 and _thunder.is_empty()
			and _yard._magic._beams.is_empty() and _yard.practice_target.hits == pulse,
			"Pulse %d shares the same payment and breath sound" % pulse)
		_yard.tick(0.235, Vector2.ZERO, false)
		_check(_yard._breath.visible and _yard.practice_target.hits == pulse, "No early pulse after %d" % pulse)
		_yard.tick(0.005, Vector2.ZERO, false)
	_check(not _yard._breath.visible and _yard.practice_target.hits == 4,
		"The breath ends after 0.96 s without a fifth hit")
	_yard.tick(1.99 - CAST.RELEASE - 0.96, Vector2.ZERO, false)
	_check(not _yard.request_spell(), "Fire Breath is cooling down until two seconds")
	_yard.tick(0.02, Vector2.ZERO, false)
	_button(true, false)
	_check(_yard.mana == 60 and _exhales.size() == 1 and _yard.request_spell(),
		"Holding RMB spends only once and a new cast is available after cooldown")


func _interrupted_breath() -> void:
	for released in [false, true]:
		_yard.reset_training()
		_exhales.clear()
		_check(_yard.set_loadout(&"falchion_staff") and _yard.request_spell(),
			"Ruby fire takes priority over learned palm lightning")
		_yard.tick(CAST.RELEASE + (0.04 if released else -0.04), Vector2.ZERO, false)
		_check(_yard.apply_training_hit(&"player", &"stagger"), "A stagger interrupts the ruby cast")
		_yard.tick(1.3, Vector2.ZERO, false)
		_check(not _yard._breath.visible and _yard.motion.cast_hand().is_empty()
			and _yard.mana == (60 if released else 90) and _exhales.size() == int(released)
			and _yard.practice_target.hits == int(released),
			"Interruption cancels only the remaining damage (released: %s)" % released)


func _shield(staff: StringName) -> void:
	_yard.reset_training()
	_yard.set_loadout(&"oak_buckler")
	var pack = _yard.inventory.pack
	_check(pack.equip(pack.recipe_product(staff).index, &"far") and _yard.guard.has_shield(), "Equip shield and staff")
	_yard.inventory.equipment_changed.emit(&"far", staff)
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
		var hint := "Hold A Block   X " if pad else "Hold LMB Block   RMB "
		hint += {CRYSTAL: "Chain Lightning", RUBY: "Fire Breath", EMERALD: "Renewal"}[staff]
		_check(hint in _yard._actions.text and not _yard.motion.is_blocking() and _yard.mana == (75 if staff == EMERALD else 60),
			"Shield and staff use separate inputs on mouse and gamepad: " + hint)


func _chain() -> void:
	_yard.reset_training()
	_yard.set_loadout(CRYSTAL)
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
	_check(is_equal_approx(_yard.motion.snapshot().lightning_sprint_left, 4.0),
		"Damage after a ward grants one boost for the whole chain")

	_patrol(PackedVector2Array())
	_yard.request_spell()
	_yard.motion.advance_2d(CAST.RELEASE, Vector2.ZERO, false, _yard._floor)
	_check(_thunder.is_empty(), "No thunder when the staff misses in an empty room")
	_check(is_zero_approx(_yard.motion.snapshot().lightning_sprint_left), "An empty cast grants no sprint")


func _cone() -> void:
	_yard.motion.reset(1)
	_check(_yard.set_loadout(RUBY), "Equip the ruby alone")
	var arena = _yard._encounter
	# Freeze pursuit and recoil to measure the same points on all four
	# pulses. A fiend at 162 HP survives the entire breath.
	arena.health_multiplier = 3.0
	arena.pursuit_multiplier = 0.0
	arena.knockback_multiplier = 0.0
	for side: int in [-1, 1]:
		var origin: Vector2 = _yard.guard.position
		_patrol(PackedVector2Array([
			origin + Vector2(68 * side, 0), origin + Vector2(350 * side, 35),
			origin - Vector2(106 * side, 0), origin + Vector2(530 * side, 0),
			# At -110 the old lane test missed boots inside the visible flame.
			origin + Vector2(180 * side, -178), origin + Vector2(180 * side, -110)]))
		for enemy in arena._enemies:
			enemy.cooldown = 2.0
		_yard.motion.reset(side)
		_yard.motion.aim_at(origin + Vector2(230 * side, -100))
		_check(_yard.request_spell(), "Breathe into a patrol facing %d" % side)
		for pulse in range(1, 5):
			_yard.tick(CAST.RELEASE if pulse == 1 else 0.24, Vector2.ZERO, false)
			for i in 6:
				var demon = arena._enemies[i]
				var expected := 40 * pulse if i in [0, 1, 5] else 0
				_check(demon.health == demon.health_max - expected,
					"Fire facing %d, pulse %d, target %d should have lost %d HP" % [side, pulse, i, expected])
		_check(_yard.mana == 60 and _exhales.size() == 1 and _thunder.is_empty(),
			"One breath hits all enemies in the cone with one mana payment")
		_yard.tick(0.25, Vector2.ZERO, false)


func _patrol(positions: PackedVector2Array, summoner := false) -> void:
	var arena = _yard._encounter
	_yard.motion.reset(1)
	_yard.motion.clear_aim()
	_yard.refill_mana()
	_yard._magic.clear()
	_thunder.clear()
	_exhales.clear()
	var pits: Array[Rect2] = []
	arena.start_room(Rect2(-1000, 350, 3200, 450), positions, pits, summoner)
	arena.set_active(true, 100)
	_check(arena.live_positions().size() == positions.size(), "Spawn the full patrol")


func _retarget_breath() -> void:
	var arena = _yard._encounter
	var origin: Vector2 = _yard.guard.position
	_patrol(PackedVector2Array([origin + Vector2(225, -112), origin + Vector2(225, 100), origin - Vector2(210, 0)]))
	for enemy in arena._enemies:
		enemy.cooldown = 3.0
	_yard.motion.aim_at(arena.aim_point(0))
	_check(_yard.request_spell(), "Start a steerable breath")
	var points := [0, 1, 2, 0]
	var doses := [0, 0, 0]
	for n in points.size():
		var target: int = points[n]
		var aim: Vector2 = arena.aim_point(target)
		_yard.motion.aim_at(aim)
		_yard.tick(CAST.RELEASE if n == 0 else 0.24, Vector2.ZERO, false)
		var jet = _yard._breath
		_check(jet.axis.dot(jet.mouth.direction_to(aim)) > 0.9999 and jet.mouth.is_equal_approx(_yard.guard.breath_origin())
			and _yard.guard._exhale.visible and _yard.guard._exhale.scale.y > 0.98, "Open mouth and aim agree on pulse %d" % n)
		doses[target] += 1
		for i in 3:
			var victim = arena._enemies[i]
			_check(victim.health == victim.health_max - 40 * doses[i], "Aim changed on pulse %d, victim %d" % [n, i])
	_yard.tick(0.4, Vector2.ZERO, false)
	_check(not _yard.guard._exhale.visible and not _yard._breath.visible and _yard.mana == 60
		and _exhales.size() == 1, "End the jet and close the mouth, paying for one cast")


func _renewal() -> void:
	_yard.reset_training()
	var hits: Array[Vector2] = []
	var waves: Array[Vector2] = []
	_yard.sound_event.connect(func(id: StringName, point: Vector2) -> void:
		if id == &"emerald_wave":
			waves.append(point))
	_yard.renewal_cast.connect(func(origin: Vector2, radius: float) -> void:
		_check(radius == 600.0, "Allies and demons use the same renewal range")
		hits.append(origin))
	_yard.set_training_health(&"player", 5)
	_button(true, true)
	_button(true, false)
	_yard.tick(CAST.RELEASE - 0.01, Vector2.ZERO, false)
	var staff: Sprite2D = _yard.guard.get_part(&"far_item")
	_check(_yard._health.player == 5 and _yard.mana == 90 and hits.is_empty() and waves.is_empty()
		and _yard._magic._palm.distance_to(staff.to_global(staff.offset + Vector2(888, 112))) < 0.1
		and _yard._magic._charging == &"renewal" and _yard.motion.cast_hand() == &"far",
		"Emerald windup raises the off-hand staff before healing or spending mana")
	_yard.tick(0.01, Vector2.ZERO, false)
	_check(_yard._health.player == 100 and _yard.mana == 75 and hits == [_yard.guard.position] and waves == hits
		and _yard._magic._renewals.size() == 1 and _yard._magic._beams.is_empty()
		and _yard.practice_target.hits == 0, "One pulse heals to full without striking the target under the cursor")
	_yard.tick(1.99 - CAST.RELEASE, Vector2.ZERO, false)
	_check(not _yard.request_spell() and _yard._magic._renewals.is_empty(), "Renewal respects the staff cooldown")
	_yard.tick(0.02, Vector2.ZERO, false)
	_check(_yard.request_spell(), "Renewal becomes available after two seconds")
	_yard.reset_training()
	var feet: Vector2 = _yard.guard.position
	_yard.set_training_health(&"player", 21)
	_yard.release_renewal(feet + Vector2(600, 1))
	_check(_yard._health.player == 21, "A friendly pulse beyond the radius cannot heal")
	_yard.release_renewal(feet + Vector2(600, 0))
	_check(_yard._health.player == 100 and _yard.mana == 90, "The ally on the edge heals without paying mana")
	_yard._health.player = 0
	_yard.release_renewal(feet)
	_check(_yard._health.player == 0, "Renewal cannot resurrect a fallen ally")
	_yard.reset_training()
	_yard.set_loadout(&"near")


func _renewal_patrol() -> void:
	var arena = _yard._encounter
	var feet: Vector2 = _yard.guard.position
	_patrol(PackedVector2Array([feet - Vector2(130, 0), feet + Vector2(510, 0), feet + Vector2(601, 0)]))
	_check(_yard.set_loadout(&"falchion_emerald_staff") and _yard.request_spell(), "Cast without aiming in a crowd")
	_yard.motion.advance_2d(CAST.RELEASE, Vector2.ZERO, false, _yard._floor)
	for i in 3:
		var enemy = arena._enemies[i]
		_check(enemy.health == enemy.health_max and enemy.propelled == (i < 2),
			"Only nearby enemies are pushed and no health is removed (%d)" % i)
	arena.tick(0.08)
	_check(arena._enemies[0].rig.position.x < feet.x - 130 and arena._enemies[1].rig.position.x > feet.x + 510,
		"Renewal drives enemies on both sides away from the caster")
