extends SceneTree

const GUARD := preload("res://actors/ember_guard/EmberGuard.tscn")
const YARD := preload("res://game/Main.tscn")
const MOTION := preload("res://actors/ember_guard/guard_motion.gd")
const ITEMS := preload("res://actors/ember_guard/guard_two_handed.gd")
const CLOSE := preload("res://actors/ember_guard/guard_close_moves.gd")
const DAMAGE := preload("res://actors/ember_guard/guard_damage_profile.gd")
const STEP := 1.0 / 120.0

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for weapon: StringName in ITEMS.ITEMS:
		_check_weapon(weapon)
	_check_backstep()
	await _check_input()
	await _check_rooms()
	print("Close combat verification: %d failures." % _failures)
	quit(0 if _failures == 0 else 1)


func _check_weapon(weapon: StringName) -> void:
	var rig := GUARD.instantiate() as EmberGuard
	root.add_child(rig)
	var motion := MOTION.new(rig, &"relaxed")
	rig.equip_hand(&"far", &"dagger")
	_check(rig.equip_hand(&"near", weapon) and rig.held_item(&"far").is_empty()
		and not rig.equip_hand(&"far", &"falchion") and rig.two_handed_item() == weapon,
		"%s occupies both slots while painting one item" % weapon)
	var worst := 0.0
	var emitted := {}
	for facing: int in [-1, 1]:
		motion.reset(facing)
		for frame in 100:
			motion.advance_in_place(STEP, frame > 50)
			worst = maxf(worst, _grip_error(rig))
		for attack: StringName in ITEMS.TIMING[weapon]:
			if attack == &"air_cut":
				continue
			motion.reset(facing)
			_check(motion.request_attack(attack), "%s starts %s" % [weapon, attack])
			var timeline := motion.snapshot()
			var take_sample := func(side: StringName, _serial: int, _previous: PackedVector2Array, current: PackedVector2Array):
				var live := motion.snapshot()
				if side == &"near" and current == rig.weapon_segment(side, attack) and live.active:
					emitted[attack] = true
			motion.strike_sampled.connect(take_sample)
			for frame in ceili(float(timeline.profile.duration) / STEP) + 2:
				motion.advance(STEP, 0.0, false)
				worst = maxf(worst, _grip_error(rig))
			motion.strike_sampled.disconnect(take_sample)
		motion.reset(facing)
		_check(motion.request_jump(), "%s can jump" % weapon)
		motion.advance(.13, 0.0, false)
		_check(motion.request_attack() and motion.snapshot().attack == &"air_cut",
			"%s enters its air action" % weapon)
		for frame in 105:
			motion.advance(STEP, 0.0, false)
			worst = maxf(worst, _grip_error(rig))
		motion.reset(facing)
		_check(motion.receive_hit(DAMAGE.preset(&"knockdown"), Vector2(facing, 0)), "%s can be hit" % weapon)
		for frame in 175:
			motion.advance(STEP, 0.0, false)
			worst = maxf(worst, _grip_error(rig))
	_check(worst < 0.09 and rig.get_part(&"far_item").texture == null,
		"%s keeps both palms registered through movement, attacks and falls (max error %.3f)" % [weapon, worst])
	_check(emitted.size() == ITEMS.TIMING[weapon].size() - 1, "%s samples each real weapon edge only in its strike window" % weapon)
	motion.reset()
	_check(motion.request_attack(&"thrust") == (weapon != &"battle_axe"), "%s thrust capability" % weapon)
	motion.reset()
	var sequence: Array[StringName] = []
	motion.attack_started.connect(func(id: StringName, _hand: StringName, _serial: int): sequence.append(id))
	if motion.request_attack():
		for expected in range(2):
			motion.advance(.16, 0.0, false)
			motion.request_attack()
			for frame in 140:
				if sequence.size() >= expected + 2:
					break
				motion.advance(STEP, 0.0, false)
	_check(sequence == ITEMS.combo(weapon), "%s chains its authored order" % weapon)
	_check(rig.equip_hand(&"near", &"falchion") and rig.equip_hand(&"far", &"dagger")
		and rig.two_handed_item().is_empty(), "%s restores independent slots" % weapon)
	rig.free()


func _grip_error(rig: EmberGuard) -> float:
	return maxf(rig.two_hand_socket(&"near").distance_to(rig.get_grip_point(&"near").global_position),
		rig.two_hand_socket(&"far").distance_to(rig.get_grip_point(&"far").global_position))


