extends SceneTree
## Play the Yard-to-Crypt flow through the same room, controls and sweep APIs.

const MAIN := preload("res://game/Main.tscn")
const STEP := 1.0 / 60.0
const MOVEMENT := [&"idle", &"walk", &"run"]
const YARD_APPROACH := Vector2(1099.0, 580.0)
const CRYPT_APPROACH := Vector2(174.0, 548.0)

var _failures := 0
var _checks := 0
var _received: Array[StringName] = []
var _scored: Array[StringName] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var yard = MAIN.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.damage_event.connect(func(target: StringName, kind: StringName, _direction: Vector2, _amount: int, _fatal: bool) -> void:
		if target == &"player":
			_received.append(kind))
	yard.strike_contact.connect(func(side: StringName, _attack_id: int, _position: Vector2) -> void:
		_scored.append(side))
	var reached_workshop := _walk_to(yard, Vector2(510, 523))
	var workshop = yard.equipment_stand
	var opened: bool = reached_workshop and workshop.try_open()
	var dressed: bool = opened and workshop.select_item(&"head", yard.guard.head_ids().back()) \
		and workshop.select_item(&"hairstyle", &"long_hair") and workshop.select_item(&"hair_color", &"silver") \
		and workshop.select_item(&"armor", &"chainmail") \
		and workshop.select_item(&"helmet", &"chainmail_coif") and workshop.select_item(&"near", &"falchion") \
		and workshop.select_item(&"beard", &"short_boxed") and workshop.select_item(&"moustache", &"trimmed") \
		and workshop.select_item(&"far", &"dagger")
	_check(dressed and yard.guard.armor_id() == &"chainmail" and yard.guard.helmet_id() == &"chainmail_coif" \
		and yard.guard.equipped_beard() == &"short_boxed" and yard.guard.equipped_moustache() == &"trimmed",
		"Workshop fits chainmail, a coif, both blades and facial hair together")
	workshop.close()
	var before: Array = _equipment(yard.guard)
	var jumped: bool = yard.request_jump(Vector2(0, -1), true)
	var rise := 0.0
	for frame in 90:
		yard.tick(STEP, Vector2(0, -1), frame < 48)
		rise = maxf(rise, float(yard.snapshot().visual_height))
	_check(jumped and rise > 30.0 and yard.snapshot().state in MOVEMENT,
		"Jump in the Yard reaches visual height and lands into steering")
	_check(not yard.request_passage(), "The door requires proximity")
	yard.set_training_health(&"player", 73)
	# The foreground lane bypasses the practice target on the way to the east passage.
	var entered: bool = _walk_to(yard, Vector2(650, 594)) and _walk_to(yard, YARD_APPROACH) \
		and yard.request_passage()
	var check: Dictionary = yard.snapshot()
	_check(entered and check.room == &"watch_crypt" and check.encounter.size() == 3
		and check.player_health == 73 and _equipment(yard.guard) == before and not check.active,
		"The east passage moves the same equipped player and current health into the Crypt")
	_check(check.encounter.map(func(enemy: Dictionary) -> StringName: return enemy.outfit)
		== [&"leather", &"chainmail", &"plate"], "The three skeletons wear distinct outfits in the playable room")
	_check(not workshop.try_open(), "The Workshop stays in the Yard")

	# Let the opponents approach under their own clocks before exercising both blades.
	var positions: Array = check.encounter.map(func(enemy: Dictionary) -> Vector2: return enemy.position)
	var reached := false
	var separate := true
	var capped := true
	var observed: Dictionary = {}
	for frame in 520:
		yard.tick(STEP, Vector2.ZERO, false)
		var enemies: Array = yard.snapshot().encounter
		var attacks := 0
		for index in enemies.size():
			var enemy: Dictionary = enemies[index]
			observed[enemy.intent] = true
			attacks += int(enemy.state == &"attack")
			reached = reached or (enemy.position as Vector2).distance_to(positions[index]) > 60.0
		capped = capped and attacks <= 2
		separate = separate and (enemies[1].position as Vector2).distance_to(enemies[2].position) > 8.0
		if not _received.is_empty():
			break
	_check(reached and separate and capped and observed.has(&"approach") and observed.has(&"attack"),
		"Three independent enemies approach, spread out and obey the attack-slot cap")
	_check(not _received.is_empty() and yard.snapshot().player_health < 73,
		"An enemy blade sweep deals damage from actual contact")
	var resumed := false
	for frame in 150:
		if yard.snapshot().state == &"grounded":
			yard.request_training_get_up(&"player")
		yard.tick(STEP, Vector2(-1, -0.22), false)
		if yard.snapshot().state == &"walk":
			resumed = true
			break
	_check(resumed and yard.snapshot().player_health > 0, "The player recovers control after a real enemy hit")
	_check(yard.restart_encounter() and _equipment(yard.guard) == before,
		"Encounter restart preserves equipped gear")
	_check_airborne_contact(yard, &"near", &"overhead", 19)
	_check_airborne_contact(yard, &"far", &"horizontal", 27)
	yard.restart_encounter()
	_scored.clear()

	# A deterministic input driver plays the room with normal attacks and movement.
	var dying := {}
	var dispersed := {}
	var staged := true
	for frame in 2200:
		var state: Dictionary = yard.snapshot()
		for index in state.encounter.size():
			var enemy: Dictionary = state.encounter[index]
			if enemy.state == &"dying":
				dying[index] = true
				staged = staged and enemy.visible and not enemy.dispersed
			elif enemy.state == &"dead":
				staged = staged and enemy.dispersed and not enemy.visible
				if not dispersed.has(index):
					staged = staged and _smoke_count() > 0
				dispersed[index] = true
		if state.cleared or state.player_health == 0:
			break
		var axis := pursuit(yard, _scored)
		yard.tick(STEP, axis, absf(axis.x) > 0.8)
	var finished: Dictionary = yard.snapshot()
	_check(finished.cleared and finished.encounter.all(func(entry: Dictionary) -> bool: return entry.state == &"dead"),
		"The playable encounter reaches the room-clear state after all three deaths")
	var encounter := yard.get_node(^"CryptEncounter")
	_check(staged and dying.size() == 3 and dispersed.size() == 3 and encounter.footprints().is_empty(),
		"Each corpse finishes its reaction, disappears into smoke and leaves no solid footprint")
	for frame in 40:
		yard.tick(STEP, Vector2.ZERO, false)
	_check(_smoke_count() == 0 and yard.snapshot().cleared,
		"Death smoke expires while the cleared room stays empty")
	_check(_scored.has(&"near") and _scored.has(&"far"),
		"Both blades score real sweep contacts in the Crypt")
	var crypt_health: int = finished.player_health
	_check(_walk_to(yard, CRYPT_APPROACH) and yard.request_passage() and yard.snapshot().room == &"training_yard"
		and yard.snapshot().player_health == crypt_health and _equipment(yard.guard) == before,
		"The west passage returns to the Yard with health and equipment")
	var fatal: bool = yard.apply_training_hit(&"player", &"death")
	for frame in 180:
		yard.tick(STEP, Vector2.ZERO, false)
	_check(fatal and yard.snapshot().state == &"dead" and yard.reset_training(&"player")
		and yard.snapshot().player_health == 100 and _equipment(yard.guard) == before,
		"Reviving in the Yard keeps the full customization")
	_check(_walk_to(yard, YARD_APPROACH) and yard.request_passage()
		and yard.snapshot().cleared and yard.snapshot().encounter.all(_hidden_corpse) and yard.restart_encounter()
		and yard.snapshot().encounter.all(_living_combatant) and _smoke_count() == 0,
		"A cleared room stays clear until an explicit reset")
	yard.free()
	print("Watch Crypt scenario checks: %d passed, %d failed." % [_checks - _failures, _failures])
	quit(1 if _failures else 0)


