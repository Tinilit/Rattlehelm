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
	_check(rig.held_item(&"far").is_empty() and not rig.equip_hand(&"far", &"pistol")
		and not rig.equip_hand(&"far", &"dagger"), "The pistol is a main-hand item with a free casting hand")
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
