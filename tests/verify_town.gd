extends SceneTree
## Visit the square's watchman and play the patrol houses along the seeded streets.
const MAIN := preload("res://game/Main.tscn")
const Plan := preload("res://game/depth_room.gd")
const Backdrop := preload("res://game/depth_backdrop.gd")
const Search := preload("res://game/scenery_search.gd")
const Door := preload("res://game/depth_door.gd")
const FINISH := {&"damage": 1000, &"reaction": &"hit_reaction"}
var yard
var failures := 0
var streets := {}
var homes := {}


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _step(frames: int) -> void:
	for i in frames:
		yard.tick(1.0 / 60.0, Vector2.ZERO, false)


func _interact() -> void:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_F
	key.pressed = true
	root.push_input(key, true)
	key.pressed = false
	root.push_input(key, true)


func _choose_village() -> bool:
	yard.guard.position = yard.Contracts.BOARD
	_interact()
	if not yard.contracts.visible or yard.contracts.choice != 1:
		return false
	_interact()
	return yard._in_crypt


func _clear() -> void:
	for id in yard._encounter.live_positions():
		yard._encounter.spell_hit(id, FINISH, Vector2.RIGHT)
	_step(90)


func _art_path(background: Backdrop) -> String:
	return background._art.resource_path if background._art != null else ""


func _check_detail(texture: Texture2D, size: Vector2, label: String) -> void:
	var hd := size * (1920.0 / 1280.0)
	_check(texture != null and texture.get_width() >= hd.x and texture.get_height() >= hd.y,
		"Full HD without upscaling for %s" % label)


func _scenery_cycle() -> void:
	var background := Backdrop.new()
	var search := Search.new()
	var doors := {}
	var paths := {}
	var names := {}
	# A cycle is odd in length. Every street must get an accessible house
	# once across two cycles, even if its first appearance has no door.
	for depth in range(1, 23):
		var street := Plan.new(depth, 29)
		var id := (depth - 1) % 11 - 1
		if id >= 0:
			id = posmod(id + 29, Plan.DISTRICTS.size())
		_check(street.scenery == id, "Scenery sequence at street %d" % depth)
		# Lantern Row has an extra patrol house before the regular even-street cycle.
		if depth == 1:
			_check(not street.house.is_zero_approx() and not street.special_house and not street.merchant_house,
				"The first street has a regular combat house")
		elif not street.house.is_zero_approx() and not street.special_house:
			_check(depth % 2 == 0 and not doors.has(id), "One entrance per pair of visits at %d" % depth)
			doors[id] = true
		var home := Plan.new(0, street.room_seed, street.scenery)
		var shop := Plan.new(0, street.room_seed, street.scenery, true)
		_check(home.entry == home.exit and home.bounds.has_point(home.exit) and is_equal_approx(home.exit.x, home.width * 0.5)
			and shop.entry == shop.exit and shop.exit == home.exit
			and street.entry == Plan.ENTRY and street.exit.x > street.width * 0.5,
			"Only interiors share a central doorway in district %d" % id)
		var original := Plan.new(0, street.room_seed)
		_check(home.scenery == id and home.indoors and home.bounds == original.bounds and home.exit == original.exit
			and home.enemies == original.enemies and home.chest_position == original.chest_position
			and home.chest_reward == original.chest_reward, "Changing the interior preserves the seeded patrol and reward")
		search.configure(shop)
		_check(absf(search._sites[0].x - search._sites[1].x) > Search.REACH.x, "Separate shop sites in district %d" % id)
		for site in search._sites:
			_check(site.x + Search.REACH.x < yard._stage.merchant.position.x - yard._stage.merchant.REACH.x,
				"Shop searches leave the entire approach clear in district %d" % id)
		for plan: Plan in [street, home]:
			background.setup(plan)
			var path := _art_path(background)
			var label := plan.location_name()
			var wall := Backdrop.wall(plan)
			search.configure(plan)
			for site in search._sites:
				_check(wall.has_point(site), "Both glints stay on the wall in %s" % label)
			_check_detail(background._art, wall.size, label)
			_check(is_equal_approx(wall.end.y, Backdrop.CURB), "Wall meets the floor in %s" % label)
			if plan.indoors:
				_check(background._wings.is_empty(), "Street textures released on entering %s" % label)
				_check_detail(background._ground, Backdrop.FLOOR_SPAN, "Floorboards")
			else:
				if not plan.house.is_zero_approx():
					_check(is_equal_approx(wall.get_center().x, plan.house.x), "Entrance alignment in %s" % label)
				_check_detail(background._ground, Vector2(Backdrop.LANE_WIDTH, wall.size.y), "Alley")
				for wing in background._wings:
					_check_detail(wing, Backdrop.FRONT, "Neighboring building")
				var span := Backdrop.FRONT.x + Backdrop.LANE_WIDTH
				_check(wall.position.x - span <= 0 and wall.end.x + (background._wings.size() - 1) * span >= plan.width,
					"Buildings reach both ends of %s" % label)
			if id == -1:
				var file := "hearth.png" if plan.indoors else ("lantern-row.png" if depth == 1 else "smithy.png")
				_check(path.get_file() == file, "Original streets and homes load their own painting")
				continue
			_check(path.get_file() == Plan.DISTRICTS[id].id + ".png", "Matching workshop and lane for %s" % label)
			var catalogue := homes if plan.indoors else streets
			if catalogue.has(id):
				_check(catalogue[id] == [path, label], "Revisiting %s loads the same art and name" % label)
				continue
			_check(not path.is_empty() and not paths.has(path), "Distinct texture for %s" % label)
			_check(not label.strip_edges().is_empty() and not names.has(label), "Distinct town name for %s" % path)
			paths[path] = true
			names[label] = true
			catalogue[id] = [path, label]
	_check(streets.size() == 10 and homes.size() == 10 and doors.size() == 11
		and paths.size() == 20 and names.size() == 20, "Ten streets and ten accessible interiors beyond the original town")
	background.setup(null)
	_check(background._art == null and background._ground == null and background._wings.is_empty(),
		"Resetting a street releases the selected paintings")
	background.free()
	search.free()


