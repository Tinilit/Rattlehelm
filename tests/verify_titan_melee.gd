extends SceneTree
## Titan sword height, lane limits and impulse through both party attack paths.

const Arena := preload("res://game/crypt_encounter.gd")
const Motion := Arena.Motion
const Guard := Arena.GUARD
const FLOOR := Rect2(60, 472, 1200, 382)
const STEP := 1.0 / 60.0

var stage := Node2D.new()
var arena := Arena.new()
var host := Guard.instantiate() as EmberGuard
var motion: Motion
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failed += 1
		push_error(message)


func _run() -> void:
	root.add_child(stage)
	stage.position = Vector2(81, -73)
	var room := Node2D.new()
	room.name = "WatchCrypt"
	stage.add_child(room)
	stage.add_child(arena)
	stage.add_child(host)
	host.position = Vector2(320, 640)
	host.equip_hand(&"near", &"falchion")
	motion = Motion.new(host)
	motion.configure_player(1.35, 0.18, 0.6, 800)
	motion.strike_sampled.connect(arena.player_sweep)
	arena.setup(host, motion, FLOOR)
	arena.demon_types = 1
	arena.critical_chance = 0.0
	arena.start_room(FLOOR, [Vector2(456, 640)])
	arena.set_active(true, 100)
	motion.apply_tonic(&"titan_potion")
	motion.advance_2d(0.25, Vector2.ZERO, false, arena._floor)
	_check(host.titan_scale == 2.0 and motion.request_attack(&"horizontal", &"near"), "Start a full-size Titan cut")
	for frame in 40:
		motion.advance_2d(STEP, Vector2.ZERO, false, arena._floor)
	var enemy := arena._enemies[0]
	_check(enemy.health == enemy.health_max - 24 and enemy.motion.plane_knockback_velocity().x > 600.0
		and enemy.motion.combat_state() == &"airborne_knockback", "One real sword sweep doubles damage and launches")
	enemy.motion.advance_2d(0.32, Vector2.ZERO, false, arena._floor)
	_check(enemy.rig.position.x > 555 and enemy.motion.visual_height() > 40, "Strong travel and lift after hitstop")
	_check_projection()
	_check_greatsword()
	_check_guest()
	_check_resistance()
	stage.free()
	print("Titan melee failures: ", failed)
	quit(int(failed > 0))


func _check_projection() -> void:
	arena.start_room(FLOOR, [Vector2(454, 680)])
	var enemy := arena._enemies[0]
	var center := arena.aim_point(0)
	var high := Vector2(center.x, host.global_position.y + 2.0 * (center.y - enemy.rig.global_position.y))
	var blade := PackedVector2Array([high - Vector2(60, 0), high + Vector2(12, 0)])
	_check(not Arena.Sweep.guard_contact(enemy.rig, blade, blade).is_finite(), "Raised steel clears the head")
	var short := PackedVector2Array([high - Vector2(100, 0), high - Vector2(83, 0)])
	_check(not arena.player_sweep(&"near", 71, short, short).is_finite(), "Height correction cannot extend the tip")
	host.position.y -= 12
	_check(not arena.player_sweep(&"near", 71, blade, blade).is_finite(), "A Titan still cannot cross a distant lane")
	host.position.y += 12
	_check(arena.player_sweep(&"near", 71, blade, blade).is_finite()
		and not arena.player_sweep(&"near", 71, blade, blade).is_finite(), "One projected hit per target per swing")
	motion.clear_tonics()
	_check(not arena.player_sweep(&"near", 72, blade, blade).is_finite(), "No projected hit after the potion expires")


func _check_greatsword() -> void:
	motion.reset(-1)
	host.equip_hand(&"near", &"greatsword")
	arena.start_room(FLOOR, [Vector2(265, 640), Vector2(100, 640)])
	motion.apply_tonic(&"titan_potion")
	motion.advance_2d(0.25, Vector2.ZERO, false, arena._floor)
	_check(motion.request_attack(&"heavy", &"near"), "Prepare a leftward Titan greatsword swing")
	for frame in 72:
		motion.advance_2d(STEP, Vector2.ZERO, false, arena._floor)
	for i in 2:
		_check(arena._enemies[i].health == 0, "The same swing reaches the hilt and tip targets")
	host.equip_hand(&"near", &"falchion")


func _check_guest() -> void:
	var rig := Guard.instantiate() as EmberGuard
	stage.add_child(rig)
	rig.position = Vector2(880, 640)
	rig.equip_hand(&"near", &"falchion")
	var controller := Motion.new(rig)
	controller.configure_player(1.35, 0.18, 0.6, 800)
	var guest := {rig = rig, motion = controller, slot = 2, health = 100}
	arena.set_allies([guest])
	arena.start_room(FLOOR, [Vector2(750, 640)], [], false, Arena.Street.new(1, 42, -1, false, &"", false, 1))
	var zombie := arena._enemies[0]
	zombie.health = 20
	controller.apply_tonic(&"titan_potion")
	rig.set_titan_scale(2.0)
	var point := arena.aim_point(0)
	var blade := PackedVector2Array([point + Vector2(80, 0), point])
	_check(arena.ally_sweep(guest, &"near", 1, blade, blade).is_finite() and zombie.rig.is_undead()
		and zombie.health == 0 and zombie.downed_time == Arena.UNDEAD_RECOVERY
		and zombie.motion.plane_knockback_velocity().x < -500,
		"A guest's low cut launches the zombie left and preserves its resurrection")
	arena.set_allies([])
	rig.free()


func _check_resistance() -> void:
	arena.start_room(FLOOR, [Vector2(457, 640)], [], false, Arena.Street.new(1, 42))
	motion.apply_tonic(&"titan_potion")
	arena.spell_hit(0, {reaction = &"hit_reaction", damage = 2}, Vector2.RIGHT)
	_check(not arena._enemies[0].propelled, "Spells do not inherit the melee impulse")
	var slot := arena._spawn(Vector2(930, 640), Arena.BOSS)
	var boss := arena._enemies[slot]
	boss.special._begin(Arena.Brute.SPIN, Vector2.LEFT)
	arena._player_hit(arena._host, slot, &"hit_reaction", Vector2.RIGHT, 24, 0, arena.aim_point(slot), false, &"near")
	_check(boss.health == boss.health_max - 24 and not boss.propelled and boss.special.kind == Arena.Brute.SPIN,
		"A committed boss still takes damage without interrupting the spin")
