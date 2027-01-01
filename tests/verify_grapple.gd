extends SceneTree
## Capture, directed throws, floor combos, room credit and co-op ownership.

const Main := preload("res://game/Main.tscn")
const Poses := preload("res://actors/ember_guard/guard_grapple.gd")
const Encounter := preload("res://game/crypt_encounter.gd")
const STEP := 1.0 / 60.0
const START := Vector2(390, 570)
const TARGET := START + Vector2(55, 0)
var yard
var arena: Encounter
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1280, 720)
	yard = Main.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_combat_effects(false)
	yard._set_room(true)
	arena = yard._encounter
	arena.demon_types = 1
	arena.critical_chance = 0
	_kick_audio()
	_throw()
	_ground_series()
	_interruption()
	_restrictions()
	_pit()
	_guest()
	yard.free()
	quit(int(failures > 0))


func _step(frames: int, axis := Vector2.ZERO) -> void:
	for i in frames:
		yard.tick(STEP, axis, false)


func _arrange(pits: Array[Rect2] = []) -> void:
	yard.guard.position = START
	yard.motion.reset(1)
	yard._inputs.clear()
	arena.set_obstacles([])
	arena.start_room(yard._stage.plan.bounds, [TARGET], pits)


func _kick_audio() -> void:
	_arrange()
	yard.set_combat_effects(true)
	yard._impact_sound.stream = null
	yard.motion.clear_aim()
	yard.motion.request_kick(Vector2.RIGHT)
	yard.motion.advance_2d(0.4, Vector2.ZERO, false, arena._floor)
	_check(yard._impact_sound.stream == yard.KICK_SOUND, "A standing kick uses the boot impact")
	_arrange()
	yard.motion.request_attack(&"horizontal")
	yard.motion.advance_2d(0.4, Vector2.ZERO, false, arena._floor)
	_check(yard._impact_sound.stream == yard.GUARD_SOUND, "A weapon hit keeps the ordinary contact sound")
	yard.set_combat_effects(false)


func _press_grab() -> void:
	var grab := InputEventKey.new()
	grab.physical_keycode = KEY_E
	grab.pressed = true
	yard._unhandled_input(grab)


func _throw() -> void:
	_arrange()
	var enemy := arena._enemies[0]
	var original_set: int = yard.inventory.pack.active_preset
	_press_grab()
	_step(35)
	_check(yard._health.player == 100 and yard.inventory.pack.active_preset == original_set,
		"E lifts without switching weapon sets")
	_check(yard.motion.combat_state() == &"lift" and enemy.motion.combat_state() == &"carried"
		and enemy.motion.visual_height() > 125.0 and arena.footprints().is_empty(),
		"A standing foe rides the hero's raised arms, with no phantom collision")
	_step(15, Vector2.RIGHT)
	_check(yard.guard.position.x > START.x and absf(enemy.rig.position.x - yard.guard.position.x) < 24,
		"Walking under a captive carries the weight with both palms")
	var destination := START + Vector2(250, 75)
	yard.motion.aim_at(yard.to_global(destination))
	yard._submit(&"yard_attack")
	_step(24)
	_check(enemy.intent == &"thrown" and enemy.motion.visual_height() > 80,
		"The primary attack releases an overhead throw into a visible arc")
	_step(36)
	_check(enemy.rig.position.distance_to(destination) < 1 and enemy.motion.is_prone(),
		"The foe lands on the cursor in both axes")
	_step(158)
	_check(enemy.motion.combat_state() == &"grounded", "Still down just before three seconds")
	_step(22)
	_check(enemy.motion.combat_state() == &"get_up", "The get-up starts three seconds after impact")
	_step(45)
	_check(not enemy.motion.is_prone() and enemy.motion.combat_state() != &"get_up",
		"The enemy resumes the fight")


func _ground_series() -> void:
	_arrange()
	var enemy := arena._enemies[0]
	enemy.motion.land_throw(Vector2.RIGHT)
	var health := enemy.health
	_step(171)
	yard.set_combat_effects(true)
	yard._impact_sound.stream = null
	yard._submit(&"yard_attack")
	var kind: StringName = yard.motion.combat_state()
	_check(kind in Poses.KICKS, "Primary attack picks a ground move")
	_step(68)
	_check(enemy.health == health - 24 and enemy.motion.is_prone() and yard.motion.combat_state() == kind,
		"A held button repeats one kick style and suppresses the pending rise")
	_check(yard._impact_sound.stream == yard.KICK_SOUND, "A ground kick uses the boot impact")
	yard.set_combat_effects(false)
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	yard._input(release)
	_step(31)
	_check(enemy.health == health - 36 and yard.guard.z_index == 0,
		"Releasing completes only the last committed strike and restores depth")
	_press_grab()
	_step(40)
	_check(enemy.motion.visual_height() > 125 and yard.motion.combat_state() == &"lift",
		"E picks a grounded opponent up again")
	_press_grab()
	_step(24)
	_check(enemy.intent == &"thrown", "Pressing E again throws the captive")


