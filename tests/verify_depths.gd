extends SceneTree
## Exercise the town square, east gate and seeded patrol streets in the game scene.
const MAIN := preload("res://game/Main.tscn")
const Plan := preload("res://game/depth_room.gd")
const Chest := preload("res://game/loot_chest.gd")
const Props := preload("res://game/arena_props.gd")
const Encounter := preload("res://game/crypt_encounter.gd")
const LANDMARK_CLEARANCE := 205.0
const FINISH := {&"damage": 1000, &"reaction": &"hit_reaction"}
var yard
var arena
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


func _layouts() -> void:
	var widths := {}
	var palettes := {}
	var rewards := {}
	var chest_count := 0
	var home := Plan.new(0, 193)
	var square := Plan.new(5, 193)
	_check(home.indoors and not home.enemies.is_empty() and home.spikes.is_empty() and home.pits.is_empty()
		and square.spikes.is_empty() and square.pits.is_empty(), "Homes and the portal square have continuous floors")
	for index in range(2, 102):
		var plan := Plan.new(index, 193)
		var same := Plan.new(index, 193)
		widths[plan.width] = true
		palettes[plan.theme] = true
		var valid := plan.enemies == same.enemies and plan.props == same.props and plan.width == same.width
		valid = valid and plan.theme == same.theme and plan.pits.is_empty() and plan.spikes.is_empty()
		valid = valid and (plan.enemies.is_empty() if index == 5 else plan.enemies.size() >= 5) and plan.bounds.has_point(Plan.ENTRY)
		valid = valid and plan.bounds.has_point(plan.exit) and plan.well == same.well and plan.house == same.house
		valid = valid and plan.herbalist_house == (index % 8 == 3)
		valid = valid and plan.watchman_house == (index % 8 == 1)
		valid = valid and (plan.house != Vector2.ZERO) == (index % 2 == 0 or plan.special_house)
		valid = valid and (plan.well != Vector2.ZERO) == ((index - 1) % 3 == 0)
		for prop in plan.props:
			valid = valid and plan.bounds.has_point(prop)
			valid = valid and _clear_of_landmarks(plan, prop)
		for spawn in plan.enemies:
			valid = valid and plan.bounds.has_point(spawn) and spawn.x > Plan.BAY and spawn.x < plan.width - Plan.BAY
			var footprint := Rect2(spawn - Encounter.HALF_EXTENT, Encounter.HALF_EXTENT * 2)
			for prop in plan.props:
				valid = valid and not footprint.intersects(Rect2(prop - Props.HALF_SIZE, Props.HALF_SIZE * 2))
		valid = valid and plan.chest_position == same.chest_position and plan.chest_reward == same.chest_reward
		if not plan.chest_reward.is_empty():
			chest_count += 1
			rewards[plan.chest_reward] = true
			valid = valid and _chest_has_clear_ground(plan)
		if not valid:
			_check(false, "Unsafe plan at depth %d" % index)
			return
	_check(widths.size() >= 4 and palettes.size() == 4,
		"100 seeded streets vary, keep landmark approaches clear and spawn patrols without traps or pits")
	_check(square.chest_reward.is_empty() and chest_count in range(20, 56)
		and rewards.size() == Chest.REWARDS.size(), "Optional seeded chests appear only past the boss with varied equipment")


