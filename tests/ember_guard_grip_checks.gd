extends RefCounted

const POSITION_TOLERANCE := 0.03
const ANGLE_TOLERANCE := 0.01
const HANDS := [&"near", &"far"]
const GRIP_LAYERS := ["hand", "item", "thumb", "fingers"]
const BEHIND_ITEM := &"behind_item"
const IN_FRONT_OF_ITEM := &"in_front_of_item"
const ANATOMY := {
	&"near": [&"right", &"upper_far"],
	&"far": [&"left", &"upper_near"],
}
const CASE_ITEMS := [
	[&"falchion", &""], [&"", &"falchion"],
	[&"dagger", &""], [&"", &"dagger"],
	[], [&"falchion", &""], [&"", &""],
]


func run(rig: Node2D, bones: Dictionary, check: Callable) -> void:
	var has_api := (
		rig.has_method(&"grip_pose_count") and rig.has_method(&"set_grip_pose")
		and rig.has_method(&"equip_hand") and rig.has_method(&"set_hand_pose")
		and rig.has_method(&"get_grip_point") and rig.has_method(&"set_grip_depth")
		and rig.has_method(&"register_held_item") and rig.has_method(&"register_hand_pose")
	)
	check.call(has_api, "The character exposes a shared bilateral grip API")
	if not has_api:
		return
	_check_default(rig, check)
	_check_weapon_matrix(rig, check)
	_check_presets(rig, bones, check)
	_check_swaps(rig, bones, check)
	_check_registered_item(rig, bones, check)
	_check_thumb_registration(rig, bones, check)
	await _check_wrist_motion(rig, bones, check)
	_check_depth(rig, bones, check)
	rig.call(&"set_grip_pose", 0)


func _check_weapon_matrix(rig: Node2D, check: Callable) -> void:
	var catalog: Array = rig.call(&"held_item_ids").filter(
		func(id: StringName) -> bool:
			var info: Dictionary = rig.call(&"held_item_info", id)
			return not info.two_handed and not info.shield)
	check.call(catalog == [&"falchion", &"dagger", &"ruby_staff", &"crystal_staff", &"emerald_staff",
		&"pistol", &"smg", &"tesla", &"hand_launcher", &"sawed_off"],
		"One-handed weapons include the three off-hand staves", catalog)
	var before: StringName = rig.call(&"held_item", &"near")
	var off_choices := [&""] + catalog
	var main_choices := off_choices.duplicate()
	for staff: StringName in EmberGuard.STAFFS:
		check.call(not rig.call(&"equip_hand", &"near", staff) and rig.call(&"held_item", &"near") == before,
			"Reject %s in the main hand without replacing existing equipment" % staff, before)
		main_choices.erase(staff)
	var spans := {}
	var errors := []
	for near: StringName in main_choices:
		for far: StringName in off_choices:
			var equipped: bool = rig.call(&"equip_hand", &"near", near) and rig.call(&"equip_hand", &"far", far)
			for side: StringName in HANDS:
				var chosen := near if side == &"near" else far
				var edge: PackedVector2Array = rig.call(&"weapon_segment", side)
				var expected := 2 if chosen in [&"falchion", &"dagger"] else 0
				if not equipped or rig.call(&"held_item", side) != chosen or edge.size() != expected:
					errors.append([near, far, side])
				if edge.size() == 2:
					spans[chosen] = edge[0].distance_to(edge[1])
	check.call(errors.is_empty() and spans.get(&"dagger", INF) + 10.0 < spans.get(&"falchion", 0.0),
		"All legal one-handed combinations use only their registered melee edges", [errors, spans])
	rig.call(&"set_grip_pose", 0)