func _interruption() -> void:
	_arrange()
	var enemy := arena._enemies[0]
	yard._submit(&"grab")
	_step(35)
	yard.motion.cancel_for_equipment()
	_step(30)
	_check(enemy.motion.is_prone() and yard.motion.combat_state() != &"lift",
		"Interrupting a lift drops the captive and releases both actors")
	yard._submit(&"yard_attack")
	_step(16)
	_check(yard.motion.combat_state() in Poses.KICKS and enemy.health < enemy.health_max,
		"The primary attack can kick a prone target after an interrupted lift")
	_arrange()
	_check(yard.guard.z_index == 0 and arena.footprints().size() == 1,
		"A room reset clears the strike and restores collisions")


func _restrictions() -> void:
	for kind in [Encounter.BOSS, Encounter.BRUTE]:
		_arrange()
		arena.start_room(yard._stage.plan.bounds, [])
		var slot := arena._spawn(TARGET, kind)
		yard._submit(&"grab")
		_check(slot >= 0 and yard.motion.combat_state() != &"lift",
			"Cannot carry %s" % Encounter.TYPES[kind])


func _pit() -> void:
	var pit := Rect2(550, 610, 94, 74)
	_arrange([pit])
	yard.motion.aim_at(yard.to_global(pit.get_center()))
	yard._submit(&"grab")
	_step(35)
	yard._submit(&"grab")
	_step(75)
	_check(arena.cleared() and arena.living_count() == 0 and arena._killed == 1,
		"Throw into a pit counts the death once and clears the room")


func _guest() -> void:
	_arrange()
	yard.start_coop()
	yard.party.join(2)
	var guest: Dictionary = yard.party.guests[2]
	guest.rig.position = TARGET + Vector2(48, 0)
	yard.party.command([2, "action", "grab"])
	_step(34)
	var enemy := arena._enemies[0]
	yard._submit(&"grab")
	_check(guest.motion.combat_state() == &"lift" and yard.motion.combat_state() != &"lift",
		"A guest can grab and the host cannot steal the same captive")
	arena.set_allies([])
	_step(30)
	_check(enemy.motion.is_prone() and arena.footprints().size() == 1,
		"A departing guest cannot leave an unreachable enemy above the room")
	arena.set_allies([guest])
	guest.rig.position = enemy.rig.position + Vector2(48, 0)
	var health := enemy.health
	yard.set_combat_effects(true)
	yard._impact_sound.stream = null
	yard.party.command([2, "input", 0, 0, 0.3, 0.8, 0])
	yard.party.command([2, "action", "kick"])
	_step(6)
	var kind: StringName = guest.motion.combat_state()
	for pulse in 10:
		yard.party.command([2, "input", 0, 0, 0.3, 0.8, 0])
		_step(6)
	_check(kind in Poses.KICKS and guest.motion.combat_state() == kind and enemy.health == health - 24,
		"A held guest kick keeps the same floor combo through two contacts")
	_check(yard._impact_sound.stream == yard.KICK_SOUND, "Guest ground kicks use the same boot impact")
	yard.set_combat_effects(false)
	yard.party.command([2, "action", "kick_stop"])
	_step(38)
	_check(enemy.health == health - 36 and guest.motion.combat_state() not in Poses.KICKS,
		"Guest key-up ends the series after the current strike")
	_arrange()
	guest.rig.position = TARGET + Vector2(52, 0)
	guest.motion.reset(-1)
	guest.motion.clear_aim()
	yard.set_combat_effects(true)
	yard._impact_sound.stream = null
	guest.motion.request_kick(Vector2.LEFT)
	guest.motion.advance_2d(0.4, Vector2.ZERO, false, arena._floor)
	_check(yard._impact_sound.stream == yard.KICK_SOUND, "A standing guest kick uses the same boot impact")


func _check(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		push_error(detail)
	else:
		print("PASS ", detail)
