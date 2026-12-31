extends SceneTree
## Switch the live figure from each menu using its actual clickable bounds.

const MAIN := preload("res://game/Main.tscn")
const Inventory := preload("res://game/guard_inventory.gd")
const ARMOR := EmberGuard.ARMOR_EQUIPMENT
const LEGS := EmberGuard.LEG_EQUIPMENT
const HELMETS := EmberGuard.HELMET_EQUIPMENT
const GUARD_ONLY := [&"leather", &"chainmail", &"plate"]

var yard
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func _click(button: Button, guest := 0) -> void:
	_check(button.is_visible_in_tree() and not button.disabled and button.size.x >= button.get_minimum_size().x,
		"The active menu has room for %s" % button.text)
	var point := button.get_global_rect().get_center()
	for down in [true, false]:
		if guest:
			var uv := point / Vector2(1280, 720)
			yard.party.command([guest, "action", "pointer", uv.x, uv.y, MOUSE_BUTTON_LEFT, down, false])
		else:
			var click := InputEventMouseButton.new()
			click.position = point
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = down
			root.push_input(click, true)


func _run() -> void:
	_check_outfit()
	yard = MAIN.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_combat_effects(false)
	await process_frame
	var guard: EmberGuard = yard.guard
	var bag: Inventory = yard.inventory
	_check(guard.body_type() == &"smith" and yard.opponent.body_type() == &"ember_guard",
		"A fresh player starts on Smith without changing the sparring partner")
	_check(yard.request_attack(), "Start an attack with the starter dagger")
	yard.tick(.07, Vector2.ZERO, false)
	var attack := yard.motion.attack_name() as StringName
	yard._open_inventory()
	await process_frame
	var worn := bag.pack.worn.duplicate()
	_check(bag._preview._figure.body_type() == &"smith" and bag._bodies.buttons.smith.button_pressed,
		"Opening the starter inventory shows Smith")
	_click(bag._bodies.buttons.ember_guard)
	_check(guard.body_type() == &"ember_guard" and bag._preview._figure.body_type() == &"ember_guard",
		"The original body remains selectable")
	_click(bag._bodies.buttons.smith)
	_check(guard.body_type() == &"smith" and bag._preview._figure.body_type() == &"smith"
		and bag._bodies.buttons.smith.button_pressed and not bag._bodies.buttons.ember_guard.button_pressed,
		"Tab switches the live character and its paper doll")
	_check(guard.held_item(&"near") == &"dagger" and guard.armor_rating() == 0 and bag.pack.worn == worn,
		"The Smith outfit grants no equipment or protection")
	_check(not attack.is_empty() and yard.motion.attack_name() == attack,
		"The body switch preserves a swing paused by the inventory")
	bag._toggle_book()
	_check(not bag._bodies.visible, "The selector does not cover recipes")
	bag._toggle_book()
	_check(bag._bodies.visible and bag._preview._figure.body_type() == &"smith", "Closing recipes retains Smith")
	bag.close()
	for i in 90:
		yard.tick(1.0 / 60.0, Vector2.ZERO, false)
	_check(yard.motion.attack_name().is_empty(), "The attack finishes on the new skeleton")

	var stand = yard.equipment_stand
	stand.update_context(stand.global_position, true)
	_check(stand.try_open(), "Open the workshop")
	await process_frame
	_check(stand._bodies.buttons.smith.button_pressed and stand._preview._figure.body_type() == &"smith"
		and stand.get_node(^"%SmithCaption").visible,
		"Opening the Workshop shows the current body")
	_check_catalog(stand, guard)
	_check(stand.set_preview_mode(&"run") and stand.select_item(&"armor", &"scale"), "Equip armor on Smith")
	_check(stand.select_item(&"legs", &"hauberk"), "Equip Hauberk boots independently of Scale armor")
	_check_kit(guard, &"scale", &"hauberk")
	_check_kit(stand._preview._figure, &"scale", &"hauberk")
	var protection := 28 + EmberGuard.armor_value(&"legs", &"hauberk")
	_check(guard.armor_rating() == protection, "Scale armor, helmet and Hauberk boots contribute separately")
	_click(stand._bodies.buttons.ember_guard)
	_check(guard.body_type() == &"ember_guard" and stand._preview._figure.body_type() == &"ember_guard"
		and not stand.get_node(^"%SmithCaption").visible
		and stand.preview_mode() == &"run" and guard.armor_id() == &"scale" and guard.helmet_id() == &"scale_helmet",
		"Switching back restores the selected outfit without interrupting the preview")
	_check_kit(guard, &"scale", &"hauberk")
	_check_catalog(stand, guard)
	_check(stand.select_item(&"armor", ARMOR.DEFAULT_ID), "Return to the base shirt")
	_click(stand._bodies.buttons.smith)
	_check_catalog(stand, guard)
	for figure: EmberGuard in [guard, stand._preview._figure]:
		_check(figure.armor_id() == ARMOR.DEFAULT_ID and figure.helmet_id().is_empty()
			and figure.equipped_leg_set() == &"hauberk" and figure.armor_rating() == EmberGuard.armor_value(&"legs", &"hauberk"),
			"The shirt has no helmet and preserves separately equipped boots")
	stand.close()
	yard._unlock_advanced_gear()
	_check(stand.try_open(), "Reopen the workshop after the portal")
	_check_catalog(stand, guard, true)
	_check(stand.select_item(&"armor", &"forge") and guard.helmet_id() == &"forge_helmet",
		"The portal unlocks the Forge set")
	_click(stand._bodies.buttons.ember_guard)
	_check_catalog(stand, guard, true)
	_check_kit(stand._preview._figure, &"forge", &"hauberk")
	_check(stand.select_item(&"armor", &"scale"), "Restore Scale armor")
	stand.close()

	bag.touch_mode = true
	yard._open_inventory()
	await process_frame
	_click(bag._bodies.buttons.smith)
	_check(bag._bodies.buttons.smith.size.y >= 50 and guard.body_type() == &"smith" and guard.armor_rating() == protection,
		"The touch control switches body and keeps the selected gear's protection")
	_check_kit(guard, &"scale", &"hauberk")
	_check_kit(bag._preview._figure, &"scale", &"hauberk")
	bag.close()
	yard.start_coop()
	yard.party.join(2)
	var guest: Dictionary = yard.party.guests[2]
	yard.party.command([2, "action", "inventory"])
	await process_frame
	_check(guest.rig.body_type() == &"smith" and guest.inventory._preview._figure.body_type() == &"smith",
		"The guest and their inventory start with Smith")
	_click(guest.inventory._bodies.buttons.ember_guard, 2)
	_check(guest.rig.body_type() == &"ember_guard" and guard.body_type() == &"smith",
		"Changing guest appearance leaves the host untouched")
	_click(guest.inventory._bodies.buttons.smith, 2)
	_check(guest.rig.body_type() == &"smith", "The guest can restore Smith with a remote pointer")
	yard.party.command([2, "action", "close"])
	yard.free()
	print("Smith menu failures: %d" % failures)
	quit(int(failures > 0))


