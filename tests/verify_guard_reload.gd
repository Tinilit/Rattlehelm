extends SceneTree
## Exercise real releases and painted poses, including large frames across reload boundaries.

const GUARD := preload("res://actors/ember_guard/EmberGuard.tscn")
const YARD := preload("res://game/Main.tscn")
const MOTION := preload("res://actors/ember_guard/guard_motion.gd")
const DAMAGE := preload("res://actors/ember_guard/guard_damage_profile.gd")
const AREA := preload("res://actors/ember_guard/guard_walkable_area.gd")
const GUNS := preload("res://actors/ember_guard/guard_firearms.gd")
const GAIT := preload("res://actors/ember_guard/guard_locomotion.gd")
const TICK := 1.0 / 120.0
const RIFLE_CAPACITY := 30
const RIFLE_RESERVE := 120
const LIGHT_RESERVE := 112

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
	_check_pose(&"shotgun", &"", -1)
	_check_pose(GUNS.LAUNCHER, &"", 1)
	_check_pose(GUNS.LAUNCHER, &"", -1)
	for facing in [1, -1]:
		_check_pose(GUNS.MUSKET, &"", facing)
		_check_pose(GUNS.CROSSBOW, &"", facing)
		_check_pose(GUNS.RAILGUN, &"", facing)
		_check_pose(GUNS.SAWED_OFF, GUNS.SAWED_OFF, facing)
		_check_pose(GUNS.FLAMETHROWER, &"", facing)
		_check_pose(GUNS.HAND_LAUNCHER, &"", facing)
		_check_pose(&"falchion", GUNS.HAND_LAUNCHER, facing)
		_check_pose(GUNS.HAND_LAUNCHER, GUNS.HAND_LAUNCHER, facing)
	_check_pose(&"tesla", &"", 1)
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


# Simulate prior shooting without selling starter supplies for future tests.
func _leave_reserve(remaining: int) -> void:
	var gun := _rig.held_item(&"near")
	var magazine := _motion.ammo(&"near")
	for i in magazine.reserve - remaining:
		_motion.consume_round(&"near")
		_motion.ammunition().refill(&"near", gun)


