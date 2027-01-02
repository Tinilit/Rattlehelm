extends SceneTree
## Exercise the same board, menu, linked plans and pooled actors as the Web game.
const MAIN := preload("res://game/Main.tscn")
const Plan := preload("res://game/depth_room.gd")
const Burial := preload("res://game/burial_scenery.gd")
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
	_check_refuges()
	yard = MAIN.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_combat_effects(false)
	var board = yard.contracts
	board.save_progress = false
	board.completed = 0
	_check(yard.request_interaction() and board.visible and board.choice == 1, "F opens the board at spawn")
	_check(board.available(1) and board.available(2) and not board.available(3)
		and not board.finished(1) and not board.finished(2), "Both contracts start open without victory marks")
	board.close()
	var spawn: Vector2 = yard.guard.position
	var former_exit := Vector2(1109, 548)
	yard.guard.position = former_exit
	yard._refresh_passage()
	_check(yard.GuildHall.BOARD_RECT.get_center().x == former_exit.x and yard._passage.visible
		and not yard.request_passage() and yard.request_interaction() and board.visible
		and not yard._in_crypt, "The old exit opens the board without sending the party outside")
	board.close()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = yard.get_canvas_transform() * Vector2(1109, 375)
	yard._unhandled_input(click)
	_check(board.visible, "Clicking the relocated board opens the map")
	board.close()
	yard.guard.position = spawn
	var legacy := ConfigFile.new()
	legacy.set_value("progress", "completed", 2)
	_check(board._read_progress(legacy) == 3, "Old sequential saves retain both completions")
	legacy.set_value("progress", "finished_mask", 2)
	_check(board._read_progress(legacy) == 2, "The new format can remember just the cemetery")
	yard.start_coop()
	yard.party.join(2)
	var guest = yard.party.guests[2]
	var guest_spawn: Vector2 = guest.rig.position
	guest.rig.position = former_exit
	_check(yard.interaction_hint(guest) == "Guild contracts" and yard.guest_interact(guest)
		and board.operator_slot == 2 and yard.party.doors.ready.is_empty(),
		"Guests can open the board at the old exit without a street vote")
	board.close()
	guest.rig.position = guest_spawn
	for slot in [3, 4]:
		yard.party.join(slot)
		_check(yard.interaction_hint(yard.party.guests[slot]) == "Guild contracts",
			"Player %d has the board action at their starting position" % slot)
		yard.party.leave(slot)
	_check(yard.guest_interact(guest) and board.operator_slot == 2 and board.available(2), "Guest can start either quest")
	yard.party.command([2, "action", "key", "ArrowRight"])
	_check(board.choice == 2, "Guest can select the cemetery before the first victory")
	yard.party.command([2, "action", "close"])
	yard.guard.position = board.BOARD
	_check(not board.visible and yard.request_interaction() and board.visible, "The host can use the physical board")
	for key in [KEY_RIGHT, KEY_ENTER]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = true
		root.push_input(event, true)
		event.pressed = false
		root.push_input(event, true)
	_check_bone(guest.pack)
	var appearances := {}
	var passages := {}
	var crit: float = yard._encounter.critical_chance
	# Dismember the shamblers and drop intact plate into a chasm.
	yard._encounter.critical_chance = 1.0
	for n in range(1, Plan.LAST_VAULT + 1):
		var stage = yard._stage
		var arena = yard._encounter
		var plan = stage.plan
		_check(yard._in_crypt and plan.cemetery and plan.number == n and not plan.has_portal
			and plan.painting_id == n and arena.living_count() >= 4 and plan.pits.is_empty() == (n == 1),
			"Cemetery area %d has its own scenery, a patrol and the correct terrain" % n)
		if plan.number != n:
			break
		if plan.has_lich:
			_check(arena._enemies[2].kind == arena.LICH and arena._enemies[0].kind == arena.KNIGHT
				and arena._enemies[1].kind == arena.KNIGHT and arena._knight_posts.size() == 2,
				"Both players encounter the same lich and two shield knights in area %d" % n)
		for id in arena.live_positions():
			var enemy = arena._enemies[id]
			appearances[enemy.skin] = true
			if n == 1:
				continue
			arena.spell_hit(id, FINISH, Vector2.RIGHT, &"pistol")
			if enemy.kind == arena.KNIGHT:
				enemy.rig.position = plan.pits[0].get_center()
				_check(enemy.downed_time > 0.0 and arena._enemy_fell(id) and not enemy.alive(),
					"A lethal critical fells the armored knight and a pit prevents revival")
		if n == 1:
			_check(stage.gate.lift == 1.0 and not arena.cleared() and not board.finished(2),
				"An open exit does not award a victory")
			yard.guard.position = plan.entry
			guest.rig.position = plan.entry
			_check(yard.request_passage() and yard.request_passage(guest) and not yard._in_crypt
				and yard._near_board(yard.guard) and not yard.request_passage() and yard.request_interaction()
				and board.visible and board.choice == 2, "Returning from a quest offers that quest at the board")
			board._accept()
			_check(yard._in_crypt and yard._stage.plan == plan and not arena.cleared(),
				"Resuming through the board keeps the same graveyard and patrol")
		if plan.finale:
			_check(plan.location_name() == "The Last Hill" and stage.gate.lift == 0.0, "The Last Hill cannot be bypassed")
		if plan.merchant_house or plan.finale:
			# Clear the outside horde before asking for the shop or the final exit.
			yard.guard.position = arena.wave_approach(yard.guard.position)
			for frame in 720:
				arena.tick(1.0 / 60.0)
				for id in arena.live_positions():
					arena.spell_hit(id, FINISH, Vector2.RIGHT, &"pistol")
				if arena.cleared():
					break
			_check(arena.cleared() and arena._rift.landed == (5 if n == 2 else 10),
				"The full wave counts before entering the refuge or finishing the cemetery")
		_step(65)
		if plan.merchant_house:
			yard.guard.position = plan.house
			guest.rig.position = plan.house
			_check(stage.marker.visible and stage.marker.position.x == plan.house.x
				and yard.interaction_hint(guest) == ("Enter church" if plan.number == 6 else "Visit trader")
				and yard.request_interaction() and yard.guest_interact(guest),
				"Both players can use F at the marked gate in %s" % plan.location_name())
			var house = yard._stage.plan
			passages[house.painting_id] = true
			_check(house.cemetery and house.merchant and yard._encounter.cleared()
				and house.pits.is_empty() and yard._stage.merchant.visible, "Warm, safe shop for %s" % plan.location_name())
			if n == 6:
				_check_church(plan, guest)
			yard.guard.position = house.exit
			guest.rig.position = house.exit
			_check(yard.request_interaction() and yard.guest_interact(guest) and yard._stage.plan == plan
				and yard.guard.position.distance_to(plan.house) < 36, "The party returns at the same entrance")
		if not plan.finale:
			yard.guard.position = plan.exit
			guest.rig.position = plan.exit
			_check(yard.request_passage() and yard.request_passage(guest), "Both players enter the next area")
	var roster := [&"zombie_19", &"zombie_17", &"zombie_10", &"zombie_01", &"zombie_03",
		&"vampire_92", &"vampire_97"]
	if appearances.has(&"lich_54"):
		roster.append(&"lich_54")
	_check(appearances.size() == roster.size() and appearances.has_all(roster) and passages.size() == 4,
		"The cemetery fields five zombies, two black knights and occasional liches, with four safe shops")
	yard._encounter.critical_chance = crit
	var last_x: float = yard.guard.position.x
	var guest_last_x: float = guest.rig.position.x
	_step(205)
	_check(yard._victory > 0.0 and yard.guard.position.x > last_x and guest.rig.position.x > guest_last_x,
		"Both heroes run to the east after the final kill")
	_step(450)
	_check(not yard._in_crypt and board.finished(2) and not board.finished(1) and yard._near_board(yard.guard),
		"Finishing the cemetery first leaves the village unchecked")
	yard.request_interaction()
	board.choice = 1
	board._accept()
	_check(yard._in_crypt and not yard._stage.plan.cemetery and yard._stage.plan.number == 1
		and not yard._encounter.cemetery and yard._encounter.living_count() > 0, "Choosing the village restores the demon roster")
	board.finish(1)
	_check(board.finished(2) and board.finished(1) and not board.finished(3), "Both orders preserve both marks")
	yard.queue_free()
	await process_frame
	quit(int(failures > 0))


