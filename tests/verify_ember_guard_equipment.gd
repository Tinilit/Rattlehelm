extends SceneTree

const YARD := preload("res://game/Main.tscn")
const GUARD := preload("res://actors/ember_guard/EmberGuard.tscn")
const MOTION := preload("res://actors/ember_guard/guard_motion.gd")
const ATTACKS := preload("res://actors/ember_guard/guard_attack_poses.gd")
const DAMAGE := preload("res://actors/ember_guard/guard_damage_profile.gd")
const LEG_EQUIPMENT := preload("res://actors/ember_guard/guard_leg_equipment.gd")
const STEP := 1.0 / 120.0
const FRAME := 1.0 / 60.0
const SIDES := [&"near", &"far"]
const CUTS := [&"horizontal", &"reverse", &"overhead", &"thrust"]
const KITS := [&"ember_guard", &"forest_scout", &"crimson_mercenary", &"iron_wanderer", &"desert_raider",
	&"leather", &"chainmail", &"plate", &"diagnostic"]
const LOWER_MODULES := [&"pelvis", &"hem_rear", &"near_thigh", &"far_thigh", &"near_lower_leg", &"far_lower_leg"]

var _passed := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_check_kit_registration()
	_check_kits()
	_check_hem_motion()
	_check_review_layers()
	await _check_live_yard()
	print("Ember Guard equipment checks: %d passed, %d failed." % [_passed, _failed])
	quit(1 if _failed else 0)


func _check_kit_registration() -> void:
	var scout := LEG_EQUIPMENT.resolve(&"forest_scout")
	_expect(scout.size() == 8 and scout.has_all(LOWER_MODULES),
		"Lower-body kits include both hems and two dedicated profile variations")
	var incomplete := scout.duplicate()
	incomplete.erase(&"pelvis")
	incomplete.erase(&"hem_rear")
	incomplete.erase(&"profile_pelvis")
	_expect(LEG_EQUIPMENT.registration_issues(incomplete) == PackedStringArray([
		"missing pelvis", "missing hem_rear", "missing profile_pelvis"]),
		"Registration rejects kits without both hems and the profile front hem")
	var misregistered := scout.duplicate()
	misregistered[&"pelvis"] = scout[&"profile_pelvis"]
	_expect(LEG_EQUIPMENT.registration_issues(misregistered) == PackedStringArray(["wrong dimensions for pelvis"]),
		"Registration rejects a waist texture from the wrong view")
	for armor: StringName in [&"leather", &"chainmail", &"plate"]:
		var matching_kit := LEG_EQUIPMENT.for_armor(armor)
		_expect(matching_kit == armor and LEG_EQUIPMENT.resolve(matching_kit).has_all(LOWER_MODULES),
			"%s armor resolves to its complete registered legwear" % armor)
	_expect(LEG_EQUIPMENT.for_armor(&"") == &"ember_guard"
		and LEG_EQUIPMENT.for_armor(&"ember_guard") == &"ember_guard"
		and LEG_EQUIPMENT.for_armor(&"unknown_armor").is_empty(),
		"Default armor restores original legwear and unknown armor has no match")