func _check_catalog(stand, guard: EmberGuard, advanced := false) -> void:
	var catalogs := {&"armor": guard.armor_ids(), &"legs": guard.leg_set_ids(), &"helmet": guard.helmet_ids()}
	for slot: StringName in catalogs:
		var picker: OptionButton = stand._pickers[slot]
		var options := []
		for i in picker.item_count:
			options.append(picker.get_item_metadata(i))
		var visible := [&"" if slot == &"helmet" else ARMOR.DEFAULT_ID]
		for family in [&"hauberk", &"scale", &"blacksteel", &"forge"]:
			if family != &"forge" or advanced:
				visible.append(HELMETS.for_armor(family) if slot == &"helmet" else family)
		_check(options == visible, "Only unlocked %s pieces appear on %s" % [slot, guard.body_type()])
		for kit in ARMOR.IDS:
			var id := HELMETS.for_armor(kit) if slot == &"helmet" else kit
			var supported := guard.body_type() == &"ember_guard" or kit not in GUARD_ONLY
			_check((id in catalogs[slot]) == supported, "Keep the fitted art catalog for %s / %s" % [slot, id])
			if id not in visible:
				_check(not stand.select_item(slot, id), "Workshop rejects direct selection of %s / %s" % [slot, id])


func _check_kit(rig: EmberGuard, armor: StringName, legs: StringName) -> void:
	# Check the drawables, since correct item IDs alone cannot catch a cached Forge outfit.
	var label := "%s / %s / %s / %s" % [rig.get_path(), rig.body_type(), armor, legs]
	var paint := ARMOR.resolve(armor)
	for part in ARMOR.PARTS:
		var sprite := rig.get_part(part)
		var expected: Texture2D = paint.get(part)
		_check(sprite.visible == (expected != null) and sprite.texture == expected,
			"%s renders the correct %s" % [label, part])
	var belt := rig.get_part(&"belt")
	var waist := ARMOR.WAIST.texture_for(armor, false, rig.body_type() == &"smith")
	_check(belt.visible and belt.texture == waist, label + " belt and tassets")
	var trousers := LEGS.resolve(legs)
	for part in LEGS.PARTS:
		var layer := rig.get_painted_part(part)
		_check(layer.visible and layer.texture == trousers[part], "%s renders the correct %s" % [label, part])
	_check_helmet(rig, HELMETS.for_armor(armor))