func _check_single_door() -> void:
	var inside: Plan = yard._stage.plan
	var doors: Array = yard._stage.get_children().filter(func(node): return node is Door and node.is_visible_in_tree())
	_check(inside.indoors and doors.size() == 1 and is_equal_approx(doors[0].position.x, inside.exit.x),
		"One visible door matches the interaction point in %s" % inside.location_name())


func _check_arrival() -> void:
	_check_single_door()
	_check(yard._near_exit() and is_equal_approx(yard.guard.position.x, yard._stage.plan.exit.x)
		and is_equal_approx(yard._camera.position.x, yard._stage.plan.exit.x),
		"Player and camera arrive at the same central door")


func _return_through_door(spawn: Vector2) -> void:
	var inside: Plan = yard._stage.plan
	for x in [inside.bounds.position.x + 16, inside.bounds.end.x - 16]:
		yard.guard.position = Vector2(x, 600)
		_step(20)
		_check_single_door()
		_check(is_equal_approx(yard._camera.position.x, inside.exit.x)
			and yard._camera.limit_left == -124 and yard._camera.limit_right == 1156,
			"The whole interior stays fixed in view at either wall of %s" % inside.location_name())
		_check(not yard.request_passage(), "No hidden exit at an old side doorway")
	yard.guard.position = spawn
	_step(1)
	_check(yard._passage.visible and yard._passage.text.begins_with("F ") and "Return" in yard._passage.text,
		"F offers a return at the original spawn point")
	_interact()
	_check(not yard._stage.plan.indoors, "F leaves through the centered door")
	if yard._in_crypt:
		_check(yard._camera.limit_left == 0 and yard._camera.limit_right == yard._stage.plan.width,
			"The street camera regains its full travel range")


func _special_house() -> void:
	var street: Plan = yard._stage.plan
	_clear()
	yard.guard.position = street.house
	_check(yard.request_passage() and yard._stage.plan == street.special_plan(),
		"The special house keeps its own equipment display")
	_step(1)
	_check_arrival()
	_return_through_door(yard.guard.position)