func _interiors() -> void:
	var safe := true
	for run_seed in 32:
		var room := Plan.new(0, run_seed)
		var plans: Array[Plan] = [room, Plan.new(0, run_seed, 0, true),
			Plan.new(1, run_seed).special_plan(), Plan.new(3, run_seed).special_plan()]
		for inside in plans:
			safe = safe and inside.width == 1032 and inside.bounds == Rect2(47, 472, 938, 178) \
				and inside.entry == Vector2(516, 530) and inside.entry == inside.exit
		var approach := Rect2(room.chest_position - Plan.CHEST_CLEARANCE, Plan.CHEST_CLEARANCE * 2)
		safe = safe and room.bounds.encloses(approach) and room.chest_reward in Chest.REWARDS \
			and not approach.has_point(room.entry) and room.enemies.size() == 4
		for enemy in room.enemies:
			var body := Rect2(enemy - Encounter.HALF_EXTENT, Encounter.HALF_EXTENT * 2)
			safe = safe and room.bounds.encloses(body) and absf(enemy.x - room.entry.x) >= 150 \
				and not approach.intersects(body)
	_check(safe, "Half-width houses keep the central entrance and chest approach clear of the patrol")


func _special_houses() -> void:
	var staves := {}
	var street := Plan.new(3, 191)
	var room: Plan = street.special_plan()
	_check(street.herbalist_house and not street.merchant_house and not street.herbalist
		and room.indoors and room.herbalist and not room.merchant and not room.has_portal
		and room.enemies.is_empty() and room.props.is_empty() and room.chest_reward.is_empty()
		and room.entry == room.exit and room.scenery == 0 and room.stand_items.size() == 1
		and room.location_name() == "Wise Woman's House",
		"The third street opens a safe herb-filled house with one doorway and an altar")
	room.stand_items.clear()
	_check(street.special_plan() == room and street.special_plan().stand_items.is_empty(),
		"The altar stays empty after a return visit")
	var opening := Plan.new(1, 191)
	var hut: Plan = opening.special_plan()
	_check(opening.watchman_house and opening.house == Vector2(1008, 530) and opening.theme == 0
		and hut.indoors and hut.watchman and not hut.herbalist and not hut.merchant
		and hut.enemies.is_empty() and hut.chest_reward.is_empty() and hut.entry == hut.exit
		and hut.scenery == 9 and hut.location_name() == "Watchman's Hut"
		and hut.stand_items == [&"oak_buckler", &"falchion", &"pistol"],
		"Lantern Row's original door leads to a safe hut with three weapons")
	hut.stand_items.clear()
	_check(opening.special_plan() == hut and opening.special_plan().stand_items.is_empty(),
		"Re-entering the hut never restocks the rack")
	var stable := true
	var opening_clear := true
	for run_seed in 32:
		var next: Plan = Plan.new(3, run_seed).special_plan()
		var same: Plan = Plan.new(3, run_seed).special_plan()
		staves[next.stand_items.front()] = true
		stable = stable and next.stand_items.size() == 1 and next.stand_items.front() in EmberGuard.STAFFS \
			and next.stand_items == same.stand_items
		opening_clear = opening_clear and _chest_has_clear_ground(Plan.new(1, run_seed))
	_check(opening_clear, "Lantern Row keeps its guaranteed chest clear of the hut and well")
	_check(stable and staves.size() == EmberGuard.STAFFS.size(),
		"A seeded altar rolls one player staff, with both spells available across runs")


func _clear_of_landmarks(plan: Plan, point: Vector2) -> bool:
	for landmark: Vector2 in [plan.house, plan.well]:
		if landmark != Vector2.ZERO and absf(point.x - landmark.x) <= LANDMARK_CLEARANCE:
			return false
	return true


func _chest_has_clear_ground(plan: Plan) -> bool:
	var box := Rect2(plan.chest_position - Plan.CHEST_CLEARANCE, Plan.CHEST_CLEARANCE * 2)
	if not plan.bounds.encloses(box) or box.position.x < Plan.BAY or box.end.x > plan.width - Plan.BAY:
		return false
	if not _clear_of_landmarks(plan, plan.chest_position):
		return false
	for prop in plan.props:
		if box.intersects(Rect2(prop - Props.HALF_SIZE, Props.HALF_SIZE * 2)):
			return false
	for enemy in plan.enemies:
		if box.grow(24.0).has_point(enemy):
			return false
	return plan.chest_reward in Chest.REWARDS