func _check_helmet(rig: EmberGuard, helmet: StringName) -> void:
	for part in HELMETS.LAYERS:
		var layer := rig.get_part(part)
		var spec := HELMETS.paint_spec(helmet, part)
		_check(layer.visible != spec.is_empty() and layer.texture == spec.get(&"texture"),
			"%s renders %s on %s" % [rig.get_path(), part, helmet])


func _check_mixed_grips(rig: EmberGuard) -> void:
	for main: StringName in [&"dagger", &"rifle"]:
		var shared := main == &"rifle"
		var offhand := &"" if shared else &"pistol"
		_check(rig.equip_hand(&"near", main) and rig.equip_hand(&"far", offhand),
			"Equip %s with mixed armor" % main)
		rig.apply_motion_pose(rig.motion_base_pose())
		for body: StringName in [&"ember_guard", &"smith"]:
			_check(rig.set_body_type(body), "Switch the armed figure to %s" % body)
			for side in EmberGuard.SIDES:
				if body == &"ember_guard":
					for part: String in ["_upper_arm", "_forearm", "_bracer"]:
						_check(absf(rig.get_part(side + part).skew) < .0001,
							"Ember Guard restores unmodified %s%s paint" % [side, part])
				var prop := rig.get_part(side + "_item")
				var item := main if side == &"near" else offhand
				var paint: Texture2D = rig.held_item_info(item).get(&"icon")
				_check(rig.held_item(side) == item and prop.visible == (paint != null) and prop.texture == paint,
					"%s retains the %s weapon layer" % [body, side])
				var socket := rig.two_hand_socket(side) if shared else prop.global_position
				_check(socket.distance_to(rig.get_grip_point(side).global_position) < .06,
					"%s retains the %s grip with %s" % [body, side, main])
	rig.equip_hand(&"near", &"")
	rig.apply_motion_pose(rig.motion_base_pose())


func _edge_at(part: Sprite2D, pixel: int) -> float:
	var material := part.material as ShaderMaterial
	if not material or part.use_parent_material:
		return -1.0
	var edge := material.get_shader_parameter(&"edge") as GradientTexture1D
	return edge.gradient.sample(float(pixel) / (edge.width - 1)).r * 255.0


func _covers_pixel(front: MeshTexture, pixel: Vector2) -> bool:
	var arrays := front.mesh.surface_get_arrays(0)
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	# Sample at pixel centers so a vertex column is never the test point.
	var point := (pixel + Vector2(0.5, 0.5)) / front.get_size()
	for i in range(0, indices.size(), 3):
		if Geometry2D.point_is_inside_triangle(point, uv[indices[i]], uv[indices[i + 1]], uv[indices[i + 2]]):
			return true
	return false


