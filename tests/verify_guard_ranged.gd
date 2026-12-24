extends SceneTree

const MAIN := preload("res://game/Main.tscn")
const BOOK := preload("res://game/spell_book.gd")
const CAST := preload("res://actors/ember_guard/guard_cast.gd")
const DAMAGE := preload("res://actors/ember_guard/guard_damage_profile.gd")
const PISTOL := preload("res://actors/ember_guard/guard_pistol.gd")
const STEP := 1.0 / 120.0

var _failures := 0
var _released: Array[Dictionary] = []
var _impacts: Array[Vector2] = []
var _yard: Node2D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_yard = MAIN.instantiate()
	root.add_child(_yard)
	_yard.set_physics_process(false)
	_yard.set_combat_effects(false)
	await process_frame
	_yard.motion.spell_released.connect(_record)
	_yard.sound_event.connect(func(id: StringName, at: Vector2) -> void:
		if id in [&"spell_impact", &"pistol_impact"]:
			_impacts.append(at))

	_reset()
	var rig: EmberGuard = _yard.guard
	rig.equip_hand(&"near", &"falchion")
	var hand_layers := [&"near_hand", &"near_thumb", &"near_fingers"]
	var blade_grip := _hand_paint(rig, hand_layers)
	var grip_rotation: float = rig.get_grip_point(&"near").get_parent().rotation
	rig.equip_hand(&"near", &"pistol")
	_check(rig.equip_hand(&"far", &"pistol") and rig.equip_hand(&"far", &"dagger")
		and rig.held_item(&"near") == &"pistol" and rig.equip_hand(&"far", &""),
		"The offhand can swap between a pistol, blade and empty hand without disturbing the main pistol")
	_check(_hand_paint(rig, hand_layers) == blade_grip
		and is_equal_approx(rig.get_grip_point(&"near").get_parent().rotation, grip_rotation),
		"The pistol uses the same palm, thumb, fingers and socket rotation as the falchion")
	for offset: Vector2 in [Vector2(250, -150), Vector2(240, -45), Vector2(-240, -151),
			Vector2(3, -230), Vector2(-3, 85), Vector2(60, -83)]:
		var target := rig.global_position + offset
		_yard.motion.aim_at(target)
		_yard.tick(0.17, Vector2.ZERO, false)
		var origin := rig.to_global(PISTOL.AIM_ORIGIN)
		var expected := Vector2(origin.x, target.y) if offset.x * _yard.motion.facing() < 0.0 else target
		_check(_follows_aim(rig.pistol_direction(), origin, expected),
			"The muzzle follows the aim direction at %s" % offset)
		_check(_registered_grip(rig), "The pistol handle stays on the one-handed grip axis at %s" % offset)
		_check(_pistol_offhand_behind_torso(rig), "The pistol offhand stays behind the torso at %s" % offset)
	_check(_yard.motion.facing() == 1, "The aim turns the actor only when the cursor clears the margin")
	var aim_origin := rig.to_global(PISTOL.AIM_ORIGIN)
	var direction := Vector2(1.0, -0.2).normalized()
	_yard.motion.aim_at(aim_origin + direction * 180.0)
	_yard.tick(0.17, Vector2.ZERO, false)
	var wrist: Vector2 = rig.diagnostics().joints.near_hand
	for distance: float in [100.0, 75.0, 50.0, 22.0, 8.0, 0.0, 1.0, 18.0]:
		_yard.motion.aim_at(aim_origin + direction * distance)
		_yard.tick(STEP, Vector2.ZERO, false)
		var current_wrist: Vector2 = rig.diagnostics().joints.near_hand
		_check(wrist.distance_to(current_wrist) < 0.06 and direction.dot(rig.pistol_direction()) > 0.9999,
			"Moving the cursor along the aim to %.0f pixels keeps the wrist steady" % distance)
	_yard.motion.aim_at(aim_origin + Vector2(-5.0, 3.0))
	_yard.tick(STEP, Vector2.ZERO, false)
	_check(direction.dot(rig.pistol_direction()) > 0.9999 and _yard.motion.facing() == 1,
		"Crossing the aim origin inside the dead zone keeps the last direction")

	_reset()
	_yard.opponent.position = rig.position + Vector2(184, 52)
	var chest: Sprite2D = _yard.opponent.get_part(&"torso")
	var target := chest.to_global(chest.get_rect().get_center())
	var window_size := root.size
	root.size = Vector2i(1056, 640)
	await process_frame
	# Apply the panned, zoomed camera's canvas transform explicitly. A
	# headless viewport can defer Camera2D updates until a rendered frame.
	var view := root.canvas_transform
	root.canvas_transform = Transform2D(Vector2(1.28, 0), Vector2(0, 1.28), Vector2(-280, -180))
	var viewport_position := _yard.get_canvas_transform() * target
	_click(viewport_position, MOUSE_BUTTON_LEFT)
	_yard.tick(0.58, Vector2.ZERO, false)
	_check(_released.size() == 1 and _follows_aim(_released[0].direction, _released[0].aim_origin, target)
		and _yard.snapshot().opponent_health == 81,
		"A low-FPS click uses the camera-transformed aim direction and hits a new depth")
	root.canvas_transform = view
	root.size = window_size

	_reset()
	var backward_target := rig.global_position + Vector2(330, -100)
	_yard.motion.aim_at(backward_target)
	var before := rig.position
	_yard.tick(0.14, Vector2.LEFT, false)
	var ready: bool = _yard.request_pistol()
	_yard.tick(STEP, Vector2.LEFT, false)
	var duplicate_blocked: bool = not _yard.request_pistol() and not _yard.request_spell()
	for frame in 9:
		_yard.tick(STEP, Vector2.LEFT, false)
	var during: Dictionary = _yard.motion.snapshot()
	var muzzle_rises: bool = not _released.is_empty() and rig.pistol_direction().y < _released[0].direction.y
	_check(_pistol_offhand_behind_torso(rig), "The pistol offhand stays behind the torso during recoil")
	_yard.tick(0.25, Vector2.LEFT, false)
	_check(ready and duplicate_blocked and muzzle_rises and during.pistol_recoil > 0.0 and during.facing == 1
		and rig.position.x < before.x - 12.0 and _follows_aim(rig.pistol_direction(), rig.to_global(PISTOL.AIM_ORIGIN), backward_target),
		"The player backpedals, fires once, recoils and returns to the moving aim")

	for loadout: StringName in [&"near", &"greatsword"]:
		for side: float in [1.0, -1.0]:
			_reset()
			_yard.set_loadout(loadout)
			var walk_target := rig.global_position + Vector2(250.0 * side, -105.0)
			_yard.motion.aim_at(walk_target)
			_yard.tick(0.16, Vector2.ZERO, false)
			var idle_facing: int = _yard.motion.facing()
			var start_x := rig.position.x
			_yard.tick(0.24, Vector2(-side, 0.0), false)
			var walking: Dictionary = _yard.motion.snapshot()
			var started_attack: bool = _yard.request_attack(&"", &"", -side)
			_check(idle_facing == int(side) and walking.state == &"walk" and walking.facing == int(side)
				and (start_x - rig.position.x) * side > 12.0 and started_attack and _yard.motion.facing() == int(side),
				"%s faces the cursor while idle, backpedaling and starting a melee attack" % loadout)

	for kind: StringName in [&"pistol", &"fire", &"ice", &"lightning"]:
		_reset()
		var wall: float = _yard._floor.wall_x(1)
		rig.position = Vector2(206, 577)
		_yard.opponent.position = Vector2(wall - 85.0, rig.position.y)
		var normal_view := root.canvas_transform
		root.canvas_transform = Transform2D(Vector2(2, 0), Vector2(0, 2), Vector2(-200, -600))
		var outside := not root.get_visible_rect().has_point(_yard.get_canvas_transform() * _yard.opponent.position)
		var cursor := rig.global_position + Vector2(162, -93)
		if kind == &"pistol":
			chest = _yard.opponent.get_part(&"torso")
			var origin := rig.to_global(PISTOL.AIM_ORIGIN)
			cursor = origin + origin.direction_to(chest.to_global(chest.get_rect().get_center())) * 162.0
		_yard.motion.aim_at(cursor)
		var started: bool = _yard.request_pistol() if kind == &"pistol" else _yard.set_spell(kind) and _yard.request_spell()
		_yard.tick(0.28, Vector2.ZERO, false)
		_yard.motion.aim_at(rig.global_position + Vector2(-140, -204))
		_yard.tick(3.4, Vector2.ZERO, false)
		var damage: int = BOOK.projectile(kind).damage
		_check(outside and started and _released.size() == 1 and _release_matches_aim(kind, cursor)
			and _yard.snapshot().opponent_health == 100 - damage,
			"%s travels beyond the cursor, camera and old range with its release aim fixed" % kind)
		root.canvas_transform = normal_view
		_reset()
		_yard.opponent.position = rig.position + Vector2(-150, -30)
		cursor = rig.global_position + Vector2(310, -96)
		_yard.motion.aim_at(cursor)
		if kind == &"pistol":
			_yard.request_pistol()
		else:
			_yard.set_spell(kind)
			_yard.request_spell()
		_yard.tick(3.4, Vector2.ZERO, false)
		_check(_impacts.size() == 1 and absf(_impacts[0].x - (wall - BOOK.projectile(kind).radius)) < 0.4,
			"%s hits the far terrain boundary when it misses every target" % kind)
		_reset()
		_yard.opponent.position = rig.position + Vector2(172, -46)
		chest = _yard.opponent.get_part(&"torso")
		target = chest.to_global(chest.get_rect().get_center())
		_yard.motion.aim_at(target)
		if kind == &"pistol":
			_yard.request_pistol()
		else:
			_yard.set_spell(kind)
			_yard.request_spell()
		_yard.tick(1.05, Vector2.ZERO, false)
		_check(_released.size() == 1 and _release_matches_aim(kind, target)
			and _yard.snapshot().opponent_health == 100 - damage,
			"%s follows the cursor into depth and hits the aimed chest" % kind)

	_reset()
	var east: float = _yard._floor.wall_x(1)
	rig.position.x = east - 16.0
	_yard.opponent.position = rig.position + Vector2(72, 0)
	_yard.motion.aim_at(rig.position + Vector2(350, -90))
	_yard.request_pistol()
	_yard.tick(0.5, Vector2.ZERO, false)
	_check(_impacts.size() == 1 and _impacts[0].x < east and _yard.snapshot().opponent_health == 100,
		"A muzzle through a near wall cannot create a bullet outside it")

	_reset()
	Input.action_press(&"yard_down")
	_click(Vector2(770, 475), MOUSE_BUTTON_LEFT)
	Input.action_release(&"yard_down")
	_check(_yard.motion.snapshot().attack == &"kick" and not _yard.request_pistol()
		and not _yard.request_spell() and _released.is_empty(), "S+LMB starts only the front kick")
	_reset()
	_click(Vector2(770, 475), MOUSE_BUTTON_RIGHT)
	_check(not _yard.motion.snapshot().attacking and not _yard.motion.snapshot().shot_pending, "RMB leaves the pistol at ready")
	_yard.request_spell()
	_check(not _yard.request_pistol() and not _yard.request_attack(&"kick"), "A cast blocks simultaneous firing and kicking")
	_yard.tick(0.15, Vector2.ZERO, false)
	_check(rig.get_part(&"far_hand").get_index() > rig.get_part(&"torso").get_index(),
		"Casting with a pistol brings the open casting palm in front of the torso")

	_reset()
	_yard.set_training_stance(&"relaxed")
	_yard.tick(0.18, Vector2.ZERO, false)
	var began: bool = _yard.request_pistol()
	_yard.tick(0.03, Vector2.ZERO, false)
	_yard.motion.receive_hit(DAMAGE.preset(&"hit_reaction"), Vector2.LEFT)
	_yard.tick(0.5, Vector2.ZERO, false)
	_check(began and _released.is_empty(), "An interruption during the raise cancels the unreleased round")

	_reset()
	_yard.opponent.position = rig.position + Vector2(274, 0)
	chest = _yard.opponent.get_part(&"torso")
	_yard.motion.aim_at(chest.to_global(chest.get_rect().get_center()))
	_yard.request_pistol()
	_yard.tick(0.028, Vector2.ZERO, false)
	_yard.motion.receive_hit(DAMAGE.preset(&"hit_reaction"), Vector2.LEFT)
	_yard.tick(0.55, Vector2.ZERO, false)
	_check(_released.size() == 1 and _yard.snapshot().opponent_health == 81,
		"An interruption after release leaves the existing round in flight")

	_check_both_hands(rig)
	_check_chest(rig)
	_reset()
	_yard.set_debug_panel_visible(true)
	await process_frame
	var panel: Control = _yard.get_node(^"%DebugPanel")
	_click(panel.get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
	_yard.tick(0.33, Vector2.ZERO, false)
	_check(_released.is_empty(), "A click in Training Tools does not shoot")
	_yard.free()
	print("Ranged combat verification: %d failures." % _failures)
	quit(0 if _failures == 0 else 1)


func _check_both_hands(rig: EmberGuard) -> void:
	for facing: int in [1, -1]:
		_reset()
		_yard.set_loadout(&"dual_pistols")
		_yard.motion.aim_at(rig.to_global(PISTOL.AIM_ORIGIN) + Vector2(250 * facing, 0))
		_yard.tick(0.2, Vector2.ZERO, false)
		_check(absf(rig.pistol_origin(&"far").y - rig.pistol_origin().y) > 9.0
			and rig.pistol_direction(&"far").dot(rig.pistol_direction()) > 0.9999,
			"Level aim separates both barrels while keeping their shots parallel")
		var target := rig.global_position + Vector2(200 * facing, -136)
		_yard.motion.aim_at(target)
		_yard.tick(0.2, Vector2.ZERO, false)
		var direction := rig.pistol_direction()
		var steady := true
		for offset: Vector2 in [Vector2(30, -158), Vector2(-21, -60), Vector2(37, -2), Vector2(-37, -2), Vector2(0, -104), Vector2(-19, -106)]:
			_yard.motion.aim_at(rig.global_position + offset)
			_yard.tick(STEP, Vector2.ZERO, false)
			for side: StringName in EmberGuard.SIDES:
				steady = steady and _extended(rig, side) and rig.pistol_direction(side).dot(direction) > 0.9999
		_check(steady and _yard.motion.facing() == facing, "Both arms keep full extension and heading over the body facing %d" % facing)
		var mouse := _yard.get_canvas_transform() * target
		_click(mouse, MOUSE_BUTTON_RIGHT)
		_click(mouse, MOUSE_BUTTON_LEFT)
		_yard.tick(STEP, Vector2.ZERO, false)
		_check(_released.size() == 2 and _released[0].from.distance_to(rig.pistol_origin(&"far")) < 0.04
			and _released[1].from.distance_to(rig.pistol_origin(&"near")) < 0.04
			and not _yard.request_pistol(&"near") and not _yard.request_pistol(&"far"),
			"RMB and LMB fire independently from the two actual muzzles facing %d" % facing)
		_yard.tick(0.04, Vector2.ZERO, false)
		_check(_extended(rig, &"near") and _extended(rig, &"far"), "Recoil keeps both elbows extended")
		_yard.tick(0.36, Vector2.ZERO, false)
		_yard.set_spell(&"fire")
		_yard.request_spell()
		_yard.tick(0.18, Vector2.ZERO, false)
		var cast_heading := rig.spell_direction()
		_yard.motion.aim_at(rig.global_position + Vector2(36 * facing, -4))
		_yard.tick(0.05, Vector2.ZERO, false)
		_check(_extended(rig, &"far") and rig.spell_direction().dot(direction) > 0.9999,
			"Moving the cursor to the front boot keeps the casting arm steady")
		_yard.motion.aim_at(rig.global_position + Vector2(-17 * facing, -91))
		_yard.tick(0.04, Vector2.ZERO, false)
		_check(_extended(rig, &"far") and _extended(rig, &"near")
			and _released.size() == 3 and _released[2].kind == &"fire"
			and rig.spell_direction().dot(direction) > 0.9999 and cast_heading.dot(direction) > 0.99,
			"Casting from dual pistols holds a steady open hand over a close cursor")
		_yard.tick(0.39, Vector2.ZERO, false)
		_check(rig.get_part(&"far_item").global_position.distance_to(rig.get_grip_point(&"far").global_position) < 0.05,
			"The casting hand regrips its own pistol")
	for side: StringName in EmberGuard.SIDES:
		_reset()
		var main := side == &"near"
		_yard.set_loadout(&"pistol_falchion" if main else &"falchion_pistol")
		var blade := &"far" if main else &"near"
		_click(Vector2(846, 450), MOUSE_BUTTON_LEFT if main else MOUSE_BUTTON_RIGHT)
		_yard.tick(0.36, Vector2.ZERO, false)
		_click(Vector2(846, 450), MOUSE_BUTTON_RIGHT if main else MOUSE_BUTTON_LEFT)
		_yard.tick(0.09, Vector2.ZERO, false)
		_check(_released.size() == 1 and _yard.motion.snapshot().attack_side == blade
			and rig.weapon_segment(side).is_empty() and _extended(rig, side),
			"Mixed loadout fires the %s pistol and swings the %s falchion" % [side, blade])


func _extended(rig: EmberGuard, side: StringName) -> bool:
	var joints: Dictionary = rig.diagnostics().joints
	var shoulder: Vector2 = joints[str(side) + "_upper_arm"]
	var wrist: Vector2 = joints[str(side) + "_hand"]
	return shoulder.distance_to(wrist) > EmberGuard.UPPER_ARM + EmberGuard.FOREARM - 0.06


func _check_chest(rig: EmberGuard) -> void:
	var chest: Node2D = _yard.chest
	for facing: int in [1, -1]:
		_reset()
		_yard.set_loadout(&"near")
		_check(not _yard.request_chest(), "Out of reach the chest stays closed")
		rig.position = chest.global_position + Vector2(-66 * facing, 4)
		var enter := InputEventAction.new()
		enter.action = &"yard_passage"
		enter.pressed = true
		root.push_input(enter, true)
		enter.pressed = false
		root.push_input(enter, true)
		_yard.tick(0.40, Vector2.ZERO, false)
		_check(not _yard.equipment_stand.get_node(^"Interaction").visible,
			"The Workshop prompt stays clear of the chest animation")
		_check(_yard.motion.snapshot().state == &"loot" and _yard.motion.facing() == facing and not chest.is_open()
			and rig.diagnostics().joints.near_shin.y > -16.0 and not _yard.request_spell()
			and not _yard.request_attack() and not _yard.request_chest(), "Enter kneels before opening, facing %d" % facing)
		_yard.tick(0.19, Vector2.ZERO, false)
		_check(chest.is_open() and chest.has_loot() and rig.held_item(&"far").is_empty(), "The lid opens before the weapon leaves")
		_yard.tick(0.25, Vector2.ZERO, false)
		_check(not chest.has_loot() and rig.held_item(&"far") == &"pistol"
			and rig.get_part(&"far_item").visible, "The pistol follows the grasping hand")
		_yard.tick(0.60, Vector2.ZERO, false)
		_check(_yard.motion.snapshot().state == &"idle" and rig.held_item(&"near") == &"falchion"
			and not _yard.request_chest(), "Standing up preserves the sword and prevents a second claim")
		_yard.tick(0.31, Vector2(-facing, 0), false)
		_check(not chest.is_open() and chest.has_loot(), "Walking out of reach closes and refills the test chest")
		_yard.tick(0.27, Vector2(facing, 0), false)
		var reopened: bool = _yard.request_chest()
		_yard.tick(1.6, Vector2.ZERO, false)
		_check(reopened and not chest.has_loot() and _yard.snapshot().loadout == &"dual_pistols",
			"Returning for another pistol fills the other hand")
	_reset()
	_yard.set_loadout(&"greatsword")
	rig.position = chest.global_position + Vector2(0, 30)
	_yard.request_chest()
	_yard.tick(2.65, Vector2.ZERO, false)
	_check(_yard.motion.snapshot().state == &"idle" and _yard._floor.contains(rig.position)
		and rig.held_item(&"near") == &"pistol" and rig.held_item(&"far").is_empty(),
		"An approach from the front navigates around the chest and replaces a two-handed weapon")
	_reset()
	_yard.set_loadout(&"dual")
	rig.position = chest.global_position + Vector2(66, 4)
	_yard.request_chest()
	_yard.tick(0.55, Vector2.ZERO, false)
	_yard.motion.receive_hit(DAMAGE.preset(&"hit_reaction"), Vector2.LEFT)
	_yard.tick(0.81, Vector2.ZERO, false)
	_check(chest.has_loot() and rig.held_item(&"far") == &"falchion" and rig.get_part(&"far_item").visible,
		"An interrupted pickup restores the weapons and leaves the loot available")


func _reset() -> void:
	_yard.set_debug_panel_visible(false)
	_yard.reset_training()
	_yard.set_training_target(&"opponent")
	_yard.guard.position = Vector2(595, 548)
	_yard.opponent.position = Vector2(807, 548)
	_yard.set_loadout(&"pistol")
	_yard.set_training_stance(&"combat")
	_yard.tick(0.2, Vector2.ZERO, false)
	_released.clear()
	_impacts.clear()


func _record(kind: StringName, from: Vector2, facing: int, _remaining: float) -> void:
	_released.append({&"kind": kind, &"from": from, &"facing": facing, &"direction": _yard.motion.ranged_direction(kind),
		&"aim_origin": _yard.guard.to_global(PISTOL.AIM_ORIGIN)})


func _release_matches_aim(kind: StringName, target: Vector2) -> bool:
	var shot := _released[0]
	if kind == &"pistol":
		return _follows_aim(shot.direction, shot.aim_origin, target)
	return _crosshair_hit(shot.from, shot.direction, target, 0.8)


func _follows_aim(direction: Vector2, origin: Vector2, target: Vector2) -> bool:
	return direction.dot(origin.direction_to(target)) > 0.9998


func _crosshair_hit(origin: Vector2, axis: Vector2, target: Vector2, tolerance: float) -> bool:
	var offset := target - origin
	return absf(axis.cross(offset)) <= tolerance and axis.dot(offset) >= 0.0


func _hand_paint(rig: EmberGuard, layers: Array) -> Array:
	var paint: Array = []
	for id: StringName in layers:
		var part := rig.get_part(id)
		paint.append([part.texture, part.offset])
	return paint


func _pistol_offhand_behind_torso(rig: EmberGuard) -> bool:
	var torso := rig.get_part(&"torso").get_index()
	for id: StringName in [&"far_upper_arm", &"far_pauldron", &"far_forearm", &"far_bracer", &"far_hand"]:
		if rig.get_part(id).get_index() >= torso:
			return false
	return true


func _registered_grip(rig: EmberGuard) -> bool:
	var socket := rig.get_grip_point(&"near")
	var item := rig.get_part(&"near_item")
	var center := item.to_global(item.offset + PISTOL.PAINT.pivot_px)
	var axis := (item.to_global(item.offset + PISTOL.PAINT.end_px) - center).normalized()
	var thumb := rig.get_part(&"near_thumb")
	var fingers := rig.get_part(&"near_fingers")
	return center.distance_to(socket.global_position) < 0.04 and axis.dot(socket.global_transform.x.normalized()) > 0.9999 \
		and thumb.get_index() < item.get_index() and item.get_index() < fingers.get_index()


func _click(at: Vector2, button: MouseButton) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.position = at
	event.pressed = true
	root.push_input(event, true)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event, true)


func _check(ok: bool, message: String) -> void:
	if ok:
		print("PASS ", message)
	else:
		_failures += 1
		push_error(message)
