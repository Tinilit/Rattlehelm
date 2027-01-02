extends SceneTree
## The east combat gate counts living votes. Passing through never heals.
const Main := preload("res://game/Main.tscn")
const Encounter := preload("res://game/crypt_encounter.gd")
const STEP := 1.0 / 60.0
var yard
var party
var arena: Encounter
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _step(frames: int) -> void:
	for i in frames:
		yard.tick(STEP, Vector2.ZERO, false)


func _street() -> void:
	var stage = yard._stage
	# Place the lone sentry away from both entrances and the moving voters.
	arena.set_obstacles([])
	arena.start_room(stage.plan.bounds, [Vector2(860, 610)])
	yard.guard.position = stage.plan.exit
	for guest in party.guests.values():
		if guest.health > 0:
			guest.rig.position = stage.plan.exit - Vector2(22, 0)


func _run() -> void:
	seed(223)
	root.size = Vector2i(1280, 720)
	yard = Main.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_combat_effects(false)
	yard._set_room(true)
	yard.start_coop()
	party = yard.party
	arena = yard._encounter
	party.join(2)
	party.join(3)
	var manual = party.guests[2]
	var fallen = party.guests[3]
	yard.set_reaction_preset(&"death")
	_street()
	fallen.mana = 5
	party.training_hit(fallen)
	_check(not arena.cleared() and yard.request_passage() and party.doors.label(1) == "Ready 1/2",
		"P1 waits for the other living player at the east gate")
	_check(not yard.request_passage(fallen) and not party.doors.confirm(3, &"next"),
		"Fallen guests cannot vote")
	_check(yard.request_passage(manual) and yard._stage.plan.number == 2 and not arena.cleared(),
		"Survivors enter the next occupied street")
	_step(2)
	_check(fallen.health == 0 and fallen.mana == 5 and fallen.motion.combat_state() == &"dead"
		and fallen.rig.position.distance_to(yard._stage.plan.entry) < 140,
		"A fallen guest stays down at the new entrance without gaining mana")
	party.join(4)
	var follower = party.guests[4]
	_street()
	yard.mana = 7
	arena.trap_hit(-1, 1000)
	follower.rig.position = yard._stage.plan.exit - Vector2(213, 0)
	party.toggle_auto(follower)
	_check(yard.request_passage(manual) and party.doors.leader_slot() == 2 and party.doors.label(2) == "Ready 1/2",
		"A living manual guest can lead Auto when P1 has fallen")
	for frame in 140:
		_step(1)
		if yard._stage.plan.number != 2:
			break
	_check(yard._stage.plan.number == 3 and party.doors.ready.is_empty() and follower.auto != null,
		"Auto reaches the guest's gate and confirms exactly once")
	_step(3)
	_check(yard._health.player == 0 and yard.mana == 7 and yard.motion.combat_state() == &"dead"
		and fallen.health == 0 and fallen.motion.combat_state() == &"dead" and not arena.cleared(),
		"Both P1 and P3 remain fallen while the new room is occupied")
	arena.set_obstacles([])
	arena.start_room(yard._stage.plan.bounds, [Vector2(860, 610)])
	arena.trap_hit(0, 1000)
	_step(1)
	_check(yard._health.player == 0 and fallen.health == 0, "The clear leaves both patients down")
	_step(540)
	_check(yard._health.player == 33 and yard.mana == 7 and fallen.health == 33
		and fallen.mana == 5 and yard.motion.can_switch_stance() and fallen.motion.can_switch_stance(),
		"Auto reaches and aids each patient separately after the transfer")

	party.leave(4)
	party.leave(3)
	_street()
	_check(not arena.cleared() and yard.request_passage() and party.doors.label(1) == "Ready 1/2",
		"A living guest must still agree during combat")
	party.training_hit(manual)
	_step(2)
	_check(yard._stage.plan.number == 4 and manual.health == 0 and party.doors.ready.is_empty(),
		"A death during a vote releases the waiting survivor")
	_check(not party.doors.confirm(1, &"street") and party.doors.label(1) == "Ready 1/2",
		"The survivor rule is exclusive to the east combat gate")
	party.doors.ready.clear()
	arena.set_obstacles([])
	arena.start_room(yard._stage.plan.bounds, [Vector2(860, 610)])
	arena.trap_hit(0, 1000)
	_step(1)
	yard.guard.position = manual.rig.position
	_check(yard.request_interaction(), "P1 can help P2 at the new entrance")
	_step(230)
	arena.start_room(yard._stage.plan.bounds, [Vector2(1220, 610)])
	arena.trap_hit(-1, 1000)
	party.toggle_auto(manual)
	_step(1)
	_check(party.doors.leader_slot() == 0 and manual.auto._target == 0 and party.doors.ready.is_empty(),
		"A lone Auto survivor pursues a distant enemy without waiting for P1")
	yard.free()
	quit(int(failures > 0))


func _check(ok: bool, label: String) -> void:
	if ok:
		print("PASS ", label)
	else:
		failures += 1
		push_error(label)