func _check_strap(belt: Sprite2D, kit: StringName, profile: bool, smith := false) -> void:
	# Test the actual draw geometry. The smithy and captured poses draw without the sprite shader.
	var label := "%s belt (profile %s)" % [kit, profile]
	if kit in [&"hauberk", &"scale", &"blacksteel"]:
		# These straps have no rear loop in their source artwork.
		var skirt := belt.texture as MeshTexture
		_check((skirt != null) == smith, label + " shortens only on Smith")
		if skirt:
			var seam: float = {&"hauberk": 91, &"scale": 86, &"blacksteel": 110}[kit]
			var height := skirt.mesh.get_aabb().end.y
			_check(absf((height - seam) / (skirt.get_height() - seam) - 2.0 / 3.0) < 0.001,
				label + " hangs two thirds of the original length below the buckle")
			_check(_covers_pixel(skirt, Vector2(380, 38)) and _covers_pixel(skirt, Vector2(240, 365)),
				label + " keeps the buckle and bottom trim")
		var paint := (skirt.base_texture if skirt else belt.texture).get_image()
		var top := 20 if kit == &"hauberk" else 7 if kit == &"scale" else 2
		_check(belt.use_parent_material and paint.get_region(Rect2i(200, 0, 100, top)).is_invisible(),
			label + " leaves the torso clear above the strap")
		for point in [Vector2i(205, 42), Vector2i(380, 38), Vector2i(240, 211)]:
			_check(paint.get_pixelv(point).a > 0.9, label + " covers the waist at " + str(point))
		return
	var front := belt.texture as MeshTexture
	_check(front != null and belt.use_parent_material, label + " uses the shared front")
	if not front:
		return
	var x := 248 if profile else 141
	_check(not _covers_pixel(front, Vector2(x, 21)) and not _covers_pixel(front, Vector2(273, 25)),
		label + " excludes the rear loop")
	_check(_covers_pixel(front, Vector2(x, 60)) and _covers_pixel(front, Vector2(503 if profile else 410, 29))
		and _covers_pixel(front, Vector2(260, 211)), label + " retains the strap, fastener and tassets")


func _check_edges(rig: EmberGuard) -> void:
	var head := rig.get_part(&"head")
	var belt := rig.get_part(&"belt")
	for body in [&"smith", &"ember_guard"]:
		rig.set_body_type(body)
		for id in rig.head_ids():
			rig.equip_head(id)
			var nape := _edge_at(head, 360)
			var target := 107.0 if body == &"smith" else 93.0
			_check(absf(nape - target) < 2.0 and _edge_at(head, 295) == 0.0,
				"%s fits %s under the ear and keeps the ear intact" % [body, id])
		for kit in [&"forge", &"grove", &"frostfang", &"hauberk", &"scale", &"blacksteel", &"bone"]:
			rig.equip_armor(kit)
			if body == &"smith" and kit == &"forge":
				_check(belt.texture.resource_path.ends_with("/smith/belt.png"), "Smith retains its original Forge belt")
				continue
			_check_strap(belt, kit, false, body == &"smith")
			if body == &"ember_guard":
				rig.set_polish_variant(2)
				_check_strap(belt, kit, true)
				rig.set_polish_variant(1)
		rig.equip_armor(&"forge")
		_check(belt.material == null and belt.use_parent_material, "Restore %s Forge belt" % body)
		rig.equip_armor(&"")
	rig.equip_head(&"adventurer")