func _check_magazines() -> void:
	_equip(GUNS.CROSSBOW)
	var first: Dictionary = _motion.ammo(&"near")
	_expect(first.capacity == 1 and first.type == &"bolt" and _motion.request_shot(), "One quarrel fits the rail")
	_motion.advance(1.2, 0, false)
	_expect(_shots == [&"near"] and not _motion.request_shot() and _motion.request_reload(), "An empty crossbow waits for R")
	_motion.advance(1.2, 1, true)
	_expect(_motion.ammo(&"near").loaded == 1 and _motion.ammo(&"near").reserve == first.reserve - 1,
		"The running reload seats exactly one spare bolt")
	_equip(GUNS.MUSKET)
	_expect(_motion.ammo(&"near").capacity == 1 and _motion.ammo(&"near").type == &"rifle_round"
		and not _motion.set_trigger(&"near", true) and _motion.request_shot(),
		"The musket starts with a single heavy round and requires a deliberate shot")
	_motion.advance(1.4, 0, false)
	_expect(_shots == [&"near"] and _motion.ammo(&"near").loaded == 0 and not _motion.request_shot()
		and not _motion.is_reloading() and _motion.request_reload(), "An empty musket waits for R")
	_motion.advance(1.2, 1, true)
	_expect(_shots.size() == 1 and _motion.ammo(&"near").loaded == 1 and _motion.ammo(&"near").reserve == RIFLE_RESERVE - 1,
		"Reloading on the move chambers exactly one musket round")
	_rig.equip_hand(&"near", GUNS.RIFLE)
	_expect(_motion.ammo(&"near").loaded == RIFLE_CAPACITY and _motion.ammo(&"near").reserve == RIFLE_RESERVE - 1,
		"Switching to the Ember Rifle uses the same reserve without creating more rounds")
	_equip(&"pistol", &"pistol")
	_expect(_motion.ammo(&"near").loaded == 6 and _motion.snapshot().ammo.far.reserve == LIGHT_RESERVE
		and not _motion.request_reload(), "Pistols start full and cannot spend a full reload")
	_motion.request_shot(&"near")
	_motion.advance(0.37, 0, false)
	var hud := _motion.snapshot()
	hud.ammo.near.loaded = 100
	_expect(_motion.ammo(&"near").loaded == 5 and _motion.ammo(&"far").loaded == 6
		and _shots == [&"near"], "Each release consumes exactly one round in the firing hand and HUD data is detached")
	_rig.equip_hand(&"near", &"smg")
	_expect(_motion.ammo(&"near").loaded == 14 and _motion.ammo(&"near").reserve == LIGHT_RESERVE,
		"SMG has its own magazine and shares the pistol reserve")
	_rig.equip_hand(&"near", &"pistol")
	_motion.reset(-1)
	_expect(_motion.ammo(&"near").loaded == 5 and _motion.consume_round(&"far")
		and _motion.ammo(&"far").loaded == 5, "Switches and room resets preserve partial magazines in both hands")
	var store := _motion.ammunition()
	_motion.reset_ammo()
	_expect(store == _motion.ammunition() and _motion.ammo(&"near").loaded == 6
		and _motion.ammo(&"far").loaded == 6, "A new run restores ammunition without detaching the backpack")
	_equip(&"tesla")
	_motion.set_trigger(&"near", true)
	_motion.advance(0.44, 0, false)
	_expect(_motion.trigger_held(&"near") and not _motion.trigger_held(&"far") and _shots.size() == 3
		and _motion.ammo(&"near").loaded == 7, "Each Tesla pulse uses one cell")
	_motion.advance(2.0, 1, true)
	_expect(_shots.size() == 10 and not _motion.trigger_held(&"near") and not _motion.request_shot()
		and _motion.request_reload(), "An empty Tesla stops its arc and accepts a manual running reload")
	_motion.advance(1.2, 1, true)
	_expect(_shots.size() == 11 and _motion.ammo(&"near").loaded == 9 and _motion.ammo(&"near").reserve == 60,
		"Tesla resumes on a held trigger after reloading ten cells")
	_motion.cancel_triggers()
	_rig.equip_hand(&"near", GUNS.RAILGUN)
	_motion.reset()
	_expect(_motion.ammo(&"near").capacity == 1 and _motion.ammo(&"near").reserve == 60
		and _motion.consume_round(&"near") and not _motion.consume_round(&"near") and _motion.request_reload(),
		"Railgun has a single shot and shares the Tesla stack without a second starter reserve")
	_motion.advance(1.2, 0, false)
	_expect(_motion.ammo(&"near").loaded == 1 and _motion.ammo(&"near").reserve == 10,
		"A manual Railgun reload consumes exactly 50 cells")
	_expect(_motion.consume_round(&"near") and not _motion.request_reload()
		and not store.can_reload(&"near", GUNS.RAILGUN), "A partial stack cannot load a Railgun")
	_rig.equip_hand(&"near", GUNS.TESLA)
	_expect(_motion.ammo(&"near").loaded == 9 and _motion.ammo(&"near").reserve == 10,
		"Tesla keeps its own magazine while spending cells from the same stack")
	_equip(GUNS.SHOTGUN)
	var shells: int = _motion.ammo(&"near").reserve
	_rig.equip_hand(&"near", GUNS.SAWED_OFF)
	_expect(_motion.ammo(&"near").reserve == shells and _motion.ammo(&"near").type == &"shell"
		and _motion.ammo(&"near").capacity == 2 and _motion.consume_round(&"near")
		and _motion.consume_round(&"near") and not _motion.consume_round(&"near"),
		"The Sawed-Off shares the shotgun reserve and holds exactly two shells")


func _check_interruption() -> void:
	_equip(&"pistol", &"falchion")
	_motion.set_stance(&"relaxed")
	_motion.advance(0.2, 0, false)
	_motion.request_shot()
	_motion.advance(0.025, 0, false)
	_motion.cancel_triggers()
	_expect(_motion.ammo(&"near").loaded == 6 and _shots.is_empty(), "A cancelled raise costs no round")
	_motion.request_shot()
	_motion.advance(0.3, 0, false)
	_expect(_motion.request_reload() and not _motion.request_jump() and not _motion.request_attack()
		and not _motion.request_cast(&"lightning") and not _motion.request_shot() and not _motion.cancel_recovery(),
		"Reload owns both hands and cannot fire, switch weapons or cast")
	_motion.advance(0.65, 0, false)
	_motion.request_dash(Vector2.RIGHT)
	_motion.advance(0.5, 0, false)
	_expect(not _motion.is_reloading() and _motion.ammo(&"near").loaded == 5 and _motion.ammo(&"near").reserve == LIGHT_RESERVE,
		"Dash interruption transfers no ammunition")
	_motion.request_reload()
	_motion.advance(_motion.snapshot().state_duration - TICK, 1, true)
	_motion.receive_hit(DAMAGE.preset(&"hit_reaction"), Vector2.LEFT)
	_motion.advance(1.4, 0, false)
	_expect(not _motion.is_reloading() and _motion.ammo(&"near").loaded == 5 and _motion.ammo(&"near").reserve == LIGHT_RESERVE,
		"Even a late hit on a running reload leaves both counts intact")


