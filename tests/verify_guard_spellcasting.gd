extends SceneTree

const MAIN := preload("res://game/Main.tscn")
const BOOK := preload("res://game/spell_book.gd")
const CAST := preload("res://actors/ember_guard/guard_cast.gd")
const DAMAGE := preload("res://actors/ember_guard/guard_damage_profile.gd")
const STEP := 1.0 / 120.0

var _failures := 0
var _releases: Array[Dictionary] = []
var _impacts: Array[Vector2] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var yard := MAIN.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_combat_effects(false)
	await process_frame
	yard.motion.spell_released.connect(func(kind: StringName, palm: Vector2, heading: int, _remaining: float) -> void:
		_releases.append({&"kind": kind, &"palm": palm, &"facing": heading,
			&"origin": yard.guard.spell_origin()}))
	yard.sound_event.connect(func(id: StringName, at: Vector2) -> void:
		if id == &"spell_impact":
			_impacts.append(at))

	_check(yard.snapshot().selected_spell == &"fire", "Fire is the default selection")
	for facing: int in [1, -1]:
		for kind: StringName in BOOK.SPELLS:
			_ready_case(yard, kind, facing, Vector2(155.0, 0.0))
			_press(KEY_E)
			for frame in 7:
				yard.tick(0.17, Vector2.ZERO, false)
				_press(KEY_E, true)
			var spec: Dictionary = BOOK.SPELLS[kind]
			_check(_releases.size() == 1 and _releases[0].kind == kind and _releases[0].facing == facing
				and _releases[0].palm.is_equal_approx(_releases[0].origin)
				and _impacts.size() == 1 and yard.snapshot().opponent_health == 100 - spec.damage,
				"%s releases from its actual palm and hits once facing %d at low FPS" % [kind, facing])
			_ready_case(yard, kind, facing, Vector2(145, 49))
			yard.request_spell()
			yard.tick(1.45, Vector2.ZERO, false)
			_check(yard.snapshot().opponent_health == 100 and _releases.size() == 1,
				"%s respects the launch lane facing %d" % [kind, facing])
			_ready_case(yard, kind, facing, Vector2(200, 0))
			var wall: float = yard._floor.wall_x(facing)
			yard.guard.position.x = wall - facing * 16.0
			yard.opponent.position.x = wall + facing * 36.0
			yard.request_spell()
			yard.tick(1.45, Vector2.ZERO, false)
			_check(yard.snapshot().opponent_health == 100 and _impacts.size() == 1
				and (_impacts[0].x - wall) * facing < 0.0,
				"%s cannot spawn through the wall facing %d" % [kind, facing])

	for weapon: StringName in [&"greatsword", &"battle_axe", &"halberd"]:
		for facing: int in [1, -1]:
			_ready_case(yard, &"fire", facing, Vector2(170, 0))
			yard.set_loadout(weapon)
			var rig: EmberGuard = yard.guard
			var motion = yard.motion
			motion.set_stance(&"combat" if facing > 0 else &"relaxed")
			var stance: StringName = motion.get_stance()
			yard.tick(0.22, Vector2.ZERO, false)
			var original := rig.to_local(rig.two_hand_socket(&"far"))
			var starts: bool = yard.request_spell()
			yard.tick(CAST.RELEASE + STEP, Vector2.ZERO, false)
			var hand: Dictionary = rig.diagnostics().hands.far
			var freed: bool = hand.pose == &"support" and rig.to_global(hand.grip).distance_to(rig.two_hand_socket(&"far")) > 6.0
			var retained := _grip_error(rig, &"near") < 0.04
			yard.tick(CAST.DURATION - CAST.RELEASE + yard.spell_pause, Vector2.ZERO, false)
			_check(starts and freed and retained and motion.get_stance() == stance
				and _grip_error(rig, &"far") < 0.04 and rig.held_item(&"near") == weapon
				and rig.to_local(rig.two_hand_socket(&"far")).distance_to(original) < 0.8,
				"%s releases the offhand and restores its %s socket facing %d" % [weapon, stance, facing])

	for running: bool in [false, true]:
		_ready_case(yard, &"ice", 1, Vector2(185, 0))
		yard.tick(0.24, Vector2.RIGHT, running)
		var anchor: Vector2 = yard.guard.position
		var started: bool = yard.request_spell()
		yard.tick(0.28, Vector2.LEFT, running)
		var moving_cast: bool = yard.guard.position.x < anchor.x and yard.snapshot().state == &"cast"
		yard.tick(0.48, Vector2.RIGHT, running)
		_check(started and moving_cast and yard.guard.position.x > anchor.x,
			"Cast permits a direction change and returns to its %s input" % ("run" if running else "walk"))

	_ready_case(yard, &"fire", 1, Vector2(155, 0))
	yard.set_loadout(&"mixed")
	var rig: EmberGuard = yard.guard
	var blade := rig.get_part(&"far_item")
	yard.request_spell()
	yard.tick(CAST.RELEASE, Vector2.ZERO, false)
	var stowed: bool = blade.visible and blade.global_position.distance_to(rig.get_grip_point(&"far").global_position) > 20.0
	yard.tick(0.4, Vector2.ZERO, false)
	_check(stowed and blade.visible and blade.global_position.distance_to(rig.get_grip_point(&"far").global_position) < 0.05
		and rig.held_item(&"far") == &"dagger", "The same offhand blade stays visible and returns from the hip")

	_ready_case(yard, &"fire", 1, Vector2(155, 0))
	yard.request_spell()
	yard.set_spell(&"ice")
	yard.tick(0.63, Vector2.ZERO, false)
	var rejects_repeat: bool = not yard.request_spell()
	yard.tick(0.18, Vector2.ZERO, false)
	var can_recast: bool = yard.request_spell()
	yard.tick(0.7, Vector2.ZERO, false)
	_check(rejects_repeat and can_recast and _releases.size() == 2 and _releases[0].kind == &"fire"
		and _releases[1].kind == &"ice", "The cooldown and selection apply between casts")

	for after_release: bool in [false, true]:
		_ready_case(yard, &"ice", 1, Vector2(220, 0))
		yard.set_loadout(&"greatsword")
		yard.request_spell()
		yard.tick(0.28 if after_release else 0.14, Vector2.ZERO, false)
		var attack_blocked: bool = not yard.request_attack() and not yard.motion.request_jump() and not yard.motion.request_backstep()
		yard.motion.receive_hit(DAMAGE.preset(&"hit_reaction"), Vector2.LEFT)
		yard.tick(0.77, Vector2.ZERO, false)
		_check(attack_blocked and _releases.size() == int(after_release)
			and yard.snapshot().opponent_health == (86 if after_release else 100)
			and _grip_error(yard.guard, &"far") < 0.04,
			"Interrupting %s release restores the grip and preserves only an existing projectile" %
			("after" if after_release else "before"))

	_ready_case(yard, &"lightning", 1, Vector2(600, 0))
	yard.guard.position = Vector2(1109, 548)
	if yard.request_passage():
		for frame in roundi(1.5 / STEP):
			yard.tick(STEP, Vector2.ZERO, false)
		var target := yard.get_node(^"Demon1") as EmberGuard
		var near_target := yard.get_node(^"Demon2") as EmberGuard
		near_target.position = target.position - Vector2(62.0, 0.0)
		yard.guard.position = target.position - Vector2(232.0, 0.0)
		yard.request_spell()
		for frame in 43:
			yard.tick(STEP, Vector2.ZERO, false)
		var enemies: Array = yard.snapshot().encounter
		_check(enemies[0].health == enemies[0].health_max and enemies[1].health == enemies[1].health_max - 16
			and _impacts.size() == 1,
			"Lightning uses encounter damage and stops at the first live target")
	else:
		_check(false, "Reach the Watch Crypt")
	yard.free()
	print("Spellcasting verification: %d failures." % _failures)
	quit(0 if _failures == 0 else 1)


func _ready_case(yard: Node, kind: StringName, facing: int, offset: Vector2) -> void:
	yard.reset_training()
	yard.set_training_target(&"opponent")
	yard.motion.reset(facing)
	yard.guard.position = Vector2(600, 548)
	yard.opponent.position = yard.guard.position + Vector2(offset.x * facing, offset.y)
	yard.set_spell(kind)
	_releases.clear()
	_impacts.clear()


func _grip_error(rig: EmberGuard, side: StringName) -> float:
	return rig.two_hand_socket(side).distance_to(rig.get_grip_point(side).global_position)


func _press(key: Key, echo: bool = false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	event.echo = echo
	root.push_input(event)
	if not echo:
		event = event.duplicate()
		event.pressed = false
		root.push_input(event)


func _check(ok: bool, message: String) -> void:
	if ok:
		print("PASS ", message)
	else:
		_failures += 1
		push_error(message)