func _check_patrol(summoners: int, brutes: int) -> void:
	var roster: Array = yard._encounter.snapshot().map(func(enemy): return enemy.outfit)
	_check(roster.size() == yard._stage.plan.enemies.size() and roster.count(&"summoner") == summoners
		and roster.count(&"brute") == brutes, "Unexpected patrol in %s: %s" % [yard._stage.plan.location_name(), roster])


func _guild_halls() -> void:
	var hall: Node2D = yard._guild
	var seen := {}
	# The background must cover a full HD viewport without upscaling.
	var scale_hd := 1920.0 / 1280.0
	_check(hall.PAVING.get_width() >= hall.FLOOR.size.x * scale_hd
		and hall.PAVING.get_height() >= hall.FLOOR.size.y * scale_hd,
		"Guild paving covers the whole lane in full HD")
	_check(hall.index == posmod(yard._stage.run_seed, 10), "The run seed selects the initial guild")
	for i in 10:
		var doors: Array = yard.get_node(^"TrainingYard").get_children().filter(func(node): return node is Door)
		_check(doors.is_empty(), "No street arch in guild hall %d" % hall.index)
		var art: Texture2D = hall._art
		_check(art != null and art.get_width() >= hall.WALL.size.x * scale_hd
			and art.get_height() >= hall.WALL.size.y * scale_hd,
			"The guild loads a detailed wall painting at full HD")
		if art != null:
			seen[art.resource_path] = true
		# A zero offset advances to the next available hall.
		hall.start_run(0)
	_check(seen.size() == 10, "All ten guild halls use distinct artwork")
	var previous: int = hall.index
	yard.reset_training()
	_check(hall.index == previous, "Training reset preserves the hall")
	yard._new_run()
	_check(hall.index != previous, "A new run changes the guild hall")
	for site: Vector2 in hall.SITES:
		yard.guard.position = Vector2(site.x, 491)
		_step(1)
		_check(yard._passage.visible and yard._passage.text.contains("Search"), "Both guild supplies show the search action")


func _square_hut() -> void:
	var parked: Plan = yard._stage.plan
	var guild_view: Texture2D = yard._guild._art
	yard.guard.position = Plan.YARD_HOUSE
	_step(1)
	_check(yard._room_status.text.contains("Adventurers' Guild") and yard._yard_marker.is_visible_in_tree()
		and yard._yard_marker._watchman and yard._near_house(), "Shield marks the open watchman's hut")
	_interact()
	_step(1)
	_check_arrival()
	var hut: Plan = yard._stage.plan
	_check(hut.watchman and hut.scenery == Plan.WATCHMAN_DISTRICT and hut.enemies.is_empty()
		and yard._encounter.cleared() and yard._encounter.living_count() == 0
		and yard._stage.display.visible and hut.stand_items == [&"oak_buckler", &"falchion", &"pistol"]
		and yard._room_status.text.contains("Safe"), "A peaceful watchman's hut keeps its untouched equipment")
	_check(yard._active_chest() == null and yard._room_obstacles().is_empty(),
		"A chest from a previous patrol house cannot block the watchman's floor")
	_return_through_door(yard.guard.position)
	_check(not yard._in_crypt and yard._stage.plan == parked and yard._yard_marker.visible and yard._near_house()
		and yard._guild._art == guild_view and yard._guild.is_visible_in_tree(),
		"The watchman's door stays open and preserves the parked street")