func _check_movement() -> void:
	for running: bool in [false, true]:
		_check_stride(running)
	_equip(&"rifle")
	_motion.consume_round(&"near")
	var start := _rig.position
	var before := _motion.ammo(&"near")
	_motion.request_reload()
	_motion.aim_at(start + Vector2(-210, -125))
	_motion.advance(0.46, 0, false)
	_expect(_motion.is_reloading() and _rig.position == start, "Changing aim alone does not cancel the kneel")
	var previous: Vector2 = _rig.diagnostics().hands.far.grip
	var largest := 0.0
	for i in 24:
		_motion.advance(TICK, 1, true)
		var grip: Vector2 = _rig.diagnostics().hands.far.grip
		largest = maxf(largest, previous.distance_to(grip))
		previous = grip
	var state := _motion.snapshot()
	_expect(state.state == &"reload" and state.locomotion_state == &"run" and state.reload_progress > 0.60
		and _rig.position.x > start.x and state.facing == -1 and not _motion.request_reload()
		and _motion.ammo(&"near") == before and largest < 10.0 and _rig.diagnostics().joints.pelvis.y < -45.0,
		"Starting a backward run raises the knee without restarting the reload (max grip step %.1f)" % largest)
	_motion.advance(0.15, 0, true)
	var upright: bool = _motion.is_reloading() and _rig.diagnostics().joints.pelvis.y < -49.0
	_motion.aim_at(_rig.position + Vector2(180, -90))
	_motion.advance(0.50, -1, false)
	_expect(upright and _motion.snapshot().state == &"walk" and _motion.facing() == 1
		and _motion.ammo(&"near").loaded == RIFLE_CAPACITY and _motion.ammo(&"near").reserve == RIFLE_RESERVE - 1
		and _rig.two_hand_socket(&"far").distance_to(_rig.get_grip_point(&"far").global_position) < 0.05,
		"Stopping, turning and walking preserve progress and restore the support grip")
	_equip(&"smg", &"pistol")
	var floor_area := AREA.new(Rect2(_rig.position - Vector2(300, 300), Vector2(600, 600)))
	_motion.consume_round(&"near")
	_motion.consume_round(&"far")
	_motion.request_reload()
	_motion.advance(_motion.snapshot().state_duration - TICK, 0, false)
	start = _rig.position
	_motion.advance_2d(0.20, Vector2.DOWN, false, floor_area)
	_expect(_motion.snapshot().state == &"walk" and _rig.position.y > start.y
		and _motion.ammo(&"near").loaded == 14 and _motion.ammo(&"far").loaded == 6
		and _motion.ammo(&"near").reserve == LIGHT_RESERVE - 2 and _motion.ammo(&"far").reserve == LIGHT_RESERVE - 2,
		"Depth movement on the last frame completes both magazines from a shared reserve")
	_motion.advance(0.3, 0, false)
	_motion.consume_round(&"near")
	_motion.request_reload()
	_motion.hitstop(0.05)
	_motion.advance(TICK, -1, false)
	_expect(_motion.is_reloading() and _motion.snapshot().reload_progress == 0.0,
		"Movement during hitstop never cancels or advances reload")
	var wall := _rig.position.x
	_motion.advance(0.45, -1, false, Vector2(wall, wall + 100.0))
	var blocked := _motion.is_reloading() and _rig.position.x == wall
	_motion.advance(0.80, 1, true, Vector2(wall, wall + 250.0))
	_expect(blocked and not _motion.is_reloading() and _rig.position.x > wall and _motion.ammo(&"near").reserve == LIGHT_RESERVE - 3,
		"Reload respects a solid wall and continues when running away")


