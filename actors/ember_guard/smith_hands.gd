extends RefCounted
## Smith's hands. One wrist-to-grip axis registers the back, fingers and
## thumb of each grasp. The weapon shaft passes between these painted layers.

static var _hands := {
	&"near": {
		&"closed": _single(&"near", preload("res://actors/ember_guard/art/smith/hands/near-closed.png"),
			Vector2(102, 46), Vector2(113, 141)),
		&"support": _support(&"near", preload("res://actors/ember_guard/art/smith/hands/near-support.png"),
			Vector2(53.286465, 123.034508), Vector2(143.5, 184)),
		&"weapon_grip": _grasp(&"near", Vector2(44, 110), Vector2(142, 114.5), Vector2(164.5, 14.5),
			preload("res://actors/ember_guard/art/smith/hands/near-grip-palm.png"),
			preload("res://actors/ember_guard/art/smith/hands/near-grip-fingers.png"),
			preload("res://actors/ember_guard/art/smith/hands/near-grip-thumb.png")),
	},
	&"far": {
		&"closed": _single(&"far", preload("res://actors/ember_guard/art/smith/hands/far-closed.png"),
			Vector2(41, 106), Vector2(135, 96)),
		&"support": _support(&"far", preload("res://actors/ember_guard/art/smith/hands/far-support.png"),
			Vector2(57.072886, 124.478868), Vector2(198.5, 161)),
		&"rifle_support": _single(&"far", preload("res://actors/ember_guard/art/smith/hands/far-rifle-support.png"),
			Vector2(42, 104), Vector2(134, 68.5)),
		&"weapon_grip": _grasp(&"far", Vector2(37, 111), Vector2(131, 108), Vector2(166, 47),
			preload("res://actors/ember_guard/art/smith/hands/far-grip-palm.png"),
			preload("res://actors/ember_guard/art/smith/hands/far-grip-fingers.png"),
			preload("res://actors/ember_guard/art/smith/hands/far-grip-thumb.png")),
	},
}


# Use the original painted Smith fists at rest. The other poses share their
# skin geometry and sockets, with leather ending before the fingertips.
static var _gloves := {
	&"near": {
		&"closed": _single(&"near", preload("res://actors/ember_guard/art/smith/hands/near-gauntlet.png"),
			Vector2(23, 8), Vector2(26, 29)),
		&"weapon_grip": _glove(&"near", &"weapon_grip", Vector3(1, 0, 154)),
		&"support": _glove(&"near", &"support", Vector3(1, 0.39, 184)),
	},
	&"far": {
		&"closed": _single(&"far", preload("res://actors/ember_guard/art/smith/hands/far-gauntlet.png"),
			Vector2(9, 12), Vector2(26, 25)),
		&"weapon_grip": _glove(&"far", &"weapon_grip", Vector3(1, 0, 131)),
		&"support": _glove(&"far", &"support", Vector3(1, -0.25, 110)),
		&"rifle_support": _glove(&"far", &"rifle_support", Vector3(-0.15, -1, -86)),
	},
}


# The far hand stays fingerless. These two near gloves cover the fingers,
# with the plate painted across the back of Blacksteel's grasp.
static var _covered := {
	&"scale": _covered_glove(
		preload("res://actors/ember_guard/art/smith/hands/scale-gauntlet.png"),
		preload("res://actors/ember_guard/art/smith/hands/scale-support.png"),
		preload("res://actors/ember_guard/art/smith/hands/scale-grip-palm.png"),
		preload("res://actors/ember_guard/art/smith/hands/scale-grip-fingers.png")),
	&"blacksteel": _covered_glove(
		preload("res://actors/ember_guard/art/smith/hands/blacksteel-gauntlet.png"),
		preload("res://actors/ember_guard/art/smith/hands/blacksteel-support.png"),
		preload("res://actors/ember_guard/art/smith/hands/blacksteel-grip-palm.png"),
		preload("res://actors/ember_guard/art/smith/hands/blacksteel-grip-fingers.png")),
}


static func pose(side: StringName, style: StringName, glove: StringName) -> Dictionary:
	var poses: Dictionary = _hands[side] if glove.is_empty() else _gloves[side]
	if side == &"near" and _covered.has(glove):
		poses = _covered[glove]
	return poses.get(style, poses.weapon_grip)


static func _covered_glove(fist: Texture2D, support: Texture2D, palm: Texture2D, fingers: Texture2D) -> Dictionary:
	# All paint shares the existing wrist, ground contact and weapon sockets.
	var closed: Dictionary = _gloves.near.closed.duplicate(true)
	var brace: Dictionary = _hands.near.support.duplicate(true)
	var grip: Dictionary = _hands.near.weapon_grip.duplicate(true)
	closed.palm.texture = fist
	brace.palm.texture = support
	grip.palm.texture = palm
	grip.fingers.texture = fingers
	grip.thumb.texture = preload("res://actors/ember_guard/art/smith/hands/covered-grip-thumb.png")
	return {&"closed": closed, &"support": brace, &"weapon_grip": grip}


static func _glove(side: StringName, style: StringName, seam: Vector3) -> Dictionary:
	var leather := ShaderMaterial.new()
	leather.shader = preload("res://actors/ember_guard/art/smith/hands/leather.gdshader")
	leather.set_shader_parameter(&"seam", seam)
	return _hands[side][style].merged({&"leather": leather})


static func _single(side: StringName, texture: Texture2D, wrist: Vector2, grip: Vector2) -> Dictionary:
	return {palm = {
		texture = texture, units_per_px = 8.0 / wrist.distance_to(grip),
		pivot_px = wrist, end_px = grip, palm_center_px = grip, grip_px = grip,
		anatomical_hand = &"right" if side == &"near" else &"left",
		thumb_side = &"upper_far" if side == &"near" else &"upper_near",
		grip_axis_offset_deg = -81.8,
	}}


static func _support(side: StringName, texture: Texture2D, wrist: Vector2, contact: Vector2) -> Dictionary:
	# The lowest painted fingertip at the authored get-up pitch (22° / 47°).
	var hand := _single(side, texture, wrist, wrist + Vector2(96, 0))
	hand.palm.support_px = contact
	return hand


static func _grasp(side: StringName, wrist: Vector2, grip: Vector2, tip: Vector2,
		palm: Texture2D, fingers: Texture2D, thumb: Texture2D) -> Dictionary:
	var hand := _single(side, palm, wrist, grip)
	hand.fingers = hand.palm.merged({texture = fingers}, true)
	hand.thumb = hand.palm.merged({texture = thumb, thumb_tip_px = tip}, true)
	hand.thumb_order = &"behind_item" if side == &"near" else &"in_front_of_item"
	return hand
