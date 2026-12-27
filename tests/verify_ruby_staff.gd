extends SceneTree
## Exercise the actual cast event, painted ruby, mana clock and demon reactions.

const MAIN := preload("res://game/Main.tscn")
const CAST := preload("res://actors/ember_guard/guard_cast.gd")
const BOOK := preload("res://game/spell_book.gd")
const STAFF := &"ruby_staff"
var _failed := 0
var _yard


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failed += 1
		push_error(message)


func _run() -> void:
	_yard = MAIN.instantiate()
	root.add_child(_yard)
	_yard.set_physics_process(false)
	_yard.set_combat_effects(false)
	_check(_yard.guard.held_item(&"near") == &"falchion" and _yard.guard.held_item(&"far") == STAFF
		and _yard.inventory.pack.owns_weapons(&"falchion", STAFF) and _yard._mana_meter.visible
		and _yard.snapshot().selected_spell == &"lightning", "Ready to cast with the starting sword and staff")
	_yard.motion.aim_at(_yard.practice_target.contact_center())
	var press := InputEventKey.new()
	press.physical_keycode = KEY_E
	press.pressed = true
	root.push_input(press, true)
	_yard.tick(CAST.RELEASE, Vector2.ZERO, false)
	press.pressed = false
	root.push_input(press, true)
	_check(_yard.practice_target.hits == 1 and _yard.mana == 84 and not _yard.knows_lightning
		and _yard._magic._beams.size() == 1 and _yard._magic._beams[0].chained,
		"E hits the practice target directly from spawn before collecting any loot")
	_yard.tick(2.0, Vector2.ZERO, false)
	_check(_yard.set_loadout(&"near") and not _yard.request_spell() and not _yard._mana_meter.visible,
		"Stowing the staff leaves the unlearned palm spell locked")
	_check(_yard.set_loadout(&"falchion_staff") and _yard.lightning_available() and _yard._mana_meter.visible,
		"Re-equipping the pair restores staff casting")
	_yard.learn_lightning()
	for side: StringName in [&"near", &"far"]:
		for facing: int in [-1, 1]:
			_cast(side, facing)
	_practice()
	_chain()
	_yard.free()
	print("Ruby Staff failures: %d" % _failed)
	quit(int(_failed != 0))


func _cast(side: StringName, facing: int) -> void:
	_yard.reset_training()
	_yard.set_training_target(&"opponent")
	var other := &"near" if side == &"far" else &"far"
	var rig: EmberGuard = _yard.guard
	rig.position = Vector2(600, 548)
	_yard.opponent.position = rig.position + Vector2(210 * facing, 0)
	rig.equip_hand(side, STAFF)
	rig.equip_hand(other, &"falchion")
	_yard.motion.reset(facing)
	_yard.motion.aim_at(_yard.opponent.position + Vector2(0, -105))
	_check(rig.ruby_staff_hand() == side and rig.weapon_segment(side).is_empty()
		and not _yard.request_attack(&"horizontal", side), "There is no staff melee attack or damage sweep")
	var grip := rig.get_grip_point(side)
	var resting := grip.global_position
	var mana: int = _yard.mana
	_yard._submit(&"yard_cast", &"lightning")
	var staff := rig.get_part(StringName(str(side) + "_item"))
	var ruby := staff.offset + Vector2(988, 120)
	_yard.tick(CAST.RELEASE * 0.5, Vector2.ZERO, false)
	_check(_yard._magic._palm.distance_to(staff.to_global(ruby)) < 0.1,
		"The charge tracks the painted ruby while the staff rises")
	_yard.tick(CAST.RELEASE * 0.5, Vector2.ZERO, false)
	var beams: Array = _yard._magic._beams
	var tip := staff.to_global(ruby)
	var hands: Dictionary = rig.diagnostics().hands
	_check(_yard.motion.cast_hand() == side and hands[side].pose == &"weapon_grip" and hands[other].pose == &"weapon_grip"
		and staff.visible and grip.global_position.y < resting.y - 30.0,
		"Raise the staff without dropping either weapon (%s / %d)" % [side, facing])
	_check(beams.size() == 1 and beams[0].chained and beams[0].start.distance_to(tip) < 0.1
		and beams[0].end.distance_to(_yard.motion.aim_target()) < 1.0 and not _yard.motion.channel_active(),
		"Holding E produces one thick bolt from the visible ruby directly to the aimed body")
	_check(_yard._magic._bursts.any(func(b): return b.flash and b.position.distance_to(tip) < 0.1),
		"The release flash shares the painted tip")
	_yard.tick(1.99 - CAST.RELEASE, Vector2.ZERO, false)
	_check(_yard.mana == mana - BOOK.SPELLS.lightning.mana and not _yard.request_spell(),
		"The bolt pays once and cannot repeat before two seconds")
	_yard.tick(0.01, Vector2.ZERO, false)
	_check(_yard.request_spell(), "The cooldown expires at two seconds")


func _practice() -> void:
	_yard.reset_training()
	_yard.set_training_target(&"straw")
	_yard.set_loadout(STAFF)
	_yard.guard.position = _yard.practice_target.global_position - Vector2(180, 0)
	_yard.motion.aim_at(_yard.practice_target.contact_center())
	_check(_yard.request_spell(), "Aim at the marked straw pad")
	_yard.tick(CAST.RELEASE, Vector2.ZERO, false)
	_check(_yard.practice_target.hits == 1, "The elevated ruby can strike the low practice target")


func _chain() -> void:
	_yard.reset_training()
	_yard.set_loadout(STAFF)
	_yard.guard.position = Vector2(240, 548)
	var arena = _yard._encounter
	arena.critical_chance = 0.0
	var positions := PackedVector2Array([Vector2(435, 548), Vector2(690, 570), Vector2(910, 515), Vector2(1050, 540)])
	arena.setup(_yard.guard, _yard.motion, _yard._floor.world_rect())
	arena.start_room(_yard._floor.world_rect(), positions)
	arena.set_active(true, 100)
	_yard._in_crypt = true
	_yard.motion.reset(1)
	_yard.motion.clear_aim()
	_check(arena.live_positions().size() == 4 and _yard.request_spell(), "A pointer-free bolt starts in a group")
	# Freeze decisions so no demon moves between the measured contacts.
	_yard.motion.advance_2d(CAST.RELEASE, Vector2.ZERO, false, _yard._floor)
	var beams: Array = _yard._magic._beams
	_check(beams.size() == 3, "Two jumps produce three contacts")
	for i in mini(3, beams.size()):
		var demon = arena._enemies[i]
		_check(beams[i].chained and (i == 0 or beams[i].start == beams[i - 1].end)
			and demon.health < demon.health_max and demon.motion.snapshot().state == &"airborne_knockback",
			"Contact %d connects through the last body and knocks a different demon down" % i)
	if arena.live_positions().size() == 4:
		var last = arena._enemies[3]
		_check(last.health == last.health_max, "A fourth target remains untouched")
	var visited: Array[int] = [0]
	_check(arena.next_lightning_target(positions[0], visited, 50.0) < 0,
		"A jump cannot cross an empty gap or bounce back to the original target")
