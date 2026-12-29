extends SceneTree

const LowerLeg := preload("res://actors/ember_guard/guard_lower_leg.gd")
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
const KITS := [
	&"ember_guard", &"leather", &"chainmail", &"plate",
	&"forge", &"grove", &"frostfang", &"bone",
	&"hauberk", &"scale", &"blacksteel",
]
const LOWER_MODULES := [&"pelvis", &"near_thigh", &"far_thigh", &"near_lower_leg", &"far_lower_leg"]

var _passed := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_check_kit_registration()
	_check_kits()
	_check_waist_motion()
	_check_review_layers()
	await _check_live_yard()
	print("Ember Guard equipment checks: %d passed, %d failed." % [_passed, _failed])
	quit(1 if _failed else 0)


func _check_kit_registration() -> void:
	var leather := LEG_EQUIPMENT.resolve(&"leather")
	_expect(leather.size() == 7 and leather.has_all(LOWER_MODULES),
		"Legwear registers independent trousers and boots in both views")
	var incomplete := leather.duplicate()
	incomplete.erase(&"pelvis")
	incomplete.erase(&"profile_pelvis")
	_expect(LEG_EQUIPMENT.registration_issues(incomplete) == PackedStringArray([
		"missing pelvis", "missing profile_pelvis"]), "Both pelvis clothing views are required")
	var misregistered := leather.duplicate()
	misregistered[&"pelvis"] = leather[&"profile_pelvis"]
	_expect(LEG_EQUIPMENT.registration_issues(misregistered) == PackedStringArray(["wrong dimensions for pelvis"]),
		"Registration rejects pants fitted to the other view")


# All kits reuse one mesh per view. Measure each boot independently, then
# take the union to check the smallest safe shared spans without runtime readback.
func _check_boot_grid(leg: LowerLeg, label: String, shared: Dictionary) -> void:
	var image := leg.texture.get_image()
	if image == null or (image.is_compressed() and image.decompress() != OK):
		_expect(false, "%s texture is readable" % label)
		return
	var bands: Array = shared.get_or_add(leg.texture.get_size(), [])
	var covered := true
	var grid = leg._grid
	var width := image.get_width()
	for row in grid.rows.size() - 1:
		var top: float = grid.rows[row]
		var bottom: float = grid.rows[row + 1]
		var first: int = 2 * (grid.columns.size() - 1)
		var end := 0
		for y in range(maxi(0, floori(top) - 1), mini(image.get_height(), ceili(bottom) + 2)):
			var span := image.get_region(Rect2i(0, y, width, 1)).get_used_rect()
			if not span.has_area():
				continue
			var weight := clampf(inverse_lerp(top, bottom, y), 0.0, 1.0)
			for col in grid.columns.size() - 1:
				var left: float = grid.columns[col]
				var right: float = grid.columns[col + 1]
				if span.position.x > right + 1 or span.end.x < left:
					continue
				var diagonal := lerpf(left, right, weight)
				first = mini(first, 2 * col + int(span.position.x > diagonal + 1))
				end = maxi(end, 2 * col + 1 + int(span.end.x >= diagonal))
		covered = covered and first < end
		if row == bands.size():
			bands.append([first, end])
		else:
			bands[row][0] = mini(bands[row][0], first)
			bands[row][1] = maxi(bands[row][1], end)
	_expect(covered, "%s paints every row from knee to sole" % label)