func _check_amulet_chest() -> void:
	yard = MAIN.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_combat_effects(false)
	yard._stage.run_seed = 303
	yard.guard.position = yard.YARD_DOOR
	_check(yard.request_passage(), "Visit Lantern Row for the amulet")
	var stage = yard._stage
	for i in yard._encounter.live_positions():
		yard._encounter.spell_hit(i, FINISH, Vector2.RIGHT)
	_step(80)
	var amulet: Dictionary = yard.inventory.pack.entry(EmberGuard.MANA_AMULET)
	yard.guard.position = stage.room_chest.position - Chest.LOOT.CHEST_OFFSET
	_check(amulet.stock == 0 and yard.request_chest(), "Open the Lantern Row chest with an empty amulet slot")
	_step(80)
	var medallion: Dictionary = yard.inventory.pack.entry(EmberGuard.CRIT_MEDALLION)
	_check(amulet.available == 1 and medallion.available == 1 and yard.guard.amulet_id().is_empty()
		and yard._loot_popups._live.any(func(card): return card.icon == amulet.icon)
		and not yard.request_chest(), "The first street chest grants both accessories alongside ordinary loot")
	_check(yard.inventory.pack.equip(amulet.index, &"amulet"), "Equip the chest accessory")
	yard.mana = 95
	yard.guard.position = stage.well.position + Vector2(0, 60)
	_check(yard.request_passage() and yard.mana == 180 and stage.well.spent,
		"A well fills the extra capacity even above the original maximum")
	yard.restart_encounter()
	_check(yard.mana == 180 and yard.guard.amulet_id() == amulet.id and amulet.stock == 1
		and not stage.room_chest.has_loot(), "Restart preserves the accessory and its looted chest")
	yard.free()