func _house(summoners: int) -> void:
	var street = yard._stage
	var encounter = yard._encounter
	var outside: Plan = street.plan
	var id: int = outside.scenery
	var entrance := outside.house
	var street_path := _art_path(street._background)
	var remaining: int = yard.mana
	_check(yard.request_passage(), "Enter the marked house")
	var spawn: Vector2 = yard.guard.position
	_step(15)
	_check_arrival()
	var inside: Plan = yard._stage.plan
	var home := [_art_path(yard._stage._background), inside.location_name()]
	_check(inside.scenery == id and home == homes.get(id, ["res://content/rooms/town/hearth.png", "Hearth Hall"])
		and yard._room_status.text.contains(inside.location_name()), "The door opens its own named interior")
	_check(yard._stage.plan.indoors and yard._encounter.living_count() == 4
		and not yard._encounter._portal.visible and not street.visible, "A fresh indoor patrol replaces the street")
	_check_patrol(summoners, 0)
	_check(yard._props.footprints().is_empty(), "No street props block the house")
	_interact()
	_check(yard._stage.plan == inside and not yard.request_passage(), "The patrol locks the arrival door")
	var learned: bool = yard.knows_lightning
	var box = yard._active_chest()
	yard.guard.position = box.position + Vector2(-65, 0)
	_check(not yard.request_chest(), "The patrol guards the house reward")
	yard.guard.position = yard._stage.plan.exit
	_check(not yard.request_passage(), "No leaving through the locked gate")
	_clear()
	yard.guard.position = box.position + Vector2(-65, 0)
	_check(yard.request_chest(), "Clearing the house unlocks the reward")
	_step(39)
	_check(box.has_grimoire != learned, "The first house offers the book without repeats")
	_step(81)
	_check(not box.has_loot() and yard.knows_lightning, "The house gives its reward and teaches lightning")
	_return_through_door(spawn)
	_step(2)
	_check(yard.knows_lightning and yard._stage == street and yard._encounter == encounter and not box.visible,
		"Return to the same street with the interior and its chest retired")
	_check(street.plan == outside and _art_path(street._background) == street_path
		and is_equal_approx(yard.guard.position.x, entrance.x), "Restore the original painting and doorway on return")
	_check(not yard._near_house() and yard.mana == remaining, "No repeated house or mana refill on return")


func _run() -> void:
	seed(29)
	yard = MAIN.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_combat_effects(false)
	_scenery_cycle()
	_guild_halls()
	yard._stage.run_seed = 29
	yard.mana = 17
	_square_hut()
	_check(not yard.knows_lightning and yard.mana == 17, "Visiting the watchman grants no spell or mana")
	_check(_choose_village() and not yard._encounter.progress().portal_room, "Opening street has a patrol")
	_check_patrol(0, 0)
	_check(yard._stage.plan.scenery == -1 and yard._stage.plan.location_name() == "Lantern Row"
		and _art_path(yard._stage._background).get_file() == "lantern-row.png", "Lantern Row has its own art and name")
	var well = yard._stage.well
	_check(not yard._near_well(), "Well out of reach from the entrance")
	yard.guard.position = well.position + Vector2(0, 60)
	yard.refill_mana()
	yard.set_training_health(&"player", yard.MAX_HEALTH)
	_check(yard.request_passage() and not well.spent, "Full HP and mana keep the well available")
	yard.set_training_health(&"player", 34)
	_step(2)
	_check(yard._health.player == 34 and yard._passage.visible and "Drink" in yard._passage.text,
		"An injured player with full mana gets a prompt without consuming the well")
	yard._passage.pressed.emit()
	_check(yard._health.player == yard.MAX_HEALTH and yard._encounter._player_health == yard.MAX_HEALTH
		and yard.mana == yard.max_mana() and well.spent and not yard._near_well(),
		"The well fully heals the player in combat even at full mana")
	yard.mana = 5
	yard.set_training_health(&"player", 27)
	yard.guard.position = Plan.ENTRY
	_check(yard.request_passage() and _choose_village(), "Resume the first street at the guild board")
	yard.guard.position = well.position + Vector2(0, 60)
	_check(not yard.request_passage() and well.spent and yard.mana == 5 and yard._health.player == 27,
		"No duplicate drinks by re-entry")
	var first: Plan = yard._stage.plan
	yard.guard.position = first.house
	_check(yard._stage.marker.visible and not yard._stage.marker._watchman
		and not yard.request_passage(), "The Lantern Row patrol guards the entrance to Hearth Hall")
	_clear()
	_check(yard._stage.marker.unlocked, "Clearing the street unlocks Hearth Hall")
	_house(0)
	yard.guard.position = Plan.ENTRY
	_check(yard.request_passage() and not yard._in_crypt, "Return west after the first house fight")
	_square_hut()
	_check(_choose_village() and yard._stage.plan == first and first.house_cleared
		and not yard._stage.marker.visible, "Revisiting the watchman leaves Hearth Hall cleared")
	yard._next_room()
	var street: Plan = yard._stage.plan
	_check(streets[street.scenery] == [_art_path(yard._stage._background), street.location_name()]
		and yard._room_status.text.contains(street.location_name()), "The first new street displays its own painting and name")
	_check_patrol(0, 0)
	yard.guard.position = yard._stage.plan.house
	_check(yard._stage.marker.position == Vector2(yard.guard.position.x, Backdrop.DOOR_CROWN),
		"Street marker sits above the actual entrance")
	_check(not yard.request_passage(), "House locked while the patrol lives")
	_clear()
	var outside = yard._active_chest()
	var props = yard._props.footprints()
	_check(outside.has_loot() and not props.is_empty() and yard._stage.marker.unlocked, "Outside loot and house available")
	_check(yard.request_passage() and yard._stage.plan.merchant and yard._stage.merchant.visible
		and yard._encounter.cleared() and yard._encounter.living_count() == 0, "The trader has a safe house")
	var spawn: Vector2 = yard.guard.position
	_check(yard._near_passage(), "The trader's door is usable immediately")
	_step(1)
	_check_arrival()
	_return_through_door(spawn)
	_check(yard._encounter.cleared() and yard._stage.plan.number == 2 and yard._stage.gate.lift == 1.0
		and yard._props.footprints() == props and outside.has_loot(), "Street props, unclaimed loot and open exit preserved")
	yard.guard.position = yard._stage.plan.exit
	_check(yard.request_passage() and yard._stage.plan.number == 3 and yard.snapshot().exit_open
		and streets[yard._stage.plan.scenery] == [_art_path(yard._stage._background), yard._stage.plan.location_name()],
		"The prepared next street changes the painting and keeps the passage open")
	_check_patrol(1, 1)
	_check(yard._stage.plan.smithy_house and yard._stage.marker.visible and not yard._stage.plan.herbalist_house,
		"Street three offers the smithy and keeps the altar for the portal")
	_special_house()
	# Reuse the home stage for a second themed house, including a restart.
	yard._next_room()
	var fourth: int = yard._stage.plan.scenery
	_check(yard.restart_encounter() and yard._stage.plan.scenery == fourth
		and streets[fourth] == [_art_path(yard._stage._background), yard._stage.plan.location_name()],
		"Restart keeps the fourth street and its artwork")
	_clear()
	yard.guard.position = yard._stage.plan.house
	_house(1)
	yard._next_room()
	yard.guard.position = yard._stage.plan.house
	_check(yard._stage.plan.herbalist_house and not yard.request_passage(),
		"The wise woman's house stays locked through the portal wave")
	yard.free()
	_touch_route()
	print("Town failures: %d" % failures)
	quit(int(failures != 0))


