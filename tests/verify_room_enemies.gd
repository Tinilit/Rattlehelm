extends SceneTree
## Swap the portal wave and fixed sentries on one translated stage.

const Spike := preload("res://game/spike_trap.gd")
const Encounter := preload("res://game/crypt_encounter.gd")
const Vitals := preload("res://game/enemy_vitals.gd")
const Guard := preload("res://actors/ember_guard/EmberGuard.tscn")
const Motion := preload("res://actors/ember_guard/guard_motion.gd")
const FLOOR := Rect2(60, 431, 2240, 186)
const PIT := Rect2(376, 475, 116, 78)
const STEP := 1.0 / 60.0
const KILL := {&"damage": 1000, &"reaction": &"hit_reaction"}

var _stage := Node2D.new()
var _encounter := Encounter.new()
var _player := Guard.instantiate() as EmberGuard
var _failures := 0
var _damage := 0
var _bursts := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.add_child(_stage)
	_stage.position = Vector2(37, 16)
	var room := Node2D.new()
	room.name = "WatchCrypt"
	_stage.add_child(room)
	_check_spikes()
	_stage.add_child(_encounter)
	# Approach the passage while still in the Yard. More than one physics
	# tick per rendered frame must not allocate the whole patrol at once.
	for tick in 10:
		_encounter.prepare_slots(3)
	var first := _stage.get_node_or_null(^"Demon1") as EmberGuard
	_check(first != null and not first.visible and not _stage.has_node(^"Demon2")
		and _encounter.snapshot().is_empty() and _encounter.footprints().is_empty(),
		"One hidden spare per frame budget stays outside the encounter")
	for frame in Encounter.PREPARE_INTERVAL + 1:
		await process_frame
	_encounter.prepare_slots(3)
	_check(first != null and first.held_item(&"near") == &"falchion" and first.get_meta(&"demon_skin") == &"fiend" and not first.visible
		and _encounter.live_positions().is_empty(), "A later frame equips the first sentry without exposing it")
	for frame in Encounter.PREPARE_INTERVAL + 1:
		await process_frame
	_encounter.prepare_slots(3)
	_stage.add_child(_player)
	_player.position = Vector2(128, 516)
	var motion := Motion.new(_player)
	_encounter.setup(_player, motion, FLOOR)
	_encounter.player_hit.connect(func(_kind: StringName, _direction: Vector2, amount: int, _fatal: bool) -> void:
		_damage += amount)
	_encounter.feedback.connect(func(kind: StringName, _point: Vector2, _direction: Vector2) -> void:
		if kind == &"spawn":
			_bursts += 1)

	var sentries := PackedVector2Array([Vector2(615, 516), Vector2(1155, 492), Vector2(2180, 524)])
	_encounter.max_demons = 1
	_encounter.start_room(FLOOR, sentries, [PIT])
	_encounter.set_active(true, 100)
	var portal := room.get_node(^"DemonPortal")
	_check(_encounter._enemies[0].rig == first and first.visible
		and _encounter.snapshot()[1].outfit == &"imp" and _encounter.snapshot()[2].outfit == &"butcher",
		"Prepared, partly equipped and cold slots activate in order with the correct skins")
	_check(_encounter.live_positions().values() == Array(sentries) and _encounter.living_count() == 3
		and _encounter.progress().spawned == 3 and not _encounter.cleared(),
		"Each sentry starts at its room-local location, including those beyond the first viewport")
	_check(not _encounter.progress().portal_room and not portal.visible and _bursts == 0,
		"Fixed rooms have no portal or burst effect")
	var imp := _encounter._enemies[1].rig
	var imp_paint := _outfit(imp)
	_advance(1)
	for i in sentries.size():
		_check(_encounter.live_positions()[i].x < sentries[i].x,
			"Sentry %d pursues a stationary player on the first tick, even off screen" % i)
	_advance(99)
	var positions := _encounter.live_positions()
	_check(positions.size() == 3 and positions[0].x < PIT.position.x
		and positions[1].x < sentries[1].x - 200 and positions[2].x < sentries[2].x - 200,
		"The whole patrol advances while the nearest enemy skirts the pit")
	_player.position = Vector2(1020, 574)
	_check(_encounter.spell_hit(2, {&"damage": 5, &"reaction": &"hit_reaction"}, Vector2.RIGHT),
		"A long-range attack reaches an approaching enemy")
	var sentry := _encounter._enemies[2]
	_check(not Vitals.shows_health(_encounter._enemies[1]) and Vitals.shows_health(sentry)
		and not Vitals.shows_mana(sentry), "Only the wounded sentry shows a health strip")
	_advance(60)
	_check(_encounter.live_positions()[2].x < positions[2].x, "A wounded sentry resumes pursuit")
	var jumped := motion.request_jump()
	motion.advance(0.21, 0, false)
	_check(jumped and not _encounter.trap_hit(-1, 13) and _damage == 0, "A jump clears extended spikes")
	motion.reset(1)
	_check(_encounter.trap_hit(-1, 13) and _damage == 13, "Spikes use the player's ordinary damage event")
	_check(not _encounter.trap_hit(10, 99) and not _encounter.trap_hit(1, -2),
		"Invalid trap targets and damage are ignored")
	_check(_encounter.trap_hit(0, 9) and _encounter.snapshot()[0].health == _encounter.HEALTH[0] - 9,
		"A spike wound affects the actual enemy health pool")
	_check(_encounter.trap_hit(0, 1000) and not _encounter.trap_hit(0, 1000)
		and not _encounter.cleared() and _encounter.progress().killed == 1,
		"Spikes can kill but never count the same foe twice")
	for index in [1, 2]:
		_encounter.spell_hit(index, {&"damage": 500, &"reaction": &"stagger"}, Vector2.LEFT)
	_advance(120)
	var progress := _encounter.progress()
	_check(_encounter.cleared() and _encounter.live_positions().is_empty() and progress.phase == &"cleared"
		and progress.killed == 3 and not progress.portal_destroyed and progress.boss_index < 0 and _bursts == 0,
		"The last kill clears the room without a timer, boss or portal")

	_player.position = Vector2(130, 516)
	motion.reset(1)
	var brink := Vector2(PIT.position.x - 16, 516)
	_encounter.start_room(FLOOR, PackedVector2Array([brink]), [PIT])
	_encounter.spell_hit(0, {&"damage": 1, &"reaction": &"ground_knockback"}, Vector2.RIGHT)
	_advance(18)
	_check(_encounter.cleared() and _encounter.progress().killed == 1 and _encounter.snapshot()[0].visible
		and _encounter.snapshot()[0].intent == &"falling" and _encounter.footprints().is_empty(),
		"Knockback over the brink immediately removes the collider but keeps the falling pose")
	_advance(ceili(Motion.Chasm.FALL_TIME / STEP))
	_check(not _encounter.snapshot()[0].visible and _encounter.progress().killed == 1,
		"Descent completes after the last kill without double-counting it")
	_encounter.reset()
	_check(_encounter.living_count() == 1 and _encounter.live_positions()[0] == brink and not portal.visible,
		"Restart recreates the same layout and releases previously killed slots")
	_check(_encounter.snapshot().size() == 1, "A smaller room does not expose retired occupants")
	_player.position = Vector2(PIT.position.x - 28, 516)
	_encounter.start_room(FLOOR, PackedVector2Array([Vector2(620, 516)]), [PIT])
	var reached := false
	for frame in 180:
		_encounter.tick(STEP)
		if _encounter.snapshot()[0].intent == &"attack":
			reached = true
			break
	_check(reached, "At the lip of a pit the sentry attacks from the shoulder that still has floor")
	_encounter.start_portal_room(FLOOR)
	_check(_encounter.progress().portal_room and portal.visible and _bursts == 1 and _encounter.living_count() == 1,
		"Returning to the first room restores the portal and its original capacity")
	_check_mobilization()
	_check_warriors()
	_check_summoner()
	_check_pillar()
	_check_ward()
	_check_harvest()
	_check_escape()
	_check_flee_cycle()
	_check_multiple_mages()
	_check_late_reserves()
	_check_cemetery()
	_encounter.start_room(FLOOR, sentries, [PIT])
	_check(_encounter._enemies[1].rig == imp and _outfit(imp) == imp_paint
		and imp.held_item(&"near") == &"falchion" and imp.held_item(&"far").is_empty()
		and not imp.ritual_origin().is_finite() and not Vitals.shows_mana(_encounter._enemies[1])
		and not Vitals.shows_health(_encounter._enemies[1]),
		"Reusing the summoner and knight slot restores the imp's outfit, weapons and bars")
	_encounter.set_active(false, 100)
	_check(not portal.visible and _encounter.live_positions().is_empty() and not _encounter.trap_hit(-1, 1),
		"Leaving the hall deactivates enemies and hazards")
	_stage.free()
	print("Room enemy failures: %d" % _failures)
	quit(1 if _failures else 0)