func _check_airborne_contact(yard: Node2D, side: StringName, attack: StringName, preparation_frames: int) -> void:
	yard.restart_encounter()
	var first: Dictionary = yard.snapshot().encounter[0]
	# Start this sweep fixture just outside the first skeleton's reach. Its own AI closes the distance.
	yard.guard.position = first.position - Vector2(90.0, 0.0)
	yard.set_training_stance(&"combat")
	var contacts: Array[Dictionary] = []
	var on_damage := func(target: StringName, _kind: StringName, _direction: Vector2, amount: int, _fatal: bool) -> void:
		if target != &"skeleton_1":
			return
		var action: Dictionary = yard.snapshot()
		contacts.append({&"amount": amount, &"side": action.attack_side, &"serial": action.attack_id,
			&"height": action.visual_height, &"airborne": action.airborne_attack})
	yard.damage_event.connect(on_damage)
	var jumped: bool = yard.request_jump()
	for frame in preparation_frames:
		yard.tick(STEP, Vector2.ZERO, false)
	var accepted: bool = yard.request_attack(attack, side, 1.0)
	var serial: int = yard.snapshot().attack_id
	var landing_active := false
	var recovered := false
	for frame in 100:
		yard.tick(STEP, Vector2.ZERO, false)
		var motion: Dictionary = yard.snapshot()
		landing_active = landing_active or (motion.jump_phase == &"landing" and motion.active \
			and motion.attack_id == serial and motion.attack_side == side)
		if motion.state in MOVEMENT and not motion.attacking:
			recovered = true
			break
	yard.damage_event.disconnect(on_damage)
	var hit_once := contacts.size() == 1
	var air_hit := false
	if hit_once:
		var hit: Dictionary = contacts[0]
		air_hit = hit.height > 0.2 and hit.airborne and hit.side == side and hit.serial == serial \
			and yard.snapshot().encounter[0].health == first.health - hit.amount
	_check(jumped and accepted and air_hit, "The %s-hand airborne %s damages a real skeleton before landing" % [side, attack])
	_check(landing_active and hit_once and recovered, "The %s-hand sweep retains one hit across landing and recovers control" % side)


