extends "res://actors/ember_guard/review/damage_review_boards.gd"

const RECOVERY_HEADERS := ["Grounded", "Early brace", "Weight transfer", "Hips rise", "Guard restored"]


func save_review_set(before: String, current: String, output: String) -> Error:
	var error := DirAccess.make_dir_recursive_absolute(output)
	if error != OK:
		return error
	for id: String in ATTACK_NAMES:
		var old := _read(before.path_join(id))
		var new := _read(current.path_join(id))
		if old.is_empty() or new.is_empty():
			return ERR_FILE_NOT_FOUND
		var name := id + "-slash-contact.png" if id != "thrust" else "thrust-contact.png"
		error = await _save(_attack(ATTACK_NAMES[id], old, new, "e01e011", id == "overhead"), output.path_join(name))
		if error != OK:
			return error
	var old_recovery := _read(before.path_join("knockdown"))
	var recovery := _read(current.path_join("knockdown"))
	var dual := _read(current.path_join("dual-knockdown"))
	var death := _read(current.path_join("fatal"))
	var cycle := _read(current.path_join("yard-cycle"))
	var gameplay := _read(current.path_join("yard-gameplay"))
	if [old_recovery, recovery, dual, death, cycle, gameplay].any(func(capture: Dictionary) -> bool: return capture.is_empty()):
		return ERR_FILE_NOT_FOUND
	error = await _save(_get_up(old_recovery, recovery, dual), output.path_join("get-up-comparison.png"))
	if error != OK:
		return error
	error = await _save(_dead_pose(death), output.path_join("dead-final-pose.png"))
	if error != OK:
		return error
	error = await _save(_combat_cycle(cycle), output.path_join("combat-cycle.png"))
	if error != OK:
		return error
	return await _save(_gameplay(gameplay), output.path_join("training-yard-gameplay.png"))


func _get_up(old: Dictionary, current: Dictionary, dual: Dictionary) -> SubViewport:
	var board := _page(Vector2i(1463, 1228), "Get up · support and recovery",
		"Native e01e011 and current rig · matched one-sword poses and the separate dual-wield rise")
	var paper: Control = board.get_node(^"Paper")
	var stages := [old, current, current, dual]
	var titles := ["Before · one sword", "After · one sword", "After · skeleton, palms and boot support", "After · dual-wield rise"]
	var center := Vector2(431, 207)
	for column: int in range(RECOVERY_HEADERS.size()):
		line_label(paper, RECOVERY_HEADERS[column], Vector2(20 + column * 289, 97), 17)
	for row: int in range(stages.size()):
		var capture: Dictionary = stages[row]
		var indices := _recovery_frames(capture)
		var y := 132 + row * 268
		line_label(paper, titles[row], Vector2(20, y), 16, HEADER)
		for column: int in range(indices.size()):
			var x := 20 + column * 289
			var selection := _selection(capture, indices[column])
			var area := Rect2(x, y + 25, 277, 207)
			var frame := _tile(paper, selection, area, center, 0.66, row >= 2)
			if row >= 2:
				_hand_contact(frame, selection.row, center, 0.66)
			line_label(paper, _recovery_label(selection.row), Vector2(x, y + 236), 13, SUBDUED)
	line_label(paper, "Gold diamond  painted palm contact · coral and blue  sole support", Vector2(20, 1204), 14, SUBDUED)
	return board


func _recovery_frames(capture: Dictionary) -> Array[int]:
	var brace := _state_frame(capture, &"get_up", 0.35)
	var transfer := _state_frame(capture, &"get_up", 0.41)
	var hand_only: Array[int] = []
	var hand_and_boots: Array[int] = []
	for index: int in range(capture.rows.size()):
		var row: Dictionary = capture.rows[index]
		if row.state != &"get_up" or row.pose.get("hand_contact", {}).is_empty():
			continue
		var contacts: Array = row.pose.contacts
		if contacts.all(func(contact: Dictionary) -> bool: return contact.get("planted", false)):
			hand_and_boots.append(index)
		else:
			hand_only.append(index)
	if not hand_only.is_empty():
		brace = hand_only[hand_only.size() / 2]
	if not hand_and_boots.is_empty():
		transfer = hand_and_boots.front()
	return [
		_state_frame(capture, &"grounded", 0.85),
		brace,
		transfer,
		_state_frame(capture, &"get_up", 0.65),
		capture.rows.size() - 2,
	]


