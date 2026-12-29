extends SceneTree
## Switch the live figure from each menu using its actual clickable bounds.

const MAIN := preload("res://game/Main.tscn")
const Inventory := preload("res://game/guard_inventory.gd")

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
	_check(guard.body_type() == &"ember_guard", "A fresh character uses the original rig")
	_check(yard.request_attack(), "Start an attack with the starter dagger")
	yard.tick(.07, Vector2.ZERO, false)
	var attack := yard.motion.attack_name() as StringName
	yard._open_inventory()
	await process_frame
	var worn := bag.pack.worn.duplicate()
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
	_check(stand.set_preview_mode(&"run") and stand.select_item(&"armor", &"grove"), "Equip armor on Smith")
	_click(stand._bodies.buttons.ember_guard)
	_check(guard.body_type() == &"ember_guard" and stand._preview._figure.body_type() == &"ember_guard"
		and not stand.get_node(^"%SmithCaption").visible
		and stand.preview_mode() == &"run" and guard.armor_id() == &"grove" and guard.helmet_id() == &"grove_helmet",
		"Switching back restores the selected outfit without interrupting the preview")
	stand.close()

	bag.touch_mode = true
	yard._open_inventory()
	await process_frame
	_click(bag._bodies.buttons.smith)
	_check(bag._bodies.buttons.smith.size.y >= 50 and guard.body_type() == &"smith" and guard.armor_rating() == 17,
		"The touch control switches body and keeps the selected gear's protection")
	bag.close()
	yard.start_coop()
	yard.party.join(2)
	var guest: Dictionary = yard.party.guests[2]
	yard.party.command([2, "action", "inventory"])
	await process_frame
	_click(guest.inventory._bodies.buttons.smith, 2)
	_check(guest.rig.body_type() == &"smith" and guest.inventory._preview._figure.body_type() == &"smith",
		"The guest can select Smith with a remote pointer")
	_click(guest.inventory._bodies.buttons.ember_guard, 2)
	_check(guest.rig.body_type() == &"ember_guard" and guard.body_type() == &"smith",
		"Changing guest appearance leaves the host untouched")
	yard.party.command([2, "action", "close"])
	yard.free()
	print("Smith menu failures: %d" % failures)
	quit(int(failures > 0))


func _check_outfit() -> void:
	var rig := preload("res://actors/ember_guard/EmberGuard.tscn").instantiate() as EmberGuard
	root.add_child(rig)
	rig.equip_hand(&"near", &"")
	var original := rig.get_part(&"near_hand").texture
	rig.set_body_type(&"smith")
	var body := rig.get_part(&"torso").texture
	var legs := rig.get_lower_leg(&"near").texture
	var face := rig.get_part(&"head").texture
	_check(body.resource_path.ends_with("/plain/torso.png") and legs.resource_path.ends_with("/plain/near-lower-leg.png")
		and not rig.get_part(&"near_pauldron").visible and rig.get_part(&"hair_front").visible,
		"Smith starts in plain clothes with his face and hair visible")
	rig.equip_armor(&"forge")
	_check(rig.get_part(&"near_pauldron").visible and rig.get_lower_leg(&"near").texture == legs
		and rig.get_part(&"head").texture == face, "Chest armor leaves the boots and head alone")
	rig.equip_leg_set(&"forge")
	rig.equip_helmet(&"forge_helmet")
	_check(rig.get_part(&"head").texture.resource_path.ends_with("/smith/helm.png")
		and not rig.get_part(&"hair_front").visible and rig.get_lower_leg(&"near").texture != legs,
		"Forge helmet and armored boots remain available")
	rig.equip_armor(&"")
	rig.equip_leg_set(&"")
	rig.equip_helmet(&"")
	_check(rig.get_part(&"torso").texture == body and rig.get_lower_leg(&"near").texture == legs
		and rig.get_part(&"head").texture == face and rig.get_part(&"hair_front").visible,
		"Removing gear restores Smith's clothes and appearance")
	for item in rig.held_item_ids():
		for side in EmberGuard.SIDES:
			if not rig.item_fits_hand(side, item):
				continue
			rig.equip_hand(&"near", &"")
			rig.equip_hand(&"far", &"")
			_check(rig.equip_hand(side, item), "Equip %s in %s" % [item, side])
			for hand in EmberGuard.SIDES:
				for layer in ["hand", "thumb", "fingers"]:
					var sprite := rig.get_part(hand + "_" + layer)
					if sprite.visible:
						_check(sprite.texture.resource_path.contains("/smith/hands/"),
							"%s uses Smith's %s %s" % [item, hand, layer])
	rig.equip_hand(&"near", &"")
	rig.equip_hand(&"far", &"")
	rig.set_body_type(&"ember_guard")
	_check(rig.get_part(&"neck").visible and rig.get_part(&"near_hand").texture == original,
		"Ember Guard keeps his own neck and hands")
	rig.free()
