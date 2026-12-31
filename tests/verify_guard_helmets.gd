extends SceneTree

const Guard := preload("res://actors/ember_guard/EmberGuard.tscn")
const Motion := preload("res://actors/ember_guard/guard_motion.gd")
const Damage := preload("res://actors/ember_guard/guard_damage_profile.gd")
const HelmetArt := preload("res://actors/ember_guard/guard_helmet_equipment.gd")
const HelmetTextures := preload("res://actors/ember_guard/guard_helmet_textures.gd")
const HELMETS: Array[StringName] = [
	&"ember_guard_helmet", &"leather_cap", &"chainmail_coif", &"plate_helmet",
	&"forge_helmet", &"grove_helmet", &"frostfang_helmet", &"bone_helmet",
	&"hauberk_helmet", &"scale_helmet", &"blacksteel_helmet",
]
const ARMOR: Array[StringName] = [
	&"ember_guard", &"leather", &"chainmail", &"plate", &"forge", &"grove", &"frostfang", &"bone",
	&"hauberk", &"scale", &"blacksteel",
]
const EXPRESSIONS: Array[StringName] = [&"neutral", &"effort", &"pain", &"closed"]
const DELTA := 1.0 / 120.0
const EPSILON := 0.001

var _guard: EmberGuard
var _mount: Marker2D
var _front: Sprite2D
var _rear: Sprite2D
var _passed := 0
var _failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_guard = Guard.instantiate()
	root.add_child(_guard)
	_mount = _guard.get_node(^"Skeleton/Root/Body/Pelvis/Torso/Neck/Head/HelmetMount") as Marker2D
	_front = _guard.get_part(&"helmet")
	_rear = _guard.get_part(&"helmet_rear")
	_expect(_guard.helmet_ids() == HELMETS and _guard.helmet_id().is_empty()
		and not _front.visible and not _rear.visible,
		"All helmets are available and guards start with unaltered head paint")
	var matches := true
	for index in ARMOR.size():
		matches = matches and HelmetArt.for_armor(ARMOR[index]) == HELMETS[index] \
			and _guard.helmet_info(HELMETS[index]).armor_id == ARMOR[index]
	_expect(matches and HelmetArt.for_armor(&"unknown_armor").is_empty(),
		"Each body armor configuration names one fitted helmet")
	_check_appearance()
	_check_motion()
	_check_smith()
	_guard.queue_free()
	await process_frame
	print("Ember Guard helmet checks: %d passed, %d failed." % [_passed, _failed])
	quit(1 if _failed != 0 else 0)


func _check_appearance() -> void:
	var base := _guard.motion_base_pose()
	var head := _guard.get_part(&"head")
	var front_hair := _guard.get_part(&"hair_front")
	var rear_hair := _guard.get_part(&"hair_rear")
	var icons := {}
	_guard.equip_hair_color(&"auburn")
	for helmet: StringName in HELMETS:
		var info := _guard.helmet_info(helmet)
		if info.icon != null:
			icons[info.icon] = true
		var closed := helmet in [&"plate_helmet", &"forge_helmet", &"blacksteel_helmet"]
		if not closed:
			_expect(_eyes_visible(info.icon, helmet), "%s leaves both eyes visible on every face" % info.label)
		if helmet == &"scale_helmet":
			_expect(_eyes_visible(HelmetTextures.FORELOCK, helmet), "The silver forelock clears both eyes")
		var stable := true
		var fitted := true
		var ordering := true
		var hair_restored := true
		for head_id: StringName in _guard.head_ids():
			_guard.equip_head(head_id)
			for hairstyle: StringName in _guard.hairstyle_ids():
				_guard.equip_hairstyle(hairstyle)
				var original_front := front_hair.texture
				var original_rear := rear_hair.texture
				_guard.equip_helmet(helmet)
				var shows_nape := not closed and hairstyle == &"long_hair"
				var shows_lock := helmet == &"scale_helmet" and hairstyle == &"ember_guard"
				for expression: StringName in EXPRESSIONS:
					_guard.apply_motion_pose(base.merged({&"expression": expression}, true))
					stable = (stable and _follows_mount() and head.visible != closed
						and _guard.diagnostics().expression == expression)
					fitted = fitted and _shell_matches_outline(head, helmet)
					ordering = (ordering and _rear.visible != closed
						and _rear.get_index() < head.get_index() and head.get_index() < _front.get_index()
						and front_hair.visible == shows_lock and rear_hair.visible == shows_nape
						and (not shows_lock or (front_hair.texture == HelmetTextures.FORELOCK
							and front_hair.get_index() < _front.get_index())))
				_guard.equip_helmet(&"")
				hair_restored = (hair_restored and front_hair.texture == original_front
					and rear_hair.texture == original_rear and _guard.equipped_hairstyle() == hairstyle
					and head.visible and _guard.equipped_hair_color() == &"auburn")
		_expect(stable, "%s follows all three faces through all four expressions" % info.label)
		_expect(fitted, "%s uses registered paint and its matching alpha outline" % info.label)
		_expect(ordering, "%s preserves approved depth, face and compatible hair policies" % info.label)
		_expect(hair_restored, "%s removal restores all seven hairstyles and the dye selection" % info.label)
	_expect(icons.size() == HELMETS.size(), "Each helmet has unique artwork")
	_expect(not _guard.equip_helmet(&"unknown_helmet") and not _guard.equip_helmet(&"open_iron")
		and _guard.helmet_id().is_empty(), "Unknown and removed helmet choices preserve the current equipment")