func _check_kits() -> void:
	var guard := GUARD.instantiate() as EmberGuard
	root.add_child(guard)
	var motion := MOTION.new(guard)
	var base_sizes: Dictionary[StringName, Vector2] = {}
	var seen: Dictionary[StringName, Array] = {}
	var shared_rows := {}
	var reference := _span_trace(guard)
	var belt := guard.get_part(&"belt")
	var belt_texture := belt.texture
	for id: StringName in LOWER_MODULES:
		var original: Texture2D = LEG_EQUIPMENT.ORIGINAL[id]
		base_sizes[id] = original.get_size()
		seen[id] = [original]
	_expect(guard.leg_set_ids() == KITS and guard.leg_set_info(&"unknown_kit").is_empty()
		and not guard.equip_leg_set(&"unknown_kit"),
		"The rig catalog exposes all registered legwear sets")
	for kit: StringName in KITS:
		var problems: Array[String] = []
		var textures := LEG_EQUIPMENT.resolve(kit)
		var info := guard.leg_set_info(kit)
		if info.get(&"icon") != textures.get(&"near_lower_leg") or info.get(&"label", "").is_empty():
			problems.append("missing legwear label or incorrect boot icon")
		var prior := guard.diagnostics()
		if not guard.equip_leg_set(kit) or guard.diagnostics().joints != prior.joints \
				or guard.diagnostics().contacts != prior.contacts:
			problems.append("equipping moved the live joints or contacts")
		if belt.texture != belt_texture or belt.get_index() <= guard.get_part(&"pelvis").get_index():
			problems.append("equipping changed the upper armor waist module or moved it behind the pants")
		for id: StringName in LOWER_MODULES:
			var texture: Texture2D = textures.get(id)
			if texture == null or texture.get_size() != base_sizes[id] or (kit != KITS[0] and texture in seen[id]):
				problems.append("texture registration or identity: %s" % id)
			seen[id].append(texture)
			var painted := guard.get_painted_part(id)
			if painted.get(&"texture") != texture or not painted.visible:
				problems.append("live paint did not swap: %s" % id)
		for side: StringName in SIDES:
			_check_boot_grid(guard.get_lower_leg(side), "%s %s" % [kit, side], shared_rows)
		var stage_texture := guard.get_part(&"pelvis").texture
		guard.set_polish_variant(2)
		_check_boot_grid(guard.get_lower_leg(&"near"), "%s profile" % kit, shared_rows)
		if guard.get_part(&"pelvis").texture != textures[&"profile_pelvis"] \
				or guard.get_part(&"pelvis").texture == stage_texture:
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
	_expect(shared_rows == LowerLeg.PAINTED_ROWS,
		"All boot meshes cover exactly the shared painted spans plus one filtering pixel", shared_rows)
	var equipped_texture := guard.get_part(&"pelvis").texture
	_expect(not guard.equip_leg_set(&"unknown_kit") and guard.equipped_leg_set() == KITS.back() \
		and guard.get_part(&"pelvis").texture == equipped_texture,
		"A rejected equip leaves the full current kit in place")
	guard.free()


func _check_waist_motion() -> void:
	var guard := GUARD.instantiate() as EmberGuard
	root.add_child(guard)
	var motion := MOTION.new(guard, &"relaxed")
	var pelvis := guard.get_part(&"pelvis")
	var belt := guard.get_part(&"belt")
	var mount := pelvis.global_transform.affine_inverse() * belt.global_transform
	var art := belt.texture.get_image()
	var bounds := Rect2i(Vector2i.ZERO, art.get_size())
	var fixed_mount := true
	var covered := true
	for index in range(132):
		motion.advance_in_place(STEP, true)
		fixed_mount = fixed_mount and (pelvis.global_transform.affine_inverse() * belt.global_transform).is_equal_approx(mount)
		var joints: Dictionary = guard.diagnostics().joints
		for thigh: StringName in [&"near_thigh", &"far_thigh"]:
			var pixel := Vector2i(belt.to_local(guard.to_global(joints[thigh])) - belt.offset)
			covered = covered and bounds.has_point(pixel) and art.get_pixelv(pixel).a > 0.9
	_expect(fixed_mount and covered and belt.material == null,
		"The single rigid belt module stays on the pelvis and covers both hip attachments during running")
	var pants := pelvis.texture
	guard.set_equipment_visible(&"belt", false)
	guard.apply_motion_pose(guard.motion_base_pose())
	_expect(not belt.visible and pelvis.visible and pelvis.texture == pants,
		"The full belt and lower armor can be hidden while the complete pants remain fitted")
	guard.free()


