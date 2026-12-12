extends SceneTree
## Play the Yard-to-Crypt flow through the same room, controls and sweep APIs.

const MAIN := preload("res://game/Main.tscn")
const STEP := 1.0 / 60.0
const MOVEMENT := [&"idle", &"walk", &"run"]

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
	yard.guard.position = Vector2(510, 523)
	yard.tick(STEP, 0.0, false)
	var workshop = yard.equipment_stand
	var opened: bool = workshop.try_open()
	var dressed: bool = opened and workshop.select_item(&"head", yard.guard.head_ids().back()) \
		and workshop.select_item(&"hairstyle", &"long_hair") and workshop.select_item(&"hair_color", &"silver") \
		and workshop.select_item(&"armor", &"chainmail") \
		and workshop.select_item(&"helmet", &"open_iron") and workshop.select_item(&"near", &"falchion") \
		and workshop.select_item(&"far", &"dagger")
	_check(dressed and yard.guard.armor_id() == &"chainmail" and yard.guard.helmet_id() == &"open_iron",
		"Workshop fits chainmail, an open helmet and both blades together")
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
	yard.guard.position = Vector2(1109, 548)
	var entered: bool = yard.request_passage()
	var check: Dictionary = yard.snapshot()
	_check(entered and check.room == &"watch_crypt" and check.encounter.size() == 3
		and check.player_health == 73 and _equipment(yard.guard) == before and not check.active,
		"The east passage moves the same equipped player and current health into the Crypt")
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
	_check(yard.restart_encounter() and _equipment(yard.guard) == before,
		"Encounter restart preserves equipped gear")

	# A deterministic input driver plays the room with normal attacks and movement.
	for frame in 2200:
		var state: Dictionary = yard.snapshot()
		if state.cleared or state.player_health == 0:
			break
		var axis := pursuit(yard, _scored)
		yard.tick(STEP, axis, absf(axis.x) > 0.8)
	var finished: Dictionary = yard.snapshot()
	_check(finished.cleared and finished.encounter.all(func(entry: Dictionary) -> bool: return entry.state == &"dead"),
		"The playable encounter reaches the room-clear state after all three deaths")
	_check(_scored.has(&"near") and _scored.has(&"far"),
		"Both blades score real sweep contacts in the Crypt")
	var crypt_health: int = finished.player_health
	yard.guard.position = Vector2(150, 548)
	_check(yard.request_passage() and yard.snapshot().room == &"training_yard"
		and yard.snapshot().player_health == crypt_health and _equipment(yard.guard) == before,
		"The west passage returns to the Yard with health and equipment")
	var fatal: bool = yard.apply_training_hit(&"player", &"death")
	for frame in 180:
		yard.tick(STEP, Vector2.ZERO, false)
	_check(fatal and yard.snapshot().state == &"dead" and yard.reset_training(&"player")
		and yard.snapshot().player_health == 100 and _equipment(yard.guard) == before,
		"Reviving in the Yard keeps the full customization")
	yard.guard.position = Vector2(1109, 548)
	_check(yard.request_passage() and yard.snapshot().cleared and yard.restart_encounter()
		and yard.snapshot().encounter.all(func(entry: Dictionary) -> bool: return entry.health == entry.health_max),
		"A cleared room stays clear until an explicit reset")
	yard.free()
	print("Watch Crypt scenario checks: %d passed, %d failed." % [_checks - _failures, _failures])
	quit(1 if _failures else 0)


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
		rig.equipped_hair_color(), rig.equipped_leg_set(), rig.held_item(&"near"), rig.held_item(&"far")]


func _check(ok: bool, detail: String) -> void:
	_checks += 1
	if ok:
		print("PASS ", detail)
	else:
		_failures += 1
		push_error(detail)
