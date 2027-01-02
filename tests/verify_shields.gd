extends SceneTree
## Directional guard uses the equipped shield and the same damage path as the street.

const MAIN := preload("res://game/Main.tscn")
const Combat := preload("res://game/combat_contact.gd")
const STEP := 1.0 / 60.0
var _yard
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, label: String) -> void:
	if condition:
		print("PASS ", label)
	else:
		_failed += 1
		push_error(label)


func _step(count: int, axis := Vector2.ZERO) -> void:
	for frame in count:
		_yard.tick(STEP, axis, true)


func _mouse(button: MouseButton, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = Vector2(995, 435)
	event.button_index = button
	event.pressed = pressed
	root.push_input(event, true)


func _run() -> void:
	_yard = MAIN.instantiate()
	root.add_child(_yard)
	_yard.set_physics_process(false)
	_yard.set_combat_effects(false)
	_check_controls()
	_check_protection()
	_check_patrol()
	_yard.free()
	print("Shield check failures: ", _failed)
	quit(int(_failed > 0))


func _check_controls() -> void:
	var guard: EmberGuard = _yard.guard
	var motion = _yard.motion
	_check(not _yard._owns_loadout(&"oak_buckler"), "No shield loadout before acquisition")
	_yard.inventory.pack.collect(&"oak_buckler")
	_check(_yard.set_loadout(&"oak_buckler") and _yard.set_training_stance(&"combat"),
		"Acquired shield in main hand and sword in off hand")
	_step(30)
	var carry: Vector2 = guard.diagnostics().hands.near.grip
	_yard.set_training_stance(&"relaxed")
	_step(50)
	var resting: Vector2 = guard.diagnostics().hands.near.grip
	var deviation := resting.distance_to(carry)
	for frame in 45:
		_step(1, Vector2.RIGHT)
		var hand: Vector2 = guard.diagnostics().hands.near.grip
		deviation = maxf(deviation, hand.distance_to(carry))
	_check(deviation < 19.0, "Relaxed and running shields stay at combat height, drift %.1f" % deviation)
	_step(15)
	_mouse(MOUSE_BUTTON_RIGHT, true)
	_step(9)
	var raised: Vector2 = guard.diagnostics().hands.near.grip
	_check(motion.is_blocking() and raised.x > carry.x + 9 and raised.y < carry.y - 9,
		"Hold RMB to present the shield in front of the chest")
	_mouse(MOUSE_BUTTON_LEFT, true)
	_mouse(MOUSE_BUTTON_LEFT, false)
	_check(not _yard.request_selected_attack() and not motion.request_cast(&"lightning")
		and not motion.request_attack(&"thrust", &"far") and _yard._inputs.is_empty(),
		"Guard prevents attacks, magic and queued strikes")
	_mouse(MOUSE_BUTTON_RIGHT, false)
	_step(4)
	_check(not motion.is_blocking() and motion.attack_name().is_empty() and _yard.request_selected_attack()
		and motion.snapshot().attack_side == &"far", "Release permits a fresh off-hand attack")
	_mouse(MOUSE_BUTTON_RIGHT, true)
	_check(not motion.is_blocking(), "No guard frames during a committed slash")
	_step(67)
	_check(motion.is_blocking(), "Held guard resumes after recovery")
	_yard._release_inputs()
	_check(not motion.is_blocking(), "Input cancellation releases guard")
	var button := InputEventJoypadButton.new()
	button.button_index = JOY_BUTTON_X
	button.pressed = true
	root.push_input(button, true)
	var defended: bool = motion.is_blocking()
	button.pressed = false
	root.push_input(button, true)
	_check(defended and not motion.is_blocking(), "Controller X guards only while held")
	guard.equip_hand(&"far", &"smg")
	motion.set_blocking(true)
	_check(not motion.request_shot(&"far") and not motion.set_trigger(&"far", true),
		"No off-hand shot or automatic fire during guard")
	_yard.set_loadout(&"near")
	_check(not motion.is_blocking() and not guard.has_shield(), "Switching weapons clears the block")


func _check_protection() -> void:
	var guard: EmberGuard = _yard.guard
	var motion = _yard.motion
	_check(guard.armor_rating() == 0 and Combat.mitigated(motion, 20, false) == 20,
		"Starter clothing leaves the ordinary damage budget intact")
	guard.set_body_type(&"ember_guard")
	guard.equip_helmet(&"ember_guard_helmet")
	_check(guard.outfit_rating() == 2, "The basic helmet and starter clothes grant no set bonus")
	guard.equip_armor(&"hauberk")
	guard.equip_leg_set(&"hauberk")
	guard.equip_helmet(&"hauberk_helmet")
	_check(guard.outfit_rating() == 35 and Combat.mitigated(motion, 100, false) == 65,
		"Completing Hauberk cuts another five points from a 100 damage hit")
	guard.equip_helmet(&"scale_helmet")
	_check(guard.outfit_rating() == 30 and Combat.mitigated(motion, 100, false) == 70,
		"An equally strong helmet from another family immediately removes the bonus")
	guard.equip_armor(&"leather")
	guard.equip_leg_set(&"chainmail")
	guard.equip_helmet(&"plate_helmet")
	_check(guard.armor_rating() == 26 and Combat.mitigated(motion, 20, false) == 15,
		"Mixed torso, legs and helmet mitigate without blocking")
	guard.equip_helmet(&"")
	guard.equip_leg_set(&"ember_guard")
	guard.equip_armor(&"ember_guard")
	for shield: StringName in [&"oak_buckler", &"griffin_shield", &"ram_shield"]:
		_check(_yard.set_loadout(shield) and guard.armor_rating() == 20 and motion.protection(false) == 20,
			"%s grants 20 armor while carried" % shield)
		var passive := Combat.apply_damage(motion, 100, &"hit_reaction", Vector2.LEFT, 20)
		_check(passive.amount == 16 and not passive.get(&"blocked", false), "Passive armor works before raising")
		motion.reset(1)
		motion.set_blocking(true)
		_check(motion.is_blocking() and motion.protection(true) == 50, "Raising adds another 30 points")
		motion.set_blocking(false)
		_check(_yard.set_loadout(&"near") and guard.armor_rating() == 0 and motion.protection(true) == 0,
			"No bonus when stowed")
	_yard.set_loadout(&"oak_buckler")
	for direction in [-1, 1]:
		motion.reset(direction)
		motion.set_blocking(true)
		var hit := Combat.apply_damage(motion, 100, &"knockdown", Vector2(-direction, 0), 20)
		_check(hit.get(&"blocked", false) and hit.amount == 10 and motion.is_blocking(),
			"Frontal hit reduced to chip damage without knockdown, facing %d" % direction)
		hit = Combat.apply_damage(motion, 100, &"knockdown", Vector2(direction, 0), 20)
		_check(not hit.get(&"blocked", false) and hit.amount == 16 and not motion.is_blocking(),
			"Rear attacks face only passive armor, facing %d" % direction)
	guard.equip_armor(&"plate")
	guard.equip_leg_set(&"plate")
	_check(guard.armor_rating() == 60 and motion.protection(true) == 90, "Plate without helmet leaves ten percent")
	guard.equip_helmet(&"plate_helmet")
	_check(guard.outfit_rating() == 55 and guard.armor_rating() == 75 and motion.protection(true) == 100,
		"Plate and passive shield stack, and active block caps at full protection")
	motion.reset(1)
	motion.set_blocking(true)
	var saved := Combat.apply_damage(motion, 100, &"knockdown", Vector2.LEFT, 20)
	_check(saved.get(&"blocked", false) and saved.amount == 0 and motion.is_blocking(),
		"Sufficient plate and an active shield negate the full blow")
	var fire := Combat.apply_damage(motion, 100, &"stagger", Vector2.LEFT, 20, 0.0, false, Combat.Guard.BYPASS)
	_check(fire.amount == 5 and not fire.get(&"blocked", false), "Fire bypasses active block and respects all passive armor")
	motion.reset(1)
	guard.equip_helmet(&"")
	guard.equip_armor(&"ember_guard")
	guard.equip_leg_set(&"ember_guard")


func _check_patrol() -> void:
	_yard._choose_contract(1)
	_check(_yard._in_crypt, "Enter a street")
	var arena = _yard._encounter
	arena.critical_chance = 0.0
	_yard.guard.position = Vector2(610, 545)
	arena.start_room(_yard._stage.plan.bounds, PackedVector2Array([
		Vector2(1440, 551), Vector2(1630, 551), Vector2(672, 545)]))
	var foe = arena._enemies[2]
	_check(not arena._enemies[0].rig.has_shield() and foe.rig.has_shield()
		and foe.rig.held_item(&"far") == &"falchion", "The patrol mixes ordinary swords and bucklers")
	_yard.motion.aim_at(foe.rig.global_position - Vector2(0, 92))
	_yard.request_selected_attack()
	var initial: int = foe.health
	_step(4)
	_check(foe.motion.is_blocking() and not foe.motion.request_attack(&"horizontal", &"far"),
		"Shield carrier sees the swing, covers up and cannot strike")
	_step(25)
	_check(foe.health < initial and foe.health > initial - 10 and foe.motion.is_blocking(),
		"An actual sword sweep chips the guard without staggering it")
	_step(14)
	_check(not foe.motion.is_blocking() and foe.motion.snapshot().attack_side == &"far",
		"The guard expires and the enemy counters with its sword")
