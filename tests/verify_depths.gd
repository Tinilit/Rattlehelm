extends SceneTree
## Walk the real portal -> east gate -> patrol rooms path with a reproducible run.
const MAIN := preload("res://game/Main.tscn")
const Plan := preload("res://game/depth_room.gd")
const FINISH := {&"damage": 1000, &"reaction": &"hit_reaction"}
var yard
var arena
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if ok:
		print("PASS ", label)
	else:
		failures += 1
		push_error(label)


func _step(frames: int) -> void:
	for i in frames:
		yard.tick(1.0 / 60.0, Vector2.ZERO, false)


func _layouts() -> void:
	var widths := {}
	var palettes := {}
	for index in range(2, 102):
		var plan := Plan.new(index, 191)
		var same := Plan.new(index, 191)
		widths[plan.width] = true
		palettes[plan.theme] = true
		var valid := plan.enemies == same.enemies and plan.pits == same.pits and plan.spikes == same.spikes
		valid = valid and plan.enemies.size() >= 5 and not plan.spikes.is_empty() and not plan.pits.is_empty()
		for hazard in plan.pits + plan.spikes:
			valid = valid and plan.bounds.encloses(hazard) and hazard.position.x > Plan.BAY
			valid = valid and hazard.end.x < plan.width - Plan.BAY
			# A player can pass on at least one side without a jump.
			valid = valid and maxf(hazard.position.y - plan.bounds.position.y, plan.bounds.end.y - hazard.end.y) >= 50
			for p in plan.enemies + plan.props:
				valid = valid and not hazard.grow(32).has_point(p)
		if not valid:
			_check(false, "Unsafe plan at depth %d" % index)
			return
	_check(widths.size() >= 4 and palettes.size() == 4, "100 reproducible plans vary and leave safe routes and spawns")


func _run() -> void:
	_layouts()
	yard = MAIN.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_combat_effects(false)
	var restart := yard.get_node(^"%Restart") as Button
	_check(not restart.is_visible_in_tree(), "Restart is hidden on arrival in the Yard")
	yard._stage.run_seed = 191
	yard.guard.position = yard.YARD_DOOR
	_check(yard.request_passage(), "Enter the portal arena")
	arena = yard._encounter
	arena.wave_min = 10
	arena.wave_max = 10
	arena.max_demons = 1
	arena.demon_types = 1
	arena.spawn_interval = 0.10
	yard.restart_encounter()
	var stage = yard._stage
	yard.guard.position = stage.plan.exit
	_step(24)
	_check(not yard.request_passage() and not yard.snapshot().exit_open and yard._camera.position.x > 1300,
		"The camera tracks right, but a live wave locks the exit")
	_check(stage.gate.visible and not stage._entry.visible, "Only the nearby door is drawn at the east wall")
	_check(yard._floor.move(yard.guard.position, Vector2(1000, 0)).x < stage.plan.bounds.end.x,
		"The new east wall stops the player past the door")
	yard.guard.position = Plan.ENTRY
	for i in 10:
		arena.spell_hit(0, FINISH, Vector2.RIGHT)
		_step(7)
	_step(85)
	_check(not yard.snapshot().exit_open and arena.progress().phase == &"boss", "The boss guards the last gate")
	arena.spell_hit(arena.progress().boss_index, FINISH, Vector2.RIGHT)
	_step(12)
	yard.guard.position = stage.plan.exit
	_check(not stage.gate.visible and stage._upcoming != null, "Hidden exit lifts while the next floor is prepared")
	_check(stage.gate.lift > 0 and not yard.request_passage(), "The player cannot pass through moving bars")
	var original: ArrayMesh = stage._background._floor
	for frame in 16:
		await process_frame
		_step(1)
	var prepared: ArrayMesh = stage._background._pending.mesh
	_check(prepared != null and stage._background._floor == original,
		"Staging the next patrol floor leaves the previous floor in view")
	_step(104)
	_check(yard.snapshot().exit_open and yard.request_passage(), "The gate opens after the boss")
	_check(yard.snapshot().depth == 2 and not arena.progress().portal_room and not arena._portal.visible
		and arena.living_count() == stage.plan.enemies.size() and not yard.boss_chest.visible
		and yard._camera.position.x == 640 and yard.guard.position == Plan.ENTRY,
		"Entering room 2 resets the camera, retires the reward chest and deploys the patrol")
	_check(stage._background._floor == prepared, "Entry uses the completed floor without rebuilding it")
	_check(not stage.gate.visible and stage._entry.visible, "Room entry restores the west door")
	var floor_mesh: ArrayMesh = stage._background._floor
	var placements: PackedVector2Array = stage.plan.enemies
	yard.restart_encounter()
	_check(floor_mesh != null and stage._background._floor == floor_mesh, "Restart retains the same static floor mesh")
	_check(stage.plan.enemies == placements and not arena._portal.visible, "Restart reuses the plan without a portal")
	for id in arena.live_positions():
		if id != 0:
			arena.spell_hit(id, FINISH, Vector2.RIGHT)
	yard.guard.position = stage.plan.exit
	_step(42)
	_check(not yard.request_passage() and arena.living_count() == 1, "A single surviving sentry locks the next room")
	arena.spell_hit(0, FINISH, Vector2.RIGHT)
	_step(49)
	_check(yard.snapshot().exit_open and not yard.boss_chest.visible, "The final sentry unlocks the door without a boss")
	_hazards()
	yard.guard.position = stage.plan.exit
	_step(2)
	var hp: int = yard.snapshot().player_health
	_check(yard.request_passage() and yard.snapshot().depth == 3 and not yard.snapshot().exit_open
		and yard.snapshot().player_health == hp and not arena._portal.visible,
		"The next plan preserves health, closes the gate and spawns no portal")
	_check(yard.request_passage() and not stage.traps[0].visible, "West door returns to the yard without traps")
	_check(yard.request_passage() and yard.snapshot().depth == 3 and not arena.progress().portal_room,
		"A round trip to the workshop retains the current floor")
	await _restart_button(restart)
	yard.free()
	print("Room failures: ", failures)
	quit(int(failures > 0))