func _check_mobilization() -> void:
	_player.position = Vector2(150, 516)
	_encounter.update_player_health(10000)
	var posts := PackedVector2Array()
	for i in 10:
		posts.append(Vector2(870 + i * 125, 516))
	_encounter.start_room(FLOOR, posts, [], true)
	_advance(1)
	for i in posts.size():
		var enemy := _encounter._enemies[i]
		_check(enemy.rig.position.x < posts[i].x and enemy.intent == &"approach",
			"All ten pursuers move on entry, including the distant summoner and Brute (slot %d)" % i)
	_advance(40)
	var mage := _encounter._enemies[1]
	_check(mage.intent == &"summon" and mage.mana == Encounter.SUMMONER_MANA - Encounter.SUMMON_COST,
		"The summoner closes to spell range and casts without waiting for player input")
	_player.position = Vector2(850, 516)
	_encounter.start_room(FLOOR, PackedVector2Array([
		Vector2(790, 516), Vector2(910, 516), Vector2(917, 493), Vector2(786, 538)]))
	_advance(1)
	_check(_encounter.snapshot().all(func(e): return e.state == &"attack"),
		"Every fighter already in reach attacks on the same tick regardless of assigned flank")


func _check_warriors() -> void:
	var posts := PackedVector2Array([Vector2(536, 500), Vector2(765, 492), Vector2(980, 520), Vector2(1250, 493)])
	_encounter.start_room(FLOOR, posts, [])
	var names := ["gladiator", "broken-horn", "butcher", "smith"]
	for i in names.size():
		var actor := _encounter._enemies[i].rig
		var key: String = "res://actors/demon/art/warriors/" + names[i]
		var hand := &"far" if i == 2 else &"near"
		var other := &"near" if i == 2 else &"far"
		_check(actor.get_part(&"head").texture.resource_path == key + "-head.png"
			and actor.held_item(hand) == &"falchion" and actor.held_item(other) == (&"oak_buckler" if i == 2 else &"")
			and actor.weapon_segment(hand).size() == 2 and actor.weapon_segment(other).is_empty(),
			"Patrol slot %d carries the existing one-handed falchion" % i)
		for view in [2, 1]:
			actor.set_polish_variant(view)
			var suffix := "-profile.png" if view == 2 else ".png"
			_check(actor.get_part(&"torso").texture.resource_path == key + "-torso" + suffix
				and actor.get_part(&"belt").texture.resource_path == key + "-waist" + suffix
				and actor.get_part(&"near_pauldron").visible == (names[i] == "gladiator")
				and not actor.get_part(&"far_pauldron").visible,
				"The %s keeps its own gear in view %d" % [names[i], view])
	_player.position = posts[0] + Vector2.UP * 48
	_advance(1)
	var front := _encounter._enemies[0].rig
	_check(front.visible and front.position.y > _player.position.y
		and absf(front.position.x - _player.position.x) < 10.0 and front.modulate.a == 1.0,
		"A warrior directly in front of the player stays opaque")


func _outfit(rig: EmberGuard) -> Dictionary:
	var paint := {}
	var modules := EmberGuard.ARMOR_EQUIPMENT.PARTS + EmberGuard.LEG_EQUIPMENT.PARTS
	modules.append_array([&"head", &"neck", &"belt", &"near_hand", &"far_hand",
		&"far_item", &"far_fingers", &"far_thumb"])
	for id: StringName in modules:
		var part := rig.get_painted_part(id)
		paint[id] = [part.get(&"texture"), part.visible, part.self_modulate, part.use_parent_material, part.material]
	return paint


func _check_summoner_art(rig: EmberGuard, profile := false) -> void:
	const ART := "res://actors/demon/art/summoner/"
	var modules := {
		&"torso": "profile-torso" if profile else "torso",
		&"belt": "belt-module-profile" if profile else "belt-module",
		&"near_lower_leg": "near-lower-leg-profile" if profile else "near-lower-leg",
		&"far_lower_leg": "far-lower-leg",
		&"near_upper_arm": "near-upper-arm", &"far_upper_arm": "far-upper-arm",
		&"near_pauldron": "near-pauldron", &"far_pauldron": "far-pauldron",
		&"near_forearm": "near-forearm", &"far_forearm": "far-forearm",
		&"near_hand": "near-closed", &"far_hand": "far-grip-palm", &"far_item": "ritual-staff",
		&"far_fingers": "far-grip-fingers", &"far_thumb": "far-grip-thumb",
	}
	for id: StringName in modules:
		var part := rig.get_painted_part(id)
		var texture := part.get(&"texture") as Texture2D
		_check(part.visible and texture != null and texture.resource_path == ART + modules[id] + ".png",
			"Summoner wears %s on the shared rig" % modules[id])
	_check(rig.diagnostics().hands.far.pose == &"weapon_grip" and _staff_gripped(rig),
		"The far hand wraps the staff with the ordinary weapon grip")
	var hood := rig.get_part(&"head")
	_check(hood.visible and hood.texture != null and hood.texture.resource_path == "res://actors/demon/art/summoner.png"
		and not rig.get_part(&"near_bracer").visible and not rig.get_part(&"far_bracer").visible
		and not rig.get_part(&"scarf_tail").visible,
		"The hood and integrated cuffs remain clear of stock accessories")


func _staff_gripped(rig: EmberGuard) -> bool:
	if rig.held_item(&"far") != &"ritual_staff":
		return false
	var socket := rig.get_grip_point(&"far").global_position
	for id: StringName in [&"far_hand", &"far_item", &"far_fingers", &"far_thumb"]:
		var layer := rig.get_part(id)
		if not layer.visible or layer.texture == null:
			return false
		var spec := rig.module_spec(id)
		var grip: Vector2 = spec.pivot_px if id == &"far_item" else spec.grip_px
		if layer.to_global(layer.offset + grip).distance_to(socket) > 0.05:
			return false
	var staff := rig.get_part(&"far_item").get_index()
	return rig.get_part(&"far_hand").get_index() < staff and staff < rig.get_part(&"far_fingers").get_index()


