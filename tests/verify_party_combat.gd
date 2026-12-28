extends SceneTree
## The host runs a single AI and damage simulation on a translated stage.

const Encounter := preload("res://game/crypt_encounter.gd")
const Guard := preload("res://actors/ember_guard/EmberGuard.tscn")
const Motion := preload("res://actors/ember_guard/guard_motion.gd")
const FLOOR := Rect2(60, 431, 2240, 186)
const STEP := 1.0 / 60.0

var _stage := Node2D.new()
var _arena := Encounter.new()
var _guest: Dictionary
var _friend: Dictionary
var _host: Dictionary
var _hits: Array[EmberGuard] = []
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _hero(point: Vector2) -> Dictionary:
	var rig: EmberGuard = Guard.instantiate()
	_stage.add_child(rig)
	rig.position = point
	return {&"rig": rig, &"motion": Motion.new(rig), &"health": 100}


func _run() -> void:
	root.add_child(_stage)
	_stage.position = Vector2(37, 16)
	var room := Node2D.new()
	room.name = "WatchCrypt"
	_stage.add_child(room)
	_stage.add_child(_arena)
	_host = _hero(Vector2(110, 512))
	_guest = _hero(Vector2(1110, 512))
	_friend = _hero(Vector2(2020, 512))
	_arena.setup(_host.rig, _host.motion, FLOOR)
	_arena.set_allies([_guest, _friend])
	_arena.ally_hit.connect(func(rig: EmberGuard, _kind: StringName, _direction: Vector2, _amount: int, _fatal: bool) -> void:
		_hits.append(rig))
	_arena.critical_chance = 0
	_arena.start_room(FLOOR, PackedVector2Array([Vector2(920, 512)]))
	_arena.set_active(true, 100)
	_check_targeting()
	_check_attacks()
	_check_specials()
	_check_repel()
	_arena.set_allies([])
	_check(not _arena.ally_spell_hit(_guest, 0, 1, Vector2.RIGHT) and _arena._nearest_hero(_guest.rig.position).rig == _host.rig,
		"Disconnected players lose both targeting and attack authority")
	_stage.free()
	quit(1 if _failures > 0 else 0)


func _check_targeting() -> void:
	var first := _arena._enemies[0]
	_arena.tick(STEP)
	_check(first.rig.position.x > 920, "Pursuit selects a closer guest instead of the distant host")
	for i in 240:
		_arena.tick(STEP)
		if not _hits.is_empty():
			break
	_check(_hits == [_guest.rig] and _guest.health < 100 and _friend.health == 100 and _arena._player_health == 100,
		"A real enemy swing damages its guest target and identifies the recipient")
	_guest.health = 0
	_arena.update_player_health(0)
	_check(_arena._nearest_hero(first.rig.position).rig == _friend.rig,
		"Enemies skip dead players, even after the host dies")
	_guest.motion.reset(1)
	_guest.health = 100
	_arena.update_player_health(100)


func _check_attacks() -> void:
	_arena.start_room(FLOOR, PackedVector2Array([Vector2(1060, 512), Vector2(1700, 512)]))
	var center := _arena.aim_point(0)
	var blade := PackedVector2Array([center + Vector2.LEFT * 42, center + Vector2.RIGHT * 42])
	_arena.critical_chance = 1.0
	var guest_strike := _arena.ally_sweep(_guest, &"near", 1, blade, blade)
	var duplicate := _arena.ally_sweep(_guest, &"near", 1, blade, blade)
	_friend.rig.position = Vector2(1010, 512)
	var friend_strike := _arena.ally_sweep(_friend, &"near", 1, blade, blade)
	_check(guest_strike.is_finite() and not duplicate.is_finite() and friend_strike.is_finite(),
		"Each guest owns its melee serial and cannot hit twice with one strike")
	_arena.critical_chance = 0.0
	_check(_arena.player_sweep(&"near", 1, blade, blade).is_finite(),
		"The host can land a swing with that same serial")
	_arena.critical_chance = 1.0
	var before := _arena._enemies[1].health
	_check(_arena.ally_spell_hit(_guest, 1, 7, Vector2.RIGHT, &"pistol") and _arena._enemies[1].health == before - 7,
		"Guest projectiles do not inherit host critical rolls")
	_arena.set_allies([_friend])
	var contacts := _arena._enemies[0].last_received
	_check(not contacts.has(_guest.rig.get_instance_id()) and contacts.has(_friend.rig.get_instance_id()),
		"Leaving clears old attack IDs while preserving the remaining player's hits")
	_arena.set_allies([_guest, _friend])
	_friend.rig.position = Vector2(2020, 512)
	_arena.critical_chance = 0.0


func _check_specials() -> void:
	_arena.start_room(FLOOR, PackedVector2Array([Vector2(1450, 600), Vector2(660, 512)]), [], true)
	_arena._pillar_next = true
	_arena.update_player_health(0)
	_arena.tick(STEP)
	_check(_arena._magic.pillar_base == _guest.rig.position, "Pillar warning targets the nearest living guest")
	for i in 90:
		_arena.tick(STEP)
		if _guest.health < 100:
			break
	_check(_guest.health < 100 and _friend.health == 100, "A summoner still casts and damages guests when the host is dead")
	_guest.motion.reset(1)
	_guest.health = 100
	_arena.start_room(FLOOR, PackedVector2Array())
	_arena._spawn(Vector2(940, 512), Encounter.BRUTE)
	for i in 75:
		_arena.tick(STEP)
	_check(_guest.health == 82 and _friend.health == 100, "The brute hits a guest once per breath")
	_guest.motion.reset(1)
	_guest.health = 100
	_arena.update_player_health(100)


func _check_repel() -> void:
	_arena.start_room(FLOOR, PackedVector2Array([Vector2(695, 512), Vector2(1010, 512), Vector2(1500, 512)]))
	var boss := _arena._spawn(Vector2(750, 600), Encounter.BOSS)
	# The boss is pushed back even during an uninterruptible windup.
	var special := _arena._enemies[boss].special
	special._begin(Encounter.Brute.SPIN, Vector2.LEFT)
	_arena.set_obstacles([Rect2(1050, 486, 20, 78)])
	_arena.repel_enemies(Vector2(840, 512), 330)
	for i in 12:
		_arena.tick(STEP)
	var points := _arena.live_positions()
	_check(points[0].x < 650 and points[1].x > 1010 and points[1].x <= 1036.1 and points[boss].x < 750,
		"Emerald pulse pushes both ways, stops at obstacles and reaches the boss")
	_check(special.kind == Encounter.Brute.SPIN, "The pulse preserves the committed spin")
	_check(_arena._enemies[2].motion.combat_state() != &"ground_knockback", "A distant fiend is outside the pulse")
	for enemy in _arena._enemies:
		_check(enemy.health == enemy.health_max, "Repulsion deals no damage")


func _check(ok: bool, detail: String) -> void:
	if not ok:
		_failures += 1
	print("PASS " if ok else "FAIL ", detail)
