extends SceneTree
## Exercise the same controls, actors, drops and exits as the Web game.

const MAIN := preload("res://game/Main.tscn")
const STEP := 1.0 / 60.0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, detail: String) -> void:
	if not ok:
		_failed += 1
		push_error(detail)


func _wait_for_board(yard: Node2D) -> bool:
	for frame in 300:
		yard.tick(STEP, Vector2.ZERO, false)
		if yard._in_crypt or yard.motion.combat_state() == &"loot":
			return false
		if yard.contracts.visible:
			break
	# Leave the map open long enough to catch repeated Auto interaction.
	for frame in 30:
		yard.tick(STEP, Vector2.ZERO, false)
	return yard.contracts.visible and not yard._in_crypt and yard._autoplay != null


func _accept_village(yard: Node2D) -> void:
	_check(_wait_for_board(yard) and yard.contracts.choice == 1, "Auto waits for a contract at the board")
	yard.contracts._accept()
	_check(yard._in_crypt and not yard._stage.plan.cemetery and yard._autoplay != null,
		"Accepting the village contract continues Auto into the first patrol")


func _run() -> void:
	seed(53)
	var yard := MAIN.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_combat_effects(false)
	_check(yard._autoplay == null, "Manual play must be the default")
	if not DisplayServer.is_touchscreen_available() and not OS.has_feature("mobile"):
		_check(yard._auto_button == null, "No extra desktop HUD")
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	yard._input(touch)
	var toggle: Button = yard._auto_button
	_check(toggle.visible and not toggle.button_pressed, "First touch exposes the control without opting in")
	toggle.button_pressed = true
	var key := InputEventKey.new()
	key.physical_keycode = KEY_W
	key.pressed = true
	yard._input(key)
	_check(yard._autoplay == null and not toggle.button_pressed, "Manual movement cancels autoplay")
	toggle.button_pressed = true
	yard.set_debug_panel_visible(true)
	_check(yard._autoplay == null, "Opening tools stops autoplay")
	yard.set_debug_panel_visible(false)
	toggle.button_pressed = true
	_check(_wait_for_board(yard), "Auto opens the board and waits at spawn")
	yard.contracts.close()
	for frame in 30:
		yard.tick(STEP, Vector2.ZERO, false)
	_check(yard._autoplay == null and not toggle.button_pressed and not yard.contracts.visible
		and not yard._in_crypt, "Dismissing the board stops Auto and leaves the party in the guild")

	# Fix the portal loadout and wave size, then play from street entry with no injected
	# movement or health changes. A timeout catches navigation deadlocks.
	_check(yard.guard.held_item(&"near") == &"dagger" and yard.guard.held_item(&"far").is_empty()
		and not yard.lightning_available(), "Start the portal run with a dagger and no magic")
	yard._stage.run_seed = 53
	var portal: int = yard.Stage.Plan.PORTAL_STREET
	yard._stage.plan = yard.Stage.Plan.new(portal, yard._stage.run_seed)
	yard._encounter.wave_max = 10
	# Exercise the portal duel, boss reward and exit with an end-of-street
	# outfit. The normal five-percent crit and starter gear are checked apart.
	var pack = yard.inventory.pack
	pack.collect(&"greatsword")
	_check(yard.set_loadout(&"greatsword"), "Equip the portal duel weapon")
	pack.collect(pack.POTION, &"consumable", 2)
	yard.guard.set_body_type(&"ember_guard")
	pack.collect(&"plate", &"armor")
	pack.collect(&"plate", &"legs")
	pack.collect(&"plate_helmet", &"helmet")
	pack.collect(EmberGuard.CRIT_MEDALLION, &"amulet")
	_check(pack.equip(pack.entry(EmberGuard.CRIT_MEDALLION).index, &"amulet")
		and yard.guard.armor_rating() == 50 and is_equal_approx(yard.guard.critical_rate(), 0.25),
		"Autoplay enters the boss street with plate and a critical medallion")
	# With the deeper platforms and direct street entry, roll 58 ends
	# in a defeat during melee. Roll 59 still exercises the fire breath
	# and reaches the reward, exit and ammunition checks.
	seed(59)
	yard._set_room(true)
	# Advance the street entry frame before Auto takes its first decision.
	yard.tick(STEP, Vector2.ZERO, true)
	toggle.button_pressed = true
	var released: Array[StringName] = []
	yard.motion.spell_released.connect(func(id, _origin, _facing, _remaining): released.append(id))
	var early_magic := false
	var saw_book := false
	var melee := false
	var boss_melee := false
	var leapt := false
	var exhaled := false
	var landed_breath := false
	var avoided_breath := false
	var reward := false
	var fell := false
	# Repeated bounds and pursuit lengthen the duel. Still require the
	# complete trip through the portal street, including the guarded reward.
	for frame in 60 * 120:
		yard.tick(STEP, Vector2.ZERO, false)
		melee = melee or yard.motion.combat_state() == &"attack"
		var progress: Dictionary = yard._encounter.progress()
		if progress.phase == &"boss":
			boss_melee = boss_melee or yard.motion.combat_state() == &"attack"
			leapt = leapt or progress.ability == &"breath_leap"
			if progress.ability == &"fire_breath":
				exhaled = leapt
				var jet = yard._encounter.special_attack(progress.boss_index)
				landed_breath = landed_breath or jet.dealt_damage
				# With the old stalls removed, Auto can escape the locked lane.
				# Count a dodge only while the flame reaches the hero's X and
				# the guard is outside the full damage cone on the ground.
				var feet: Vector2 = yard.guard.position
				var forward: float = (feet.x - jet._mouth.x) * jet.direction
				if forward > 0 and jet._length >= forward and yard.motion.visual_height() == 0:
					var half_width: float = 20.0 + 25.0 * forward / jet.RANGE
					avoided_breath = avoided_breath or absf(feet.y - jet.lane_y(feet.x)) > half_width
		if yard.boss_chest.is_open() and yard.boss_chest.has_loot():
			saw_book = saw_book or (yard.boss_chest.has_grimoire and not yard.knows_lightning)
		reward = reward or (yard.boss_chest.landed() and not yard.boss_chest.has_loot())
		if not reward and (yard.knows_lightning or not yard.motion.cast_hand().is_empty()):
			early_magic = true
		fell = fell or yard._stage.falling
		if yard._stage.plan.number == portal + 1 or not toggle.button_pressed:
			break
	_check(melee and yard.guard.held_item(&"near") == &"greatsword",
		"Use the equipped greatsword and keep it after the boss chest")
	_check(exhaled and (landed_breath or avoided_breath),
		"The boss leaps and exhales far enough to hit or force the guard out of the flame lane")
	_check(boss_melee and reward, "Engage the boss in melee and collect its reward")
	_check(not released.has(&"lightning") and not early_magic, "Clear the portal street with no starting magic")
	_check(saw_book and yard.knows_lightning, "Autoplay learns lightning from the boss chest")
	_check(yard._stage.plan.number == portal + 1 and not fell and toggle.button_pressed, "Continue through the exit")
	toggle.button_pressed = false
	_check(yard._autoplay == null and not yard.motion.has_aim(), "Stop clears targeting")

	# Use a known automatic weapon regardless of the random boss reward.
	_check(yard.set_loadout(&"rifle"), "Equip rifle for the next patrol")
	if yard.guard.held_item(&"near") != &"rifle":
		yard.free()
		quit(1)
		return
	# A full starting reserve now outlasts this patrol. Leave a half-magazine
	# in the bag to exercise a partial reload followed by weapon fallback.
	var rifle: Dictionary = yard.motion.ammo(&"near")
	var spare := int(rifle.capacity) / 2
	yard.motion.ammunition().take_reserve(rifle.type, rifle.reserve - spare)
	var before: int = released.count(&"rifle")
	toggle.button_pressed = true
	for frame in 600:
		yard.tick(STEP, Vector2.ZERO, false)
		if released.has(&"rifle") and yard.motion.trigger_held(&"near"):
			break
	_check(released.has(&"rifle") and yard.motion.trigger_held(&"near"), "Fire real rounds at the patrol")
	yard.get_window().focus_exited.emit()
	_check(not toggle.button_pressed and not yard.motion.channel_active() and not yard.motion.trigger_held(&"near"),
		"Focus loss must release held attacks")
	toggle.button_pressed = true
	var reloaded := false
	for frame in 1200:
		yard.tick(STEP, Vector2.ZERO, false)
		reloaded = reloaded or yard.motion.is_reloading()
		if yard.guard.held_item(&"near") == &"greatsword":
			break
	var empty: Dictionary = yard.motion.ammunition().snapshot(&"near", &"rifle")
	_check(reloaded and released.count(&"rifle") - before == rifle.loaded + spare
		and empty.loaded == 0 and empty.reserve == 0 and yard.guard.held_item(&"near") == &"greatsword",
		"Reload, then fall back to the acquired greatsword when rounds run out")
	yard._health.player = 0
	yard._refresh_passage()
	_check(yard._autoplay == null and not toggle.visible and not yard._inventory_button.visible,
		"Death releases autoplay controls")
	yard.tick(STEP, Vector2.ZERO, false)
	_check(toggle.visible and not toggle.button_pressed and yard._health.player > 0 and not yard._in_crypt,
		"Automatic return to the guild waits for a new autoplay tap")
	yard.free()
	_starter_route()
	_crafted_staff(&"crystal", &"crystal_staff", &"falchion_crystal_staff", &"lightning")
	_crafted_staff(&"ruby", &"ruby_staff", &"falchion_staff", &"fire_breath")
	_emerald_staff()
	_magic()
	_touch_pack()
	print("Autoplay failures: %d" % _failed)
	quit(int(_failed != 0))