func _check_kits() -> void:
	var guard := GUARD.instantiate() as EmberGuard
	root.add_child(guard)
	var motion := MOTION.new(guard)
	var base_sizes: Dictionary[StringName, Vector2] = {}
	var seen: Dictionary[StringName, Array] = {}
	var reference := _span_trace(guard)
	var belt := guard.get_part(&"belt")
	var belt_texture := belt.texture
	for id: StringName in LOWER_MODULES:
		var original: Texture2D = LEG_EQUIPMENT.ORIGINAL[id]
		base_sizes[id] = original.get_size()
		seen[id] = [original]
	_expect(guard.leg_set_ids() == KITS and guard.leg_set_info(&"diagnostic").get(&"diagnostic", false)
		and not guard.equip_leg_set(&"unknown_kit"),
		"The original legwear, armor matches and diagnostic kit use the rig catalog")
	for kit: StringName in KITS:
		var problems: Array[String] = []
		var textures := LEG_EQUIPMENT.resolve(kit)
		var prior := guard.diagnostics()
		if not guard.equip_leg_set(kit) or guard.diagnostics().joints != prior.joints \
				or guard.diagnostics().contacts != prior.contacts:
			problems.append("equipping moved the live joints or contacts")
		if belt.texture != belt_texture or belt.get_index() <= guard.get_part(&"pelvis").get_index():
			problems.append("equipping changed the separate belt or moved it behind waist clothing")
		for id: StringName in LOWER_MODULES:
			var texture: Texture2D = textures.get(id)
			if texture == null or texture.get_size() != base_sizes[id] or (kit != KITS[0] and texture in seen[id]):
				problems.append("texture registration or identity: %s" % id)
			seen[id].append(texture)
			var painted := guard.get_painted_part(id)
			if painted.get(&"texture") != texture or not painted.visible:
				problems.append("live paint did not swap: %s" % id)
		if not _hem_covers_hips(guard):
			problems.append("the front hem exposes a hip attachment")
		var stage_texture := guard.get_part(&"pelvis").texture
		guard.set_polish_variant(2)
		if guard.get_part(&"pelvis").texture != textures[&"profile_pelvis"] \
				or guard.get_part(&"pelvis").texture == stage_texture \
				or guard.get_part(&"hem_rear").texture != textures[&"hem_rear"] \
				or not _hem_covers_hips(guard):
			problems.append("kit did not provide registered profile waist clothing")
		guard.set_polish_variant(1)
		motion.reset()
		_check_pose(guard, reference, problems, "idle")
		for running: bool in [false, true]:
			for index in range(90):
				motion.advance_in_place(STEP, running)
				_check_pose(guard, reference, problems, "run" if running else "walk")
		for side: StringName in SIDES:
			guard.equip_hand(side, &"falchion")
			for attack: StringName in CUTS:
				motion.reset()
				if not motion.request_attack(attack, side):
					problems.append("missing %s %s" % [side, attack])
				for index in range(28):
					motion.advance(2.0 * STEP, 0.0, false)
					_check_pose(guard, reference, problems, str(attack))
		for reaction: StringName in [&"hit_reaction", &"ground_knockback", &"knockdown", &"death"]:
			motion.reset()
			var fatal := reaction == &"death"
			var profile := DAMAGE.preset(&"knockdown" if fatal else reaction)
			motion.receive_hit(profile, Vector2.RIGHT, fatal)
			var visited: Array[StringName] = []
			for index in range(101):
				motion.advance(3.0 * STEP, 0.0, false)
				var state: StringName = motion.snapshot().state
				if state not in visited:
					visited.append(state)
				_check_pose(guard, reference, problems, str(state))
			if reaction == &"knockdown" and (&"get_up" not in visited or &"idle" not in visited):
				problems.append("missing get-up cycle")
			if fatal and &"dead" not in visited:
				problems.append("missing dead pose")
		_expect(problems.is_empty(), "%s stays seated over gait, attacks, knockdown, get-up and death" % kit,
			problems.slice(0, 5))
	var equipped_texture := guard.get_part(&"pelvis").texture
	_expect(not guard.equip_leg_set(&"unknown_kit") and guard.equipped_leg_set() == &"diagnostic" \
		and guard.get_part(&"pelvis").texture == equipped_texture,
		"A rejected equip leaves the full current kit in place")
	guard.free()


func _hem_covers_hips(guard: EmberGuard) -> bool:
	var hem := guard.get_part(&"pelvis")
	var paint := hem.texture.get_image()
	var bounds := Rect2i(Vector2i.ZERO, paint.get_size())
	var joints: Dictionary = guard.diagnostics().joints
	for side: StringName in SIDES:
		var hip: Vector2 = joints[_part(side, "thigh")]
		var origin := Vector2i(hem.to_local(guard.to_global(hip)) - hem.offset)
		for offset: Vector2i in [Vector2i.ZERO, Vector2i(12, 0), Vector2i(-12, 0), Vector2i(0, 12)]:
			var pixel := origin + offset
			if not bounds.has_point(pixel) or paint.get_pixelv(pixel).a < 0.9:
				return false
	return true


func _check_hem_motion() -> void:
	var guard := GUARD.instantiate() as EmberGuard
	root.add_child(guard)
	var motion := MOTION.new(guard, &"relaxed")
	var front := guard.get_part(&"pelvis").material as ShaderMaterial
	var rear := guard.get_part(&"hem_rear").material as ShaderMaterial
	var separate := false
	var raised := false
	for index in range(132):
		motion.advance_in_place(STEP, true)
		var near: Vector2 = front.get_shader_parameter(&"near_bend")
		var far: Vector2 = front.get_shader_parameter(&"far_bend")
		var behind: Vector2 = rear.get_shader_parameter(&"near_bend")
		separate = separate or absf(near.y - far.y) > 0.5
		raised = raised or (near.y < -0.7 and behind.y > near.y and behind.y < 0.0)
	_expect(separate and raised, "Each front panel yields to its own raised thigh and the rear moves less")
	var leather: Vector2 = front.get_shader_parameter(&"far_bend")
	guard.equip_leg_set(&"plate")
	var plate: Vector2 = front.get_shader_parameter(&"far_bend")
	_expect(leather.length() > 0.01 and plate.length() < leather.length(),
		"Equipping plate immediately dampens movement at the current pose")
	for index in range(84):
		motion.advance_2d(STEP, Vector2.ZERO, false, null)
	var settled: Vector2 = front.get_shader_parameter(&"near_bend")
	_expect(settled.is_zero_approx(), "The relaxed front hem settles after the gait stops")
	guard.free()