func _recovery_label(row: Dictionary) -> String:
	if row.state == &"get_up":
		return "%d ms into Get Up" % roundi(float(row.state_time) * 1000)
	return String(row.state).capitalize()


func _hand_contact(frame: Control, row: Dictionary, center: Vector2, zoom: float) -> void:
	var contact: Variant = row.pose.get("hand_contact", {})
	if not contact is Dictionary or contact.is_empty():
		return
	var point: Variant = contact.get("point")
	if not point is Vector2:
		return
	var canvas: Transform2D = Transform2D(0.0, Vector2.ONE * zoom, 0.0, frame.size * 0.5 - center * zoom) * row.transform
	var marker := Line2D.new()
	var screen: Vector2 = canvas * point
	marker.points = PackedVector2Array([screen + Vector2(-6, 0), screen + Vector2(0, -6),
		screen + Vector2(6, 0), screen + Vector2(0, 6), screen + Vector2(-6, 0)])
	marker.width = 2.0
	marker.default_color = Color("f5c366")
	marker.antialiased = true
	frame.add_child(marker)


func _dead_pose(death: Dictionary) -> SubViewport:
	var board := _page(Vector2i(1463, 615), "Death · final grounded pose",
		"Native terminal pose · closed expression, resting limbs, sword grip and floor support")
	var paper: Control = board.get_node(^"Paper")
	var item := _selection(death, _state_frame(death, &"dead", 0.70))
	line_label(paper, "Final art · 2×", Vector2(20, 97), 18, HEADER)
	line_label(paper, "Skeleton and floor · 2×", Vector2(748, 97), 18, HEADER)
	_tile(paper, item, Rect2(20, 130, 709, 290), Vector2(403, 276), 1.25)
	_tile(paper, item, Rect2(748, 130, 695, 290), Vector2(403, 276), 1.25, true)
	line_label(paper, "Close view · resting head, glove and sword", Vector2(20, 436), 15, HEADER)
	_tile(paper, item, Rect2(20, 464, 1423, 128), Vector2(409, 316), 1.65)
	return board


func _combat_cycle(capture: Dictionary) -> SubViewport:
	var board := _page(Vector2i(1463, 735), "Training Yard · full combat cycle",
		"Actual confirmed heavy hit against the training opponent · hit, fall, grounded wait and recovered control")
	var paper: Control = board.get_node(^"Paper")
	var labels := ["Confirmed impact", "Airborne recoil", "Grounded", "Get up", "Guard restored"]
	var indices := [
		_state_frame(capture, &"airborne_knockback", 0.0, true),
		_state_frame(capture, &"airborne_knockback", 0.49, true),
		_state_frame(capture, &"grounded", 0.55, true),
		_state_frame(capture, &"get_up", 0.59, true),
		capture.rows.size() - 3,
	]
	var center := Vector2(659, 427)
	var zoom := 0.9
	for column: int in range(labels.size()):
		var x := 20 + column * 289
		var item := _selection(capture, indices[column])
		line_label(paper, labels[column], Vector2(x, 97), 17, HEADER)
		_tile(paper, item, Rect2(x, 129, 277, 247), center, zoom)
		_tile(paper, item, Rect2(x, 400, 277, 247), center, zoom, true)
		line_label(paper, _moment(item.row.target), Vector2(x, 662), 12, SUBDUED)
	line_label(paper, "Normal and slowed playback preserve the complete timing and transition boundaries.", Vector2(20, 704), 14)
	return board


func _gameplay(capture: Dictionary) -> SubViewport:
	var board := _page(Vector2i(1463, 555), "Training Yard · gameplay and diagnostics",
		"Actual game renders · everyday HUD and optional live hitbox/skeleton inspection")
	var paper: Control = board.get_node(^"Paper")
	var active_debug := 105
	for index: int in range(92, capture.rows.size()):
		if capture.rows[index].active and capture.rows[index].yard.get("hitboxes_visible", false):
			active_debug = index
			break
	var frames := [32, active_debug]
	var names := ["Run · normal HUD", "Attack · debug controls and overlays"]
	for column: int in range(frames.size()):
		var x := 20 + column * 725
		line_label(paper, names[column], Vector2(x, 97), 17, HEADER)
		_tile(paper, _selection(capture, frames[column]), Rect2(x, 129, 707, 398), Vector2(640, 360), 0.552)
	return board