func _touch_route() -> void:
	yard = MAIN.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_combat_effects(false)
	# A parked custom street must not choose the interior of the square.
	_check(_choose_village(), "Enter the first street before returning to the square")
	yard._next_room()
	yard._next_room()
	_check(yard.request_passage() and not yard._in_crypt and yard._stage.plan.number == 3,
		"Return west with a third-street patrol saved")
	yard._enable_touch()
	var marker = yard._yard_marker
	var sill := Vector2(Plan.YARD_HOUSE.x, Backdrop.CURB)
	_check(marker.position.x == sill.x and marker.hit_test(Vector2.ZERO)
		and marker.hit_test(sill - marker.position) and not marker.hit_test(sill - marker.position + Vector2(0, 30)),
		"The house tap area covers the medallion through the doorstep and stops before the lane")
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	tap.pressed = true
	tap.position = yard._yard_marker.get_global_transform_with_canvas().origin
	yard._unhandled_input(tap)
	_check(yard._autoplay != null and not yard._in_crypt, "Tapping the house starts a walk from the square")
	for frame in 240:
		_step(1)
		if yard._in_crypt:
			break
	_check(yard._stage.plan.watchman and yard._stage.plan.scenery == Plan.WATCHMAN_DISTRICT
		and yard._encounter.cleared() and yard._autoplay._arena == yard._encounter,
		"Tapping the square's shield enters the watchman's hut even with a smithy street parked")
	yard.set_autoplay(false)
	yard.guard.position = Plan.ENTRY
	_check(yard.restart_encounter() and yard._encounter.cleared(), "Restart keeps the watchman's hut peaceful")
	_check_patrol(0, 0)
	_step(1)
	_check_arrival()
	yard.free()
