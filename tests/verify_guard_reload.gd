extends SceneTree
## Exercise real releases and painted poses, including large frames across reload boundaries.

const GUARD := preload("res://actors/ember_guard/EmberGuard.tscn")
const YARD := preload("res://game/Main.tscn")
const MOTION := preload("res://actors/ember_guard/guard_motion.gd")
const DAMAGE := preload("res://actors/ember_guard/guard_damage_profile.gd")
const AREA := preload("res://actors/ember_guard/guard_walkable_area.gd")
const TICK := 1.0 / 120.0

var _rig: EmberGuard
var _motion: MOTION
var _shots: Array[StringName] = []
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_rig = GUARD.instantiate()
	root.add_child(_rig)
	_motion = MOTION.new(_rig)
	_motion.configure_player(1.35, 0.18, 0.60, 640.0)
	_motion.spell_released.connect(_record_shot)
	_check_magazines()
	_check_interruption()
	_check_movement()
	_check_automatic()
	_check_empty_reserve()
	_check_pose(&"rifle", &"", 1)
	_check_pose(&"pistol", &"", -1)
	_check_pose(&"", &"smg", 1)
	_check_pose(&"smg", &"pistol", -1)
	_check_pose(&"falchion", &"pistol", 1)
	_rig.free()
	_check_yard()
	print("Reload verification: %d failures." % _failures)
	quit(int(_failures > 0))


func _record_shot(_gun: StringName, _origin: Vector2, _facing: int, _left: float) -> void:
	_shots.append(_motion.firing_side())


func _equip(near: StringName, far := &"", facing := 1) -> void:
	_rig.equip_hand(&"near", near)
	_rig.equip_hand(&"far", far)
	_motion.reset(facing)
	_motion.reset_ammo()
	_motion.set_stance(&"combat")
	_motion.advance(0.25, 0.0, false)
	_shots.clear()


func _check_magazines() -> void:
	_equip(&"pistol", &"pistol")
	_expect(_motion.ammo(&"near").loaded == 8 and _motion.snapshot().ammo.far.reserve == 32
		and not _motion.request_reload(), "Pistols start full and cannot spend a full reload")
	_motion.request_shot(&"near")
	_motion.advance(0.37, 0, false)
	var hud := _motion.snapshot()
	hud.ammo.near.loaded = 100
	_expect(_motion.ammo(&"near").loaded == 7 and _motion.ammo(&"far").loaded == 8
		and _shots == [&"near"], "Each release consumes exactly one round in the firing hand and HUD data is detached")
	_rig.equip_hand(&"near", &"smg")
	_expect(_motion.ammo(&"near").loaded == 24 and _motion.ammo(&"near").reserve == 96,
		"SMG has its own magazine and reserve")
	_rig.equip_hand(&"near", &"pistol")
	_motion.reset(-1)
	_expect(_motion.ammo(&"near").loaded == 7 and _motion.consume_execution_round(&"far")
		and _motion.ammo(&"far").loaded == 7, "Switches and room resets preserve partial magazines, executions spend a round")
	_motion.reset_ammo()
	_expect(_motion.ammo(&"near").loaded == 8 and _motion.ammo(&"far").loaded == 8, "A new run restores ammunition")
	_equip(&"tesla")
	_motion.set_trigger(&"near", true)
	_motion.advance(0.44, 0, false)
	_expect(_motion.trigger_held(&"near") and not _motion.trigger_held(&"far") and _shots.size() == 3
		and _motion.ammo(&"near").is_empty() and not _motion.request_reload(), "Tesla pulses at 0.2 s without a ballistic magazine")