func _check_pose(guard: EmberGuard, reference: PackedFloat32Array, problems: Array[String], phase: String) -> void:
	var spans := _span_trace(guard)
	for index in range(spans.size()):
		if absf(spans[index] - reference[index]) > 0.04 or not is_finite(spans[index]):
			problems.append("joint length at %s" % phase)
			break
	for side: StringName in SIDES:
		var leg := guard.get_lower_leg(side)
		if leg == null or leg.polygon.size() < 4 or leg.texture == null:
			problems.append("unpainted integrated leg at %s" % phase)


func _span_trace(guard: EmberGuard) -> PackedFloat32Array:
	var joints: Dictionary = guard.diagnostics().joints
	var spans := PackedFloat32Array()
	for side: StringName in SIDES:
		var thigh: Vector2 = joints[_part(side, "thigh")]
		var shin: Vector2 = joints[_part(side, "shin")]
		var foot: Vector2 = joints[_part(side, "foot")]
		var shoulder: Vector2 = joints[_part(side, "upper_arm")]
		var elbow: Vector2 = joints[_part(side, "forearm")]
		var wrist: Vector2 = joints[_part(side, "hand")]
		for distance: float in [thigh.distance_to(shin), shin.distance_to(foot),
				shoulder.distance_to(elbow), elbow.distance_to(wrist)]:
			spans.append(distance)
	return spans


func _check_review_layers() -> void:
	var guard := GUARD.instantiate() as EmberGuard
	root.add_child(guard)
	guard.equip_hand(&"near", &"falchion")
	guard.equip_hand(&"far", &"falchion")
	for direction in [-1, 1]:
		guard.set_facing(direction)
		for side: StringName in SIDES:
			var profile := ATTACKS.profile(&"overhead", side, &"sword")
			var base := guard.motion_base_pose()
			var windup := ATTACKS.time_at_phase(&"overhead", 0.32, profile.duration)
			guard.apply_motion_pose(ATTACKS.sample(&"overhead", side, windup, base, &"sword"))
			var prepared := _grip_order(guard, side, side == &"near")
			var cut := ATTACKS.time_at_phase(&"overhead", 0.415, profile.duration)
			guard.apply_motion_pose(ATTACKS.sample(&"overhead", side, cut, base, &"sword"))
			var fore := _grip_order(guard, side, true)
			_expect(prepared and fore, "Facing %d %s Overhead keeps the complete grip in its intended depth" % [direction, side])
	guard.free()


func _grip_order(guard: EmberGuard, side: StringName, foreground: bool) -> bool:
	var head := guard.get_part(&"head").get_index()
	var hand := guard.get_part(_part(side, "hand")).get_index()
	var item := guard.get_part(_part(side, "item")).get_index()
	var thumb := guard.get_part(_part(side, "thumb")).get_index()
	var fingers := guard.get_part(_part(side, "fingers")).get_index()
	var wrist := guard.get_part(_part(side, "forearm")).get_index()
	var thumb_ok := (hand < thumb and thumb < item) if side == &"near" else fingers < thumb
	var complete := [hand, item, thumb, fingers, wrist]
	for layer: int in complete:
		if (layer > head) != foreground:
			return false
	return hand < item and item < fingers and thumb_ok


