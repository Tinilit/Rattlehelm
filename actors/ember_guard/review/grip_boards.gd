extends "res://actors/ember_guard/review/polish_boards.gd"

const GRIP_DEPTH_NAMES := {
	&"back_layer": "Palm", &"thumb_layer": "Thumb", &"item_layer": "Item", &"front_layer": "Fingers",
}
const HAND_SIDES: Array[StringName] = [&"near", &"far"]
const CLOSE_ZOOM := 4.35
const THUMB_ZOOM := 5.5


func save_grips(guard: PackedScene, count: int, directory: String) -> Error:
	if count < 1:
		return ERR_INVALID_DATA
	var error := DirAccess.make_dir_recursive_absolute(directory)
	if error != OK:
		return error
	var checks := await _sample_family(guard, &"grip", count, 0, true)
	error = await _save(_default_stance(checks[0]), directory.path_join("ember-guard-one-hand-stance.png"))
	if error != OK:
		return error
	error = await _save(_contact_sheet(checks), directory.path_join("ember-guard-grip-checks.png"))
	if error != OK:
		return error
	error = await _save(_hand_details(checks), directory.path_join("ember-guard-grip-closeups.png"))
	if error != OK or checks.size() < 2:
		return error
	return await _save(_thumb_details(checks[0], checks[1]), directory.path_join("ember-guard-thumb-order.png"))


func _default_stance(pose: Dictionary) -> SubViewport:
	var board := _page(Vector2i(1148, 565), "Ember Guard · One-handed combat stance",
		"Near-hand sword and free far hand · the default pose used in the Training Yard")
	var paper: Control = board.get_node(^"Paper")
	var titles := ["Game scale · 1×", "Enlarged · 2×", "Silhouette · 2×"]
	for index: int in range(titles.size()):
		var x := 20 + 372 * index
		line_label(paper, titles[index], Vector2(x, 103), 17, HEADER)
		_tile(paper, pose, Rect2(x, 132, 364, 411), 1.0 if index == 0 else 2.0,
			DARK_STAGE if index < 2 else LIGHT_STAGE, &"silhouette" if index == 2 else &"artwork")
	return board


func _contact_sheet(poses: Array[Dictionary]) -> SubViewport:
	var columns := 4
	var rows := ceili(float(poses.size()) / columns)
	var board := _page(Vector2i(1472, 109 + rows * 417), "Ember Guard · Grip checks",
		"Native static poses · same camera, floor, and magnification")
	var paper: Control = board.get_node(^"Paper")
	for index: int in range(poses.size()):
		var pose := poses[index]
		var snapshot: Dictionary = pose["snapshot"]
		var row := index / columns
		var row_length := mini(poses.size() - row * columns, columns)
		var x := 20 + 362 * (index % columns) + (columns - row_length) * 181
		var y := 105 + 417 * row
		line_label(paper, _stance_name(snapshot, index), Vector2(x, y), 17, HEADER)
		_tile(paper, pose, Rect2(x, y + 28, 346, 366), 1.8, LIGHT_STAGE, &"artwork")
	return board


func _hand_details(poses: Array[Dictionary]) -> SubViewport:
	var board := _page(Vector2i(1472, 153 + 248 * poses.size()), "Ember Guard · Wrist and thumb details",
		"4.35× · artwork paired with actual layer colors and socket positions")
	var paper: Control = board.get_node(^"Paper")
	_depth_legend(paper)
	var titles := ["Near hand · artwork", "Near hand · depth and sockets", "Far hand · artwork", "Far hand · depth and sockets"]
	for column: int in range(titles.size()):
		line_label(paper, titles[column], Vector2(20 + column * 362, 113), 17, HEADER)
	for index: int in range(poses.size()):
		var capture := poses[index]
		var snapshot: Dictionary = capture["snapshot"]
		var hands: Dictionary = snapshot.get("hands", {})
		var y := 150 + index * 248
		line_label(paper, _stance_name(snapshot, index), Vector2(20, y), 16)
		for side_index: int in range(HAND_SIDES.size()):
			var side := HAND_SIDES[side_index]
			var hand: Dictionary = hands.get(side, {})
			var x := 20 + side_index * 724
			var artwork := Rect2(x, y + 25, 346, 187)
			var colored := Rect2(x + 362, y + 25, 346, 187)
			_grip_closeups(paper, capture, hand, artwork, colored, CLOSE_ZOOM)
			line_label(paper, hand_label(hand), Vector2(x, y + 218), 14, SUBDUED)
			line_label(paper, _depth_label(snapshot, hand), Vector2(colored.position.x, y + 218), 13, SUBDUED)
	return board