func _check_interruption() -> void:
	_equip(&"pistol", &"falchion")
	_motion.set_stance(&"relaxed")
	_motion.advance(0.2, 0, false)
	_motion.request_shot()
	_motion.advance(0.025, 0, false)
	_motion.cancel_triggers()
	_expect(_motion.ammo(&"near").loaded == 8 and _shots.is_empty(), "A cancelled raise costs no round")
	_motion.request_shot()
	_motion.advance(0.3, 0, false)
	_expect(_motion.request_reload() and not _motion.request_jump() and not _motion.request_attack()
		and not _motion.request_cast(&"ice") and not _motion.request_shot() and not _motion.cancel_recovery(),
		"Reload owns both hands and cannot fire, switch weapons or cast")
	_motion.advance(0.65, 0, false)
	_motion.request_dash(Vector2.RIGHT)
	_motion.advance(0.5, 0, false)
	_expect(not _motion.is_reloading() and _motion.ammo(&"near").loaded == 7 and _motion.ammo(&"near").reserve == 32,
		"Dash interruption transfers no ammunition")
	_motion.request_reload()
	_motion.advance(_motion.snapshot().state_duration - TICK, 0, false)
	_motion.receive_hit(DAMAGE.preset(&"hit_reaction"), Vector2.LEFT)
	_motion.advance(1.4, 0, false)
	_expect(not _motion.is_reloading() and _motion.ammo(&"near").loaded == 7 and _motion.ammo(&"near").reserve == 32,
		"Even a late interruption leaves both counts intact")


func _check_movement() -> void:
	_equip(&"rifle")
	_motion.consume_execution_round(&"near")
	var start := _rig.position
	var before := _motion.ammo(&"near")
	_motion.request_reload()
	_motion.aim_at(start + Vector2(-210, -125))
	_motion.advance(0.46, 0, false)
	_expect(_motion.is_reloading() and _rig.position == start, "Changing the aim alone does not cancel the kneel")
	var previous: Vector2 = _rig.diagnostics().hands.far.grip
	_motion.advance(TICK, 1, true)
	var cancelled := _motion.snapshot()
	_expect(cancelled.state == &"run" and cancelled.reload_progress == 0.0 and cancelled.reload_side == &""
		and _rig.position.x > start.x and cancelled.facing == -1 and not _motion.request_reload(),
		"Running cancels immediately, preserves aim and prevents restarting while moving")
	var largest := 0.0
	for i in 20:
		var grip: Vector2 = _rig.diagnostics().hands.far.grip
		largest = maxf(largest, previous.distance_to(grip))
		previous = grip
		_motion.advance(TICK, 1, true)
	_motion.advance(1.4, 0, false)
	_expect(largest < 13.0 and _motion.ammo(&"near") == before and not _motion.is_reloading()
		and _rig.two_hand_socket(&"far").distance_to(_rig.get_grip_point(&"far").global_position) < 0.05,
		"Interrupted rifle support regrips smoothly (max step %.1f) and standing still never restarts the reload" % largest)
	_equip(&"smg", &"pistol")
	var floor_area := AREA.new(Rect2(_rig.position - Vector2(300, 300), Vector2(600, 600)))
	_motion.consume_execution_round(&"near")
	_motion.consume_execution_round(&"far")
	_motion.request_reload()
	_motion.advance(_motion.snapshot().state_duration - TICK, 0, false)
	_motion.advance_2d(0.20, Vector2.DOWN, false, floor_area)
	_expect(_motion.snapshot().state == &"walk" and _motion.ammo(&"near").loaded == 23
		and _motion.ammo(&"far").loaded == 7 and _motion.ammo(&"near").reserve == 96
		and _motion.ammo(&"far").reserve == 32,
		"Depth movement on the last frame cancels both magazines before the transfer")
	_motion.advance(0.3, 0, false)
	_motion.request_reload()
	_motion.hitstop(0.05)
	_motion.advance(TICK, -1, false)
	_expect(not _motion.is_reloading(), "Even movement during hitstop immediately cancels reload")
	_motion.advance(0.1, 0, false)
	var wall := _rig.position.x
	var kneeling := _motion.request_reload()
	_motion.advance(0.3, 0, false)
	_motion.advance(TICK, -1, false, Vector2(wall, wall + 100.0))
	_expect(kneeling and not _motion.is_reloading() and _rig.position.x == wall,
		"Attempted movement into a wall cancels even without a position change")