func _advance_ritual(rig: EmberGuard, frames: int) -> void:
	var fist := rig.get_part(&"near_hand").texture
	var stayed_low := true
	var gripped := _staff_gripped(rig)
	for frame in frames:
		_encounter.tick(STEP)
		gripped = gripped and _staff_gripped(rig)
		if rig.get_part(&"near_hand").texture != fist or rig.spell_origin(&"near").y < rig.global_position.y - 95:
			stayed_low = false
	_check(stayed_low, "The near fist stays closed and low throughout the ritual")
	_check(gripped, "The staff stays between the far palm and fingers at their shared grip")


func _check_ritual_hands(mage: Encounter.Demon, origin: Vector2) -> void:
	var rig := mage.rig
	_check_summoner_art(rig)
	var far_palm := rig.spell_origin(&"far")
	_check(mage.kind == Encounter.SUMMONER and mage.motion.combat_state() == &"summon"
		and rig.held_item(&"near").is_empty() and rig.held_item(&"far") == &"ritual_staff"
		and rig.position == origin and far_palm.y < rig.global_position.y - 120,
		"The mage plants his feet and raises the staff in his far hand")
	var staff := rig.get_part(&"far_item")
	var spec := rig.module_spec(&"far_item")
	if spec.is_empty():
		return
	# Independent bounds on the upright artwork catch a misregistered socket
	# even if the rig and its spark follow the same wrong pixel.
	_check(Rect2(80, 440, 16, 160).has_point(spec.pivot_px) and Rect2(80, 74, 16, 32).has_point(spec.end_px),
		"The grip lies inside the leather wrap and the source inside the luminous crystal")
	var tip := staff.to_global(staff.offset + spec.end_px)
	var fire := mage.magic.fire
	_check(tip.y < far_palm.y and tip.is_equal_approx(rig.ritual_origin())
		and fire.is_visible_in_tree() and fire.to_global(fire._source).is_equal_approx(tip),
		"The ritual spark starts at the painted staff head on the translated stage")


func _check_summoner() -> void:
	_player.position = Vector2(180, 518)
	_encounter.update_player_health(10000)
	_encounter.start_room(FLOOR, PackedVector2Array([Vector2(1850, 503), Vector2(615, 516)]), [PIT], true)
	var mage := _encounter._enemies[1]
	var origin := mage.rig.position
	_check(mage.mana == mage.mana_max and mage.mana > 0 and Vitals.shows_mana(mage)
		and not Vitals.shows_health(mage), "A fresh summoner shows only his full mana strip")
	_check(_staff_gripped(mage.rig) and mage.rig.held_profile(&"far") == &"none"
		and mage.rig.weapon_segment(&"far").is_empty() and &"ritual_staff" not in _player.held_item_ids(),
		"The staff starts equipped without a melee hitbox or a player inventory entry")
	mage.rig.set_polish_variant(2)
	_check_summoner_art(mage.rig, true)
	mage.rig.set_polish_variant(1)
	_advance_ritual(mage.rig, 53)
	_check_ritual_hands(mage, origin)
	var cost := mage.mana_max - mage.mana
	_check(cost == Encounter.SUMMON_COST and cost > 0, "The ritual costs mana before release")
	var head := mage.rig.get_part(&"head")
	var hood := head.global_transform * head.get_rect()
	var anchor := Vitals.head_top(mage.rig)
	_check(_encounter._vitals.is_visible_in_tree() and mage in _encounter._vitals._enemies
		and is_equal_approx(anchor.x, hood.get_center().x) and anchor.y <= hood.position.y,
		"The live bars follow the top of the hood on the translated stage")
	var left_tip := mage.rig.ritual_origin() - mage.rig.global_position
	for cap: StringName in [&"near_pauldron", &"far_pauldron"]:
		var relative := mage.rig.get_part(cap).rotation - mage.rig.get_part(&"torso").rotation
		_check(cos(relative) > 0.8, "The ritual keeps both metal shoulder caps upright")
	var seal := mage.magic.circle
	_check(seal != null and seal.visible and not PIT.grow(18).has_point(seal.position)
		and mage.motion.facing() == -1 and _encounter.living_count() == 2,
		"The pentagram advertises a clear tile before anything spawns")
	var near_palm := mage.rig.spell_origin(&"near")
	var far_palm := mage.rig.spell_origin(&"far")
	var largest_step := 0.0
	var kept_staff := true
	var prior_tip := mage.rig.ritual_origin()
	var largest_tip_step := 0.0
	_encounter.spell_hit(1, {&"damage": 3, &"reaction": &"stagger"}, Vector2.RIGHT)
	for frame in 42:
		_encounter.tick(STEP)
		kept_staff = kept_staff and _staff_gripped(mage.rig)
		var next_near := mage.rig.spell_origin(&"near")
		var next_far := mage.rig.spell_origin(&"far")
		var next_tip := mage.rig.ritual_origin()
		largest_tip_step = maxf(largest_tip_step, prior_tip.distance_to(next_tip))
		prior_tip = next_tip
		largest_step = maxf(largest_step, maxf(near_palm.distance_to(next_near), far_palm.distance_to(next_far)))
		near_palm = next_near
		far_palm = next_far
	_check(largest_step < 16.0, "Neither arm snaps on interruption (%.1f px per frame)" % largest_step)
	_check(largest_tip_step < 16.0, "The staff head returns smoothly (%.1f px per frame)" % largest_tip_step)
	_check(kept_staff and not seal.visible and not mage.magic.fire.is_visible_in_tree()
		and _encounter.progress().spawned == 2, "A stagger cancels the ritual and spark while preserving the grip")
	_check(mage.mana == mage.mana_max - cost and Vitals.shows_health(mage) and Vitals.shows_mana(mage),
		"An interrupted ritual stays paid for and the wounded mage shows both bars")
	_player.position = origin + Vector2(375, 0)
	_encounter.reset()
	_advance_ritual(mage.rig, 53)
	_check_ritual_hands(mage, origin)
	var right_tip := mage.rig.ritual_origin() - mage.rig.global_position
	_check(right_tip.x > 0.0 and right_tip.distance_to(Vector2(-left_tip.x, left_tip.y)) < 0.05,
		"Turning mirrors the raised staff and source at the same instant of the ritual")
	var marked := seal.position
	_check(marked.x > origin.x and mage.motion.facing() == 1, "The next ritual faces the other way")
	_player.position = marked
	_advance_ritual(mage.rig, 42)
	_check(not seal.visible and _encounter.progress().spawned == 2, "Never spawn inside a player who entered the seal")
	_player.position = origin + Vector2(375, 0)
	_encounter.reset()
	_advance(70)
	marked = seal.position
	_encounter.tick(0.55)
	var adds := _encounter.snapshot()
	_check(adds.size() == 3 and adds[2].position == marked and adds[2].outfit == &"fiend"
		and _encounter._enemies[2].rig.held_item(&"far") == &"falchion" and _encounter._enemies[2].rig.has_shield(),
		"Crossing release on a long tick spawns one ordinary armed fiend at the seal")
	var cap := 2 + Encounter.SUMMON_LIMIT
	for i in 120:
		_encounter.tick(0.25)
		if _encounter.living_count() == cap:
			break
	_check(_encounter.living_count() == cap, "One reserve funds a full patrol including intervening pillars")
	# Refill once so mana exhaustion cannot mask a broken summon cap.
	mage.mana = mage.mana_max
	for i in 36:
		_encounter.tick(0.25)
	_check(_encounter.living_count() == cap and _encounter.progress().total == cap,
		"Repeated casts respect the live reinforcement budget")
	_encounter.spell_hit(2, KILL, Vector2.LEFT)
	for i in 48:
		_encounter.tick(0.25)
		if _encounter.progress().spawned > cap:
			break
	_check(_encounter.progress().spawned == cap + 1 and _encounter.snapshot().size() == cap
		and _encounter.living_count() == cap, "After a death the mage can reuse a slot beyond the initial quota")
	_encounter.spell_hit(0, KILL, Vector2.RIGHT)
	_encounter.spell_hit(1, KILL, Vector2.LEFT)
	_advance(45)
	_check(not _encounter.cleared() and _encounter.living_count() == Encounter.SUMMON_LIMIT,
		"Summoned fiends survive the caster and still guard the exit")
	for id in _encounter.live_positions():
		_encounter.spell_hit(id, KILL, Vector2.RIGHT)
	_check(_encounter.cleared() and _encounter.progress().killed == cap + 1, "The last fiend opens the exit")
	_encounter.reset()
	_advance(53)
	_check(seal.visible and _encounter.snapshot().size() == 2, "Restart discards old reinforcements")
	_encounter.spell_hit(1, KILL, Vector2.RIGHT)
	_advance(140)
	_check(not seal.visible and _encounter.progress().total == 2 and _encounter.living_count() == 1
		and not Vitals.shows_health(mage) and not Vitals.shows_mana(mage),
		"Killing the mage during the ritual stops pending and future casts")