func _starter_route() -> void:
	var yard := MAIN.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_combat_effects(false)
	# Isolate the route to the first street chest from the patrol and breakables.
	var plan = yard._stage.plan
	plan.enemies.clear()
	plan.props.clear()
	plan.chest_reward = &"greatsword"
	_check(yard._active_chest() == null, "The guild has no chest")
	yard.set_autoplay(true)
	yard._set_room(true)
	var pack = yard.inventory.pack
	_check(yard._in_crypt and yard.motion.combat_state() != &"loot" and pack.owned_count(&"dagger") == 1
		and not pack.items.any(func(item: Dictionary): return item.available > 0),
		"Enter the first street with only the equipped starter dagger")
	for frame in 600:
		yard.tick(STEP, Vector2.ZERO, false)
		if pack.owns_weapons(&"greatsword", &""):
			break
	_check(pack.owns_weapons(&"greatsword", &"") and yard.guard.held_item(&"near") == &"dagger",
		"Collect the first street chest reward without replacing the dagger")
	yard.free()


func _crafted_staff(stone: StringName, staff: StringName, kit: StringName, spell: StringName) -> void:
	var yard := MAIN.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_combat_effects(false)
	yard._enable_touch()
	var pack = yard.inventory.pack
	pack.collect(&"falchion")
	pack.add_resource(&"ingot", 2)
	pack.add_resource(stone, 1)
	_check(pack.craft(staff) and yard.set_loadout(kit),
		"Equip a crafted staff alongside a collected sword")
	# A lethal critical can refill the entire cost on the release frame.
	yard._encounter.critical_chance = 0.0
	yard._auto_button.button_pressed = true
	_accept_village(yard)
	var released: Array[StringName] = []
	yard.motion.spell_released.connect(func(id, _origin, _facing, _remaining): released.append(id))
	for frame in 60 * 15:
		yard.tick(STEP, Vector2.ZERO, false)
		if released.has(spell):
			break
	_check(yard.guard.held_item(&"near") == &"falchion" and yard.guard.held_item(&"far") == staff,
		"Autoplay keeps the sword and crafted staff into the first patrol")
	_check(yard._in_crypt and not yard.knows_lightning and released.has(spell) and yard.mana == 60,
		"Autoplay pays 30 mana on the first patrol before finding a book (street %s, learned %s, spells %s, mana %d)"
		% [yard._in_crypt, yard.knows_lightning, released, yard.mana])
	yard.free()