func _run() -> void:
	_layouts()
	_interiors()
	_special_houses()
	_check_amulet_chest()
	yard = MAIN.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_combat_effects(false)
	var restart := yard.get_node(^"%Restart") as Button
	_check(not restart.is_visible_in_tree(), "Restart is hidden on arrival in the Yard")
	# Two consecutive street chests, the first containing a rifle and a full bundle of loose rounds.
	yard._stage.run_seed = 303
	yard.guard.position = yard.YARD_DOOR
	_check(yard.request_passage(), "Enter the first patrol street")
	arena = yard._encounter
	_check(not arena.progress().portal_room and arena.living_count() >= 4, "The opening patrol has no portal")
	var stage = yard._stage
	yard.guard.position = stage.plan.exit
	_step(24)
	_check(not yard.request_passage() and not yard.snapshot().exit_open and yard._camera.position.x > 1300,
		"The camera tracks right, but a live wave locks the exit")
	_check(stage.gate.visible and not stage._entry.visible, "Only the nearby door is drawn at the east wall")
	_check(yard._floor.move(yard.guard.position, Vector2(1000, 0)).x < stage.plan.bounds.end.x,
		"The new east wall stops the player past the door")
	yard.guard.position = Plan.ENTRY
	for i in arena.live_positions():
		arena.spell_hit(i, FINISH, Vector2.RIGHT)
	_step(12)
	yard.guard.position = stage.plan.exit
	_check(not stage.gate.visible and stage._upcoming != null, "The off-screen gate rises while the next street is prepared")
	_check(stage.gate.lift > 0 and not yard.request_passage(), "The player cannot pass through moving bars")
	var original: Plan = stage.plan
	var prepared: Plan = stage._upcoming
	_step(16)
	_check(stage._background._plan == original and prepared != null and prepared.number == 2,
		"Preparing the next patrol leaves the square visible while its gate rises")
	_step(104)
	_check(yard.snapshot().exit_open and yard.request_passage(), "The gate opens after the patrol")
	_check(yard.snapshot().depth == 2 and not arena.progress().portal_room and not arena._portal.visible
		and arena.living_count() == stage.plan.enemies.size() and not yard.boss_chest.visible
		and yard._camera.position.x == 640 and yard.guard.position == Plan.ENTRY,
		"Entering room 2 resets the camera, retires the reward chest and deploys the patrol")
	_check(stage.plan == prepared and stage._background._plan == stage.plan,
		"The backdrop and the encounter switch to the same prepared street")
	_check(not stage.gate.visible and stage._entry.visible, "Room entry restores the west door")
	var placements: PackedVector2Array = stage.plan.enemies
	yard.restart_encounter()
	_check(stage._background._plan == prepared and stage.plan == prepared, "Restart retains the street and its scenery")
	_check(stage.plan.enemies == placements and not arena._portal.visible, "Restart reuses the plan without a portal")
	for id in arena.live_positions():
		if id != 0:
			arena.spell_hit(id, FINISH, Vector2.RIGHT)
	yard.guard.position = stage.plan.exit
	_step(42)
	_check(not yard.request_passage() and arena.living_count() == 1, "A single surviving sentry locks the next room")
	arena.spell_hit(0, FINISH, Vector2.RIGHT)
	_step(49)
	_check(yard.snapshot().exit_open and not yard.boss_chest.visible, "The final sentry unlocks the door without a boss")
	_cross_street()
	_check_depth_chest()
	yard.guard.position = stage.plan.exit
	_step(2)
	var hp: int = yard.snapshot().player_health
	_check(yard.request_passage() and yard.snapshot().depth == 3 and not yard.snapshot().exit_open
		and yard.snapshot().player_health == hp and not arena._portal.visible,
		"The next plan preserves health, closes the gate and spawns no portal")
	var next_chest: Chest = stage.room_chest
	_check(next_chest != null and next_chest.has_loot() and next_chest.position == stage.plan.chest_position
		and next_chest.reward() == stage.plan.chest_reward, "The next chest follows its own room plan")
	_check(yard.request_passage() and next_chest != null and not next_chest.visible,
		"West door returns to the Yard and hides the street chest")
	_check(yard.request_passage() and yard.snapshot().depth == 3 and not arena.progress().portal_room,
		"A round trip to the workshop retains the current floor")
	_check(next_chest != null and stage.room_chest == next_chest and next_chest.has_loot(),
		"Returning from the Yard keeps the same chest")
	await _restart_button(restart)
	for depth in [3,4]:
		_check(stage.plan.number == depth and not arena.progress().portal_room, "No early boss")
		for id in arena.live_positions():
			arena.spell_hit(id, FINISH, Vector2.RIGHT)
		_step(55)
		yard.guard.position = stage.plan.exit
		_check(yard.request_passage(), "Advance from street %d" % depth)
	_check(stage.plan.number == 5 and arena._portal.visible and arena.progress().portal_room
		and not yard.snapshot().exit_open, "The fifth street starts the portal encounter")
	yard._next_room()
	_check(stage.plan.number == 6 and not arena._portal.visible and arena.living_count() > 0,
		"Street patrols resume beyond the portal")
	yard.free()
	print("Room failures: ", failures)
	quit(int(failures > 0))