func _restart_button(button: Button) -> void:
	var plan = yard._stage.plan
	for pit in [false, true]:
		_check(not button.is_visible_in_tree(), "Restart stays hidden while the player is alive")
		if pit:
			yard.set_training_health(&"player", 1)
			yard.guard.position = plan.pits[0].get_center()
			_step(1)
			_check(yard._stage.falling, "A lethal fall still plays the pit animation")
			_step(30)
		else:
			arena.trap_hit(-1, yard.MAX_HEALTH)
			_step(1)
		await process_frame
		_check(yard.snapshot().player_health == 0 and button.is_visible_in_tree() and not button.disabled,
			"Defeat offers a clickable Restart button")
		var center := button.get_global_transform_with_canvas() * (button.size * 0.5)
		for pressed in [true, false]:
			var event := InputEventMouseButton.new()
			event.position = center
			event.global_position = center
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = pressed
			root.push_input(event, true)
		_step(2)
		var state: Dictionary = yard.snapshot()
		_check(state.player_health == yard.MAX_HEALTH and yard._stage.plan == plan
			and yard.guard.position == Plan.ENTRY and yard.guard.modulate.a == 1.0
			and arena.living_count() == plan.enemies.size() and not button.is_visible_in_tree(),
			"Clicking Restart restores the original patrol, entry point and full HP in the same room")
		_check(not state.attacking and state.buffered_inputs == 0, "The click never triggers a weapon swing")


func _hazards() -> void:
	var stage = yard._stage
	var trap = stage.traps[0]
	var before: int = yard.snapshot().player_health
	yard.guard.position = trap.position
	trap.configure(stage.plan.spikes[0], 0.55)
	_step(10)
	_check(yard.snapshot().player_health == before, "A glowing plate warns before doing damage")
	_step(45)
	_check(yard.snapshot().player_health == before - stage.SPIKE_DAMAGE, "One spike extension hits once")
	_step(46)
	yard.guard.position = trap.position
	trap.configure(stage.plan.spikes[0], 0.61)
	yard.request_jump()
	_step(32)
	_check(yard.snapshot().player_health == before - stage.SPIKE_DAMAGE, "A jump clears the blades")
	_step(53)
	var pit: Rect2 = stage.plan.pits[0]
	var bank := pit.get_center() - Vector2(pit.size.x / 2 + 46, 0)
	yard.guard.position = bank
	yard.motion.aim_at(bank - Vector2(170, 85))
	_step(2)
	yard.guard.position = pit.get_center()
	_step(1)
	_check(stage.falling and not yard.request_passage(), "Stepping into an open pit begins a fall")
	_step(34)
	_check(yard.guard.position.distance_to(bank) < 1 and yard.guard.transform.y.is_equal_approx(Vector2.DOWN)
		and yard.motion.facing() == -1 and yard.guard.transform.x.is_equal_approx(Vector2.LEFT)
		and yard.snapshot().player_health == before - stage.SPIKE_DAMAGE - stage.FALL_DAMAGE,
		"Fall rescue restores the last safe ground, upright and still facing left")