func _check_pose(guard: EmberGuard, reference: PackedFloat32Array, problems: Array[String], phase: String) -> void:
	var spans := _span_trace(guard)
	for index in range(spans.size()):
		if absf(spans[index] - reference[index]) > 0.04 or not is_finite(spans[index]):
			problems.append("joint length at %s" % phase)
			break
	for side: StringName in SIDES:
		var leg := guard.get_lower_leg(side)
		if leg == null or leg.polygon.size() < 4 or leg.texture == null \
				or leg.mesh == null or leg.mesh.get_surface_count() != 1 \
				or leg.normalized_uv.size() != leg.polygon.size() or leg.indices.size() != leg.polygons.size() * 3:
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
		and stand.select_item(&"legs", &"blacksteel")
	var equipped: Dictionary = yard.snapshot()
	_expect(selected and equipped.loadout == &"custom" and equipped.leg_set == &"blacksteel"
		and guard.held_item(&"near") == &"dagger" and guard.held_item(&"far") == &"falchion",
		"The equipment menu installs different live weapons and boots in their independent slots")
	_press_key(KEY_ESCAPE)
	_expect(not stand.is_open(), "Closing the equipment menu returns to the same yard state")
	yard.reset_training()
	yard.set_training_target(&"opponent")
	yard.opponent.position = guard.position + Vector2(70.0, 60.0)
	var off_lane_health: int = yard.snapshot().opponent_health
	_press_attack(JOY_BUTTON_RIGHT_STICK)
	_travel(yard, Vector2.ZERO, 53)
	_expect(yard.snapshot().opponent_health == off_lane_health, "A cut cannot hit a guard in a different floor lane")

	for facing in [-1, 1]:
		for depth in [-43, 43]:
			yard.reset_training()
			motion.reset(facing)
			yard.opponent.position = guard.position + Vector2(71 * facing, depth)
			_press_attack(JOY_BUTTON_RIGHT_STICK)
			_travel(yard, Vector2.ZERO, 53)
			_expect(yard.snapshot().opponent_health < 100 and yard.snapshot().impact_count == 1,
				"A nearby cut strikes once at depth %d facing %d" % [depth, facing])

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
	_press_attack(JOY_BUTTON_X)
	var off: Dictionary = yard.snapshot()
	_travel(yard, Vector2.ZERO, 58)
	_expect(off.attack_side == &"far" and off.attack_item == &"falchion" and contacts.size() == 1
		and contacts[0][0] == &"far" and yard.snapshot().opponent_health < 100 and live_segments.same_socket,
		"The off-hand control delivers one real hit from the off-hand weapon and its own socket", [contacts, yard.snapshot().opponent_health])

	yard.reset_training()
	yard.opponent.position = guard.position + Vector2(182.0, 0.0)
	# This check specifically exercises all three blade profiles.
	motion.combo_kick_chance = 0.0
	var chain: Array[Array] = []
	var record_attack := func(attack: StringName, side: StringName, _serial: int) -> void:
		chain.append([attack, side, motion.snapshot().attack_item])
	motion.attack_started.connect(record_attack)
	_press_attack(JOY_BUTTON_A)
	_press_attack(JOY_BUTTON_A)
	for index in range(90):
		_travel(yard, Vector2.ZERO, 1)
		if chain.size() == 2:
			_press_attack(JOY_BUTTON_A)
	motion.attack_started.disconnect(record_attack)
	_expect(chain == [[&"horizontal", &"near", &"dagger"], [&"reverse", &"far", &"falchion"],
		[&"overhead", &"near", &"dagger"]], "The combo control chains all three attacks across the two equipped weapon profiles", chain)

	yard.reset_training()
	_travel(yard, Vector2(-1.0, -0.18), 56, true)
	_press_attack(JOY_BUTTON_RIGHT_STICK)
	_press_key(KEY_I)
	var refused: bool = not stand.is_open()
	_travel(yard, Vector2.ZERO, 56)
	_press_key(KEY_I)
	var changed: bool = stand.is_open() and stand.select_item(&"near", &"") and stand.select_item(&"legs", &"hauberk")
	stand.close()
	yard.reset_training()
	_press_attack(JOY_BUTTON_RIGHT_STICK)
	var empty: Dictionary = yard.snapshot()
	_press_attack(JOY_BUTTON_A)
	var single: Dictionary = yard.snapshot()
	_expect(refused and changed and empty.state == &"idle" and single.attack_side == &"far"
		and guard.weapon_segment(&"near").is_empty(), "A live swing blocks re-equipping and an empty main hand produces no blade")
	_expect(yard.y_sort_enabled and not guard.y_sort_enabled and not yard.opponent.y_sort_enabled,
		"Floor origin sorting keeps each actor's internal paint stack together")
	yard.free()


func _travel(yard: Node, input: Vector2, times: int, running := false) -> void:
	for index in times:
		yard.tick(FRAME, input, running)


func _press_attack(button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = true
	root.push_input(event)
	event = event.duplicate() as InputEventJoypadButton
	event.pressed = false
	root.push_input(event)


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