func _mage_room(side := 1) -> Encounter.Demon:
	# Start the other pursuer far enough away to isolate spell damage.
	var origin := Vector2(1100, 516)
	_player.position = origin + Vector2(side * 390, 0)
	_encounter._player_motion.reset(-side)
	_encounter.start_room(FLOOR, PackedVector2Array([Vector2(220, 516) if side > 0 else Vector2(2180, 516), origin]), [PIT], true)
	return _encounter._enemies[1]


func _check_pillar() -> void:
	for response in [&"stand", &"dodge", &"interrupt"]:
		var mage := _mage_room()
		var marked := _player.position
		var before := _damage
		_advance(85)
		# Remove the first reinforcement before it can deal unrelated damage.
		_encounter.spell_hit(2, KILL, Vector2.RIGHT)
		_advance(60)
		_check(mage.mana == mage.mana_max, "A harvested fiend cannot overfill the staff")
		for frame in 240:
			_encounter.tick(STEP)
			if mage.intent == &"pillar":
				break
		var magic := mage.magic
		_check(mage.intent == &"pillar" and mage.mana == mage.mana_max - Encounter.PILLAR_COST
			and magic.is_visible_in_tree() and magic.pillar_base == marked and not mage.magic.circle.visible,
			"After a summon the staff pays once for a fire warning at the player's feet")
		if response == &"dodge":
			_player.position.y += 50
		elif response == &"interrupt":
			_encounter.spell_hit(1, KILL, Vector2.RIGHT)
		_advance(65)
		_check(_damage == before and (response == &"interrupt" or magic.pillar_base == marked),
			"The pillar never tracks a dodge or damages during the windup")
		_encounter.tick(0.30)
		var impact := _damage - before
		_advance(48)
		_check((impact > 0) == (response == &"stand") and _damage == before + impact
			and not magic.is_visible_in_tree() and _encounter.progress().spawned == 3,
			"One pillar release across a long frame, response %s (damage %d)" % [response, impact])


func _check_ward() -> void:
	const SHOT := {&"damage": 5, &"reaction": &"hit_reaction"}
	var mage := _mage_room()
	_advance(53)
	var before := mage.mana
	var chance := _encounter.critical_chance
	_encounter.critical_chance = 1.0
	for kind: StringName in [&"pistol", &"lightning", &"rifle"]:
		_check(not _encounter.spell_hit(1, SHOT, Vector2.LEFT, kind) and mage.health == mage.health_max
			and mage.mana == before - Encounter.WARD_COST, "One ward stops even a critical %s" % kind)
	_encounter.critical_chance = 0.0
	_advance(2)
	_check(mage.magic.ward_active() and mage.magic.circle.visible,
		"Raising a barrier leaves the summon in progress")
	_advance(96)
	_check(_encounter.progress().spawned == 3 and _encounter.spell_hit(1, SHOT, Vector2.LEFT, &"pistol")
		and mage.health == mage.health_max - SHOT.damage and mage.mana == before - Encounter.WARD_COST,
		"After the barrier expires the mage is vulnerable during its cooldown")
	mage = _mage_room()
	_encounter.spell_hit(1, SHOT, Vector2.LEFT, &"pistol")
	_player.position = mage.rig.position + Vector2(70, 0)
	var chest := _encounter.aim_point(1)
	var blade := PackedVector2Array([chest + Vector2(45, 0), chest - Vector2(35, 0)])
	_check(mage.magic.ward_active() and _encounter.player_sweep(&"near", 1, blade, blade).is_finite()
		and mage.health < mage.health_max, "A raised ward still admits melee hits")
	mage = _mage_room()
	mage.mana = Encounter.WARD_COST - 1
	_check(_encounter.spell_hit(1, SHOT, Vector2.LEFT, &"rifle") and mage.mana == Encounter.WARD_COST - 1,
		"Insufficient mana cannot buy a barrier")
	_encounter.critical_chance = chance


func _check_harvest() -> void:
	var mage := _mage_room()
	mage.mana = Encounter.SUMMON_COST
	_advance(102)
	_check(mage.mana == 0 and _encounter.spell_hit(0, KILL, Vector2.LEFT)
		and not _encounter.spell_hit(0, KILL, Vector2.LEFT) and _encounter.spell_hit(2, KILL, Vector2.RIGHT),
		"The last mana buys a fiend, then two allies die in the same frame")
	_advance(18)
	var magic := mage.magic
	_check(mage.mana == 0 and magic._souls.size() == 2
		and magic.to_global(magic._tip).is_equal_approx(mage.rig.ritual_origin()),
		"Both souls fly toward the moving crystal before restoring mana")
	_advance(32)
	_check(mage.mana == 2 * Encounter.SOUL_MANA and magic._souls.is_empty(),
		"Each soul restores mana exactly once, including the summoned fiend")
	mage = _mage_room()
	mage.mana = 0
	_advance(300)
	_check(mage.mana == 0 and _encounter.progress().spawned == 2 and not mage.magic.visible
		and not mage.magic.circle.visible, "An empty staff cannot cast or regenerate by waiting")
	_encounter.spell_hit(0, KILL, Vector2.RIGHT)
	_advance(15)
	mage = _mage_room()
	mage.mana = 0
	_advance(60)
	_check(mage.mana == 0 and not magic.visible, "No soul survives a room restart")