func _walk_to(yard: Node2D, destination: Vector2) -> bool:
	for frame in 440:
		var remaining: Vector2 = destination - yard.guard.position
		if remaining.length_squared() <= 16.0:
			yard.tick(STEP, Vector2.ZERO, false)
			return true
		yard.tick(STEP, remaining.normalized(), remaining.length_squared() > 2304.0)
	return false


# The driver reads the live encounter and submits ordinary gameplay input.
static func pursuit(yard: Node2D, scored: Array[StringName]) -> Vector2:
	var state: Dictionary = yard.snapshot()
	if state.state == &"grounded":
		yard.request_training_get_up(&"player")
	if state.state not in MOVEMENT:
		return Vector2.ZERO
	var closest := Vector2.INF
	for enemy: Dictionary in state.encounter:
		if enemy.health > 0:
			var candidate: Vector2 = enemy.position - yard.guard.position
			if candidate.length_squared() < closest.length_squared():
				closest = candidate
	if not closest.is_finite():
		return Vector2.ZERO
	var facing := 1.0 if closest.x >= 0.0 else -1.0
	var side := &"far" if not scored.has(&"far") or scored.size() % 3 == 2 else &"near"
	var reach := 45.0 if side == &"far" else 71.0
	if absf(closest.y) <= 12.0 and absf(closest.x) <= reach:
		if yard.request_attack(&"horizontal" if side == &"far" else &"overhead", side, facing):
			return Vector2.ZERO
	var desired := Vector2(closest.x - facing * (reach - 8.0), closest.y * 1.8)
	return desired.normalized()


func _equipment(rig: EmberGuard) -> Array:
	return [rig.armor_id(), rig.helmet_id(), rig.equipped_head(), rig.equipped_hairstyle(),
		rig.equipped_hair_color(), rig.equipped_beard(), rig.equipped_moustache(), rig.equipped_leg_set(),
		rig.held_item(&"near"), rig.held_item(&"far")]


func _hidden_corpse(entry: Dictionary) -> bool:
	return entry.state == &"dead" and entry.dispersed and not entry.visible


func _living_combatant(entry: Dictionary) -> bool:
	return entry.health == entry.health_max and not entry.dispersed and entry.visible


func _smoke_count() -> int:
	var count := 0
	for effect: CanvasItem in get_nodes_in_group(&"skeleton_death_smoke"):
		count += int(effect.is_visible_in_tree())
	return count


func _check(ok: bool, detail: String) -> void:
	_checks += 1
	if ok:
		print("PASS ", detail)
	else:
		_failures += 1
		push_error(detail)
