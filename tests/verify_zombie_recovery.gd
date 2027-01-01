extends SceneTree
## Death credit, ten prone seconds, permanent finishers and shared party inputs.
const Main := preload("res://game/Main.tscn")
const Encounter := preload("res://game/crypt_encounter.gd")
const Plan := preload("res://game/depth_room.gd")
const STEP := 1.0 / 60.0
const FEET := Vector2(485, 602)
const SPELL := {&"damage": 9999, &"reaction": &"hit_reaction"}
var yard
var arena: Encounter
var foe: Encounter.Demon
var failures := 0
var fragments := 0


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
	arena.shattered.connect(func(_rig, _origin): fragments += 1)
	_recovery()
	_throw()
	_permanent()
	_auto()
	_coop()
	yard.free()
	quit(int(failures > 0))


func _setup(pits: Array[Rect2] = []) -> void:
	yard.guard.position = FEET - Vector2(50, 0)
	yard.motion.reset(1)
	yard._inputs.clear()
	arena.set_obstacles([])
	arena.critical_chance = 0.0
	arena.start_room(yard._stage.plan.bounds, [FEET], pits, false, Plan.new(1, 1, -1, false, &"", false, 1))
	foe = arena._enemies[0]


func _step(frames: int) -> void:
	for i in frames:
		yard.tick(STEP, Vector2.ZERO, false)


func _down() -> void:
	arena.spell_hit(0, SPELL, Vector2.RIGHT)
	for i in 60:
		if foe.motion.is_prone():
			break
		_step(1)


func _recovery() -> void:
	_setup()
	_down()
	_check(foe.health == 0 and foe.motion.is_prone() and absf(foe.downed_time - 10.0) <= STEP
		and not arena.cleared() and arena.living_count() == 1 and arena._killed == 0,
		"A fallen zombie holds the door without earning a kill")
	_check(not arena.spell_hit(0, SPELL, Vector2.RIGHT) and not arena.cleared(), "Plain attacks do not finish a resting zombie")
	_step(593)
	_check(foe.motion.is_prone() and foe.health == 0 and not foe.dispersed, "Still down just before ten seconds")
	_step(12)
	_check(foe.health == foe.health_max and foe.motion.combat_state() == &"get_up"
		and arena._killed == 0 and arena.living_count() == 1, "One full-health rise at ten seconds")
	_step(58)
	_down()
	yard.guard.position = foe.rig.position - Vector2(45, 0)
	yard._submit(&"yard_attack")
	_step(23)
	_check(arena.cleared() and arena.living_count() == 0 and arena._killed == 1, "The primary ground attack ends the second life")
	_check(yard.motion.combat_state() in [&"stomp", &"soccer_kick"], "The boot follows through after a killing blow")
	_step(64)
	_check(foe.dispersed and arena._killed == 1, "The corpse retires exactly once")


func _throw() -> void:
	_setup()
	_down()
	yard.guard.position = foe.rig.position - Vector2(46, 0)
	yard._submit(&"grab")
	_step(45)
	yard.motion.aim_at(yard.to_global(foe.rig.position + Vector2(160, 0)))
	yard._submit(&"grab")
	_step(65)
	_check(foe.health == 0 and foe.motion.is_prone() and foe.downed_time > 8.0 and not arena.cleared(),
		"Landing on solid ground preserves the longer zombie recovery")
	var pit := Rect2(692, 564, 160, 72)
	_setup([pit])
	_down()
	yard.guard.position = foe.rig.position - Vector2(46, 0)
	yard._submit(&"grab")
	_step(60)
	_check(foe.motion.combat_state() == &"carried" and foe.downed_time > 0.0
		and not arena.cleared(), "A fallen zombie can be lifted")
	yard.motion.aim_at(yard.to_global(pit.get_center()))
	yard._submit(&"grab")
	_step(82)
	_check(arena.cleared() and arena._killed == 1 and not foe.alive(), "A pit permanently takes a downed captive")


func _permanent() -> void:
	_setup()
	arena.critical_chance = 1.0
	arena.spell_hit(0, {&"damage": 1, &"reaction": &"hit_reaction"}, Vector2.RIGHT, &"pistol")
	_check(foe.execution == null and foe.health == foe.health_max - 2 and foe.downed_time == 0.0,
		"A nonlethal crit only deals double damage")
	arena.spell_hit(0, SPELL, Vector2.RIGHT, &"pistol")
	_check(foe.execution != null and not foe.alive() and arena.cleared(), "Lethal dismemberment bypasses revival")
	_setup()
	foe.health = 1
	arena.detonate(foe.rig.global_position, 0)
	_check(fragments == 1 and foe.dispersed and arena.cleared(), "A lethal explosion scatters the zombie")
	_setup()
	_down()
	arena.detonate(foe.rig.get_part(&"torso").global_position, -1)
	_check(fragments == 2 and foe.dispersed and arena.cleared(), "Splash damage can finish an already fallen zombie")
	_setup()
	_down()
	arena.start_room(yard._stage.plan.bounds, [FEET], [], false, yard._stage.plan)
	arena.spell_hit(0, SPELL, Vector2.RIGHT)
	_check(arena.cleared() and arena._enemies[0].downed_time == 0, "A pooled village demon dies normally")


func _auto() -> void:
	_setup()
	_down()
	yard.guard.position = foe.rig.position - Vector2(174, 6)
	yard.set_autoplay(true)
	_step(110)
	yard.set_autoplay(false)
	_check(arena.cleared() and arena._killed == 1, "Autoplay walks up and finishes the last fallen zombie")


func _coop() -> void:
	yard.start_coop()
	yard.party.join(2)
	var guest = yard.party.guests[2]
	_setup()
	_down()
	guest.rig.position = foe.rig.position + Vector2(40, 0)
	yard.party.command([2, "input", 0, 0, 0.35, 0.75, 0])
	yard.party.command([2, "action", "kick"])
	yard.party.command([2, "action", "kick_stop"])
	_step(25)
	_check(arena.cleared() and arena._killed == 1, "Guest can finish a zombie felled by P1")
	_setup()
	_down()
	guest.rig.position = foe.rig.position + Vector2(40, 0)
	yard.guard.position = foe.rig.position - Vector2(44, 0)
	yard._submit(&"yard_attack")
	yard.party.command([2, "input", 0, 0, 0.35, 0.75, 1])
	_step(25)
	_check(arena.cleared() and arena._killed == 1, "Simultaneous boots award one kill")
	_setup()
	_down()
	guest.rig.position = foe.rig.position + Vector2(164, 0)
	yard.party.command([2, "action", "auto"])
	_step(110)
	_check(arena.cleared() and arena._killed == 1, "Guest Auto also closes to boot range")


func _check(ok: bool, label: String) -> void:
	if ok:
		print("PASS ", label)
	else:
		failures += 1
		push_error(label)