func _check_escape() -> void:
	for side in [-1, 1]:
		var mage := _mage_room(side)
		_advance(53)
		var start := mage.rig.position
		var before := mage.mana
		_player.position = start + Vector2(side * 85, 0)
		_advance(4)
		var landing := mage.rig.position
		_check(landing.distance_to(_player.position) > 260 and FLOOR.grow(-14).has_point(landing)
			and not PIT.grow(18).has_point(landing) and mage.mana == before - Encounter.BLINK_COST
			and not mage.magic.circle.visible and mage.magic.visible,
			"A close approach from side %d interrupts the ritual and buys one safe blink" % side)
		# Chase immediately, before the mage has time to start a new cast.
		var approach := 1 if landing.x > FLOOR.get_center().x else -1
		_player.position = landing + Vector2(approach * 75, 0)
		before = mage.mana
		_advance(15)
		var retreat := (landing.x - mage.rig.position.x) * approach
		_check(retreat > 5 and retreat < 120 and mage.mana == before and mage.motion.combat_state() in [&"walk", &"run"],
			"The mage retreats on foot during blink cooldown (%.1f px)" % retreat)
		_advance(21)
		_check(_encounter.progress().spawned == 2, "The abandoned seal cannot release a fiend")
		# Cover the preferred landing and chase again from the same side.
		var wall := Rect2(landing - Vector2(38, 90), Vector2(76, 180))
		_encounter.set_obstacles([wall])
		mage = _mage_room(side)
		_player.position = start + Vector2(side * 85, 0)
		_advance(4)
		_check(not wall.grow(14).has_point(mage.rig.position)
			and mage.rig.position.distance_to(_player.position) > 260,
			"A blocked landing forces the blink to another clear tile")
		_encounter.set_obstacles([])
	var empty := _mage_room()
	var prior_attacks := empty.motion.attack_id()
	empty.mana = 0
	_player.position = empty.rig.position + Vector2(65, 0)
	_advance(18)
	var distance := empty.rig.position.distance_to(_player.position)
	_check(distance > 70 and distance < 180 and empty.mana == 0 and empty.motion.attack_id() == prior_attacks,
		"With no mana the summoner still runs away without attacking in melee")


func _check_flee_cycle() -> void:
	for side in [-1, 1]:
		var mage := _mage_room(side)
		_player.position = mage.rig.position + Vector2(side * 205, 0)
		var forward := true
		var last := mage.rig.position.x
		for frame in 90:
			_encounter.tick(STEP)
			if mage.intent != &"flee":
				break
			forward = forward and mage.motion.facing() == -side and mage.motion.combat_state() == &"run" \
				and (last - mage.rig.position.x) * side > 0
			last = mage.rig.position.x
		_check(forward and mage.rig.position.distance_to(_player.position) >= Encounter.SAFE_RANGE
			and mage.motion.facing() == side and mage.intent == &"summon",
			"The mage faces his run until safe, then turns to his staff (side %d)" % side)
		# Follow inside the retreat trigger, clear of the pentagram and the blink radius.
		_player.position = mage.rig.position + Vector2(side * 185, 54)
		if side == -1:
			_encounter.spell_hit(1, {&"damage": 2, &"reaction": &"stagger"}, Vector2.RIGHT)
		var casts := 0
		var last_release := 0
		var longest_gap := 0
		for frame in 260:
			var released := mage.magic.released
			_encounter.tick(0.05)
			if mage.intent == &"flee":
				break
			if not released and mage.magic.released:
				if casts > 0:
					longest_gap = maxi(frame - last_release, longest_gap)
				last_release = frame
				casts += 1
		_check(mage.intent == &"flee" and mage.motion.facing() == -side and casts in [3, 4]
			and longest_gap * 0.05 < 2.8,
			"The next run follows 3–4 completed spells, excluding interruptions (%d spells, %.2f s gap)" %
			[casts, longest_gap * 0.05])
		_encounter.reset()
		_player.position = mage.rig.position + Vector2(-side * 205, 0)
		_advance(5)
		_check(mage.intent == &"flee" and mage.motion.facing() == side,
			"Restart clears the run direction and unfinished spell quota")
	var cornered := _mage_room()
	# A thin wall lies between the mage and the far end of his escape probe.
	var wall := Rect2(1080, FLOOR.position.y, 4, FLOOR.size.y)
	_encounter.set_obstacles([wall])
	_player.position = cornered.rig.position + Vector2(185, 0)
	_advance(90)
	_check(cornered.rig.position.x >= wall.end.x + Encounter.HALF_EXTENT.x and cornered.intent == &"summon",
		"A blocked escape ends in a cast instead of running against a solid wall")
	_encounter.set_obstacles([])
	var pursued := _mage_room()
	_player.position = pursued.rig.position + Vector2(85, 0)
	_advance(1)
	var landing := pursued.rig.position
	_advance(174)
	var waited := not pursued.magic.blink_ready()
	_advance(10)
	_player.position = landing + Vector2(85, 0)
	var before := pursued.mana
	_advance(2)
	_check(waited and pursued.rig.position.distance_to(_player.position) > Encounter.RETREAT_RANGE
		and pursued.mana == before - Encounter.BLINK_COST,
		"A pursuer can trigger a second paid teleport after three seconds")


func _check_multiple_mages() -> void:
	var street := Encounter.Street.new(11, 13)
	_player.position = Vector2(1260, 529)
	_encounter.update_player_health(10000)
	_encounter.start_room(street.bounds, street.enemies, [], true, street)
	var left := _encounter._mages[0]
	var right := _encounter._mages[1]
	for i in _encounter.live_positions():
		if _encounter._enemies[i].kind != Encounter.SUMMONER:
			_encounter.spell_hit(i, KILL, Vector2.LEFT)
	left.rig.position = _player.position - Vector2(410, 0)
	right.rig.position = _player.position + Vector2(430, 0)
	_advance(20)
	_check(left.magic != right.magic and left.magic.circle.visible and right.magic.circle.visible
		and left.magic.circle.position.distance_to(right.magic.circle.position) > 140,
		"Two casters can warn, aim and channel independently")
	_check(_encounter._ward_blocks(left, _player) and not right.magic.ward_active()
		and right.mana - left.mana == Encounter.WARD_COST, "A barrier belongs only to the targeted mage")
	var total: int = _encounter.progress().total
	_encounter.spell_hit(_encounter._enemies.find(left), KILL, Vector2.LEFT)
	_check(not left.magic.circle.visible and not left.magic.ward_active() and right.magic.circle.visible,
		"Killing a summoner interrupts only their own ritual")
	_advance(76)
	_check(_encounter.progress().total == total + 1 and _encounter.living_count() == 2,
		"The surviving mage still summons one demon")
	_encounter.reset()
	_check(not right.magic.circle.visible and right.magic.cast.is_empty() and _encounter._mages.size() == 2,
		"Reset clears both rituals and avoids duplicate casters")


func _check_late_reserves() -> void:
	var street := Encounter.Street.new(35, 54)
	_player.position = street.entry
	_encounter.start_room(street.bounds, street.enemies, [], true, street)
	var total: int = _encounter.progress().total
	_check(_encounter.living_count() == street.PATROL_LIMIT and total > street.PATROL_LIMIT,
		"Large patrols retain a bounded active group and count future enemies")
	var killed := Vector3i.ZERO
	for wave in total:
		for i in _encounter.live_positions():
			match _encounter._enemies[i].kind:
				Encounter.BOSS: killed.x += 1
				Encounter.BRUTE: killed.y += 1
				Encounter.SUMMONER: killed.z += 1
			_encounter.spell_hit(i, KILL, Vector2.RIGHT)
		if _encounter.cleared():
			break
		_advance(22)
	_check(killed == Vector3i(6, 7, 7) and _encounter.cleared() and _encounter.progress().killed == total,
		"Street 35 delivers every reserve and waits for the last kill")