func _eyes_visible(texture: Texture2D, helmet: StringName) -> bool:
	var paint := texture.get_image()
	for head_id: StringName in _guard.head_ids():
		var face := HelmetArt.HEADS.registration(head_id)
		for eye: Vector2 in [face.near_eye_px, face.far_eye_px]:
			var point := Vector2i(eye + HelmetArt.canvas_offset(helmet))
			for x in range(point.x - 5, point.x + 6):
				for y in range(point.y - 5, point.y + 6):
					if paint.get_pixel(x, y).a > 0.01:
						return false
	return true


func _check_motion() -> void:
	var motion := Motion.new(_guard)
	_guard.equip_hairstyle(&"long_hair")
	_guard.equip_hand(&"near", &"falchion")
	_guard.equip_hand(&"far", &"dagger")
	for index in HELMETS.size():
		var helmet := HELMETS[index]
		_guard.equip_helmet(helmet)
		_guard.equip_armor(ARMOR[index])
		_guard.equip_leg_set(ARMOR[index])
		var registered := true
		var visited: Dictionary[StringName, bool] = {}
		var overhead_front := true
		for facing in [-1, 1]:
			motion.reset(facing)
			registered = _advance(motion, 12, 0, false, visited) and registered
			registered = _advance(motion, 20, facing, false, visited) and registered
			registered = _advance(motion, 30, facing, true, visited) and registered
			registered = motion.request_jump(Vector2(float(facing), 0.35), true) and registered
			registered = _advance(motion, 112, 0, false, visited) and registered
			for attack: StringName in [&"overhead", &"thrust"]:
				for side: StringName in [&"near", &"far"]:
					registered = motion.request_attack(attack, side) and registered
					var above := false
					for frame in 130:
						motion.advance(DELTA, 0, false)
						registered = _follows_mount() and registered
						if motion.snapshot().active:
							var held := _guard.get_part(StringName(str(side) + "_item"))
							above = above or held.get_index() > _front.get_index()
					if attack == &"overhead":
						overhead_front = overhead_front and above
			registered = motion.receive_hit(Damage.preset(&"knockdown"), Vector2(float(facing), 0.0)) and registered
			registered = _advance(motion, 315, 0, false, visited) and registered
			registered = motion.receive_hit(Damage.preset(&"knockdown"), Vector2.LEFT, true) and registered
			registered = _advance(motion, 135, 0, false, visited) and registered
		_expect(registered and visited.has_all([&"idle", &"walk", &"run", &"jump_apex", &"jump_landing",
			&"knockdown", &"grounded", &"get_up", &"dying", &"dead"]),
			"%s tracks the head in both facings from movement and jumps through falling, recovery and death" % helmet)
		_expect(overhead_front, "%s stays behind the active edge during both hands' overhead strikes" % helmet)
	_expect(_guard.helmet_id() == HELMETS.back() and _guard.equipped_hairstyle() == &"long_hair",
		"Movement, attacks, recovery, death and reset keep cosmetic choices")


func _advance(motion: Motion, frames: int, axis: float, running: bool,
		visited: Dictionary[StringName, bool]) -> bool:
	var registered := true
	for frame in frames:
		motion.advance(DELTA, axis, running)
		visited[motion.snapshot().state] = true
		registered = _follows_mount() and registered
	return registered