func _check_church(street: Plan, guest: Dictionary) -> void:
	var village := Plan.new(7, 113)
	_check(village.church_house and not village.house.is_zero_approx() and village.special_plan().church,
		"The village has its own accessible church without replacing a specialist")
	var room: Plan = yard._stage.plan
	_check(room.church and room.painting_id == Plan.SANCTUARY and yard._stage.merchant.figure.priest,
		"The gate leads to the priest and the stained-glass sanctuary")
	var flask: Dictionary = guest.pack.entry(&"holy_water")
	var initial: int = flask.stock
	yard.guard.position = yard._stage.display.approach(-1)
	_check(yard.request_interaction() and flask.stock == initial, "The altar waits for the kneeling animation")
	_step(100)
	_check(flask.stock == initial + 1 and street.special_plan().stand_items.is_empty()
		and not yard.request_interaction(), "One shared holy water pickup per church survives re-entry")
	guest.rig.position = yard._stage.merchant.position + Vector2(-88, 30)
	yard._gold = 24
	_check(yard.guest_interact(guest), "A guest can trade with the priest")
	var shop = yard.party.menus.trade
	if is_instance_valid(shop):
		_check(shop._offers[0].id == &"holy_water" and shop.transact() and shop.transact()
			and not shop.transact() and yard._gold == 0 and flask.stock == initial + 3,
			"Additional holy water stacks for the whole party and costs twelve gold per vial")
		shop.close()