func _check_stride(running: bool) -> void:
	_equip(&"rifle")
	var other := GUARD.instantiate() as EmberGuard
	root.add_child(other)
	other.position = _rig.position
	other.equip_hand(&"near", &"rifle")
	var control := MOTION.new(other)
	control.configure_player(1.35, 0.18, 0.60, 640.0)
	for motion: MOTION in [_motion, control]:
		motion.advance(.25, 1.0, running)
	_motion.set_trigger(&"near", true)
	for motion: MOTION in [_motion, control]:
		motion.advance(.17, 1.0, running)
	var started := _motion.request_reload()
	var largest := 0.0
	var stable := started and _shots.size() == 2
	var support_travel := 0.0
	var duration: float = _motion.snapshot().state_duration
	for i in ceili(duration / TICK) + 10:
		if i == 20:
			_motion.set_trigger(&"near", false)
		_motion.advance(TICK, 1.0, running)
		control.advance(TICK, 1.0, running)
		var state := _motion.snapshot()
		stable = stable and absf(state.plane_velocity.x - GAIT.speed(running) * 1.35) < 0.1 \
			and _rig.position.distance_to(other.position) < 0.02 and _shots.size() == 2
		var reload_feet := _rig.kick_entry()
		var control_feet := other.kick_entry()
		for side in EmberGuard.SIDES:
			largest = maxf(largest, reload_feet[side].point.distance_to(control_feet[side].point))
		var gun := _rig.get_part(&"near_item")
		var fore_end := gun.to_global(gun.offset + GUNS.SUPPORT)
		support_travel = maxf(support_travel, fore_end.distance_to(_rig.get_grip_point(&"far").global_position))
	_expect(stable and largest < 0.02 and support_travel > 20.0 and _motion.ammo(&"near").loaded == RIFLE_CAPACITY
		and _motion.snapshot().state == (&"run" if running else &"walk"),
		"Reload during a burst keeps normal %s velocity and boot tracks (error %.3f)" % ["run" if running else "walk", largest])
	other.free()


func _check_automatic() -> void:
	_equip(&"rifle")
	_motion.set_trigger(&"near", true)
	_motion.advance(3.0, 0, false)
	_expect(_shots.size() == 24 and _motion.ammo(&"near").loaded == RIFLE_CAPACITY - 24,
		"The rifle still fires eight rounds per second beyond the former magazine limit")
	# Leave the trigger down for longer than a complete reload after the last round.
	_motion.advance(2.0, 0, false)
	_expect(_shots.size() == RIFLE_CAPACITY and not _motion.is_reloading() and _motion.ammo(&"near").loaded == 0
		and _motion.ammo(&"near").reserve == RIFLE_RESERVE and _motion.snapshot().can_switch_stance
		and _rig.diagnostics().expression == &"neutral" and not _motion.request_shot(),
		"Holding an empty rifle never reloads, fires or locks the stance")
	_expect(_motion.request_reload(), "Explicit input starts a kneeling reload on an empty gun")
	_motion.advance(1.22, 0, false)
	_expect(_shots.size() == RIFLE_CAPACITY + 2 and _motion.ammo(&"near").loaded == RIFLE_CAPACITY - 2
		and _motion.ammo(&"near").reserve == RIFLE_RESERVE - RIFLE_CAPACITY,
		"Automatic fire resumes across a long frame only after the manual reload completes")
	_equip(&"rifle")
	_motion.set_trigger(&"near", true)
	_motion.advance(.17, 0, false)
	_motion.request_reload()
	_motion.advance(0.4, 0, false)
	_motion.set_trigger(&"near", false)
	_motion.advance(1.2, 0, false)
	_expect(_shots.size() == 2 and _motion.ammo(&"near").reserve == RIFLE_RESERVE - 2, "Releasing during manual reload prevents a new burst")
	_equip(&"smg")
	for i in 13:
		_motion.consume_round(&"near")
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
	_motion.advance(0.4, -1, true)
	_motion.request_dash(Vector2.LEFT)
	_motion.advance(1.25, 0, false)
	_expect(not _motion.is_reloading() and _shots.size() == 1 and _motion.ammo(&"near").loaded == 0
		and _motion.ammo(&"near").reserve == LIGHT_RESERVE, "A dry trigger never restarts a running reload interrupted by a dash")
	_motion.set_trigger(&"near", true)
	_motion.request_reload()
	_motion.cancel_triggers()
	_motion.advance(1.4, 0, false)
	_expect(_shots.size() == 1 and not _motion.trigger_held(&"near") and _motion.ammo(&"near").loaded == 14,
		"Focus loss cancels resumption without duplicating the final shot")
	_equip(&"smg", &"smg")
	_leave_reserve(8)
	for side in EmberGuard.SIDES:
		_motion.set_trigger(side, true)
	_motion.advance(1.6, -1, false)
	_motion.request_reload()
	_motion.advance(1.12, -1, false)
	_expect(_shots.size() == 29 and _motion.ammo(&"near").loaded == 7 and _motion.ammo(&"far").loaded == 0
		and _motion.trigger_held(&"near") and not _motion.trigger_held(&"far"),
		"One light stack reloads only the hand receiving rounds and never resumes an empty trigger")