func _check_backstep() -> void:
	var rig := GUARD.instantiate() as EmberGuard
	root.add_child(rig)
	var motion := MOTION.new(rig)
	for facing: int in [-1, 1]:
		rig.position = Vector2(100, 0)
		motion.reset(facing)
		_check(motion.request_backstep() and not motion.request_attack() and not motion.request_jump(),
			"Backstep has its own non-cancellable state")
		motion.advance(.16, float(-facing), true)
		_check(motion.snapshot().facing == facing and motion.snapshot().visual_height > 4.0
			and (rig.position.x - 100.0) * facing < -12.0, "Backstep lifts and retreats while watching the enemy")
		_check(motion.receive_hit(DAMAGE.preset(&"hit_reaction"), Vector2(-facing, 0))
			and motion.snapshot().state == &"airborne_knockback", "Backstep stays vulnerable")
	rig.position = Vector2(11, 0)
	motion.reset(1)
	motion.request_backstep()
	motion.advance(CLOSE.BACKSTEP_DURATION + .08, 0, false, Vector2(10, 100))
	_check(is_equal_approx(rig.position.x, 10.0) and motion.snapshot().state == &"idle",
		"The retreat stops at the wall and completes recovery")
	rig.free()


func _check_input() -> void:
	var yard := YARD.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	await process_frame
	yard.set_training_target(&"opponent")
	yard.guard.equip_hand(&"near", &"")
	yard.guard.equip_hand(&"far", &"")
	yard.opponent.position = yard.guard.position + Vector2(48, 0)
	Input.action_press(&"yard_down")
	_mouse(MOUSE_BUTTON_LEFT)
	Input.action_release(&"yard_down")
	_check(yard.motion.snapshot().attack == &"kick" and not yard.motion.snapshot().airborne_attack,
		"Down plus primary click kicks with bare hands")
	var extended := false
	for frame in 63:
		yard.tick(STEP, Vector2.ZERO, false)
		if yard.motion.snapshot().active and yard.guard.diagnostics().knees.near < 35.0:
			extended = true
	_check(extended, "The boot extends from the chamber before it retracts")
	_check(yard.snapshot().opponent_health == 95, "Boot contact does five damage exactly once")
	yard.reset_training()
	Input.action_press(&"yard_left")
	var jump := InputEventAction.new()
	jump.action = &"yard_jump"
	jump.pressed = true
	root.push_input(jump)
	Input.action_release(&"yard_left")
	_check(yard.motion.snapshot().state == &"backstep", "Backward Space takes the backstep branch")
	yard.reset_training()
	yard.set_debug_panel_visible(true, true)
	_mouse(MOUSE_BUTTON_LEFT)
	_check(yard.motion.snapshot().state == &"idle", "Mouse input in menu navigation cannot score a strike")
	yard.set_debug_panel_visible(false)
	yard.guard.position = Vector2(510, 523)
	yard.tick(STEP, Vector2.ZERO, false)
	var workshop = yard.equipment_stand
	var opened: bool = workshop.try_open() and workshop.select_item(&"near", &"greatsword")
	_mouse(MOUSE_BUTTON_RIGHT)
	var occupied := workshop.get_node(^"%OffHand") as OptionButton
	var preview := workshop.get_node(^"%PreviewFigure/Viewport/EmberGuard") as EmberGuard
	_check(opened and occupied.disabled and preview.two_handed_item() == &"greatsword"
		and yard.motion.snapshot().state == &"idle", "Workshop reserves the support slot and previews without attacking")
	yard.queue_free()


func _check_rooms() -> void:
	# Hit a live sparring guard and then the first active swordsman through the shared sweep system.
	for weapon: StringName in ITEMS.ITEMS:
		var yard := YARD.instantiate()
		root.add_child(yard)
		yard.set_physics_process(false)
		await process_frame
		var attack := &"thrust" if weapon == &"halberd" else &"horizontal"
		var distance := {&"greatsword": 75.0, &"battle_axe": 100.0, &"halberd": 134.0}[weapon] as float
		yard.set_training_target(&"opponent")
		_check(yard.set_loadout(weapon), "%s has a Training Tools loadout" % weapon)
		yard.opponent.position = yard.guard.position + Vector2(distance, 0)
		yard.request_attack(attack, &"near", 1.0)
		yard.tick(.94, Vector2.ZERO, false)
		_check(yard.snapshot().opponent_health < 100, "%s contacts the Yard guard" % weapon)
		yard.reset_training()
		yard.guard.position = Vector2(1109, 548)
		if not yard.request_passage():
			_check(false, "Reach the Crypt with %s equipped" % weapon)
			yard.free()
			continue
		var target := yard.get_node(^"Skeleton1") as EmberGuard
		yard.guard.position = target.position - Vector2(distance + 10.0, 0)
		yard.request_attack(attack, &"near", 1.0)
		for frame in 105:
			yard.tick(STEP, Vector2.ZERO, false)
		_check(yard.snapshot().encounter[0].health < 46, "%s scores against a live Crypt skeleton" % weapon)
		yard.free()


func _mouse(button: MouseButton) -> void:
	var event := InputEventMouseButton.new()
	event.position = Vector2(600, 400)
	event.button_index = button
	event.pressed = true
	root.push_input(event)
	event = event.duplicate() as InputEventMouseButton
	event.pressed = false
	root.push_input(event)


func _check(ok: bool, message: String) -> void:
	if ok:
		print("PASS ", message)
	else:
		_failures += 1
		push_error(message)