func _check_cemetery() -> void:
	var seen := {}
	var knights := {}
	for depth in range(1, Encounter.Street.LAST_VAULT + 1):
		var patrol := true
		var room := Encounter.Street.new(depth, 53, -1, false, &"", true, depth)
		_encounter.start_room(room.bounds, room.enemies, room.pits, true, room)
		var outfits := {}
		var guards := 0
		var casters := 0
		for slot: int in _encounter.live_positions():
			var enemy := _encounter._enemies[slot]
			var rig := enemy.rig
			if enemy.kind == Encounter.LICH:
				casters += 1
				patrol = patrol and depth >= 3 and enemy.skin == &"lich_54" and rig.is_undead() \
					and rig.held_item(&"near").is_empty() and not rig.held_item(&"far").is_empty()
				continue
			if enemy.kind == Encounter.KNIGHT:
				guards += 1
				knights[enemy.skin] = true
				patrol = patrol and enemy.skin in Encounter.DemonSkin.KNIGHTS \
					and rig.body_type() == &"smith" and rig.has_shield() and rig.held_item(&"far") == &"falchion" \
					and rig.weapon_segment(&"near").is_empty() and rig.weapon_segment(&"far").size() == 2
				continue
			patrol = patrol and enemy.kind < Encounter.BOSS and enemy.skin in Encounter.DemonSkin.UNDEAD \
				and rig.is_undead() and rig.body_type() == enemy.skin and rig.get_node(^"Skeleton") == rig.undead \
				and rig.held_item(&"near") == enemy.skin and rig.held_item(&"far").is_empty() \
				and rig.get_part(&"head").texture.resource_path == "res://content/undead/%d/head.png" % rig.undead.fit.id
			if not seen.has(enemy.skin):
				enemy.motion.advance_in_place(0.32, true)
				enemy.motion.flush_paint()
				var joints := rig.undead.bones
				_check(enemy.motion.combat_state() == &"walk"
					and rig.to_local(joints.near_hand.global_position).x - rig.to_local(joints.near_upper_arm.global_position).x > 31.0
					and rig.to_local(joints.far_hand.global_position).x - rig.to_local(joints.far_upper_arm.global_position).x > 31.0,
					"Undead %s extends both arms and walks even on a run request" % enemy.skin)
				seen[enemy.skin] = true
			outfits[enemy.skin] = true
		var total: int = _encounter.progress().spawned
		var expected_guards := 0 if depth < 3 else (2 if depth >= 5 or room.has_lich else 1)
		_check(patrol and guards == expected_guards and casters == int(room.has_lich)
			and outfits.size() == mini(5, total - guards - casters)
			and not _encounter.progress().portal_room,
			"Vault %d fields the expected knight count (%d) and shambler lineup without a portal" % [depth, expected_guards])
	_check(seen.size() == 5 and knights.has_all([&"vampire_92", &"vampire_97"]),
		"All five shambler rigs and both knight designs appear in the cemetery")
	_check_lich()
	_check_knights()
	_check_lich_guards()
	_encounter.start_portal_room(FLOOR)
	_check(not _encounter.cemetery and _encounter._enemies[0].skin == &"fiend"
		and not _encounter._enemies[0].rig.is_undead()
		and _encounter._enemies[0].rig.get_part(&"torso").self_modulate == Color.WHITE,
		"Returning to the village restores a normal warrior in the pooled slot")


func _check_lich() -> void:
	var room: Encounter.Street
	var eligible := 0
	for run in 32:
		var candidate := Encounter.Street.new(3, run, -1, false, &"", false, 3)
		if candidate.has_lich:
			room = candidate
			eligible += 1
	_check(eligible > 0 and eligible < 32 and not Encounter.Street.new(3, 7).has_lich,
		"Liches are an occasional cemetery roll starting on street three")
	if room == null:
		return
	var posts := PackedVector2Array([Vector2(2100, 564), Vector2(2020, 516), Vector2(660, 516)])
	_player.position = Vector2(260, 516)
	_encounter._player_motion.reset(1)
	_encounter.update_player_health(100)
	_encounter.start_room(FLOOR, posts, [], false, room)
	var lich := _encounter._enemies[2]
	_advance(41)
	_check(lich.kind == Encounter.LICH and lich.hex.visible and lich.rig.undead.cast_weight > 0.95
		and not lich.hex.flying and lich.mana > 0, "A lifted staff warns before releasing the spell")
	_player.position.y += 57
	_advance(13)
	_check(lich.hex.flying and lich.mana == 0 and lich.hex.point.distance_to(lich.rig.undead.spell_origin()) < 3.0,
		"The bolt leaves the staff crystal and spends the lich's mana")
	_advance(65)
	var fire := _encounter.hex_fire
	_check(_encounter._player_health == 100 and not lich.hex.flying and lich.mana > 0 and fire.visible,
		"A sidestep after the lock evades the burst, leaving fire at the original target")
	_advance(30)
	_check(_encounter._player_health == 100 - Encounter.HexFire.BURN_DAMAGE,
		"The edge of the fire still burns a player who dodged the initial bolt")
	_encounter.reset()
	_check(not fire.visible, "Resetting the room puts out the flames")
	_encounter._player_motion.reset(1)
	_encounter.update_player_health(100)
	_player.position.y = 516
	_advance(114)
	_check(_encounter._player_health == 100 - Encounter.HexFire.BURST_DAMAGE,
		"A stationary target takes one burst, without a second hit from the projectile")
	_encounter.trap_hit(2, 1000, Vector2.RIGHT)
	_advance(30)
	_check(lich.health == 0 and _encounter._player_health == 100 - Encounter.HexFire.BURST_DAMAGE - Encounter.HexFire.BURN_DAMAGE,
		"The fire keeps burning after the caster falls")
	var ally := Guard.instantiate() as EmberGuard
	_stage.add_child(ally)
	ally.position = Vector2(340, 516)
	ally.equip_armor(&"blacksteel")
	var guest := {&"rig": ally, &"motion": Motion.new(ally), &"health": 100}
	_encounter._player_motion.reset(1)
	_encounter.update_player_health(100)
	_encounter.set_allies([guest])
	_encounter.reset()
	_advance(100)
	var mitigated := Encounter.Combat.mitigated(guest.motion, Encounter.HexFire.BURST_DAMAGE, false)
	_check(mitigated < Encounter.HexFire.BURST_DAMAGE and guest.health == 100 - mitigated
		and _encounter._player_health == 100, "The nearer guest takes armor-reduced damage independently of friendly fire")
	_encounter.set_allies([])
	ally.free()
	_encounter.props = Encounter.LichMagic.Props.new()
	_encounter.props.setup(_stage)
	var barrel := _encounter.props._items[0]
	barrel.position = Vector2(325, 516)
	barrel.show()
	_encounter.reset()
	_advance(104)
	_check(not barrel.visible and _encounter._player_health == 100 and fire.visible,
		"A barrel intercepts the spell and keeps the hero outside the initial explosion")
	_encounter.props = null
	_encounter.reset()
	var guard := _encounter._enemies[0]
	var warded := _encounter._enemies[1]
	guard.rig.position = lich.rig.position + Vector2(52, 0)
	warded.rig.position = lich.rig.position - Vector2(52, 0)
	warded.antimagic_time = 2.0
	var feet := lich.rig.global_position
	for shot in 2:
		fire.ignite(_encounter, feet - Vector2(0, 80), feet)
	var bursts := 2 * Encounter.HexFire.BURST_DAMAGE
	_check(guard.health == guard.health_max - bursts and lich.health == lich.health_max - bursts
		and warded.health == warded.health_max, "Two impacts splash both the caster and unwarded knight")
	fire.advance(Encounter.HexFire.PULSE, _encounter)
	_check(guard.health == guard.health_max - bursts - Encounter.HexFire.BURN_DAMAGE
		and warded.health == warded.health_max, "Overlapping patches burn once per pulse and respect magic wards")
	fire.advance(Encounter.HexFire.LIFE - Encounter.HexFire.PULSE, _encounter)
	_check(not fire.visible, "Hexfire expires after five seconds")
	_encounter.reset()
	_advance(36)
	_encounter.trap_hit(2, 1000, Vector2.RIGHT)
	_check(not lich.hex.visible and lich.downed_time == Encounter.UNDEAD_RECOVERY,
		"A fallen lich loses the windup and waits for a stake like other undead")
	_encounter.start_room(FLOOR, posts, [], false, Encounter.Street.new(1, 1))
	_check(lich.kind != Encounter.LICH and lich.hex == null and not lich.rig.is_undead()
		and lich.mana_max == 0, "Recycling the caster in a village removes the staff and magic")