func _check_live_yard() -> void:
	var yard := YARD.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	await process_frame
	var guard := yard.guard as EmberGuard
	var stand = yard.equipment_stand
	var motion = yard.motion
	var start := guard.position
	_press_key(KEY_I)
	var distant: bool = not stand.is_open()
	_travel(yard, Vector2(-1.0, -0.18), 56, true)
	var arrived := guard.position.x < start.x - 115.0 and guard.position.y < start.y - 10.0
	_press_key(KEY_I)
	_expect(distant and arrived and stand.is_open(), "The true yard route reaches the stand and I opens it only in range")
	var selected: bool = stand.select_item(&"near", &"dagger") and stand.select_item(&"far", &"falchion") \
		and stand.select_item(&"legs", &"iron_wanderer")
	var equipped: Dictionary = yard.snapshot()
	_expect(selected and equipped.loadout == &"custom" and equipped.leg_set == &"iron_wanderer"
		and guard.held_item(&"near") == &"dagger" and guard.held_item(&"far") == &"falchion",
		"The equipment menu installs different live weapons and boots in their independent slots")
	_press_key(KEY_ESCAPE)
	_expect(not stand.is_open(), "Closing the equipment menu returns to the same yard state")
	yard.reset_training()
	yard.set_training_target(&"opponent")
	yard.opponent.position = guard.position + Vector2(70.0, 60.0)
	var off_lane_health: int = yard.snapshot().opponent_health
	_press_key(KEY_U)
	_travel(yard, Vector2.ZERO, 53)
	_expect(yard.snapshot().opponent_health == off_lane_health, "A cut cannot hit a guard in a different floor lane")

	yard.reset_training()
	yard.opponent.position = guard.position + Vector2(71.0, 0.0)
	var contacts: Array[Array] = []
	var live_segments := {"same_socket": true}
	yard.strike_contact.connect(func(side: StringName, serial: int, _point: Vector2) -> void:
		contacts.append([side, serial]))
	motion.strike_sampled.connect(func(side: StringName, _serial: int, _previous: PackedVector2Array,
			current: PackedVector2Array) -> void:
		var actual := guard.weapon_segment(side)
		live_segments.same_socket = live_segments.same_socket and actual.size() == 2 \
			and current[0].distance_to(actual[0]) < 0.01 and current[1].distance_to(actual[1]) < 0.01)
	_press_key(KEY_K)
	var off: Dictionary = yard.snapshot()
	_travel(yard, Vector2.ZERO, 58)
	_expect(off.attack_side == &"far" and off.attack_item == &"falchion" and contacts.size() == 1
		and contacts[0][0] == &"far" and yard.snapshot().opponent_health < 100 and live_segments.same_socket,
		"K delivers one real hit from the off-hand weapon and its own socket", [contacts, yard.snapshot().opponent_health])

	yard.reset_training()
	yard.opponent.position = guard.position + Vector2(182.0, 0.0)
	var chain: Array[Array] = []
	var record_attack := func(attack: StringName, side: StringName, _serial: int) -> void:
		chain.append([attack, side, motion.snapshot().attack_item])
	motion.attack_started.connect(record_attack)
	_press_key(KEY_J)
	_press_key(KEY_J)
	for index in range(90):
		_travel(yard, Vector2.ZERO, 1)
		if chain.size() == 2:
			_press_key(KEY_J)
	motion.attack_started.disconnect(record_attack)
	_expect(chain == [[&"horizontal", &"near", &"dagger"], [&"reverse", &"far", &"falchion"],
		[&"overhead", &"near", &"dagger"]], "J chains all three attacks across the two equipped weapon profiles", chain)

	yard.reset_training()
	_travel(yard, Vector2(-1.0, -0.18), 56, true)
	_press_key(KEY_U)
	_press_key(KEY_I)
	var refused: bool = not stand.is_open()
	_travel(yard, Vector2.ZERO, 56)
	_press_key(KEY_I)
	var changed: bool = stand.is_open() and stand.select_item(&"near", &"") and stand.select_item(&"legs", &"diagnostic")
	stand.close()
	yard.reset_training()
	_press_key(KEY_U)
	var empty: Dictionary = yard.snapshot()
	_press_key(KEY_J)
	var single: Dictionary = yard.snapshot()
	_expect(refused and changed and empty.state == &"idle" and single.attack_side == &"far"
		and guard.weapon_segment(&"near").is_empty(), "A live swing blocks re-equipping and an empty main hand produces no blade")
	_expect(yard.y_sort_enabled and not guard.y_sort_enabled and not yard.opponent.y_sort_enabled,
		"Floor origin sorting keeps each actor's internal paint stack together")
	yard.free()


func _travel(yard: Node, input: Vector2, times: int, running := false) -> void:
	for index in times:
		yard.tick(FRAME, input, running)


func _press_key(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = true
	root.push_input(event)
	event = event.duplicate() as InputEventKey
	event.pressed = false
	root.push_input(event)


func _part(side: StringName, role: String) -> StringName:
	return StringName("%s_%s" % [side, role])


func _expect(ok: bool, description: String, detail: Variant = null) -> void:
	if ok:
		_passed += 1
		print("PASS ", description)
	else:
		_failed += 1
		push_error("FAIL %s %s" % [description, "" if detail == null else str(detail)])