func _check_automatic() -> void:
	_equip(&"rifle")
	_motion.set_trigger(&"near", true)
	_motion.advance(5.0, 0, false)
	_expect(_shots.size() == 30 and not _motion.is_reloading() and _motion.ammo(&"near").loaded == 0
		and _motion.ammo(&"near").reserve == 120 and _motion.snapshot().can_switch_stance
		and _rig.diagnostics().expression == &"neutral" and not _motion.request_shot(),
		"Holding an empty rifle never reloads, fires or locks the stance")
	_expect(_motion.request_reload(), "Explicit input starts a kneeling reload on an empty gun")
	_motion.advance(1.22, 0, false)
	_expect(_shots.size() == 32 and _motion.ammo(&"near").loaded == 28 and _motion.ammo(&"near").reserve == 90,
		"Automatic fire resumes across a long frame only after the manual reload completes")
	_motion.request_reload()
	_motion.advance(0.4, 0, false)
	_motion.set_trigger(&"near", false)
	_motion.advance(1.2, 0, false)
	_expect(_shots.size() == 32 and _motion.ammo(&"near").reserve == 88, "Releasing during manual reload prevents a new burst")
	_equip(&"smg")
	for i in 23:
		_motion.consume_execution_round(&"near")
	_motion.request_jump()
	_motion.advance(0.25, 0, false)
	_motion.set_trigger(&"near", true)
	_motion.advance(0.16, 0, false)
	_expect(_motion.is_jumping() and not _motion.is_reloading() and not _motion.request_reload() and _shots.size() == 1,
		"An empty aerial weapon cannot reload in the air")
	_motion.advance(1.9, 0, false)
	_expect(not _motion.is_reloading() and _motion.snapshot().visual_height == 0.0 and _shots.size() == 1
		and _motion.ammo(&"near").loaded == 0, "Landing does not start a reload even with the trigger held")
	_motion.request_reload()
	_motion.advance(0.4, 0, false)
	_motion.advance(TICK, -1, false)
	_motion.advance(1.25, 0, false)
	_expect(not _motion.is_reloading() and _shots.size() == 1 and _motion.ammo(&"near").loaded == 0
		and _motion.ammo(&"near").reserve == 96, "A dry trigger never restarts an interrupted reload")
	_motion.set_trigger(&"near", true)
	_motion.request_reload()
	_motion.cancel_triggers()
	_motion.advance(1.4, 0, false)
	_expect(_shots.size() == 1 and not _motion.trigger_held(&"near") and _motion.ammo(&"near").loaded == 24,
		"Focus loss cancels resumption without duplicating the final shot")


func _check_empty_reserve() -> void:
	_equip(&"pistol")
	# Drain the magazines in uneven batches to leave a partial final refill.
	for size: int in [7, 7, 7, 7, 6]:
		for i in size:
			_motion.consume_execution_round(&"near")
		_motion.request_reload()
		_motion.advance(1.15, 0, false)
	_expect(_motion.ammo(&"near").loaded == 6 and _motion.ammo(&"near").reserve == 0,
		"The last magazine is limited to the remaining reserve")
	for i in 6:
		_motion.request_shot()
		_motion.advance(0.36, 0, false)
	_expect(_shots.size() == 6 and not _motion.request_reload() and not _motion.request_shot()
		and not _motion.consume_execution_round(&"near") and not _motion.is_reloading(),
		"Exhausted guns cannot fire or start an empty reload loop")


