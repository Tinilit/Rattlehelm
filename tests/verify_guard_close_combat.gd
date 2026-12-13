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
	_check_weapon(&"greatsword")
	_check_transitions()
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
	_check(rig.held_item_ids() == [&"falchion", &"dagger", &"greatsword"], "The weapon catalog exposes only the two one-handed items and Greatsword")
	var art: Dictionary = ITEMS.ITEMS[weapon]
	var pixels: Image = art.texture.get_image()
	_check(pixels.get_pixelv(Vector2i(art.pivot_px)).a > .9 and pixels.get_pixelv(Vector2i(art.support_px)).a > .9
		and pixels.get_pixelv(Vector2i(art.hit_from_px)).a > .9 and pixels.get_pixelv(Vector2i(art.hit_to_px)).a > .9
		and art.hit_from_px.x > 484.0 and art.hit_to_px.x <= art.end_px.x,
		"The contacts sit on the painted grip and blade, beyond the quillons")
	var worst := 0.0
	var emitted := {}
	for facing: int in [-1, 1]:
		motion.reset(facing)
		for frame in 100:
			motion.advance_in_place(STEP, frame > 50)
			worst = maxf(worst, _grip_error(rig))
		for attack: StringName in ITEMS.TIMING:
			if attack == &"air_cut":
				continue
			motion.reset(facing)
			_check(motion.request_attack(attack), "%s starts %s" % [weapon, attack])
			var timeline := motion.snapshot()
			var take_sample := func(side: StringName, _serial: int, _previous: PackedVector2Array, current: PackedVector2Array):
				var live := motion.snapshot()
				if side == &"near" and current == rig.weapon_segment(side) and live.active:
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
	_check(emitted.size() == ITEMS.TIMING.size() - 1, "%s samples each real weapon edge only in its strike window" % weapon)
	motion.reset()
	_check(motion.request_attack(&"thrust"), "%s thrust capability" % weapon)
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
	_check(sequence == ITEMS.SWORD_COMBO, "%s chains its authored order" % weapon)
	_check(rig.equip_hand(&"near", &"falchion") and rig.equip_hand(&"far", &"dagger")
		and rig.two_handed_item().is_empty(), "%s restores independent slots" % weapon)
	rig.free()


func _grip_error(rig: EmberGuard) -> float:
	return maxf(rig.two_hand_socket(&"near").distance_to(rig.get_grip_point(&"near").global_position),
		rig.two_hand_socket(&"far").distance_to(rig.get_grip_point(&"far").global_position))


func _blade_trace(rig: EmberGuard) -> PackedVector2Array:
	var path := PackedVector2Array([rig.to_local(rig.two_hand_socket(&"near"))])
	for point: Vector2 in rig.weapon_segment(&"near"):
		path.append(rig.to_local(point))
	return path


func _trace(rig: EmberGuard, motion: MOTION, frames: int, axis: float = 0.0, running: bool = false) -> Vector2:
	var worst := Vector2.ZERO
	var previous := _blade_trace(rig)
	for frame in frames:
		motion.advance(STEP, axis, running)
		var current := _blade_trace(rig)
		worst.x = maxf(worst.x, current[0].distance_to(previous[0]))
		worst.y = maxf(worst.y, current[2].distance_to(previous[2]))
		previous = current
	return worst


func _check_transitions() -> void:
	var rig := GUARD.instantiate() as EmberGuard
	root.add_child(rig)
	rig.equip_hand(&"near", &"greatsword")
	var motion := MOTION.new(rig)
	for facing: int in [-1, 1]:
		motion.reset(facing)
		motion.set_stance(&"combat")
		motion.advance(.24, 0.0, false)
		var pose := rig.diagnostics()
		var feet: Array = pose.contacts
		var grip := _blade_trace(rig)[0]
		_check(feet[1].point.x - feet[0].point.x > 30.0 and pose.knees.near > 15.0 and pose.knees.near < 50.0
			and grip.y > pose.joints.neck.y + 20.0, "Greatsword uses the authored staggered stance at facing %d" % facing)
		motion.set_stance(&"relaxed")
		var calm := _trace(rig, motion, 26)
		motion.set_stance(&"combat")
		calm = calm.max(_trace(rig, motion, 26))
		_trace(rig, motion, 65, float(facing), true)
		var braking := _trace(rig, motion, 32)
		motion.request_backstep()
		var backstep := _trace(rig, motion, 58)
		motion.request_attack(&"kick")
		var kick := _trace(rig, motion, 66)
		motion.receive_hit(DAMAGE.preset(&"hit_reaction"), Vector2(-facing, 0))
		var hit := _trace(rig, motion, 81)
		motion.request_attack(&"horizontal")
		motion.advance(.15, 0.0, false)
		motion.request_attack()
		var chain := _trace(rig, motion, 130)
		motion.request_jump()
		var jump := _trace(rig, motion, 18)
		_check(motion.request_attack(), "The Greatsword can cut during the traced jump")
		var air := _trace(rig, motion, 105)
		_check(calm.x < 3.5 and calm.y < 8.0 and braking.x < 6.0 and braking.y < 12.0
			and backstep.y < 11.0 and kick.y < 15.0 and hit.y < 15.0 and chain.y < 28.0
			and jump.y < 14.0 and air.y < 28.0,
			"Continuous sword motion through stance, braking, backstep, kick, hit, combo and airborne transitions at facing %d (%s)" %
			[facing, [calm, braking, backstep, kick, hit, chain, jump, air]])
	rig.free()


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
	yard.set_training_speed(.25)
	yard.tick(STEP, Vector2.LEFT, false)
	OS.delay_msec(140)
	yard._request_jump_input(Vector2.LEFT)
	_check(yard.motion.is_jumping(), "An expired turn chord gives a normal jump even at quarter speed")
	yard.reset_training()
	yard.tick(STEP, Vector2.LEFT, false)
	yard.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	yard._request_jump_input(Vector2.LEFT)
	_check(yard.motion.is_jumping(), "Focus loss clears the chord before the next jump")
	yard.reset_training()
	yard.set_training_speed(1.0)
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
	var picker := workshop.get_node(^"%PreviewMode") as OptionButton
	var labels: Array[String] = []
	for index in picker.item_count:
		labels.append(picker.get_item_text(index))
	_check(opened and "Heavy Attack" in labels and "Off-hand Attack" not in labels
		and workshop.set_preview_mode(&"thrust"), "Greatsword previews its heavy attack and thrust")
	workshop.select_item(&"near", &"")
	_check(not workshop.set_preview_mode(&"thrust") and workshop.preview_mode() == &"relaxed_idle",
		"The Workshop removes unavailable attacks and resets their previews")
	workshop.select_item(&"near", &"greatsword")
	_check(opened and occupied.disabled and preview.two_handed_item() == &"greatsword"
		and yard.motion.snapshot().state == &"idle", "Workshop reserves the support slot and previews without attacking")
	yard.queue_free()


func _check_rooms() -> void:
	# Hit a live sparring guard and then the first active swordsman through the shared sweep system.
	var weapon := &"greatsword"
	var yard := YARD.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	await process_frame
	var attack := &"horizontal"
	var distance := 75.0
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
		return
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