func _check_knights() -> void:
	var motion := _encounter._player_motion
	var posts := PackedVector2Array([Vector2(2050, 516), Vector2(568, 516)])
	var hits := {}
	var blades := {}
	var saved_crit := _encounter.critical_chance
	var weapon := _player.held_item(&"near")
	_encounter.update_player_health(10000)
	_encounter.critical_chance = 0.0
	_player.equip_hand(&"near", &"pistol")
	_player.position = Vector2(500, 516)
	# Cycle the same knight rig from steel to necro and back.
	for run in [3, 1, 3]:
		var room := Encounter.Street.new(3, run, -1, false, &"", false, 3)
		motion.reset(1)
		_encounter.start_room(FLOOR, posts, [], false, room)
		var guard := _encounter._enemies[1]
		_advance(2)
		var blade := guard.rig.get_part(&"far_item").texture
		if blades.has(guard.necro_sword):
			_check(blades[guard.necro_sword] == blade, "The original sword returns on the recycled Smith rig")
		blades[guard.necro_sword] = blade
		var start := guard.health
		_check(start == _encounter._enemies[0].health_max * 9, "A knight has nine times a standard zombie's HP")
		var landed := _encounter.spell_hit(1, Encounter.Book.BULLET, Vector2.RIGHT, &"pistol")
		_check(_encounter.knight_blocking(1) and not landed and guard.health == start,
			"The raised necro shield rejects the entire shot")
		var shield := guard.rig.get_part(&"near_item")
		var span := shield.get_rect().size * shield.scale.abs()
		for item: Dictionary in EmberGuard.GRIP_ART.SHIELDS.values():
			var other: Vector2 = item.texture.get_size() * item.units_per_px
			_check(span.x > other.x and span.y > other.y, "Necroshield is larger than " + item.label)
		var hp := _encounter._player_health
		_advance(10)
		_check(guard.rig.get_part(&"pelvis").position.y > -38.0 and _encounter.knight_blocking(1),
			"The knight plants one knee while the shield is raised")
		_advance(72)
		var damage := hp - _encounter._player_health
		_check(not _encounter.knight_blocking(1) and damage > 0 and guard.last_dealt.has(_player.get_instance_id()),
			"The knight counterattacks with the sword after releasing its shield")
		if hits.has(guard.necro_sword):
			_check(hits[guard.necro_sword] == damage, "Returning to the same vault restores the same blade")
		hits[guard.necro_sword] = damage
		_encounter.trap_hit(1, 1000, Vector2.RIGHT)
		_check(guard.alive() and guard.health == 0 and guard.downed_time == 5.0 and _encounter.progress().killed == 0
			and guard.antimagic_time == 0.0 and not guard.ward.visible and not _encounter.knight_blocking(1),
			"A fallen knight drops both guards and awaits a stake or revival")
	_check(hits.has_all([false, true]) and hits[true] > hits[false], "The rare necro blade hits harder")
	_check(blades.has_all([false, true]) and blades[true] != null and blades[false] != null and blades[true] != blades[false],
		"The necro sword and the ordinary falchion have different artwork")
	_check_shield_wear(posts)
	_player.equip_hand(&"near", weapon)
	motion.reset(1)
	_player.position = Vector2(160, 516)
	_check_knight_cover(posts)
	_check_knight_ward(posts)
	_encounter.critical_chance = saved_crit
	motion.reset(1)
	var gap := Rect2(400, FLOOR.position.y, 100, FLOOR.size.y)
	_encounter.start_room(FLOOR, posts, [gap], false, Encounter.Street.new(4, 5, -1, false, &"", false, 4))
	var knight := _encounter._enemies[1]
	var jumped := false
	for i in 180:
		_advance(1)
		jumped = jumped or knight.motion.is_jumping()
		if jumped and not knight.motion.is_jumping():
			break
	_check(jumped and knight.rig.position.x < gap.position.x and knight.health == knight.health_max,
		"A shield knight vaults a full-depth rift and lands on the hero's bank")


func _check_shield_wear(posts: PackedVector2Array) -> void:
	var room := Encounter.Street.new(5, 1, -1, false, &"", true, 5)
	var patrol := posts.duplicate()
	for x in [1860, 1680, 1500, 1320]:
		patrol.append(Vector2(x, 516))
	_encounter.start_room(FLOOR, patrol, [], false, room)
	_advance(2)
	var knight := _encounter._enemies[1]
	var point := _encounter.aim_point(1)
	var hero := _encounter._host
	_check(_encounter.knight_blocking(1) and knight.shield_hp == 500, "A fresh necroshield has 500 HP")
	_encounter._player_hit(hero, 1, &"hit_reaction", Vector2.RIGHT, 17, 0.0, point, true, &"near")
	_check(knight.health == knight.health_max and knight.shield_hp == 466 and _encounter._enemies[5].shield_hp == 500,
		"A frontal melee critical spends its full doubled damage on one knight's shield")
	_encounter._player_hit(hero, 1, &"hit_reaction", Vector2.LEFT, 17, 0.0, point, false, &"near")
	_check(knight.health == knight.health_max - 17 and knight.shield_hp == 466,
		"A sword strike from behind bypasses shield durability")

	# Break through while both kinds of protection are up.
	_encounter.start_room(FLOOR, posts, [], false, room)
	knight.antimagic_cooldown = 0.0
	_advance(2)
	var sword := knight.rig.get_part(&"far_item").texture
	_encounter._player_hit(hero, 1, &"hit_reaction", Vector2.RIGHT, 501, 0.0, point, false, &"near")
	_check(knight.shield_hp == 0 and knight.health == knight.health_max and not knight.rig.has_shield()
		and not _encounter.knight_blocking(1) and knight.rig.get_part(&"far_item").texture == sword
		and knight.rig.weapon_segment(&"far").size() == 2 and _encounter.knight_antimagic(1)
		and not _encounter.spell_hit(1, Encounter.Book.SPELLS.lightning, Vector2.RIGHT, &"lightning"),
		"The last block absorbs excess damage and leaves the knight's blade and magic ward intact")
	var dropped := _encounter.trap_hit(1, 1000, Vector2.RIGHT) and knight.health == 0 and knight.downed_time > 0.0
	_advance(375)
	_check(dropped and knight.health == knight.health_max and knight.shield_hp == 0 and not knight.rig.has_shield()
		and not _encounter.knight_blocking(1), "Revival does not regrow the destroyed shield")
	_encounter.start_room(FLOOR, posts, [], false, room)
	_advance(2)
	_check(knight == _encounter._enemies[1] and knight.shield_hp == 500 and knight.rig.has_shield()
		and _encounter.knight_blocking(1), "Reusing the same knight in a new patrol restores its shield")


