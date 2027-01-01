extends SceneTree
## The host runs a single AI and damage simulation on a translated stage.

const Encounter := preload("res://game/crypt_encounter.gd")
const Main := preload("res://game/Main.tscn")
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
	_check_tesla()
	_check_repel()
	_arena.set_allies([])
	_check(not _arena.ally_spell_hit(_guest, 0, 1, Vector2.RIGHT) and _arena._nearest_hero(_guest.rig.position).rig == _host.rig,
		"Disconnected players lose both targeting and attack authority")
	_stage.free()
	_check_finishers()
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
	_guest.rig.equip_hand(&"far", &"dagger")
	_host.rig.equip_hand(&"near", &"dagger")
	for attack: StringName in Encounter.Combat.ATTACK_REACTIONS:
		var effect := Encounter.Combat.attack_effect(_host.rig, &"near", attack, Encounter.Combat.ATTACK_REACTIONS[attack])
		_check(effect.kind == Encounter.Combat.ATTACK_REACTIONS[attack] and Encounter.Combat.melee_damage(effect.kind, effect.scale) == 3,
			"Dagger keeps its reaction and deals three damage on %s" % attack)
	var center := _arena.aim_point(0)
	var blade := PackedVector2Array([center + Vector2.LEFT * 42, center + Vector2.RIGHT * 42])
	_arena.critical_chance = 1.0
	var hp := _arena._enemies[0].health
	var guest_strike := _arena.ally_sweep(_guest, &"far", 1, blade, blade)
	var duplicate := _arena.ally_sweep(_guest, &"far", 1, blade, blade)
	_check(_arena._enemies[0].health == hp - 6, "Guest off-hand dagger crit deals six damage")
	_friend.rig.position = Vector2(1010, 512)
	var friend_strike := _arena.ally_sweep(_friend, &"near", 1, blade, blade)
	_check(guest_strike.is_finite() and not duplicate.is_finite() and friend_strike.is_finite(),
		"Each guest owns its melee serial and cannot hit twice with one strike")
	_arena.critical_chance = 0.0
	hp = _arena._enemies[0].health
	_check(_arena.player_sweep(&"near", 1, blade, blade).is_finite() and _arena._enemies[0].health == hp - 3,
		"The host's main-hand dagger deals three damage with that same serial")
	_host.rig.equip_amulet(EmberGuard.CRIT_MEDALLION)
	_check(is_equal_approx(_guest.rig.critical_rate(), 0.05) and is_equal_approx(_host.rig.critical_rate(), 0.25),
		"Guest projectiles do not inherit the host's medallion")
	_host.rig.equip_amulet(&"")
	_arena.critical_chance = 1.0
	var before := _arena._enemies[1].health
	_check(_arena.ally_spell_hit(_guest, 1, 7, Vector2.RIGHT, &"pistol") and _arena._enemies[1].health == before - 14,
		"Guest critical hits double damage like host hits")
	_arena.set_allies([_friend])
	var contacts := _arena._enemies[0].last_received
	_check(not contacts.has(_guest.rig.get_instance_id()) and contacts.has(_friend.rig.get_instance_id()),
		"Leaving clears old attack IDs while preserving the remaining player's hits")
	_arena.set_allies([_guest, _friend])
	_friend.rig.position = Vector2(2020, 512)
	_arena.critical_chance = 0.0


func _check_specials() -> void:
	_arena.start_room(FLOOR, PackedVector2Array([Vector2(1450, 600), Vector2(660, 512)]), [], true)
	_arena._enemies[1].magic.pillar_next = true
	_arena.update_player_health(0)
	_arena.tick(STEP)
	_check(_arena._enemies[1].magic.pillar_base == _guest.rig.position, "Pillar warning targets the nearest living guest")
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