func _check_empty_reserve() -> void:
	_equip(&"pistol")
	_leave_reserve(8)
	# Drain the magazines in uneven batches to leave a partial final refill.
	for size: int in [5, 5]:
		for i in size:
			_motion.consume_round(&"near")
		_motion.request_reload()
		_motion.advance(1.15, 0, false)
	_expect(_motion.ammo(&"near").loaded == 4 and _motion.ammo(&"near").reserve == 0,
		"The last magazine is limited to the remaining reserve")
	for i in 4:
		_motion.request_shot()
		_motion.advance(0.36, 0, false)
	_expect(_shots.size() == 4 and not _motion.request_reload() and not _motion.request_shot()
		and not _motion.consume_round(&"near") and not _motion.is_reloading(),
		"Exhausted guns cannot fire or start an empty reload loop")


func _check_pose(near: StringName, far: StringName, facing: int) -> void:
	_equip(near, far, facing)
	for side in EmberGuard.SIDES:
		if _rig.held_item(side) == GUNS.RAILGUN:
			_motion.set_trigger(side, true)
			_motion.advance(GUNS.RAIL_CHARGE, 0, false)
			_motion.set_trigger(side, false)
		elif _rig.is_firearm(side):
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
			if GUNS.is_long_gun(near):
				var error := _rig.get_grip_point(side).global_position.distance_to(_rig.two_hand_socket(side))
				grip_error = maxf(grip_error, error)
				if side == &"far" and _motion.is_reloading():
					# Measure travel from the fixed fore-end, not the moving hand socket.
					var gun := _rig.get_part(&"near_item")
					var normal := gun.to_global(gun.offset + GUNS.ITEMS[near].grip_px.far)
					support_travel = maxf(support_travel, normal.distance_to(_rig.get_grip_point(side).global_position))
			elif _rig.is_firearm(side):
				grip_error = maxf(grip_error, _rig.get_grip_point(side).global_position.distance_to(_rig.get_part(side + "_item").global_position))
		previous = view
	var transferred := true
	for side in handled:
		var ammo := _motion.ammo(side)
		var used := 0
		for active in handled:
			if _motion.ammo(active).type == ammo.type:
				used += GUNS.shot_cost(_motion.ammo(active).weapon)
		transferred = transferred and ammo.loaded == ammo.capacity and ammo.reserve == GUNS.AMMUNITION[ammo.weapon].y - used
	_expect(started and position_ok and lowest > -11.0 and grip_error < 0.05 and hand_step < 9.0
		and (not GUNS.is_long_gun(near) or support_travel > 20.0) and transferred and handled.size() == count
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
	_expect(yard.snapshot().state == &"reload" and yard.snapshot().ammo.near.loaded == RIFLE_CAPACITY - 1
		and yard.snapshot().reload_progress > 0.3 and yard._ammo.visible, "R starts a visible reload instead of resetting the yard")
	yard.motion.set_trigger(&"near", false)
	yard.tick(0.80, Vector2.UP, false)
	_expect(yard.snapshot().state == &"walk" and yard.snapshot().ammo.near.loaded == RIFLE_CAPACITY
		and yard.snapshot().ammo.near.reserve == RIFLE_RESERVE - 1, "Moving finishes the yard reload and returns to the current gait")
	yard.motion.consume_round(&"near")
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
	_expect(yard.snapshot().ammo.near.loaded == RIFLE_CAPACITY and yard.snapshot().ammo.near.reserve == RIFLE_RESERVE - 2,
		"Focus loss clears the trigger in the actual yard")
	yard._choose_contract(1)
	_expect(yard._in_crypt and yard.snapshot().ammo.near.reserve == RIFLE_RESERVE - 2,
		"Room passage keeps the current reserve")
	_expect(yard.restart_encounter() and yard.snapshot().ammo.near.reserve == RIFLE_RESERVE,
		"Restarting the encounter restores the full reserve")
	yard.guard.position = yard.CRYPT_DOOR
	yard.request_passage()
	yard.motion.consume_round(&"near")
	yard.reset_training(&"opponent")
	var retained: int = yard.snapshot().ammo.near.loaded
	yard.reset_training(&"player")
	_expect(yard.snapshot().room == &"training_yard" and retained == RIFLE_CAPACITY - 1 and yard.snapshot().ammo.near.loaded == RIFLE_CAPACITY,
		"Only the player's training reset replenishes the player's firearm")
	yard.free()


func _expect(ok: bool, label: String) -> void:
	if not ok:
		_failures += 1
		push_error(label)
	else:
		print("PASS ", label)