func _check_bare_hands(rig: EmberGuard) -> void:
	rig.set_body_type(&"smith")
	var motion := preload("res://actors/ember_guard/guard_motion.gd").new(rig, &"relaxed")
	for kit in rig.armor_ids():
		_check(rig.equip_armor(kit), "Equip %s on Smith" % kit)
		motion.reset(1)
		var cap := rig.get_part(&"far_pauldron")
		if kit != ARMOR.DEFAULT_ID:
			_check(cap.get_index() > rig.get_part(&"far_upper_arm").get_index()
				and cap.get_index() < rig.get_part(&"torso").get_index(), "%s far cap covers the sleeve" % kit)
		for style in [&"closed", &"support"]:
			var pose := rig.motion_base_pose(true)
			pose.hands_free = true
			pose.near_empty_style = style
			pose.far_empty_style = style
			rig.apply_motion_pose(pose)
			for side in EmberGuard.SIDES:
				var hand := rig.get_part(side + "_hand")
				_check(hand.texture.resource_path.ends_with("/smith/hands/%s-%s.png" % [side, style])
					and hand.material == null, "%s keeps Smith's bare %s %s hand" % [kit, side, style])

	# Change armor while holding a weapon so cached grip layers are checked too.
	for weapon: StringName in [&"greatsword", &"rifle"]:
		_check(rig.equip_hand(&"near", weapon), "Equip %s" % weapon)
		rig.apply_motion_pose(rig.motion_base_pose())
		for kit in rig.armor_ids():
			rig.equip_armor(kit)
			for side in EmberGuard.SIDES:
				var hand := rig.get_part(side + "_hand")
				var support: bool = weapon == &"rifle" and side == &"far"
				var palm := "rifle-support" if support else "grip-palm"
				_check(hand.texture.resource_path.ends_with("/smith/hands/%s-%s.png" % [side, palm])
					and hand.material == null, "%s keeps the bare %s palm on %s" % [kit, side, weapon])
				for layer in ["fingers", "thumb"]:
					var sprite := rig.get_part(side + "_" + layer)
					if support:
						_check(not sprite.visible, "Rifle support has no separate %s layer" % layer)
					else:
						_check(sprite.visible and sprite.texture.resource_path.ends_with("/smith/hands/%s-grip-%s.png" % [side, layer])
							and (side == &"far" or sprite.material == null), "%s %s %s on %s" % [kit, side, layer, weapon])
				_check(rig.two_hand_socket(side).distance_to(rig.get_grip_point(side).global_position) < .06,
					"Changing armor keeps the %s grip" % side)
	rig.equip_hand(&"near", &"")
	rig.equip_armor(&"")
	rig.apply_motion_pose(rig.motion_base_pose())
	rig.set_body_type(&"ember_guard")


