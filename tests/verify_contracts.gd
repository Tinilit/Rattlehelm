extends SceneTree
## Exercise the same board, menu, linked plans and pooled actors as the Web game.
const MAIN := preload("res://game/Main.tscn")
const Plan := preload("res://game/depth_room.gd")
const FINISH := {&"damage": 100000, &"reaction": &"hit_reaction"}
var yard
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if ok:
		print("PASS ", label)
	else:
		failures += 1
		push_error(label)


func _step(frames: int) -> void:
	for i in frames:
		yard.tick(1.0 / 60.0, Vector2.ZERO, false)


func _run() -> void:
	yard = MAIN.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_combat_effects(false)
	var board = yard.contracts
	board.save_progress = false
	board.completed = 0
	yard.guard.position = board.BOARD
	_check(yard.request_interaction() and board.visible and board.choice == 1, "F opens the guild board")
	_check(not board.available(2) and not board.available(3), "Only the village is initially unlocked")
	board.close()
	board.finish(1)
	yard.start_coop()
	yard.party.join(2)
	var guest = yard.party.guests[2]
	guest.rig.position = board.BOARD
	_check(yard.guest_interact(guest) and board.operator_slot == 2 and board.choice == 2, "Guest can open the unlocked map")
	yard.party.command([2, "action", "close"])
	_check(not board.visible and yard.request_interaction() and board.available(1) and board.available(2)
		and not board.available(3), "The host can replay the village or select the graveyard")
	board._accept()
	var appearances := {}
	var passages := {}
	for n in range(1, Plan.LAST_VAULT + 1):
		var stage = yard._stage
		var arena = yard._encounter
		var plan = stage.plan
		_check(yard._in_crypt and plan.cemetery and plan.number == n and not plan.has_portal
			and plan.painting_id == n and arena.living_count() >= 4 and not plan.pits.is_empty(),
			"Vault %d has its own scenery, a patrol and a usable pit" % n)
		if plan.number != n:
			break
		for id in arena.live_positions():
			appearances[arena._enemies[id].skin] = true
			arena.spell_hit(id, FINISH, Vector2.RIGHT)
		_step(65)
		if plan.merchant_house:
			yard._enter_house()
			var house = yard._stage.plan
			passages[house.painting_id] = true
			_check(house.cemetery and house.merchant and yard._encounter.cleared()
				and house.pits.is_empty() and yard._stage.merchant.visible, "Warm, safe shop for %s" % plan.location_name())
			yard._leave_house()
		if not plan.finale:
			yard.guard.position = plan.exit
			guest.rig.position = plan.exit
			_check(yard.request_passage() and yard.request_passage(guest), "Both players enter the next area")
	_check(appearances.size() == 20 and passages.size() == 4, "All twenty undead and four shop interiors appear")
	var last_x: float = yard.guard.position.x
	_step(205)
	_check(yard._victory > 0.0 and yard.guard.position.x > last_x and guest.rig.position.x > last_x,
		"Both heroes run to the east after the final kill")
	_step(450)
	_check(not yard._in_crypt and board.completed == 2 and yard._near_board(yard.guard),
		"Party returns to the notice board with progress")
	yard.request_interaction()
	board.choice = 1
	board._accept()
	_check(yard._in_crypt and not yard._stage.plan.cemetery and yard._stage.plan.number == 1
		and not yard._encounter.cemetery and yard._encounter.living_count() > 0, "Village replay restores the demon roster")
	yard.queue_free()
	await process_frame
	quit(int(failures > 0))