func _check_pose(near: StringName, far: StringName, facing: int) -> void:
	_equip(near, far, facing)
	for side in EmberGuard.SIDES:
		if _rig.is_firearm(side):
			_motion.request_shot(side)
	_motion.advance(0.21, 0, false)
	var origin := _rig.position
	var count := _shots.size()
	var started := _motion.request_reload()
	var duration: float = _motion.snapshot().state_duration
	var position_ok := true
	var previous := _rig.diagnostics()
	var lowest := -INF
	var grip_error := 0.0
	var hand_step := 0.0
	var support_travel := 0.0
	var handled: Array[StringName] = []
	for frame in ceili(duration / TICK) + 4:
		_motion.advance(TICK, 0, false)
		var view := _rig.diagnostics()
		var state := _motion.snapshot()
		lowest = maxf(lowest, view.joints.near_shin.y)
		if state.state == &"reload" and not handled.has(state.reload_side):
			handled.append(state.reload_side)
		position_ok = position_ok and origin.is_equal_approx(_rig.position) and state.facing == facing
		for side in EmberGuard.SIDES:
			var point: Vector2 = view.hands[side].grip
			hand_step = maxf(hand_step, point.distance_to(previous.hands[side].grip))
			if near == &"rifle":
				var error := _rig.get_grip_point(side).global_position.distance_to(_rig.two_hand_socket(side))
				if side == &"near" or not _motion.is_reloading():
					grip_error = maxf(grip_error, error)
				else:
					support_travel = maxf(support_travel, error)
			elif _rig.is_firearm(side):
				grip_error = maxf(grip_error, _rig.get_grip_point(side).global_position.distance_to(_rig.get_part(side + "_item").global_position))
		previous = view
	var transferred := true
	for side in handled:
		var ammo := _motion.ammo(side)
		transferred = transferred and ammo.loaded == ammo.capacity and ammo.reserve == 4 * ammo.capacity - 1
	_expect(started and position_ok and lowest > -11.0 and grip_error < 0.05 and hand_step < 9.0
		and (near != &"rifle" or support_travel > 20.0) and transferred and handled.size() == count
		and _shots.size() == count and not _motion.is_reloading() and previous.joints.pelvis.y < -50.0,
		"%s/%s kneels, works the weapon and stands once (knee %.1f, grip %.3f, hand step %.1f)" %
		[near, far, lowest, grip_error, hand_step])


func _check_yard() -> void:
	var yard := YARD.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_loadout(&"rifle")
	yard.motion.set_trigger(&"near", true)
	yard.tick(0.18, Vector2.ZERO, false)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_R
	key.pressed = true
	root.push_input(key, true)
	key.pressed = false
	root.push_input(key, true)
	yard.tick(0.40, Vector2.ZERO, false)
	_expect(yard.snapshot().state == &"reload" and yard.snapshot().ammo.near.loaded == 29
		and yard.snapshot().reload_progress > 0.3 and yard._ammo.visible, "R starts a visible reload instead of resetting the yard")
	yard.tick(TICK, Vector2.UP, false)
	yard.tick(1.4, Vector2.ZERO, false)
	_expect(yard.snapshot().state == &"idle" and yard.snapshot().ammo.near.loaded == 29
		and yard.snapshot().ammo.near.reserve == 120, "Moving cancels the yard reload and clears its progress")
	var button := InputEventJoypadButton.new()
	button.button_index = JOY_BUTTON_B
	button.pressed = true
	root.push_input(button, true)
	button.pressed = false
	root.push_input(button, true)
	yard.tick(0.4, Vector2.ZERO, false)
	_expect(yard.snapshot().state == &"reload", "B on the controller starts a fresh manual reload")
	yard.motion.set_trigger(&"near", true)
	yard.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	yard.tick(1.0, Vector2.ZERO, false)
	_expect(yard.snapshot().ammo.near.loaded == 30 and yard.snapshot().ammo.near.reserve == 119,
		"Focus loss clears the trigger in the actual yard")
	yard.guard.position = yard.YARD_DOOR
	_expect(yard.request_passage() and yard.snapshot().ammo.near.reserve == 119,
		"Room passage keeps the current reserve")
	_expect(yard.restart_encounter() and yard.snapshot().ammo.near.reserve == 120,
		"Restarting the encounter restores the full reserve")
	yard.guard.position = yard.CRYPT_DOOR
	yard.request_passage()
	yard.motion.consume_execution_round(&"near")
	yard.reset_training(&"opponent")
	var retained: int = yard.snapshot().ammo.near.loaded
	yard.reset_training(&"player")
	_expect(yard.snapshot().room == &"training_yard" and retained == 29 and yard.snapshot().ammo.near.loaded == 30,
		"Only the player's training reset replenishes the player's firearm")
	yard.free()


func _expect(ok: bool, label: String) -> void:
	if not ok:
		_failures += 1
		push_error(label)
	else:
		print("PASS ", label)