func _check_outfit() -> void:
	var rig := preload("res://actors/ember_guard/EmberGuard.tscn").instantiate() as EmberGuard
	root.add_child(rig)
	_check_edges(rig)
	rig.equip_hand(&"near", &"")
	_check_bare_hands(rig)
	var original := rig.get_part(&"near_hand").texture
	rig.set_body_type(&"smith")
	var body := rig.get_part(&"torso").texture
	var waist := rig.get_part(&"belt")
	var sash := waist.texture
	var legs := rig.get_lower_leg(&"near").texture
	var face := rig.get_part(&"head").texture
	_check(body.resource_path.ends_with("/plain/torso.png") and legs.resource_path.ends_with("/plain/near-lower-leg.png")
		and not rig.get_part(&"near_pauldron").visible and rig.get_part(&"hair_front").visible,
		"Smith starts in plain clothes with his face and hair visible")
	_check(waist.visible and sash == EmberGuard.SMITH.SHIRT.belt.texture and rig.armor_rating() == 0,
		"Smith's red sash belongs to the shirt and grants no protection")
	rig.equip_helmet(&"ember_guard_helmet")
	_check_helmet(rig, &"ember_guard_helmet")
	rig.equip_armor(&"forge")
	_check(waist.texture != sash and rig.get_part(&"near_pauldron").visible and rig.get_lower_leg(&"near").texture == legs
		and rig.get_part(&"head").texture == face, "Chest armor leaves the boots and head alone")
	rig.equip_leg_set(&"forge")
	rig.equip_helmet(&"forge_helmet")
	_check(rig.get_part(&"head").texture.resource_path.ends_with("/smith/helm.png")
		and rig.get_part(&"head").material == null
		and not rig.get_part(&"hair_front").visible
		and rig.get_part(&"torso").texture == EmberGuard.SMITH.PARTS.torso.texture
		and rig.get_lower_leg(&"near").texture == EmberGuard.SMITH.PARTS.near_lower_leg.texture,
		"Forge helmet and armored boots remain available")
	for kit in GUARD_ONLY:
		_check(not rig.equip_armor(kit), "Smith rejects %s armor" % kit)
		_check(not rig.equip_leg_set(kit), "Smith rejects %s boots" % kit)
		_check(not rig.equip_helmet(HELMETS.for_armor(kit)), "Smith rejects %s headgear" % kit)
	_check(rig.armor_id() == &"forge" and rig.equipped_leg_set() == &"forge" and rig.helmet_id() == &"forge_helmet",
		"Rejecting incompatible gear leaves the current Smith outfit intact")
	for kit: StringName in [&"grove", &"frostfang", &"hauberk", &"scale", &"blacksteel", &"bone"]:
		_check(rig.equip_armor(kit) and rig.equip_leg_set(kit) and rig.equip_helmet(HELMETS.for_armor(kit)),
			"Equip %s on Smith" % kit)
		_check_kit(rig, kit, kit)
	_check(rig.set_equipment_visible(&"near_bracer", false) and rig.equip_armor(&"frostfang")
		and not rig.get_part(&"near_bracer").visible, "Changing Smith's armor respects hidden bracers")
	_check(rig.set_equipment_visible(&"near_bracer", true) and rig.equip_helmet(&"frostfang_helmet"),
		"Replace Bone chest and helmet with Frostfang")
	_check_kit(rig, &"frostfang", &"bone")
	_check_mixed_grips(rig)
	_check_all_grips(rig)
	rig.equip_armor(&"")
	_check(waist.visible and waist.texture == sash and rig.equipped_leg_set() == &"bone",
		"Unequipping the cuirass restores the sash over armored legs")
	rig.equip_leg_set(&"")
	rig.equip_helmet(&"")
	_check(waist.texture == sash and rig.get_part(&"torso").texture == body and rig.get_lower_leg(&"near").texture == legs
		and rig.get_part(&"head").texture == face and rig.get_part(&"hair_front").visible,
		"Removing gear restores Smith's clothes and appearance")
	for kit in GUARD_ONLY:
		rig.set_body_type(&"ember_guard")
		_check(waist.texture != sash, "Ember Guard keeps his own belt")
		_check(rig.equip_armor(kit) and rig.equip_leg_set(kit) and rig.equip_helmet(HELMETS.for_armor(kit)),
			"Ember Guard can equip the full %s set" % kit)
		_check_kit(rig, kit, kit)
		rig.set_body_type(&"smith")
		_check(rig.armor_id() == ARMOR.DEFAULT_ID and rig.equipped_leg_set() == LEGS.DEFAULT_ID
			and rig.helmet_id().is_empty() and rig.armor_rating() == 0
			and waist.texture == sash and rig.get_part(&"torso").texture == body and rig.get_lower_leg(&"near").texture == legs
			and rig.get_part(&"head").visible and rig.get_part(&"head").texture == face,
			"Switching to Smith removes the %s set, its appearance and all protection" % kit)
	for layer in ARMOR.OVERLAYS + HELMETS.LAYERS:
		var sprite := rig.get_part(layer)
		_check(not sprite.visible and sprite.texture == null, "No stale %s on the plain shirt" % layer)
	_check_all_grips(rig)
	rig.set_body_type(&"ember_guard")
	_check(rig.get_part(&"neck").visible and rig.get_part(&"near_hand").texture == original,
		"Ember Guard keeps his own neck and hands")
	rig.free()


func _check_all_grips(rig: EmberGuard) -> void:
	for item in rig.held_item_ids():
		for side in EmberGuard.SIDES:
			if not rig.item_fits_hand(side, item):
				continue
			rig.equip_hand(&"near", &"")
			rig.equip_hand(&"far", &"")
			_check(rig.equip_hand(side, item), "Equip %s in %s" % [item, side])
			rig.apply_motion_pose(rig.motion_base_pose())
			var prop := rig.get_part(side + "_item")
			var shared := not rig.two_handed_item().is_empty()
			_check(prop.visible and prop.texture == rig.held_item_info(item).icon, "Paint %s in %s" % [item, side])
			for hand in EmberGuard.SIDES:
				_check(rig.get_part(hand + "_hand").visible, "Show %s hand with %s" % [hand, item])
				if shared or hand == side:
					var socket := rig.two_hand_socket(hand) if shared else prop.global_position
					_check(socket.distance_to(rig.get_grip_point(hand).global_position) < .06,
						"Smith grips %s with %s" % [item, hand])
				for layer in ["hand", "thumb", "fingers"]:
					var sprite := rig.get_part(hand + "_" + layer)
					if sprite.visible:
						_check(sprite.texture.resource_path.contains("/smith/hands/"),
							"%s uses Smith's %s %s" % [item, hand, layer])
	rig.equip_hand(&"near", &"")
	rig.equip_hand(&"far", &"")