func _thumb_details(near_pose: Dictionary, far_pose: Dictionary) -> SubViewport:
	var board := _page(Vector2i(1392, 724), "Ember Guard · Thumb placement",
		"Default right-hand grip and left-hand equipment check · each thumb is a separate painted layer")
	var paper: Control = board.get_node(^"Paper")
	_depth_legend(paper)
	line_label(paper, "Game scale · 1×", Vector2(20, 113), 17, HEADER)
	line_label(paper, "Wrist and handle · 5.5×", Vector2(285, 113), 17, HEADER)
	line_label(paper, "Painted layers and sockets · 5.5×", Vector2(828, 113), 17, HEADER)
	var poses := [near_pose, far_pose]
	for index: int in range(poses.size()):
		var pose: Dictionary = poses[index]
		var snapshot: Dictionary = pose["snapshot"]
		var side := HAND_SIDES[index]
		var hand: Dictionary = snapshot.get("hands", {}).get(side, {})
		var y := 150 + index * 278
		line_label(paper, String(snapshot.get("name", "")), Vector2(20, y), 16)
		line_label(paper, thumb_label(hand), Vector2(285, y), 16)
		_tile(paper, pose, Rect2(20, y + 27, 249, 222), 1.0, DARK_STAGE, &"artwork")
		_grip_closeups(paper, pose, hand, Rect2(285, y + 27, 527, 222), Rect2(828, y + 27, 544, 222), THUMB_ZOOM)
		line_label(paper, _depth_label(snapshot, hand), Vector2(828, y + 253), 14, SUBDUED)
	return board


func _grip_closeups(paper: Control, capture: Dictionary, hand: Dictionary,
		artwork: Rect2, colored: Rect2, zoom: float) -> void:
	var wrist: Vector2 = hand.get("wrist", Vector2.ZERO)
	var grip: Vector2 = hand.get("grip", wrist)
	var focus := wrist.lerp(grip, 0.62)
	_tile(paper, capture, artwork, zoom, LIGHT_STAGE, &"close_up", focus)
	var depth := {"texture": capture["colored"], "snapshot": capture["snapshot"]}
	var detail := _tile(paper, depth, colored, zoom, LIGHT_STAGE, &"close_up", focus)
	var origin := colored.size * 0.5 - focus * zoom
	_marker(detail, origin + wrist * zoom, false)
	if StringName(hand.get("item", &"")) != &"":
		_marker(detail, origin + grip * zoom, true)


func _depth_legend(paper: Control) -> void:
	var x := 22.0
	for role: StringName in PALETTE.GRIP_LABELS:
		var swatch := ColorRect.new()
		swatch.position = Vector2(x, 91)
		swatch.size = Vector2(13, 13)
		swatch.color = PALETTE.GRIP_COLORS[role]
		paper.add_child(swatch)
		line_label(paper, PALETTE.GRIP_LABELS[role], Vector2(x + 18, 87), 14)
		x += 130.0
	_marker(paper, Vector2(x + 8, 97), false, INK)
	line_label(paper, "Wrist", Vector2(x + 21, 87), 14)
	_marker(paper, Vector2(x + 87, 97), true, INK)
	line_label(paper, "GripPoint", Vector2(x + 101, 87), 14)


func _marker(parent: Control, point: Vector2, diamond: bool, color := PAPER) -> void:
	var marker := Panel.new()
	marker.position = point - Vector2(5, 5)
	marker.size = Vector2(10, 10)
	marker.pivot_offset = Vector2(5, 5)
	marker.rotation = PI * 0.25 if diamond else 0.0
	var style := StyleBoxFlat.new()
	style.draw_center = false
	style.border_color = color
	style.set_border_width_all(2)
	style.set_corner_radius_all(0 if diamond else 5)
	style.shadow_color = Color("392c24")
	style.shadow_size = 1
	marker.add_theme_stylebox_override(&"panel", style)
	parent.add_child(marker)


func _layer_material(id: StringName, snapshot: Dictionary) -> Material:
	return _palette.grip_material_for(id, snapshot.get("hands", {}))


func _depth_label(snapshot: Dictionary, hand: Dictionary) -> String:
	var labels := {}
	for role: StringName in GRIP_DEPTH_NAMES:
		labels[hand.get(role, &"")] = GRIP_DEPTH_NAMES[role]
	var values := PackedStringArray()
	for layer: Dictionary in snapshot.get("layers", []):
		var id: StringName = layer["id"]
		if labels.has(id):
			values.append("%s %d" % [labels[id], layer["z"]])
	return "  →  ".join(values)


static func thumb_label(hand: Dictionary) -> String:
	match hand.get("thumb_order", &""):
		&"behind_item": return "Thumb behind handle"
		&"in_front_of_item": return "Thumb in front of handle"
	return ""


static func hand_label(hand: Dictionary) -> String:
	var item := String(hand.get("item", ""))
	var label := item.capitalize() if not item.is_empty() else String(hand.get("pose", "")).capitalize()
	var anatomical_hand := String(hand.get("anatomical_hand", "")).capitalize()
	return "%s · %s" % [anatomical_hand, label] if not anatomical_hand.is_empty() else label