func _follows_mount() -> bool:
	var helmet := _guard.helmet_id()
	var layers: Array[Sprite2D] = [_front]
	if _rear.visible:
		layers.append(_rear)
	for layer: Sprite2D in layers:
		var part := _guard.module_spec(layer.name)
		var relative := _mount.global_transform.affine_inverse() * layer.global_transform
		var scale: float = part.units_per_px
		if (layer.texture == null or layer.offset != -_guard.helmet_info(helmet).pivot_px
				or relative.origin.length() > EPSILON or absf(relative.get_rotation()) > EPSILON
				or absf(relative.get_scale().x - scale) > EPSILON
				or absf(relative.get_scale().y - scale) > EPSILON):
			return false
	return true


func _check_smith() -> void:
	_guard.set_body_type(&"smith")
	_guard.equip_hairstyle(&"ember_guard")
	var head := _guard.get_part(&"head")
	for kit in [&"grove", &"frostfang", &"bone", &"hauberk", &"scale"]:
		var helmet := HelmetArt.for_armor(kit)
		_guard.equip_armor(&"ember_guard")
		_guard.equip_helmet(helmet)
		_expect(_shell_matches_outline(head, helmet), "%s also fits Smith's shirt" % helmet)
		if kit == &"hauberk":
			# The bridge should frame the eyes and the mail should still meet the jaw.
			var paint := _front.texture.get_image()
			var brow := Vector2i(_front.to_local(head.to_global(head.offset + Vector2(262, 164))) - _front.offset)
			var chin := Vector2i(_front.to_local(head.to_global(head.offset + Vector2(307, 427))) - _front.offset)
			_expect(paint.get_pixelv(brow).a < 0.02 and paint.get_pixelv(chin).a > 0.9,
				"Hauberk leaves Smith's brow clear and covers the neck below his chin")
		_expect((_front.material != null) == (kit == &"hauberk"), "%s uses its own rear edge" % helmet)
		_guard.equip_armor(kit)
		var art := _front.texture.get_image()
		var clear := true
		var fitted := true
		for face_id in _guard.head_ids():
			_guard.equip_head(face_id)
			var face := HelmetArt.HEADS.registration(face_id)
			for direction in [-1, 1]:
				var motion := Motion.new(_guard, &"relaxed")
				motion.reset(direction)
				motion.advance(DELTA, float(direction), true)
				fitted = fitted and _front.global_transform.is_equal_approx(_rear.global_transform) \
					and _shell_matches_outline(head, helmet)
				for eye: Vector2 in [face.near_eye_px, face.far_eye_px]:
					var pixel := Vector2i(_front.to_local(head.to_global(head.offset + eye)) - _front.offset)
					for x in range(pixel.x - 4, pixel.x + 5):
						for y in range(pixel.y - 4, pixel.y + 5):
							clear = clear and art.get_pixel(x, y).a < 0.02
		_expect(clear, "%s leaves Smith's eyes clear on every face" % helmet)
		_expect(fitted, "%s fits both layers and the contact outline on Smith" % helmet)
	_guard.equip_armor(&"ember_guard")
	_guard.equip_helmet(&"blacksteel_helmet")
	_expect(_shell_matches_outline(head, &"blacksteel_helmet"), "Blacksteel also fits Smith's shirt")
	_guard.equip_armor(&"blacksteel")
	_expect(not head.visible and not _rear.visible and _front.visible
		and _shell_matches_outline(head, &"blacksteel_helmet"), "Blacksteel closes the visor on Smith")
	_guard.set_body_type(&"ember_guard")
	_expect(_follows_mount() and _shell_matches_outline(head, _guard.helmet_id()),
		"Switching back restores the original shell fit")


func _shell_matches_outline(head: Sprite2D, helmet: StringName) -> bool:
	var shell_to_head := head.global_transform.affine_inverse() * _front.global_transform
	if _guard.body_type() == &"smith":
		if shell_to_head.x.length() < 1.08 or shell_to_head.y.length() < 1.05:
			return false
	elif absf(shell_to_head.x.length() - 1.0) > EPSILON or absf(shell_to_head.y.length() - 1.0) > EPSILON:
		return false
	var raw: Array = HelmetTextures.OUTLINES[helmet]
	if raw.size() < 8:
		return false
	var fitted: Array = _guard.module_spec(&"head").contact_outline_px
	for i in raw.size():
		var shell_pixel: Vector2 = raw[i] + HelmetArt.canvas_offset(helmet) + _front.offset
		# Compare in world space so a long run does not amplify translation
		# rounding through the inverse of the much smaller head scale.
		var contact := head.to_global(head.offset + fitted[i])
		if _front.to_global(shell_pixel).distance_to(contact) >= EPSILON:
			return false
	return true


func _expect(passed: bool, label: String) -> void:
	if passed:
		_passed += 1
		print("PASS ", label)
	else:
		_failed += 1
		push_error("FAIL " + label)