func _check_tesla() -> void:
	_arena.start_room(FLOOR, PackedVector2Array([Vector2(960, 512), Vector2(867, 512), Vector2(680, 512)]))
	var first := _arena._enemies[0]
	var second := _arena._enemies[1]
	var far := _arena._enemies[2]
	first.motion.request_attack(&"horizontal")
	var links := _arena.tesla_discharge(0, Vector2.LEFT, _guest)
	_check(links.size() == 5 and first.health == first.health_max - 12 and second.health == second.health_max - 12
		and far.health == far.health_max and far.stun == 0.0, "A guest can repeatedly shock a close pair without reaching a distant third")
	_check(first.stun == 0.5 and second.stun == 0.5 and first.motion.attack_name().is_empty()
		and _guest.health == 100 and _friend.health == 100, "Tesla interrupts a swing and stuns both enemies without hitting allies")
	second.health = 1
	links = _arena.tesla_discharge(0, Vector2.LEFT, _guest)
	_check(links.size() == 2 and second.health <= 0, "A dead enemy is never picked again in the same discharge")


func _check_repel() -> void:
	_arena.start_room(FLOOR, PackedVector2Array([Vector2(695, 512), Vector2(1010, 512), Vector2(1500, 512)]))
	var boss := _arena._spawn(Vector2(750, 600), Encounter.BOSS)
	# Renewal is an exception to the boss's usual resistance during windup.
	var special := _arena._enemies[boss].special
	special._begin(Encounter.Brute.SPIN, Vector2.LEFT)
	var fighter := _arena._enemies[0]
	_check(fighter.motion.request_attack(&"horizontal"), "A warrior starts a swing before Renewal")
	_arena.set_obstacles([Rect2(1050, 486, 20, 78)])
	_arena.repel_enemies(Vector2(840, 512), 330)
	for i in 12:
		_arena.tick(STEP)
	var points := _arena.live_positions()
	_check(points[0].x < 650 and points[1].x > 1010 and points[1].x <= 1036.1 and points[boss].x < 750,
		"Emerald pulse pushes both ways, stops at obstacles and reaches the boss")
	_check(special.kind.is_empty() and fighter.motion.attack_name().is_empty(), "The pulse cancels spin and melee windups")
	_check(_arena._enemies[2].stun == 0 and _arena._enemies[2].motion.combat_state() != &"ground_knockback",
		"A distant fiend is outside the pulse")
	for enemy in _arena._enemies:
		_check(enemy.health == enemy.health_max, "Repulsion deals no damage")
	for i in 47:
		_arena.tick(STEP)
	for index in [0, 1, boss]:
		var enemy := _arena._enemies[index]
		_check(enemy.stun > 0 and enemy.intent == &"stunned" and enemy.motion.attack_name().is_empty(),
			"Enemy %d remains stunned for the full second, including after a wall rebound" % index)
	_arena.tick(STEP)
	_check(fighter.stun == 0 and _arena._enemies[boss].stun == 0, "The stun ends after exactly 60 simulation steps")
	_arena.tick(STEP)
	_check(fighter.intent != &"stunned" and _arena._enemies[boss].intent != &"stunned", "Normal AI resumes after one second")

	_arena.start_room(FLOOR, PackedVector2Array([Vector2(1450, 600), Vector2(660, 512)]), [], true)
	_arena._enemies[1].magic.pillar_next = true
	_arena.tick(STEP)
	_check(_arena._enemies[1].magic.cast == &"pillar", "A summoner begins a pillar spell")
	_arena.repel_enemies(_arena._enemies[1].rig.position, 120)
	for i in 59:
		_arena.tick(STEP)
	_check(_arena._enemies[1].magic.cast.is_empty() and _arena._enemies[1].intent == &"stunned" and not _arena._ward_blocks(_arena._enemies[1], _host.rig),
		"Renewal cancels the pillar and prevents further spells or wards while stunned")


