extends SceneTree
## Exercise the fifth street sentry in an actual patrol on a translated stage.

const Encounter := preload("res://game/crypt_encounter.gd")
const Move := preload("res://game/brute_ability.gd")
const Guard := preload("res://actors/ember_guard/EmberGuard.tscn")
const Motion := preload("res://actors/ember_guard/guard_motion.gd")
const FLOOR := Rect2(60, 430, 2240, 220)
const STEP := 1.0 / 60.0

var _arena := Encounter.new()
var _hero := Guard.instantiate() as EmberGuard
var _motion: Motion
var _brute: Encounter.Demon
var _errors := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var stage := Node2D.new()
	root.add_child(stage)
	stage.position = Vector2(360, 57)
	var room := Node2D.new()
	room.name = "WatchCrypt"
	stage.add_child(room)
	stage.add_child(_hero)
	stage.add_child(_arena)
	_motion = Motion.new(_hero)
	_arena.setup(_hero, _motion, FLOOR)
	_arena.set_active(true, 100)
	for side: int in [-1, 1]:
		_check_rush(side)
		_check_breath(side)
		for gap: int in [26, 80, 148]:
			_place(gap, side)
			_brute.special._fire_delay = 4.0
			_ticks(34)
			_check(_arena._player_health < 100, "Axe connects at %d facing %d" % [gap, side])
	_check_interrupts()
	if _errors == 0:
		print("Brute patrol, charge, breath, axe sweep and interruption checks passed.")
	quit(int(_errors != 0))


func _place(gap: int, side: int) -> void:
	_hero.position = Vector2(800, 540)
	_motion.reset(-side)
	_arena.update_player_health(100)
	_arena.set_obstacles([])
	_arena.start_room(FLOOR, PackedVector2Array([Vector2(1650, 470), Vector2(1800, 480),
		Vector2(1910, 510), Vector2(2060, 580), _hero.position - Vector2(side * gap, 0)]), [], true)
	_brute = _arena._enemies[4]


func _check_rush(side: int) -> void:
	_place(415, side)
	_check(_brute.kind == Encounter.BRUTE and _brute.health == 280 and _brute.rig.held_item(&"near") == &"battle_axe"
		and is_equal_approx(_brute.rig.transform.x.length(), Move.DemonSkin.SKINS.boss.size),
		"The street Brute is an axe wielder the size of the Sovereign")
	var start := _brute.rig.position
	_ticks(20)
	_check(_brute.intent == Move.RUSH and _brute.rig.position.is_equal_approx(start)
		and _brute.motion.facing() == side, "Braces facing the player before moving")
	_ticks(29)
	_check((_brute.rig.position.x - start.x) * side > 150 and _arena._player_health == 100,
		"Rush accelerates before contact")
	_ticks(27)
	_check(_arena._player_health == 80 and (_hero.position.x - _brute.rig.position.x) * side > 0,
		"One rush hit, stopping on the approach side")
	_place(415, side)
	_ticks(20)
	_hero.position.y += 78
	_ticks(57)
	_check(_arena._player_health == 100 and _brute.motion.facing() == side
		and (_brute.rig.position.x - _hero.position.x) * side > 0, "Sidestepping lets the rush pass")
	_place(415, side)
	var wall := start.x + 220 * side
	_arena.set_obstacles([Rect2(wall - 5, 450, 10, 170)])
	_ticks(64)
	_check((_brute.rig.position.x - wall) * side < -14 and _arena._player_health == 100,
		"A solid prop stops a rushing Brute")


func _check_breath(side: int) -> void:
	_place(205, side)
	_ticks(31)
	_check(_brute.intent == Move.FIRE and _arena._player_health == 100 and _brute.motion.facing() == side
		and _brute.rig.get_part(&"head").texture == Move.DemonSkin.ROAR, "The mouth opens before damage")
	_motion.execution_invulnerable = true
	_ticks(20)
	_check(_arena._player_health == 100 and not _brute.special.dealt_damage, "Invulnerability blocks fire")
	_motion.execution_invulnerable = false
	_ticks(36)
	_check(_arena._player_health == 82 and _brute.special.dealt_damage, "One hit for the full exhale")
	_ticks(18)
	_check(not _brute.special.visible and _brute.rig.get_part(&"head").texture == Move.DemonSkin.SKINS.brute.head,
		"Recovery clears the flames and closes the mouth")
	_place(205, side)
	_ticks(28)
	_hero.position.y -= 70
	_ticks(57)
	_check(_arena._player_health == 100, "Stepping out of the fire lane avoids damage")


func _check_interrupts() -> void:
	_place(415, 1)
	_ticks(25)
	_arena.spell_hit(4, {damage = 5, reaction = &"hit_reaction"}, Vector2.LEFT)
	_check(_brute.health == 275 and _brute.special.rushing(), "A glancing hit does not stop the rush")
	_arena.spell_hit(4, {damage = 5, reaction = &"stagger"}, Vector2.LEFT)
	_check(_brute.special.kind.is_empty(), "A stagger interrupts the rush")
	_place(205, -1)
	_ticks(35)
	_arena.spell_hit(4, {damage = 500, reaction = &"hit_reaction"}, Vector2.RIGHT)
	_ticks(60)
	_check(not _brute.special.visible and _arena._player_health == 100, "No lingering fire after death")
	_place(205, -1)
	_ticks(31)
	_arena.set_active(false, 100)
	_check(not _brute.special.visible and _brute.special.kind.is_empty(), "Leaving the room cancels the ability")


func _ticks(count: int) -> void:
	for i in count:
		_arena.tick(STEP)
		_motion.advance(STEP, 0, false)


func _check(condition: bool, description: String) -> void:
	if not condition:
		_errors += 1
		push_error(description)