func _check_depth_chest() -> void:
	var stage = yard._stage
	var chest: Chest = stage.room_chest
	_check(chest != null and chest.landed() and chest.has_loot()
		and chest.get_parent() == yard and chest.position == stage.plan.chest_position,
		"A generated chest is grounded and sorts with the player")
	if chest == null:
		return
	var sounds: Array[StringName] = []
	yard.sound_event.connect(func(id, _point): sounds.append(id))
	var approach := chest.position + Chest.LOOT.CHEST_OFFSET * Vector2(-1, -1)
	yard.guard.position = approach
	_step(1)
	_check(yard._floor.contains(approach) and not yard._floor.contains(chest.position)
		and yard.request_chest(), "The floor blocks the chest and leaves its pickup point accessible")
	_step(40)
	_check(yard._loot_popups.active_count() == 0 and not sounds.has(&"loot_pickup"),
		"The lid alone does not award anything")
	_step(85)
	var cards: Dictionary = {}
	for item in yard._loot_popups._live:
		cards[item.icon] = item.count
	var weapon: Dictionary = yard.guard.held_item_info(chest.reward())
	var ammo: Dictionary = yard.AmmoDrop.TYPES.rifle_round
	_check(cards.size() == 4 and cards.get(Chest.GRIMOIRE) == 1 and cards.get(weapon.icon) == 1
		and cards.get(ammo.icon) == ammo.count and sounds.count(&"loot_pickup") == 1,
		"Four distinct rewards use their own art and quantities with one chest sound")
	var extras := 0
	for item: Dictionary in yard.inventory.pack.items:
		if item.slot in yard.inventory.pack.OUTFIT and item.stock and not yard.inventory.pack.is_base_outfit(item):
			extras += item.stock
			_check(cards.get(item.icon) == 1 and yard.inventory.pack.worn[item.slot] == item.index and item.available == 0,
				"The chest popup matches the new armor on the player")
	_check(yard.knows_lightning and extras == 1 and yard.guard.armor_rating() > 0
		and yard.guard.held_item(&"near") == &"falchion" and yard.inventory.pack.owned_count(chest.reward()) == 1,
		"The seeded chest equips the armor upgrade and packs the new weapon")
	_check(chest.reward() == &"rifle" and ammo.count == 45 and yard.inventory.pack.item_count(&"rifle_round") == ammo.count
		and yard.set_loadout(&"rifle") and yard.motion.ammo(&"near").reserve == 120 + ammo.count,
		"Opening the chest adds loose rounds and equipping its rifle grants the starting reserve once")
	_check(not chest.has_loot() and not yard.request_chest(), "The usual chest interaction claims the reward once")
	stage._configure_room_chest(true)
	_check(not chest.has_loot() and chest.landed(), "Reconfiguring the same room never refills its chest")


func _restart_button(button: Button) -> void:
	var plan = yard._stage.plan
	_check(not button.is_visible_in_tree(), "Restart stays hidden while the player is alive")
	yard.set_training_health(&"player", 1)
	yard.guard.position = plan.enemies[0] - Vector2(60, 0)
	for frame in 180:
		_step(1)
		if button.visible:
			break
	await process_frame
	_check(yard.snapshot().player_health == 0 and button.is_visible_in_tree() and not button.disabled,
		"Defeat offers a clickable Restart button")
	var center := button.get_global_transform_with_canvas() * (button.size * 0.5)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = center
		event.global_position = center
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		root.push_input(event, true)
	_step(2)
	var state: Dictionary = yard.snapshot()
	_check(state.player_health == yard.MAX_HEALTH and yard._stage.plan == plan
		and yard.guard.position == Plan.ENTRY and yard.guard.modulate.a == 1.0
		and arena.living_count() == plan.enemies.size() and not button.is_visible_in_tree(),
		"Clicking Restart restores the original patrol, entry point and full HP in the same room")
	_check(not state.attacking and state.buffered_inputs == 0, "The click never triggers a weapon swing")


func _cross_street() -> void:
	var stage = yard._stage
	var before: int = yard.snapshot().player_health
	# The central lane in this fixture clears the shopfronts, crates and chest.
	yard.guard.position = Vector2(Plan.ENTRY.x, 562)
	for frame in 1100:
		yard.tick(1.0 / 60.0, Vector2.RIGHT, true)
		if stage.falling or yard.guard.position.x >= stage.plan.exit.x:
			break
	_check(yard.guard.position.x >= stage.plan.exit.x and not stage.falling
		and stage.traps.is_empty() and yard.snapshot().player_health == before,
		"Cross a cleared street on foot without spikes, a jump, a fall or damage")