func _emerald_staff() -> void:
	var yard := MAIN.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.inventory.pack.collect(&"emerald_staff")
	yard.set_loadout(&"emerald_staff")
	yard.set_autoplay(true)
	yard._autoplay._prepare_weapon()
	yard._autoplay._try_magic(Vector2(90, 0))
	_check(yard.guard.held_item(&"near") == &"dagger" and yard.guard.held_item(&"far") == &"emerald_staff"
		and yard.motion.cast_hand().is_empty(), "Autoplay pairs a lone healing staff with the dagger and saves mana at full HP")
	yard.set_training_health(&"player", 54)
	yard._autoplay._try_magic(Vector2(90, 0))
	_check(yard.motion.cast_hand() == &"far", "Autoplay uses renewal when wounded")
	yard.free()


func _magic() -> void:
	var yard := MAIN.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_combat_effects(false)
	yard.learn_lightning()
	_check(yard.request_interaction() and yard.contracts.visible, "Open the contract map at spawn")
	yard.contracts._accept()
	yard._encounter.critical_chance = 0.0
	# Shoot and cast with separate hands. The first two pulses cost 12
	# mana, then a sustained target should get a new cast after cooldown.
	yard.guard.position = Vector2(1200, 590)
	# Keep a target alive for the final pulse even if the pistol lands every shot.
	yard._encounter.health_multiplier = 3.0
	yard._encounter.start_room(yard._stage.plan.bounds, PackedVector2Array([Vector2(1590, 590), Vector2(1670, 525)]))
	yard.set_loadout(&"pistol")
	yard.mana = 18
	yard.set_autoplay(true)
	var paired := false
	var first_burst := -1
	var dry := false
	for frame in 120:
		yard.tick(STEP, Vector2.ZERO, false)
		if yard.motion.cast_hand() == &"far" and yard.motion.ammo(&"near").loaded < yard.motion.ammo(&"near").capacity:
			paired = true
		if frame == 35:
			first_burst = yard.mana
		if yard.mana == 0:
			dry = true
			_check(not yard.motion.channel_active(), "Release the beam when the last pulse drains the pool")
	_check(paired and first_burst == 6, "A free palm can cast a short burst alongside pistol shots")
	_check(dry and yard.motion.cast_hand().is_empty(), "An empty mana pool never locks the attacking hand")
	yard.free()