func _check_default(rig: Node2D, check: Callable) -> void:
	var states := _hands(rig)
	var near: Dictionary = states.get(&"near", {})
	var far: Dictionary = states.get(&"far", {})
	var ready: bool = near.get("item") == &"falchion" and near.get("pose") == &"weapon_grip"
	var unarmed: bool = far.get("item") == &"" and far.get("pose") in [&"closed", &"support"]
	check.call(ready and unarmed,
		"The one-handed starting guard arms the near hand and leaves the far hand free", states)


func _check_presets(rig: Node2D, bones: Dictionary, check: Callable) -> void:
	var count: int = rig.call(&"grip_pose_count")
	check.call(count >= CASE_ITEMS.size(), "The review exposes all seven grip arrangements", count)
	if count < CASE_ITEMS.size():
		return
	var state_errors := []
	var drawing_errors := []
	for index in CASE_ITEMS.size():
		rig.call(&"set_grip_pose", index)
		var states := _hands(rig)
		var near: Dictionary = states.get(&"near", {})
		var far: Dictionary = states.get(&"far", {})
		var items := [near.get("item"), far.get("item")]
		var correct: bool = items == CASE_ITEMS[index]
		if index == 4:
			correct = items[0] in [&"falchion", &"dagger"] and items[1] in [&"falchion", &"dagger"] and &"falchion" in items
		if index == 5:
			correct = correct and far.get("pose") == &"support"
		elif index == 6:
			correct = correct and near.get("pose") == &"closed"
		if not correct:
			state_errors.append([index, items, near.get("pose"), far.get("pose")])
		for side: StringName in HANDS:
			var defects := _hand_errors(rig, side, _wrist(bones, side), states.get(side, {}))
			if not defects.is_empty():
				drawing_errors.append([index, side, defects])
		var near_paint := _part(rig, &"near_hand")
		var far_paint := _part(rig, &"far_hand")
		if near_paint == null or far_paint == null or near_paint.texture == far_paint.texture:
			drawing_errors.append([index, "near and far hand art are not independent"])
	check.call(state_errors.is_empty(), "The seven review poses equip the intended hands and show open support and closed guard", state_errors)
	check.call(drawing_errors.is_empty(), "Both hands use their own unflipped art and align the wrist, grip, thumb and fingers with the actual painted layers", drawing_errors)


