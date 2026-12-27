extends SceneTree
## Swap the portal wave and fixed sentries on one translated stage.

const Spike := preload("res://game/spike_trap.gd")
const Encounter := preload("res://game/crypt_encounter.gd")
const Guard := preload("res://actors/ember_guard/EmberGuard.tscn")
const Motion := preload("res://actors/ember_guard/guard_motion.gd")
const FLOOR := Rect2(60, 431, 2240, 186)
const PIT := Rect2(376, 475, 116, 78)
const STEP := 1.0 / 60.0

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
		and _encounter.snapshot()[1].outfit == &"imp" and _encounter.snapshot()[2].outfit == &"brute",
		"Prepared, partly equipped and cold slots activate in order with the correct skins")
	_check(_encounter.live_positions().values() == Array(sentries) and _encounter.living_count() == 3
		and _encounter.progress().spawned == 3 and not _encounter.cleared(),
		"Each sentry starts at its room-local location, including those beyond the first viewport")
	_check(not _encounter.progress().portal_room and not portal.visible and _bursts == 0,
		"Fixed rooms have no portal or burst effect")
	var imp := _encounter._enemies[1].rig
	var imp_paint := _outfit(imp)
	_advance(100)
	var positions := _encounter.live_positions()
	_check(positions.size() == 3 and positions[0].x < PIT.position.x
		and positions[1] == sentries[1] and positions[2] == sentries[2],
		"The near sentry walks around the pit while distant sentries wait")
	_player.position = Vector2(850, 516)
	_advance(18)
	_check(_encounter.live_positions()[1].x < sentries[1].x,
		"Advancing along the hall wakes the next group")
	_check(_encounter.spell_hit(2, {&"damage": 5, &"reaction": &"hit_reaction"}, Vector2.RIGHT),
		"A long-range attack reaches an enemy not yet in pursuit")
	_advance(60)
	_check(_encounter.live_positions()[2].x < sentries[2].x, "A wounded sentry joins the chase")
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
	_check(_encounter.cleared() and _encounter.progress().killed == 1 and not _encounter.snapshot()[0].visible
		and _encounter.footprints().is_empty(), "Knockback over the brink immediately removes the victim and its collider")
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
	_check_warriors()
	_check_summoner()
	_encounter.start_room(FLOOR, sentries, [PIT])
	_check(_encounter._enemies[1].rig == imp and _outfit(imp) == imp_paint
		and imp.held_item(&"near") == &"falchion" and imp.held_item(&"far").is_empty()
		and not imp.ritual_origin().is_finite(),
		"Reusing the summoner slot clears the staff and restores the imp's outfit and weapons")
	_encounter.set_active(false, 100)
	_check(not portal.visible and _encounter.live_positions().is_empty() and not _encounter.trap_hit(-1, 1),
		"Leaving the hall deactivates enemies and hazards")
	_stage.free()
	print("Room enemy failures: %d" % _failures)
	quit(1 if _failures else 0)


func _check_warriors() -> void:
	var posts := PackedVector2Array([Vector2(536, 500), Vector2(765, 492), Vector2(980, 520), Vector2(1250, 493)])
	_encounter.start_room(FLOOR, posts, [])
	var names := ["gladiator", "broken-horn", "butcher", "smith"]
	for i in names.size():
		var actor := _encounter._enemies[i].rig
		var key: String = "res://actors/demon/art/warriors/" + names[i]
		_check(actor.get_part(&"head").texture.resource_path == key + "-head.png"
			and actor.held_item(&"near") == &"falchion" and actor.held_item(&"far").is_empty()
			and actor.weapon_segment(&"near").size() == 2 and actor.weapon_segment(&"far").is_empty(),
			"Patrol slot %d carries the existing one-handed falchion" % i)
		for view in [2, 1]:
			actor.set_polish_variant(view)
			var suffix := "-profile.png" if view == 2 else ".png"
			_check(actor.get_part(&"torso").texture.resource_path == key + "-torso" + suffix
				and actor.get_part(&"belt").texture.resource_path == key + "-waist" + suffix
				and actor.get_part(&"near_pauldron").visible == (names[i] == "gladiator")
				and not actor.get_part(&"far_pauldron").visible,
				"The %s keeps its own gear in view %d" % [names[i], view])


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
	var fire := _encounter._fire
	_check(tip.y < far_palm.y and tip.is_equal_approx(rig.ritual_origin())
		and fire.is_visible_in_tree() and fire.to_global(fire._source).is_equal_approx(tip),
		"The ritual spark starts at the painted staff head on the translated stage")


func _check_summoner() -> void:
	const KILL := {&"damage": 1000, &"reaction": &"hit_reaction"}
	_player.position = Vector2(180, 518)
	_encounter.update_player_health(10000)
	_encounter.start_room(FLOOR, PackedVector2Array([Vector2(1850, 503), Vector2(615, 516)]), [PIT], true)
	var mage := _encounter._enemies[1]
	var origin := mage.rig.position
	_check(_staff_gripped(mage.rig) and mage.rig.held_profile(&"far") == &"none"
		and mage.rig.weapon_segment(&"far").is_empty() and &"ritual_staff" not in _player.held_item_ids(),
		"The staff starts equipped without a melee hitbox or a player inventory entry")
	mage.rig.set_polish_variant(2)
	_check_summoner_art(mage.rig, true)
	mage.rig.set_polish_variant(1)
	_advance_ritual(mage.rig, 73)
	_check_ritual_hands(mage, origin)
	var left_tip := mage.rig.ritual_origin() - mage.rig.global_position
	for cap: StringName in [&"near_pauldron", &"far_pauldron"]:
		var relative := mage.rig.get_part(cap).rotation - mage.rig.get_part(&"torso").rotation
		_check(cos(relative) > 0.8, "The ritual keeps both metal shoulder caps upright")
	var seal := _encounter._circle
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
	_check(kept_staff and not seal.visible and not _encounter._fire.is_visible_in_tree()
		and _encounter.progress().spawned == 2, "A stagger cancels the ritual and spark while preserving the grip")
	_player.position = origin + Vector2(375, 0)
	_encounter.reset()
	_advance_ritual(mage.rig, 73)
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
		and _encounter._enemies[2].rig.held_item(&"near") == &"falchion",
		"Crossing release on a long tick spawns one ordinary armed fiend at the seal")
	for i in 90:
		_encounter.tick(0.25)
	var cap := 2 + Encounter.SUMMON_LIMIT
	_check(_encounter.living_count() == cap and _encounter.progress().total == cap,
		"Repeated casts respect the live reinforcement budget")
	_encounter.spell_hit(2, KILL, Vector2.LEFT)
	_advance(160)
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
	_advance(73)
	_check(seal.visible and _encounter.snapshot().size() == 2, "Restart discards old reinforcements")
	_encounter.spell_hit(1, KILL, Vector2.RIGHT)
	_advance(140)
	_check(not seal.visible and _encounter.progress().total == 2 and _encounter.living_count() == 1,
		"Killing the mage during the ritual stops pending and future casts")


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