func _tap(panel: Control, point: Vector2) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = point
	panel._gui_input(click)


func _touch_pack() -> void:
	var yard := MAIN.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_combat_effects(false)
	yard._enable_touch()
	yard.set_autoplay(true)
	var auto = yard._autoplay
	var bag = yard.inventory
	_check(not bag.pack.owns_weapons(&"oak_buckler", &"dagger"), "Autoplay starts without a shield")
	bag.pack.collect(&"oak_buckler")
	_check(yard.request_attack(), "Start swinging before opening the pack")
	yard._inventory_button.pressed.emit()
	var origin: Vector2 = yard.guard.position
	yard.tick(STEP, Vector2.RIGHT, true)
	_check(paused and bag.visible and bag.touch_mode and yard.guard.position == origin
		and not yard.get_node("Overlay/Controls").visible, "Autoplay pauses and gear stays editable mid-swing")
	_tap(bag, bag._card(0).get_center())
	_tap(bag, bag.TOUCH_MAIN.get_center())
	_check(yard.guard.held_item(&"near") == &"oak_buckler" and yard.motion.attack_name().is_empty(),
		"Tap a shield to equip it and immediately end the swing")
	_tap(bag, bag._card(0).get_center())
	_tap(bag, bag.TOUCH_OFF.get_center())
	_check(yard.guard.held_item(&"far") == &"dagger", "Move the displaced blade to the other hand")
	bag.pack.collect(EmberGuard.MANA_AMULET, &"amulet")
	var accessory: Dictionary = bag.pack.entry(EmberGuard.MANA_AMULET)
	_tap(bag, bag._card(bag._touch_items().find(accessory)).get_center())
	_tap(bag, bag.TOUCH_MAIN.get_center())
	_check(yard.max_mana() == 180 and accessory.available == 0 and yard.guard.held_item(&"far") == &"dagger",
		"The touch amulet slot preserves the dagger and shield")
	_tap(bag, bag.TOUCH_SLOTS.amulet.get_center())
	_tap(bag, bag.TOUCH_MAIN.get_center())
	_check(yard.max_mana() == 90 and accessory.available == 1, "Touch can remove the amulet during autoplay")
	_tap(bag, bag.TOUCH_EXIT.get_center())
	_check(not paused and not bag.visible and yard._autoplay == auto and yard._auto_button.button_pressed,
		"Closing resumes the same autoplay without another tap")
	_accept_village(yard)
	_check(yard._in_crypt and yard.guard.held_item(&"near") == &"oak_buckler"
		and yard.guard.held_item(&"far") == &"dagger", "Enter the street with the chosen shield and dagger")
	var attacks: Array[StringName] = []
	yard.motion.attack_started.connect(func(_id, hand, _serial): attacks.append(hand))
	yard.mana = 0
	for frame in 600:
		yard.tick(STEP, Vector2.ZERO, false)
		if not attacks.is_empty():
			break
	_check(attacks == [&"far"], "Advance into combat with a shield and swing the off-hand dagger")
	yard._inventory_button.pressed.emit()
	for item in bag.pack.items.duplicate():
		if item.slot != &"ammo" and item.id != &"ember_guard":
			bag.pack.collect(item.id, item.slot)
	_check(yard.guard.armor_id() == &"forge" and bag.pack.remove(&"armor"),
		"Put away the automatically fitted Forge armor before choosing it again on touch")
	bag.pack.reconcile()
	for family: StringName in [&"forge", &"scale"]:
		var items: Array = bag._touch_items()
		var index := items.find_custom(func(item): return item.slot == &"armor" and item.id == family)
		_check(index >= bag.TOUCH_COUNT, "%s is available beyond the first page" % family)
		if index < 0:
			continue
		var page: int = index / bag.TOUCH_COUNT
		for step in range(bag._page, page):
			_tap(bag, bag.TOUCH_NEXT.get_center())
		_tap(bag, bag._card(index % bag.TOUCH_COUNT).get_center())
		var piece: Dictionary = items[index]
		_tap(bag, bag.TOUCH_MAIN.get_center())
		_check(bag._page == page and bag.pack.worn.get(piece.slot) == piece.index,
			"Equip %s from another page" % family)
		_check(not bag._touch_items().any(func(item): return item.id == &"ember_guard"),
			"The base outfit never occupies a touch inventory card")
		_tap(bag, bag.TOUCH_SLOTS[piece.slot].get_center())
		_tap(bag, bag.TOUCH_MAIN.get_center())
		_check(bag.pack.worn.get(piece.slot) != piece.index and piece.available == 1
			and yard.guard.armor_id() == &"ember_guard", "Removing %s restores the built-in outfit" % family)
	bag.close()
	yard.free()