func _check_finishers() -> void:
	var yard = Main.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_combat_effects(false)
	yard.start_coop()
	yard.party.join(2)
	var guest: Dictionary = yard.party.guests[2]
	guest.pack.collect(&"pistol")
	guest.pack.collect(&"falchion")
	_check(yard.set_loadout(&"near"), "P1 draws the falchion P2 collected for the paired finisher")
	var plan = yard.Stage.Plan.new(1, 42)
	plan.props.clear()
	plan.enemies = PackedVector2Array([Vector2(354, 535), Vector2(696, 535)])
	yard._stage.plan = plan
	yard.guard.position = yard.YARD_DOOR
	guest.rig.position = yard.YARD_DOOR
	_check(yard.guest_interact(guest), "P2 confirms the street entrance")
	_check(yard.request_passage() and not yard.party.equip(guest, &"pistol_falchion"),
		"P2 cannot take the falchion from P1's hand")
	yard.inventory.pack.collect(&"falchion")
	_check(yard.party.equip(guest, &"pistol_falchion")
		and guest.pack.worn.far != yard.inventory.pack.worn.near, "P2 equips the second copy in the offhand")
	var arena: Encounter = yard._encounter
	arena.critical_chance = 1.0
	for disconnect in [false, true]:
		yard.restart_encounter()
		yard.guard.position = Vector2(250, 535)
		guest.rig.position = Vector2(800, 535)
		guest.motion.reset(-1)
		guest.health = 60
		guest.mana = 0
		yard.mana = 0
		for i in 2:
			arena._enemies[i].health = 1
			arena._enemies[i].rig.position = plan.enemies[i]
		guest.motion.aim_at(arena.aim_point(1))
		guest.motion.request_attack(&"horizontal", &"far")
		for frame in 36:
			guest.motion.advance_2d(STEP, Vector2.ZERO, false, yard._floor)
			if guest.motion.execution_invulnerable:
				break
		_check(guest.motion.execution_invulnerable and guest.motion._finisher_hand == &"far"
			and guest.motion.facing() == -1 and arena._enemies[1].health == 1 and guest.mana == 0
			and not yard.motion.execution_invulnerable, "P2 reserves the victim with its own arm and facing")
		yard.party._friendly(guest, 80, yard.guard.global_position)
		_check(guest.health == 60 and not arena.trap_hit(1, 100), "P2 and its victim are protected until impact")
		if disconnect:
			yard.party.leave(2)
			_check(arena._enemies[1].health == 0 and arena.living_count() == 1 and yard.mana == 0,
				"Leaving mid-finisher settles the lethal contact without crediting P1")
			_check(yard.inventory.pack.owned_count(&"falchion") == 2 and yard.inventory.pack.owned_count(&"pistol") == 1,
				"Both of the departing guest's weapons return to the shared bag")
			break
		yard.motion.aim_at(arena.aim_point(0))
		yard.request_attack(&"horizontal", &"near")
		for frame in 36:
			yard.motion.advance_2d(STEP, Vector2.ZERO, false, yard._floor)
			if yard.motion.execution_invulnerable:
				break
		_check(yard.motion.execution_invulnerable and guest.motion.execution_invulnerable,
			"Two heroes can execute different enemies concurrently")
		for frame in 48:
			guest.motion.advance_2d(STEP, Vector2.ZERO, false, yard._floor)
		_check(guest.health == 70 and guest.mana == 30 and not guest.motion.execution_invulnerable
			and arena._enemies[1].health == 0 and arena._enemies[0].health == 1 and yard.mana == 0,
			"P2's impact restores only P2, once, and leaves the other victim pending")
		for frame in 48:
			yard.motion.advance_2d(STEP, Vector2.ZERO, false, yard._floor)
		_check(yard.mana == 30 and guest.mana == 30 and arena.cleared(), "P1 completes the second strike independently")
	yard.free()


func _check(ok: bool, detail: String) -> void:
	if not ok:
		_failures += 1
	print("PASS " if ok else "FAIL ", detail)