func _check_refuges() -> void:
	# View 6 belongs to the village church. View 21 replaces it outdoors.
	var outdoors := [1, 2, 3, 4, 5, 21, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16]
	for id in outdoors:
		var art := load("res://content/contracts/views%d.png" % id) as Texture2D
		_check(art != null and art.get_width() >= 1700 and art.get_height() >= 880,
			"Full-resolution cemetery panorama %d" % id)
	var gate := load("res://content/contracts/wicket.png") as Texture2D
	_check(gate != null and gate.get_image().get_pixel(0, 0).a < 0.05, "The cemetery gate has a transparent surround")
	var aligned := true
	var open_air := true
	var escorted := true
	var widths := {}
	for run in 24:
		var leads := {}
		for n in range(1, Plan.LAST_VAULT + 1):
			var plan := Plan.new(n, run, -1, false, &"", false, n)
			if plan.has_lich:
				escorted = escorted and plan.knight_count == 2 and plan.enemies[2].x >= \
					maxf(plan.enemies[0].x, plan.enemies[1].x) + Plan.LICH_GUARD_GAP
			if not plan.burial_panels.is_empty():
				leads[plan.burial_panels[0]] = true
			for panel in plan.burial_panels:
				open_air = open_air and panel in outdoors
			var rect := Burial.gate_rect(plan)
			if n not in [2, 6, 10, 14]:
				aligned = aligned and not rect.has_area() and plan.house.is_zero_approx()
				continue
			widths[plan.width] = true
			aligned = aligned and rect.has_area() and is_equal_approx(rect.get_center().x, plan.house.x) \
				and absf(rect.end.y - Burial.CURB) < 20 and rect.position.x > 0 and rect.end.x < plan.width
			for prop in plan.props:
				aligned = aligned and absf(plan.house.x - prop.x) > 205
			for gap in plan.pits:
				aligned = aligned and not gap.grow(60).has_point(plan.house)
		open_air = open_air and leads.has_all(outdoors)
	_check(open_air, "Every area opens on its own outdoor graveyard and uses only cemetery panoramas")
	_check(escorted, "Even after chasms displace patrols, both escorts spawn a grenade's width ahead of their lich")
	_check(aligned and widths.size() >= 5, "Only the four working entrances get gates with clear approaches at every width")


func _check_bone(pack) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7309
	var found := {}
	var bone := 0
	var outside := 0
	for i in 500:
		var item: Dictionary = pack.roll_armor(rng, true)
		if item.get(&"armor_id", item.id) == &"bone":
			bone += 1
			if not found.has(item.slot):
				pack.collect(item.id, item.slot, 1, true)
				found[item.slot] = item.stock == 1 and pack.worn[item.slot] == item.index
		var other: Dictionary = pack.roll_armor(rng)
		if other.get(&"armor_id", other.id) == &"bone":
			outside += 1
	_check(found.size() == 3 and not found.values().has(false) and bone in range(70, 130)
		and outside == 0, "Bone drops sometimes, only in the cemetery, and all three pieces equip")