func _check_knight_cover(posts: PackedVector2Array) -> void:
	var shooter := Guard.instantiate() as EmberGuard
	_stage.add_child(shooter)
	shooter.position = Vector2(1005, 516)
	shooter.equip_hand(&"near", &"pistol")
	var guest := {&"rig": shooter, &"motion": Motion.new(shooter), &"health": 100}
	_encounter.set_allies([guest])
	_encounter.start_room(FLOOR, posts, [], false, Encounter.Street.new(3, 1, -1, false, &"", false, 3))
	var knight := _encounter._enemies[1]
	_advance(30)
	_check(knight.rig.position.is_equal_approx(posts[1]) and knight.motion.facing() == 1 and knight.intent == &"block"
		and not _encounter.ally_spell_hit(guest, 1, 19, Vector2.LEFT, &"pistol") and knight.health == knight.health_max,
		"A knight plants its shield toward a distant gunner even when the host is closer")
	_advance(30)
	_check(knight.rig.position.x < posts[1].x and _encounter.knight_antimagic(1)
		and _encounter.ally_spell_hit(guest, 1, 19, Vector2.LEFT, &"pistol") and knight.health < knight.health_max,
		"The charge resumes and a physical shot can penetrate the magic ward")
	_check(knight.shield_hp == 500 - 19, "Only the guest shot fired into a raised shield consumes durability")
	_encounter.set_allies([])
	shooter.free()


func _check_knight_ward(posts: PackedVector2Array) -> void:
	_encounter.start_room(FLOOR, posts, [], false, Encounter.Street.new(3, 1, -1, false, &"", false, 3))
	var knight := _encounter._enemies[1]
	var serial := knight.motion.attack_id()
	_advance(47)
	_check(knight.motion.combat_state() == &"run" and knight.rig.position.x < posts[1].x - 100
		and not _encounter.knight_antimagic(1), "A knight runs straight at the party before the first ward")
	_advance(1)
	var hp := knight.health
	var lightning := _encounter.spell_hit(1, Encounter.Book.SPELLS.lightning, Vector2.RIGHT, &"lightning")
	var fire := _encounter.spell_hit(1, Encounter.Book.BREATH_HIT, Vector2.RIGHT, &"fire_breath")
	_encounter.repel_enemies(_player.position, Encounter.Book.RENEWAL_RADIUS)
	_check(_encounter.knight_antimagic(1) and knight.ward.visible and not lightning and not fire and knight.health == hp
		and knight.stun == 0.0 and knight.repel.is_zero_approx() and not knight.propelled,
		"The ward stops lightning, fire breath and Renewal's push and stun")
	_advance(299)
	_check(_encounter.knight_antimagic(1) and knight.motion.attack_id() > serial + 1,
		"The knight keeps pressing with sword attacks for the full five-second ward")
	_advance(1)
	_check(not _encounter.knight_antimagic(1) and not knight.ward.visible
		and _encounter.spell_hit(1, Encounter.Book.SPELLS.lightning, Vector2.RIGHT, &"lightning") and knight.health < hp,
		"Magic deals damage again precisely five seconds later")
	_check(knight.shield_hp == 500, "Neither a warded nor an unwarded spell damages the necroshield")
	_advance(419)
	_check(not _encounter.knight_antimagic(1), "The ward leaves a seven-second opening")
	_advance(1)
	_check(_encounter.knight_antimagic(1), "The ward returns during sustained combat")
	_encounter.update_player_health(0)
	_check(not _encounter.knight_antimagic(1) and not knight.ward.visible and not _encounter.knight_blocking(1),
		"A party wipe clears both guards and the glow")
	_encounter.update_player_health(10000)


func _check_lich_guards() -> void:
	var room := Encounter.Street.new(3, 3, -1, false, &"", false, 3)
	var posts := PackedVector2Array([Vector2(350, 516), Vector2(418, 516), Vector2(680, 516)])
	_player.position = Vector2(240, 516)
	var weapon := _player.held_item(&"near")
	_player.equip_hand(&"near", &"pistol")
	_encounter.start_room(FLOOR, posts, [], false, room)
	_advance(2)
	var lead := _encounter._enemies[0]
	var rear := _encounter._enemies[1]
	var lich := _encounter._enemies[2]
	_check(lead.kind == Encounter.KNIGHT and rear.kind == Encounter.KNIGHT and lich.kind == Encounter.LICH
		and _encounter.knight_blocking(0) and _encounter.knight_blocking(1)
		and _encounter.knight_antimagic(0) and not _encounter.knight_antimagic(1),
		"Both escorts cover a shot at the lich and stagger their magic wards")
	var source := _player.global_position + Vector2.UP * 95
	var shot := _encounter.spell_contact(95, source, _encounter.aim_point(2), Encounter.Book.BULLET.radius, true)
	_check(shot.target == 0 and _encounter.block_bullet(shot.target, 19) and lead.shield_hp == 481 and rear.shield_hp == 500,
		"A shot aimed at the lich hits the front escort's shield and wears it down independently")
	for guard in 2:
		_encounter.detonate(_encounter.aim_point(guard), guard)
	_check(lich.health == lich.health_max and lead.health < lead.health_max and rear.health < rear.health_max,
		"A direct grenade on either guard hurts the guards but misses their lich")
	_encounter.reset()
	_player.position.y += 86
	_advance(28)
	_check(lead.rig.position.y > posts[0].y + 23 and rear.rig.position.y > posts[1].y + 23,
		"Both guards leave their old lane to intercept the moving shooter")
	_player.position.y = 516
	var ally := Guard.instantiate() as EmberGuard
	_stage.add_child(ally)
	ally.position = Vector2(202, 604)
	_encounter.set_allies([{&"rig": ally, &"motion": Motion.new(ally), &"health": 100}])
	_encounter.reset()
	_advance(24)
	_check(_encounter.knight_blocking(0) and absf(lead.rig.position.y - posts[0].y) < 5
		and rear.rig.position.y > posts[1].y + 20,
		"With two firing angles, one knight covers the host while the other intercepts P2")
	_encounter.set_allies([])
	ally.free()
	_encounter.reset()
	_advance(2)
	_encounter.block_bullet(0, 500)
	_advance(10)
	_check(lead.shield_hp == 0 and not lead.rig.has_shield() and lead.rig.position.x < posts[0].x
		and rear.shield_hp == 500, "A disarmed escort closes for melee without regrowing its shield")
	_player.equip_hand(&"near", weapon)


func _check_spikes() -> void:
	var trap := Spike.new()
	_stage.add_child(trap)
	var zone := Rect2(430, 480, 138, 62)
	trap.configure(zone, 0)
	trap.advance(1.9)
	_check(trap.position == zone.get_center() and not trap.active() and trap.cycle == 0,
		"The warning precedes damage at the exact floor location")
	trap.advance(0.18)
	_check(trap.active() and trap.cycle == 1, "One thrust starts one damage window")
	trap.advance(0.32)
	_check(trap.active() and trap.cycle == 1, "Repeated contact during extension keeps the same cycle")
	trap.advance(0.45)
	_check(not trap.active() and trap.cycle == 1, "The retracted plate is harmless")
	trap.advance(2.0 * Spike.PERIOD)
	_check(not trap.active() and trap.cycle == 3, "A long frame preserves the cycle counter")
	trap.configure(zone, 0.72)
	_check(trap.active() and trap.cycle == 1, "Reconfiguring at an offset resets the damage window")
	trap.free()


func _advance(frames: int) -> void:
	for frame in frames:
		_encounter.tick(STEP)


func _check(ok: bool, detail: String) -> void:
	if not ok:
		_failures += 1
	print("PASS " if ok else "FAIL ", detail)