func _hand_errors(rig: Node2D, side: StringName, wrist: Bone2D, state: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	var anatomy: Array = ANATOMY[side]
	if state.get("anatomical_hand") != anatomy[0] or state.get("thumb_side") != anatomy[1]:
		errors.append("handedness")
	var back_id := _id(side, "hand")
	var item_id := _id(side, "item")
	var fingers_id := _id(side, "fingers")
	if [state.get("back_layer"), state.get("item_layer"), state.get("front_layer")] != [back_id, item_id, fingers_id]:
		errors.append("layer IDs")
	var back := _part(rig, back_id)
	var item := _part(rig, item_id)
	var fingers := _part(rig, fingers_id)
	var forearm := _part(rig, _id(side, "forearm"))
	var socket := wrist.get_node_or_null(^"WeaponSocket") as Marker2D
	var grip := socket.get_node_or_null(^"GripPoint") as Marker2D if socket != null else null
	var reported_grip := rig.call(&"get_grip_point", side) as Marker2D
	if grip == null or grip != reported_grip or back == null or item == null or fingers == null or forearm == null:
		errors.append("missing socket or art")
		return errors
	var spec := _spec(rig, back_id)
	var sleeve := _spec(rig, _id(side, "forearm"))
	if [spec.get("anatomical_hand"), spec.get("thumb_side")] != anatomy:
		errors.append("module anatomy")
	var palm := _painted_pixel(rig, back, spec.get("palm_center_px", Vector2.INF))
	var grip_point := rig.to_local(grip.global_position)
	var wrist_point := rig.to_local(wrist.global_position)
	var visible_wrist := _painted_pixel(rig, back, spec.get("pivot_px", Vector2.INF))
	var sleeve_end := _painted_pixel(rig, forearm, sleeve.get("end_px", Vector2.INF))
	if not _matches(wrist_point, visible_wrist) or not _matches(wrist_point, sleeve_end) or not _matches(wrist_point, state.get("wrist", Vector2.INF)):
		errors.append("wrist")
	if not _matches(palm, state.get("palm", Vector2.INF)) or not _matches(grip_point, state.get("grip", Vector2.INF)):
		errors.append("palm or grip")
	if not _painted_without_flip(back) or back.texture != spec.get("texture"):
		errors.append("back palm art")

	var held: StringName = state.get("item", &"")
	if held.is_empty():
		if item.is_visible_in_tree() or fingers.is_visible_in_tree():
			errors.append("empty hand hides item and fingers overlay")
	elif not _wrapped_item(rig, back, item, fingers, grip, spec, _spec(rig, item_id), _spec(rig, fingers_id), state):
		errors.append("item or fingers registration")
	if not _thumb_fits(rig, side, state, back, item, fingers):
		errors.append("thumb visibility, registration or layer order")
	return errors


func _wrapped_item(rig: Node2D, back: Sprite2D, item: Sprite2D, fingers: Sprite2D, grip: Marker2D,
		palm_spec: Dictionary, item_spec: Dictionary, finger_spec: Dictionary, state: Dictionary) -> bool:
	if not _painted_without_flip(item) or not _painted_without_flip(fingers):
		return false
	if back.get_parent() != item.get_parent() or item.get_parent() != fingers.get_parent():
		return false
	if not (back.get_index() < item.get_index() and item.get_index() < fingers.get_index()):
		return false
	var grip_point := rig.to_local(grip.global_position)
	var hand_grip := _painted_pixel(rig, back, palm_spec.get("grip_px", Vector2.INF))
	var hand_pivot := _painted_pixel(rig, back, palm_spec.get("pivot_px", Vector2.INF))
	var fingers_grip := _painted_pixel(rig, fingers, finger_spec.get("grip_px", Vector2.INF))
	var fingers_pivot := _painted_pixel(rig, fingers, finger_spec.get("pivot_px", Vector2.INF))
	var item_grip := _painted_pixel(rig, item, item_spec.get("pivot_px", Vector2.INF))
	var item_end := _painted_pixel(rig, item, item_spec.get("end_px", Vector2.INF))
	var item_axis := item_end - item_grip
	var axis_angle := item_axis.angle()
	var socket_axis := (rig.global_transform.affine_inverse() * grip.global_transform).x.angle()
	var expected_angle: float = state.get("angle", INF)
	var grip_turn := deg_to_rad(float(palm_spec.get("grip_axis_offset_deg", INF)))
	var visible_turn := (hand_grip - hand_pivot).angle_to(item_axis)
	return (
		state.get("pose") not in [&"", &"closed", &"support"] and item.texture == item_spec.get("texture")
		and fingers.texture == finger_spec.get("texture")
		and _matches(grip_point, hand_grip) and _matches(grip_point, fingers_grip) and _matches(grip_point, item_grip)
		and _matches(hand_pivot, fingers_pivot)
		and absf(angle_difference(axis_angle, socket_axis)) <= ANGLE_TOLERANCE
		and absf(angle_difference(axis_angle, expected_angle)) <= ANGLE_TOLERANCE
		and absf(angle_difference(visible_turn, grip_turn)) <= ANGLE_TOLERANCE
	)


func _thumb_fits(rig: Node2D, side: StringName, state: Dictionary, back: Sprite2D,
		item: Sprite2D, fingers: Sprite2D) -> bool:
	var thumb_id := _id(side, "thumb")
	var thumb := _part(rig, thumb_id)
	if thumb == null or state.get("thumb_layer") != thumb_id:
		return false
	var spec := _spec(rig, thumb_id)
	if state.get("item", &"") == &"" or spec.is_empty():
		return not thumb.is_visible_in_tree()
	if not _painted_without_flip(thumb) or thumb.texture != spec.get("texture"):
		return false
	var order: StringName = state.get("thumb_order", &"")
	if order not in [BEHIND_ITEM, IN_FRONT_OF_ITEM] or thumb.get_parent() != item.get_parent():
		return false
	var layered := (
		back.get_index() < thumb.get_index() and item.get_index() < fingers.get_index()
		and (thumb.get_index() > item.get_index()) == (order == IN_FRONT_OF_ITEM)
	)
	var wrist := _painted_pixel(rig, thumb, spec.get("pivot_px", Vector2.INF))
	var grip := _painted_pixel(rig, thumb, spec.get("grip_px", Vector2.INF))
	var tip_matches := true
	if spec.has("thumb_tip_px"):
		var tip := _painted_pixel(rig, thumb, spec.get("thumb_tip_px"))
		tip_matches = _matches(tip, state.get("thumb", Vector2.INF))
	return layered and tip_matches and _matches(wrist, state.get("wrist", Vector2.INF)) and _matches(grip, state.get("grip", Vector2.INF))


func _check_swaps(rig: Node2D, bones: Dictionary, check: Callable) -> void:
	rig.call(&"set_grip_pose", 4)
	var failures := []
	for side: StringName in HANDS:
		var other := _other_side(side)
		var arm := _wrist(bones, side).get_parent().get_parent() as Bone2D
		var before := _bone_transforms(bones)
		var stable_body := _bone_transforms(bones, arm)
		var untouched := _capture_hand(rig, other)
		for item: StringName in [&"dagger", &"falchion", &""]:
			var accepted: bool = rig.call(&"equip_hand", side, item)
			var active: Dictionary = _hands(rig).get(side, {})
			var fixed := _bone_transforms(bones, arm) == stable_body if item.is_empty() else _bone_transforms(bones) == before
			if not accepted or active.get("item") != item or not fixed or _capture_hand(rig, other) != untouched:
				failures.append([side, item, "changed gear, body or swap was rejected"])
			var defects := _hand_errors(rig, side, _wrist(bones, side), active)
			if not defects.is_empty():
				failures.append([side, item, defects])
		var empty := _capture_hand(rig, other)
		var free_art: Array[Texture2D] = []
		for pose: StringName in [&"support", &"closed"]:
			var posed: bool = rig.call(&"set_hand_pose", side, pose)
			var active: Dictionary = _hands(rig).get(side, {})
			if not posed or active.get("pose") != pose or active.get("item") != &"" or _capture_hand(rig, other) != empty or _bone_transforms(bones, arm) != stable_body:
				failures.append([side, pose, "free-hand pose did not stay independent"])
			free_art.append(_part(rig, _id(side, "hand")).texture)
		if free_art[0] == free_art[1]:
			failures.append([side, "support and closed pose share one texture"])
	check.call(failures.is_empty(), "Either hand swaps falchion, dagger and empty poses without changing the other hand or skeleton", failures)

	var near_dagger: bool = rig.call(&"equip_hand", &"near", &"dagger")
	var far_dagger: bool = rig.call(&"equip_hand", &"far", &"dagger")
	rig.call(&"set_stance", 2)
	var changed := _hands(rig)
	var retained: bool = near_dagger and far_dagger and changed.get(&"near", {}).get("item") == &"dagger" and changed.get(&"far", {}).get("item") == &"dagger"
	for side: StringName in HANDS:
		retained = retained and _hand_errors(rig, side, _wrist(bones, side), changed.get(side, {})).is_empty()
	check.call(retained, "Both hands keep their daggers through a stance change", changed)


func _check_registered_item(rig: Node2D, bones: Dictionary, check: Callable) -> void:
	rig.call(&"set_grip_pose", 4)
	var image := Image.create_empty(24, 14, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	var replacement := ImageTexture.create_from_image(image)
	var id := &"grip_regression_prop"
	var registered: bool = rig.call(&"register_held_item", id, replacement, Vector2(4, 9), Vector2(20, 3), 0.7)
	var before := _bone_transforms(bones)
	var failures := []
	for side: StringName in HANDS:
		var untouched := _capture_hand(rig, _other_side(side))
		var equipped: bool = rig.call(&"equip_hand", side, id)
		var active: Dictionary = _hands(rig).get(side, {})
		var art := _part(rig, _id(side, "item"))
		var defects := _hand_errors(rig, side, _wrist(bones, side), active)
		if not equipped or art.texture != replacement or not defects.is_empty() or _capture_hand(rig, _other_side(side)) != untouched:
			failures.append([side, defects])
	check.call(registered and failures.is_empty() and _bone_transforms(bones) == before,
		"A newly registered item with its own grip coordinates fits both hands without changing their pose", failures)
	_check_registered_hand(rig, bones, id, check)


func _check_registered_hand(rig: Node2D, bones: Dictionary, item: StringName, check: Callable) -> void:
	var palm := _spec(rig, &"near_hand").duplicate(true)
	var overlay := _spec(rig, &"near_fingers").duplicate(true)
	palm.texture = ImageTexture.create_from_image(palm.texture.get_image())
	overlay.texture = ImageTexture.create_from_image(overlay.texture.get_image())
	var style := &"grip_regression_alternate"
	var wrong_hand: bool = rig.call(&"register_hand_pose", &"far", style, palm, overlay)
	var registered: bool = rig.call(&"register_hand_pose", &"near", style, palm, overlay)
	var before := _bone_transforms(bones)
	var untouched := _capture_hand(rig, &"far")
	var equipped: bool = rig.call(&"equip_hand", &"near", item, style)
	var active: Dictionary = _hands(rig).get(&"near", {})
	var defects := _hand_errors(rig, &"near", _wrist(bones, &"near"), active)
	var near_paint := _part(rig, &"near_hand")
	var fingers := _part(rig, &"near_fingers")
	var thumb := _part(rig, &"near_thumb")
	var fitted: bool = active.get("pose") == style and near_paint.texture == palm.texture and fingers.texture == overlay.texture
	check.call(not wrong_hand and registered and equipped and fitted and defects.is_empty()
		and thumb != null and not thumb.is_visible_in_tree()
		and _capture_hand(rig, &"far") == untouched and _bone_transforms(bones) == before,
		"An alternate palm and overlay register only for their anatomical hand and fit the same item contract", defects)


func _check_thumb_registration(rig: Node2D, bones: Dictionary, check: Callable) -> void:
	rig.call(&"set_grip_pose", 4)
	var near_thumb := _part(rig, &"near_thumb")
	var far_thumb := _part(rig, &"far_thumb")
	var states := _hands(rig)
	var separate: bool = (
		near_thumb != null and far_thumb != null and _painted_without_flip(near_thumb)
		and _painted_without_flip(far_thumb) and near_thumb.texture != far_thumb.texture
		and states.get(&"near", {}).get("thumb_order") == BEHIND_ITEM
		and states.get(&"far", {}).get("thumb_order") == IN_FRONT_OF_ITEM
	)
	check.call(separate, "The native pair uses independently painted thumbs behind the near grip and over the far grip")
	if not separate:
		return
	var failures := []
	for side: StringName in HANDS:
		var palm := _spec(rig, _id(side, "hand"))
		var fingers := _spec(rig, _id(side, "fingers"))
		var thumb := _spec(rig, _id(side, "thumb")).duplicate(true)
		var thumb_paint: Texture2D = thumb.texture
		thumb.texture = ImageTexture.create_from_image(thumb_paint.get_image())
		var misaligned := thumb.duplicate(true)
		misaligned.pivot_px += Vector2.RIGHT
		var invalid: bool = rig.call(&"register_hand_pose", side, &"misaligned_thumb", palm, fingers, misaligned, BEHIND_ITEM)
		var unspecified: bool = rig.call(&"register_hand_pose", side, &"unspecified_thumb", palm, fingers, thumb)
		var before := _bone_transforms(bones)
		var other := _other_side(side)
		var untouched := _capture_hand(rig, other)
		for order: StringName in [BEHIND_ITEM, IN_FRONT_OF_ITEM]:
			var style := StringName("alternate_thumb_" + str(order))
			var added: bool = rig.call(&"register_hand_pose", side, style, palm, fingers, thumb, order)
			var equipped: bool = rig.call(&"equip_hand", side, &"dagger", style)
			var state: Dictionary = _hands(rig).get(side, {})
			var defects := _hand_errors(rig, side, _wrist(bones, side), state)
			if invalid or unspecified or not added or not equipped or state.get("thumb_order") != order or not defects.is_empty():
				failures.append([side, order, invalid, unspecified, added, equipped, defects])
			if _bone_transforms(bones) != before or _capture_hand(rig, other) != untouched:
				failures.append([side, order, "changed the skeleton or other hand"])
		var visible_thumb := _part(rig, _id(side, "thumb"))
		var emptied: bool = rig.call(&"equip_hand", side, &"")
		var hidden := not visible_thumb.is_visible_in_tree()
		var restored: bool = rig.call(&"equip_hand", side, &"dagger", &"alternate_thumb_in_front_of_item")
		var restored_hand: Dictionary = _hands(rig).get(side, {})
		if not emptied or not hidden or not restored or visible_thumb.texture != thumb.texture:
			failures.append([side, "custom thumb visibility after switching to an empty hand"])
		elif not _hand_errors(rig, side, _wrist(bones, side), restored_hand).is_empty():
			failures.append([side, "custom thumb placement after re-equipping"])
	check.call(failures.is_empty(), "Either hand can register both thumb depth choices without moving the grip or the other hand", failures)


func _check_wrist_motion(rig: Node2D, bones: Dictionary, check: Callable) -> void:
	var failures := []
	for side: StringName in HANDS:
		rig.call(&"set_grip_pose", 4)
		var wrist := _wrist(bones, side)
		var other := _other_side(side)
		var held := _part(rig, _id(side, "item"))
		var before := held.global_position
		var untouched := _capture_hand(rig, other)
		wrist.rotation += 0.19
		await rig.get_tree().process_frame
		var active: Dictionary = _hands(rig).get(side, {})
		var defects := _hand_errors(rig, side, wrist, active)
		if held.global_position.distance_to(before) <= POSITION_TOLERANCE or _capture_hand(rig, other) != untouched or not defects.is_empty():
			failures.append([side, defects])
		var animated_pose := _bone_transforms(bones)
		var swapped: bool = rig.call(&"equip_hand", side, &"dagger")
		active = _hands(rig).get(side, {})
		defects = _hand_errors(rig, side, wrist, active)
		if not swapped or _bone_transforms(bones) != animated_pose or _capture_hand(rig, other) != untouched or not defects.is_empty():
			failures.append([side, "equipment swap at rotated wrist", defects])
	check.call(failures.is_empty(), "Both grip stacks follow wrist motion, and replacing an item preserves the current pose", failures)


func _check_depth(rig: Node2D, bones: Dictionary, check: Callable) -> void:
	var failures := []
	for side: StringName in HANDS:
		rig.call(&"set_grip_pose", 4)
		var before := _bone_transforms(bones)
		var torso := _part(rig, &"torso")
		var item := _part(rig, _id(side, "item"))
		var foreground := item.get_index() > torso.get_index()
		var torso_depth := _depth(rig, &"torso")
		var grip_depth_changed: bool = rig.call(&"set_grip_depth", side, torso_depth + (-10 if foreground else 10))
		var active: Dictionary = _hands(rig).get(side, {})
		if not grip_depth_changed or not _grip_paint_crossed(rig, side, torso, not foreground):
			failures.append([side, "grip depth"])
		if _bone_transforms(bones) != before or not _hand_errors(rig, side, _wrist(bones, side), active).is_empty():
			failures.append([side, "grip depth changed grip alignment or bones"])
		var thumb_id := _id(side, "thumb")
		var requested_depth := torso_depth + (10 if foreground else -10)
		var thumb_depth_changed: bool = rig.call(&"set_layer", thumb_id, requested_depth)
		active = _hands(rig).get(side, {})
		if not thumb_depth_changed or _depth(rig, thumb_id) != requested_depth or not _grip_paint_crossed(rig, side, torso, foreground):
			failures.append([side, "thumb layer"])
		if _bone_transforms(bones) != before or not _hand_errors(rig, side, _wrist(bones, side), active).is_empty():
			failures.append([side, "thumb layer changed grip alignment or bones"])
	check.call(failures.is_empty(), "Both grip depth and explicit thumb depth move the whole grip stack without reparenting or breaking alignment", failures)


func _grip_paint_crossed(rig: Node2D, side: StringName, torso: Sprite2D, in_front: bool) -> bool:
	for suffix: String in GRIP_LAYERS:
		var layer := _part(rig, _id(side, suffix))
		if layer == null or (layer.get_index() > torso.get_index()) != in_front:
			return false
	return true


func _hands(rig: Node2D) -> Dictionary:
	var view: Dictionary = rig.call(&"diagnostics")
	return view.get("hands", {})


func _capture_hand(rig: Node2D, side: StringName) -> Array:
	var state: Dictionary = _hands(rig).get(side, {})
	var snapshot: Array = [state.duplicate(true)]
	for suffix: String in GRIP_LAYERS:
		var part := _part(rig, _id(side, suffix))
		if part != null:
			snapshot.append([part.texture, part.global_transform if part.visible else null, part.visible])
	return snapshot


func _bone_transforms(bones: Dictionary, excluded: Bone2D = null) -> Dictionary:
	var transforms := {}
	for id: StringName in bones:
		var bone: Bone2D = bones[id]
		if excluded != null and (bone == excluded or excluded.is_ancestor_of(bone)):
			continue
		transforms[id] = [bone.get_parent(), bone.global_transform]
	return transforms


func _depth(rig: Node2D, id: StringName) -> int:
	var view: Dictionary = rig.call(&"diagnostics")
	for layer: Dictionary in view.get("layers", []):
		if layer.get("id") == id:
			return layer.get("z", 0)
	return 0


func _wrist(bones: Dictionary, side: StringName) -> Bone2D:
	return bones[&"NearHand"] if side == &"near" else bones[&"FarHand"]


func _other_side(side: StringName) -> StringName:
	return &"far" if side == &"near" else &"near"


func _id(side: StringName, suffix: String) -> StringName:
	return StringName(str(side) + "_" + suffix)


func _part(rig: Node2D, id: StringName) -> Sprite2D:
	return rig.call(&"get_part", id) as Sprite2D


func _spec(rig: Node2D, id: StringName) -> Dictionary:
	return rig.call(&"module_spec", id)


func _painted_without_flip(sprite: Sprite2D) -> bool:
	return sprite.texture != null and sprite.is_visible_in_tree() and not sprite.flip_h and not sprite.flip_v and sprite.scale.x > 0.0 and sprite.scale.y > 0.0


func _painted_pixel(rig: Node2D, sprite: Sprite2D, pixel: Vector2) -> Vector2:
	return rig.to_local(sprite.to_global(sprite.offset + pixel)) if pixel.is_finite() else Vector2.INF


func _matches(first: Vector2, second: Vector2) -> bool:
	return first.is_finite() and second.is_finite() and first.distance_to(second) <= POSITION_TOLERANCE
