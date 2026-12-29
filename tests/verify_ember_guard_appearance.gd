extends SceneTree

const GUARD := preload("res://actors/ember_guard/EmberGuard.tscn")
const YARD := preload("res://game/Main.tscn")
const Motion := preload("res://actors/ember_guard/guard_motion.gd")
const HEAD_ART := preload("res://actors/ember_guard/guard_head_equipment.gd")
const HEADS := [&"adventurer", &"veteran", &"rogue"]
const STYLES := [&"ember_guard", &"short_crop", &"swept_back", &"messy_adventurer", &"mohawk", &"long_hair", &"bald"]
const EXPRESSIONS := [&"neutral", &"effort", &"pain", &"closed"]

var _passed := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_check_appearance()
	_check_gorget()
	await _check_live_workshop()
	await _check_crafting()
	print("Ember Guard appearance checks: %d passed, %d failed." % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _check_gorget() -> void:
	# Compare the fitted portion of the old scarf, excluding the loose knot
	# and pointed tip. The collar still uses its original canvas and pivot.
	var scarf: Image = EmberGuard.ART.PARTS[&"neck"].texture.get_image()
	var leather := EmberGuard.GORGET.get_image()
	var covered := 0
	var samples := 0
	for x in range(90, 310, 4):
		for y in range(32, 134, 4):
			if scarf.get_pixel(x, y).a > 0.9:
				samples += 1
				covered += int(leather.get_pixel(x, y).a > 0.9)
	_expect(leather.get_size() == scarf.get_size() and covered >= samples * 0.87,
		"The gorget preserves the fitted scarf coverage under the jaw (%d/%d)" % [covered, samples])
	var guard := GUARD.instantiate() as EmberGuard
	guard.show_scarf = false
	root.add_child(guard)
	var motion := Motion.new(guard)
	for kit: StringName in guard.armor_ids():
		guard.equip_armor(kit)
		var joined := true
		for face in HEADS:
			guard.equip_head(face)
			for facing in [-1, 1]:
				motion.reset(facing)
				for step in 12:
					joined = joined and _neck_joined(guard)
					motion.advance_in_place(1.0 / 24.0, true)
		_expect(joined, "%s keeps a continuous neck between head and torso at rest and running" % kit)
	guard.free()


func _neck_joined(guard: EmberGuard) -> bool:
	var neck := guard.get_part(&"neck")
	var head := guard.get_part(&"head")
	var torso := guard.get_part(&"torso")
	# Probe in game units along the moving neck's axes, in either facing.
	var frame := neck.global_transform.orthonormalized()
	var skull := head.global_transform.affine_inverse() * frame
	var chest := torso.global_transform.affine_inverse() * frame
	var collar := neck.global_transform.affine_inverse() * frame
	for x in range(-12, 13):
		for y in range(-6, 5):
			var p := Vector2(x, y)
			if not neck.is_pixel_opaque(collar * p) and not head.is_pixel_opaque(skull * p) \
					and not torso.is_pixel_opaque(chest * p):
				return false
	return neck.visible and not guard.get_part(&"scarf_tail").visible


func _check_crafting() -> void:
	var yard := YARD.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	await process_frame
	var rig := yard.guard as EmberGuard
	var sound := yard.get_node(^"CraftSound") as AudioStreamPlayer2D
	# Observe the actual prop through the inspection and release, including the pool refill.
	var previous := -1
	for cycle in 2:
		var seen := {}
		var stable := true
		for index in Motion.CRAFT.ITEM_COUNT:
			stable = yard.request_craft() and stable
			yard.tick(0.34, Vector2.ZERO, false)
			var prop := int(rig._workpiece.item)
			stable = stable and rig._workpiece.visible and prop != previous and not yard.request_craft()
			seen[prop] = true
			previous = prop
			yard.tick(1.10, Vector2.ZERO, false)
			stable = stable and rig._workpiece.visible and rig._workpiece.item == prop
			yard.tick(0.24, Vector2.ZERO, false)
			stable = stable and not rig._workpiece.visible
		_expect(stable and seen.has_all(range(10)), "Craft cycle %d shows ten distinct stable props" % (cycle + 1))
	var key := InputEventKey.new()
	key.physical_keycode = KEY_J
	for kit: StringName in [&"rifle", &"dual_smgs", &"greatsword", &"dual"]:
		yard.reset_training()
		yard.set_loadout(kit)
		var facing := -1 if kit in [&"dual_smgs", &"dual"] else 1
		yard.motion.reset(facing)
		yard.set_training_stance(&"combat")
		yard.tick(0.25, Vector2.ZERO, false)
		var items := [rig.held_item(&"near"), rig.held_item(&"far")]
		var start := rig.position
		var hand := rig.get_grip_point(&"near")
		var entry := hand.global_position
		key.pressed = true
		root.push_input(key, true)
		key.pressed = false
		root.push_input(key, true)
		_expect(yard.inventory.book.is_visible_in_tree() and paused, "J opens the recipe book")
		yard.inventory.pack.add_resource(&"sage",1)
		yard.inventory.pack.add_resource(&"yarrow",1)
		_expect(yard.inventory.book.craft(),"Make a potion")
		yard.inventory.close()
		# Closing a modal restores mouse aim. Keep it on the tested side so
		# we measure the returning palm, independent of a whole-body turn.
		yard.motion.clear_aim()
		_expect(yard.motion.snapshot().state == &"craft" and sound.playing
			and absf(sound.stream.get_length() - Motion.CRAFT.DURATION) < 0.03
			and not yard.request_attack() and not yard.request_jump() and not yard.request_spell()
			and not yard.request_craft() and yard.set_loadout(kit) and yard.motion.combat_state() == &"craft",
			"Closing the book starts one synchronized craft action with %s" % kit)
		yard.tick(0.01, Vector2.ZERO, false)
		_expect(hand.global_position.distance_to(entry) < 3.0, "The near palm starts from the equipped grip")
		yard.tick(0.36, Vector2.RIGHT, false)
		var first := rig.get_grip_point(&"near").global_position
		yard.tick(0.16, Vector2.ZERO, false)
		_expect(first.distance_to(rig.get_grip_point(&"near").global_position) > 3.0
			and rig._workpiece.visible and not rig.get_part(&"near_item").visible
			and not rig.get_part(&"far_item").visible and rig.weapon_segment(&"near").is_empty()
			and rig.position.is_equal_approx(start) and rig.get_part(&"near_hand").get_index() > rig.get_part(&"far_hand").get_index(),
			"Craft frees both palms, works an object and keeps the feet still with %s" % kit)
		yard.tick(Motion.CRAFT.DURATION - 0.54, Vector2.ZERO, false)
		var support := rig.get_grip_point(&"far")
		var returning := support.global_position
		yard.tick(0.02, Vector2.ZERO, false)
		_expect(support.global_position.distance_to(returning) < 4.0, "The far palm meets the returning grip")
		yard.tick(0.24, Vector2.ZERO, false)
		_expect(yard.motion.snapshot().state == &"idle" and not rig._workpiece.visible
			and items == [rig.held_item(&"near"), rig.held_item(&"far")]
			and rig.get_part(&"near_item").visible and rig.get_part(&"far_item").visible == (not items[1].is_empty()),
			"Craft restores the %s loadout" % kit)
	yard.request_craft()
	yard.tick(0.55, Vector2.ZERO, false)
	_expect(yard.set_loadout(&"near") and not sound.playing and yard.motion.combat_state() == &"idle",
		"Changing equipment stops the craft action and its sound")
	yard.request_craft()
	yard.tick(0.55, Vector2.ZERO, false)
	yard.apply_training_hit(&"player")
	_expect(not sound.playing and not rig._workpiece.visible and yard.motion.snapshot().state == &"hit_reaction",
		"Damage interrupts both the craft pose and the sound")
	yard.reset_training()
	yard.set_combat_effects(false)
	_expect(yard.request_craft() and not sound.playing, "Craft respects the effects mute switch")
	yard.free()


func _check_appearance() -> void:
	var guard := GUARD.instantiate() as EmberGuard
	root.add_child(guard)
	var head := guard.get_part(&"head")
	var rear := guard.get_part(&"hair_rear")
	var front := guard.get_part(&"hair_front")
	_expect(guard.head_ids() == HEADS and guard.hairstyle_ids() == STYLES and guard.hair_color_ids().size() >= 6,
		"The catalog supplies three skulls, six hair silhouettes, bald and a hair palette")
	var skulls: Dictionary[Texture2D, bool] = {}
	var hairstyles: Dictionary[Array, bool] = {}
	var stance := guard.motion_base_pose()
	var baseline: Dictionary = guard.diagnostics()
	for head_id: StringName in HEADS:
		guard.equip_head(head_id)
		guard.apply_motion_pose(stance)
		skulls[head.texture] = true
		var registration := guard.head_registration()
		for hairstyle: StringName in STYLES:
			guard.equip_hairstyle(hairstyle)
			_expect(_ear_is_clear(head, front, rear),
				"%s with %s keeps the near ear in front of its rear locks" % [head_id, hairstyle])
			if head_id == HEADS[0]:
				hairstyles[[rear.texture, front.texture]] = true
			var poses: Dictionary[Texture2D, bool] = {}
			var hair_textures := [rear.texture, front.texture]
			var anchored := true
			for expression: StringName in EXPRESSIONS:
				stance[&"expression"] = expression
				guard.apply_motion_pose(stance)
				poses[head.texture] = true
				var view := guard.diagnostics()
				anchored = anchored and view.expression == expression and view.joints == baseline.joints \
					and guard.head_registration() == registration and [rear.texture, front.texture] == hair_textures \
					and _attached(head, rear, hairstyle, false) and _attached(head, front, hairstyle, true)
			var painted := rear.visible or front.visible
			_expect(anchored and poses.size() == EXPRESSIONS.size() and painted == (hairstyle != &"bald"),
				"%s with %s holds the same skull and hair through all expressions" % [head_id, hairstyle])
		stance[&"expression"] = &"neutral"
	_expect(skulls.size() == HEADS.size() and hairstyles.size() == STYLES.size(),
		"Each face and hair silhouette has its own registration data and paint")
	guard.equip_head(&"veteran")
	guard.equip_hairstyle(&"long_hair")
	guard.equip_hair_color(&"auburn")
	var layer_transforms := _under_head(head, rear, front)
	var motion := Motion.new(guard, &"relaxed")
	var follows := true
	for facing in [-1, 1]:
		motion.reset(facing)
		for index in 90:
			motion.advance_in_place(1.0 / 120.0, true)
			var current := _under_head(head, rear, front)
			follows = follows and current[0].is_equal_approx(layer_transforms[0]) \
				and current[1].is_equal_approx(layer_transforms[1])
	_expect(follows and guard.equipped_hair_color() == &"auburn" and (rear.material != null or front.material != null),
		"Long hair follows the running head in both directions with its own palette")
	_check_facial_hair(guard, stance)
	guard.free()


func _attached(head: Sprite2D, sprite: Sprite2D, hairstyle: StringName, foreground: bool) -> bool:
	if not sprite.visible:
		return true
	var fitted := head.global_transform.affine_inverse() * sprite.global_transform
	var expected := HEAD_ART.scalp_fit(hairstyle)
	var crown := HEAD_ART.SCALP_ANCHOR + HEAD_ART.HAIR_CANVAS_OFFSET
	var temple := Vector2(128.0, 227.0) + HEAD_ART.HAIR_CANVAS_OFFSET
	return (sprite.texture != null and fitted.origin.is_zero_approx() and is_zero_approx(fitted.get_rotation())
		and fitted.get_scale().is_equal_approx(expected.get_scale())
		and (fitted * (sprite.offset + crown) - head.offset).is_equal_approx(expected * crown)
		and (fitted * (sprite.offset + temple) - head.offset).is_equal_approx(expected * temple)
		and (sprite.get_index() > head.get_index()) == foreground)


func _ear_is_clear(head: Sprite2D, front: Sprite2D, rear: Sprite2D) -> bool:
	if not front.visible:
		return not rear.visible
	if not rear.visible or rear.get_index() >= head.get_index():
		return false
	var hair := front.texture.get_image()
	var ear_rim := [Vector2(65, 205), Vector2(89, 205), Vector2(50, 222), Vector2(115, 224),
		Vector2(36, 246), Vector2(51, 278), Vector2(120, 269), Vector2(102, 303)]
	for point: Vector2 in ear_rim:
		var pixel := Vector2i(front.to_local(head.to_global(head.offset + point)) - front.offset)
		if hair.get_pixelv(pixel).a > 0.05:
			return false
	return true


func _check_facial_hair(guard: EmberGuard, stance: Dictionary) -> void:
	var head := guard.get_part(&"head")
	var beard := guard.get_part(&"beard")
	var moustache := guard.get_part(&"moustache")
	var hat := guard.get_part(&"helmet")
	_expect(not beard.visible and not moustache.visible and guard.equipped_beard().is_empty()
		and guard.equipped_moustache().is_empty(), "Facial hair is independently optional by default")
	guard.equip_hairstyle(&"bald")
	var faces_fit := true
	for id: StringName in HEADS:
		guard.equip_head(id)
		for beard_id: StringName in guard.beard_ids():
			guard.equip_beard(beard_id)
			for moustache_id: StringName in guard.moustache_ids():
				guard.equip_moustache(moustache_id)
				for facing: int in [-1, 1]:
					guard.set_facing(facing)
					for expression: StringName in EXPRESSIONS:
						guard.apply_motion_pose(stance.merged({&"expression": expression, &"head_deg": 13.0}, true))
						faces_fit = (faces_fit and _facial_fit(guard, head, beard, &"beard")
							and _facial_fit(guard, head, moustache, &"moustache"))
	_expect(faces_fit and guard.beard_ids().size() == 3 and guard.moustache_ids().size() == 3,
		"Beards and moustaches independently fit all three heads, expressions and mirrored sockets")
	var open := guard.equip_helmet(&"leather_cap")
	_expect(open and beard.visible and moustache.visible and head.get_index() < beard.get_index()
		and beard.get_index() < moustache.get_index() and moustache.get_index() < hat.get_index()
		and beard.material != null and beard.material == moustache.material,
		"Open headwear shows the face attachments below its rim using the same dye")
	var closed := guard.equip_helmet(&"plate_helmet")
	_expect(closed and not beard.visible and not moustache.visible and guard.equipped_beard() == &"full"
		and guard.equipped_moustache() == &"imperial", "The closed helmet preserves both choices while hiding their paint")
	var removed := guard.equip_helmet(&"")
	_expect(removed and beard.visible and moustache.visible and guard.equip_moustache(&"")
		and beard.visible and not moustache.visible and not guard.equip_beard(&"unknown")
		and guard.equipped_beard() == &"full" and guard.equip_beard(&"") and not beard.visible,
		"Removing the helmet restores facial hair and either slot can be cleared separately")


func _facial_fit(guard: EmberGuard, head: Sprite2D, hair: Sprite2D, slot: StringName) -> bool:
	var spec := guard.module_spec(slot)
	var face_socket := head.to_global(head.offset + (spec.head_anchor_px as Vector2))
	var hair_socket := hair.to_global(hair.offset + (spec.pivot_px as Vector2))
	return hair.visible and hair.texture == spec.texture and face_socket.is_equal_approx(hair_socket)


func _under_head(head: Sprite2D, rear: Sprite2D, front: Sprite2D) -> Array[Transform2D]:
	var world_to_head := head.global_transform.affine_inverse()
	return [world_to_head * rear.global_transform, world_to_head * front.global_transform]


func _check_live_workshop() -> void:
	root.size = Vector2i(1280, 720)
	var yard := YARD.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	await process_frame
	var guard := yard.guard as EmberGuard
	# This catalog check includes the three sets exclusive to Ember Guard.
	_expect(guard.set_body_type(&"ember_guard"), "Switch from Smith for the complete Workshop catalog")
	var stand = yard.equipment_stand
	var initial_stance: StringName = yard.snapshot().stance
	_press_pad(JOY_BUTTON_BACK)
	_expect(initial_stance == &"relaxed" and yard.snapshot().stance == &"combat",
		"The player starts relaxed and the gamepad stance control switches to Combat")
	guard.position = stand.position + Vector2(86, 27)
	yard.tick(1.0 / 60.0, Vector2.ZERO, false)
	_press_pad(JOY_BUTTON_LEFT_SHOULDER)
	await process_frame
	var focused := root.gui_get_focus_owner()
	_press_pad(JOY_BUTTON_DPAD_DOWN)
	_expect(stand.is_open() and not yard.set_training_stance(&"relaxed")
		and focused == stand.get_node(^"%MainHand") and root.gui_get_focus_owner() == stand.get_node(^"%OffHand"),
		"The gamepad opens the Workshop near its stand and navigates independent equipment rows")
	var kit_pairs := {
		&"ember_guard": &"ember_guard_helmet", &"leather": &"leather_cap",
		&"chainmail": &"chainmail_coif", &"plate": &"plate_helmet",
		&"forge": &"forge_helmet", &"grove": &"grove_helmet",
		&"frostfang": &"frostfang_helmet", &"bone": &"bone_helmet",
		&"hauberk": &"hauberk_helmet", &"scale": &"scale_helmet", &"blacksteel": &"blacksteel_helmet",
	}
	_expect(_picker_items(stand.get_node(^"%Armor")) == kit_pairs.keys()
		and _picker_items(stand.get_node(^"%LegEquipment")) == kit_pairs.keys()
		and _picker_items(stand.get_node(^"%Helmet")) == [&""] + kit_pairs.values(),
		"The Workshop exposes all armor, legwear and helmet kits")
	var equipped: bool = stand.select_item(&"head", &"rogue") and stand.select_item(&"hairstyle", &"swept_back") \
		and stand.select_item(&"beard", &"short_boxed") and stand.select_item(&"moustache", &"trimmed") \
		and stand.select_item(&"hair_color", &"silver") and stand.select_item(&"legs", &"leather") \
		and stand.select_item(&"near", &"dagger") and stand.select_item(&"far", &"falchion")
	var preview: bool = stand.set_preview_mode(&"run")
	var preview_figure := stand.get_node(^"%PreviewFigure/Viewport/EmberGuard") as EmberGuard
	_expect(equipped and preview and stand.preview_mode() == &"run" and guard.equipped_head() == &"rogue" \
		and guard.equipped_hairstyle() == &"swept_back" and guard.equipped_hair_color() == &"silver" \
		and guard.equipped_beard() == &"short_boxed" and guard.equipped_moustache() == &"trimmed" \
		and preview_figure.equipped_beard() == &"short_boxed" and preview_figure.equipped_moustache() == &"trimmed" \
		and guard.equipped_leg_set() == &"leather" and guard.held_item(&"near") == &"dagger" \
		and guard.held_item(&"far") == &"falchion" and yard.snapshot().state == &"idle",
		"The Workshop immediately dresses the live guard and previews run without moving the player")
	var kits_fit := true
	for armor: StringName in kit_pairs:
		kits_fit = stand.select_item(&"armor", armor) and kits_fit
		kits_fit = kits_fit and guard.armor_id() == armor and guard.helmet_id() == kit_pairs[armor] \
			and guard.equipped_leg_set() == &"leather" and preview_figure.armor_id() == armor \
			and preview_figure.helmet_id() == kit_pairs[armor] and preview_figure.equipped_leg_set() == &"leather" \
			and preview_figure.get_part(&"belt").texture == guard.get_part(&"belt").texture
	_expect(kits_fit, "Body Armor changes its matching helmet and complete belt module while the live and preview pants stay selected")
	_expect(stand.select_item(&"armor", &"plate") and stand.select_item(&"helmet", &"chainmail_coif")
		and stand.select_item(&"legs", &"ember_guard")
		and guard.armor_id() == &"plate" and guard.helmet_id() == &"chainmail_coif"
		and guard.equipped_leg_set() == &"ember_guard" and preview_figure.helmet_id() == &"chainmail_coif"
		and preview_figure.equipped_leg_set() == &"ember_guard" and preview_figure.armor_id() == &"plate"
		and preview_figure.get_part(&"belt").texture == guard.get_part(&"belt").texture,
		"Plate armor, a Chainmail helmet and Ember Guard legwear can be mixed live and in the preview")
	_expect(stand.select_item(&"helmet", &"") and stand.select_item(&"legs", &"leather") \
		and stand.select_item(&"moustache", &"") and not stand.select_item(&"armor", &"unknown_armor") \
		and guard.armor_id() == &"plate" and guard.helmet_id().is_empty() \
		and guard.equipped_leg_set() == &"leather" and guard.equipped_beard() == &"short_boxed" \
		and guard.equipped_moustache().is_empty() and preview_figure.equipped_moustache().is_empty(),
		"The Workshop keeps independent armor overrides and facial hair choices")
	for figure: EmberGuard in [guard, preview_figure]:
		var neck := figure.get_part(&"neck")
		_expect(neck.visible and neck.texture == EmberGuard.GORGET and neck.is_pixel_opaque(Vector2.ZERO)
			and not figure.get_part(&"scarf_tail").visible and figure.get_part(&"head").visible
			and figure.get_part(&"torso").visible, "The player and Workshop keep the gorget fitted after changing armor")
	var panel := stand.get_node(^"%EquipmentPanel") as Control
	_expect(root.get_visible_rect().encloses(panel.get_global_rect()), "The complete Workshop fits the game's viewport")
	_press_pad(JOY_BUTTON_B)
	_expect(not stand.is_open() and stand.try_open() and stand.preview_mode() == &"run" and guard.equipped_head() == &"rogue" \
		and not stand.select_item(&"head", &"unknown") and guard.equipped_head() == &"rogue",
		"The gamepad can close the Workshop, and reopening preserves choices and rejects an unknown module")
	_expect(not stand.select_item(&"near", &"rifle") and not stand.select_item(&"far", &"ruby_staff")
		and not stand.select_item(&"near", &"railgun") and &"railgun" not in _picker_items(stand.get_node(^"%MainHand"))
		and not stand.select_item(&"far", &"sawed_off") and &"sawed_off" not in _picker_items(stand.get_node(^"%OffHand"))
		and &"hand_launcher" not in _picker_items(stand.get_node(^"%MainHand"))
		and &"tesla" in _picker_items(stand.get_node(^"%OffHand")),
		"The early Workshop offers only starting weapons, even for direct selections")
	stand.close()
	yard._unlock_advanced_gear()
	_expect(stand.try_open(), "Reopen the Workshop after defeating the portal boss")
	_check_workshop_weapons(stand, guard, preview_figure)
	yard.free()


func _check_workshop_weapons(stand: Node, guard: EmberGuard, figure: EmberGuard) -> void:
	var main := stand.get_node(^"%MainHand") as OptionButton
	var off := stand.get_node(^"%OffHand") as OptionButton
	var modes := stand.get_node(^"%PreviewMode") as OptionButton
	var single_hand := [&"", &"falchion", &"dagger", &"ruby_staff", &"crystal_staff", &"emerald_staff",
		&"pistol", &"smg", &"tesla", &"hand_launcher", &"sawed_off"]
	var main_items := [&""] + guard.held_item_ids()
	for id in EmberGuard.STAFFS:
		main_items.erase(id)
	_expect(_picker_items(main) == main_items and _picker_items(off) == single_hand,
		"The Workshop offers the single-shot launcher on either side and the flamethrower only in the main hand")
	_expect(stand.select_item(&"near", &"railgun") and off.disabled and guard.two_handed_item() == &"railgun"
		and figure.two_handed_item() == &"railgun" and not stand.select_item(&"far", &"pistol"),
		"The late Workshop equips a two-handed Railgun on both the player and the preview")
	var main_single := single_hand.duplicate()
	for id in EmberGuard.STAFFS:
		main_single.erase(id)
	for near: StringName in main_single:
		for far: StringName in single_hand:
			var equipped: bool = stand.select_item(&"near", near) and not off.disabled and stand.select_item(&"far", far)
			_expect(equipped and guard.held_item(&"near") == near and guard.held_item(&"far") == far
				and figure.held_item(&"near") == near and figure.held_item(&"far") == far
				and main.get_selected_metadata() == near and off.get_selected_metadata() == far,
				"Workshop slots, player and preview agree for main '%s' and off '%s'" % [near, far])
	_expect(stand.select_item(&"near", &"falchion") and stand.select_item(&"far", &"ruby_staff")
		and not stand.select_item(&"near", &"ruby_staff") and main.get_selected_metadata() == &"falchion"
		and guard.staff_hand() == &"far" and figure.staff_hand() == &"far",
		"A rejected main-hand staff leaves the player, Workshop and preview in sync")
	stand.select_item(&"far", &"falchion")
	stand.select_item(&"near", &"pistol")
	_expect(figure.held_item(&"far") == &"falchion" and stand.set_preview_mode(&"off_attack")
		and modes.text == "Off-hand Attack" and stand.set_preview_mode(&"thrust"),
		"A main pistol preserves the off-hand blade and its attack previews")
	stand.select_item(&"far", &"pistol")
	_expect(stand.preview_mode() == &"relaxed_idle" and not stand.set_preview_mode(&"air_attack")
		and not stand.set_preview_mode(&"thrust"), "Dual pistols clear melee-only preview modes")
	var preview := stand.get_node(^"%PreviewFigure")
	var shots: Array[StringName] = []
	preview._motion.spell_released.connect(func(kind: StringName, point: Vector2, _facing: int, _time: float) -> void:
		for side: StringName in [&"near", &"far"]:
			if figure.held_item(side) == kind and figure.pistol_origin(side).is_equal_approx(point):
				shots.append(side))
	for mode: StringName in [&"main_attack", &"off_attack"]:
		var label := "Main-hand Shot" if mode == &"main_attack" else "Off-hand Shot"
		_expect(stand.set_preview_mode(mode) and modes.text == label, "Dual pistols offer the %s preview" % label)
		preview._physics_process(0.01)
		preview._physics_process(0.15)
	_expect(shots == [&"near", &"far"], "Each shot preview fires from its own muzzle")
	for side: StringName in [&"near", &"far"]:
		shots.clear()
		var mode := &"main_attack" if side == &"near" else &"off_attack"
		_expect(stand.select_item(side, &"hand_launcher") and stand.set_preview_mode(mode)
			and modes.text.ends_with("Grenade"), "The %s hand launcher has its own preview" % side)
		preview._physics_process(0.01)
		preview._physics_process(0.15)
		_expect(shots == [side], "One grenade launches from the %s gun" % side)
		shots.clear()
		_expect(stand.select_item(side, &"sawed_off") and stand.set_preview_mode(mode)
			and modes.text.ends_with("Blast"), "The %s Sawed-Off has a blast preview" % side)
		preview._physics_process(0.01)
		preview._physics_process(0.15)
		_expect(shots == [side], "One blast fires from the %s gun" % side)
	stand.select_item(&"near", &"smg")
	stand.select_item(&"far", &"smg")
	_expect(not stand.set_preview_mode(&"thrust") and not stand.set_preview_mode(&"air_attack"),
		"Paired SMGs omit blade attacks")
	_check_burst(stand, shots, &"near", "Main-hand Burst")
	_check_burst(stand, shots, &"far", "Off-hand Burst")
	_expect(stand.select_item(&"near", &"rifle") and off.disabled and guard.held_item(&"far").is_empty()
		and figure.two_handed_item() == &"rifle" and stand.preview_mode() == &"relaxed_idle"
		and not stand.select_item(&"far", &"smg"), "Equipping a rifle ends the off-hand preview and reserves both hands")
	var rifle_modes := _picker_items(modes)
	_expect(&"off_attack" not in rifle_modes and &"thrust" not in rifle_modes and &"air_attack" not in rifle_modes
		and &"craft" in rifle_modes and &"kick" not in rifle_modes, "The rifle offers crafting and omits unavailable attacks")
	_check_burst(stand, shots, &"near", "Rifle Burst")
	shots.clear()
	_expect(stand.select_item(&"near", &"railgun") and stand.set_preview_mode(&"main_attack")
		and modes.text == "Charge Railgun", "The Railgun has a charge preview")
	for frame in 30:
		preview._physics_process(1.0 / 60)
	_expect(shots.is_empty(), "The Railgun charges before firing")
	for frame in 56:
		preview._physics_process(1.0 / 60)
	_expect(shots == [&"near"], "One charged shot fires from the Railgun muzzle")
	_expect(stand.select_item(&"near", &"flamethrower") and off.disabled and stand.set_preview_mode(&"main_attack")
		and modes.text == "Flame Jet", "The flamethrower reserves both hands")
	for frame in 15:
		preview._physics_process(1.0 / 60)
	_expect(preview._flame.visible and preview._flame.origin.distance_to(figure.pistol_origin()) < 0.05,
		"Workshop flames follow the nozzle")
	for frame in 22:
		preview._physics_process(1.0 / 60)
	_expect(not preview._flame.visible, "The jet fades between bursts")
	stand.select_item(&"near", &"tesla")
	stand.set_preview_mode(&"main_attack")
	shots.clear()
	var continuous := true
	for frame in floori(preview.BURST_DURATION * 60.0):
		preview._physics_process(1.0 / 60.0)
		# The raised hand emits its first arc after the aiming windup.
		if not shots.is_empty():
			continuous = continuous and preview._effects.channel_active(&"near") \
				and preview._effects.arc(&"near").start.distance_to(figure.pistol_origin()) < 0.05
	preview._physics_process(1.0 / 60.0)
	_expect(modes.text == "Main-hand Lightning" and shots.has(&"near") and continuous
		and not preview._effects.channel_active(&"near"),
		"The Tesla preview keeps one arc on the muzzle throughout the burst and ends it on release")
	_expect(stand.select_item(&"near", &"falchion") and not off.disabled and stand.select_item(&"far", &"smg")
		and stand.set_preview_mode(&"thrust") and stand.set_preview_mode(&"off_attack"),
		"Switching back to a blade with an SMG restores thrust and off-hand fire")


func _check_burst(stand: Node, shots: Array[StringName], side: StringName, label: String) -> void:
	var preview := stand.get_node(^"%PreviewFigure")
	var mode := &"main_attack" if side == &"near" else &"off_attack"
	shots.clear()
	_expect(stand.set_preview_mode(mode) and stand.get_node(^"%PreviewMode").text == label,
		"The Workshop offers the %s preview" % label)
	for frame in 30:
		preview._physics_process(1.0 / 60.0)
	var count := shots.size()
	preview._physics_process(0.20)
	_expect(count >= 2 and shots.size() == count and shots.count(side) == count,
		"%s fires several rounds from its own muzzle and pauses" % label)


func _picker_items(picker: OptionButton) -> Array[StringName]:
	var ids: Array[StringName] = []
	for index in picker.item_count:
		ids.append(picker.get_item_metadata(index))
	return ids


func _press_pad(button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = true
	root.push_input(event)
	event = event.duplicate() as InputEventJoypadButton
	event.pressed = false
	root.push_input(event)


func _expect(ok: bool, description: String) -> void:
	if ok:
		_passed += 1
		print("PASS ", description)
	else:
		_failed += 1
		push_error("FAIL %s" % description)
