extends "res://actors/ember_guard/review/review_boards.gd"

const OVERLAY := preload("res://actors/ember_guard/review/pose_overlay.gd")
const STAGE := Color("293340")
const ATTACK_NAMES := {"horizontal": "Horizontal slash", "reverse": "Reverse slash",
	"overhead": "Overhead slash", "thrust": "Thrust"}
const PHASE_NAMES := ["Anticipation", "Strike", "Follow-through", "Recovery"]

var _textures: Dictionary[String, Texture2D] = {}


func save_review_set(before: String, current: String, output: String) -> Error:
	var error := DirAccess.make_dir_recursive_absolute(output)
	if error != OK:
		return error
	var samples := {}
	for id: String in ["horizontal", "reverse", "overhead", "thrust", "combo", "near", "far", "dual",
			"light", "stagger", "ground", "airborne", "knockdown", "fatal", "yard-light", "yard-heavy",
			"yard-cycle", "yard-fatal", "yard-interrupt"]:
		samples[id] = _read(current.path_join(id))
		if samples[id].is_empty():
			return ERR_FILE_NOT_FOUND
	for id: String in ATTACK_NAMES:
		var old := _read(before.path_join(id))
		if old.is_empty():
			return ERR_FILE_NOT_FOUND
		error = await _save(_attack(ATTACK_NAMES[id], old, samples[id]), output.path_join(id + "-slash-contact.png" if id != "thrust" else "thrust-contact.png"))
		if error != OK:
			return error
	error = await _save(_combo(samples), output.path_join("combo-and-handedness.png"))
	if error != OK:
		return error
	error = await _save(_impact(samples), output.path_join("impact-reactions.png"))
	if error != OK:
		return error
	var fall: Dictionary = samples.knockdown
	var fatal: Dictionary = samples.fatal
	var fall_cases := [
		_selection(fall, _state_frame(fall, &"airborne_knockback", 0.17), "Lift and loss of balance"),
		_selection(fall, _peak_height(fall), "Airborne recoil"),
		_selection(fall, _state_frame(fall, &"knockdown", 0.0), "Ground contact"),
		_selection(fall, _state_frame(fall, &"grounded", 0.6), "Grounded settle"),
	]
	error = await _save(_reaction_board("Knockdown and ground contact", fall_cases), output.path_join("fall-and-grounded.png"))
	if error != OK:
		return error
	var recovery_cases := [
		_selection(fall, _state_frame(fall, &"get_up", 0.18), "Get up · brace"),
		_selection(fall, _state_frame(fall, &"get_up", 0.67), "Get up · load transfer"),
		_selection(fatal, _state_frame(fatal, &"dying", 0.56), "Fatal fall"),
		_selection(fatal, _state_frame(fatal, &"dead", 0.5), "Dead rest"),
	]
	error = await _save(_reaction_board("Recovery and death", recovery_cases), output.path_join("get-up-and-death.png"))
	if error != OK:
		return error
	return await _save(_yard_board(samples), output.path_join("training-yard-scenarios.png"))


func _read(folder: String) -> Dictionary:
	var source := FileAccess.open(folder.path_join("capture.dat"), FileAccess.READ)
	if source == null:
		push_error("No native review samples in %s." % folder)
		return {}
	var rows: Variant = source.get_var()
	return {"folder": folder, "rows": rows} if rows is Array and not rows.is_empty() else {}


func _attack(title: String, old: Dictionary, current: Dictionary, baseline := "652117e", high_windup := false) -> SubViewport:
	var board := _page(Vector2i(1463, 1049), "%s · before and after" % title,
		"Native %s and current rig · same camera, ground plane and request time · times measured from attack start" % baseline)
	var paper: Control = board.get_node(^"Paper")
	var old_poses := _attack_indices(old)
	var new_poses := _attack_indices(current)
	var old_reach := _furthest_tip(old)
	var new_reach := _furthest_tip(current)
	if title == "Thrust":
		old_poses[1] = int(old_reach.y)
		new_poses[1] = int(new_reach.y)
	if high_windup:
		old_poses[0] = _highest_windup(old, old_poses[0])
		new_poses[0] = _highest_windup(current, new_poses[0])
	var center := Vector2(358, 194 if high_windup else 200)
	var zoom := 0.71 if high_windup else 0.76
	for column: int in range(PHASE_NAMES.size()):
		var x := 20 + column * 359
		var old_index := old_poses[column]
		var new_index := new_poses[column]
		var old_row: Dictionary = old.rows[old_index]
		var new_row: Dictionary = current.rows[new_index]
		line_label(paper, PHASE_NAMES[column], Vector2(x, 97), 18)
		line_label(paper, "Before · %d ms" % roundi(float(old_row.attack_time) * 1000), Vector2(x, 131), 14, HEADER)
		line_label(paper, "After · %d ms" % roundi(float(new_row.attack_time) * 1000), Vector2(x, 413), 14, HEADER)
		_tile(paper, _selection(old, old_index), Rect2(x, 156, 346, 240), center, zoom)
		_tile(paper, _selection(current, new_index), Rect2(x, 438, 346, 240), center, zoom)
		_tile(paper, _selection(current, new_index), Rect2(x, 721, 346, 240), center, zoom, true)
	line_label(paper, "After · skeleton and ground support", Vector2(20, 697), 15, HEADER)
	var old_window: Vector2 = old.rows[old_poses[1]].profile.active
	var new_window: Vector2 = current.rows[new_poses[1]].profile.active
	line_label(paper, "Active hit window   Before %d–%d ms    After %d–%d ms" % [
		roundi(old_window.x * 1000), roundi(old_window.y * 1000), roundi(new_window.x * 1000), roundi(new_window.y * 1000),
	], Vector2(20, 989), 16)
	line_label(paper, "Peak visible blade-tip reach during active frames   Before %.1f px    After %.1f px" % [old_reach.x, new_reach.x],
		Vector2(20, 1015), 15, SUBDUED)
	return board


func _combo(samples: Dictionary) -> SubViewport:
	var board := _page(Vector2i(1463, 1127), "Combos and independent hands",
		"Native key poses · original grip attachments, sword hand and skeleton retained in every frame")
	var paper: Control = board.get_node(^"Paper")
	var ids := ["combo", "near", "far", "dual"]
	var labels := ["Three-hit combo", "Near-hand attack", "Far-hand attack", "Alternating dual wield"]
	for row: int in range(ids.size()):
		var y := 100 + row * 250
		var capture: Dictionary = samples[ids[row]]
		var frames := _attack_indices(capture)
		var selected := [frames[0], frames[1], frames[2]]
		if row in [0, 3]:
			selected = [_attack_indices(capture, &"horizontal")[1],
				_attack_indices(capture, &"reverse")[1], _attack_indices(capture, &"overhead")[1]]
		line_label(paper, labels[row], Vector2(20, y), 17, HEADER)
		for column: int in range(selected.size()):
			var key: Dictionary = capture.rows[selected[column]]
			var x := 20 + column * 480
			var phase: String = String(key.attack).capitalize() if row in [0, 3] else PHASE_NAMES[column]
			line_label(paper, "%s · %s · %d ms" % [phase, String(key.side).capitalize(), roundi(key.attack_time * 1000)],
				Vector2(x, y + 21), 14)
			var choice := _selection(capture, selected[column])
			_tile(paper, choice, Rect2(x, y + 46, 227, 183), Vector2(359, 220), 0.61)
			_tile(paper, choice, Rect2(x + 235, y + 46, 227, 183), Vector2(359, 220), 0.61, true)
	return board


func _impact(samples: Dictionary) -> SubViewport:
	var board := _page(Vector2i(1463, 966), "Impact reactions",
		"Shared state controller · fixed floor and camera · actual movement and visual height")
	var paper: Control = board.get_node(^"Paper")
	var config := [
		["light", &"hit_reaction", "Light hit reaction"], ["stagger", &"stagger", "Stagger"],
		["ground", &"ground_knockback", "Ground knockback"], ["airborne", &"airborne_knockback", "Airborne knockback"],
	]
	line_label(paper, "Initial response", Vector2(20, 128), 15, HEADER)
	line_label(paper, "Mid-reaction or flight apex", Vector2(20, 399), 15, HEADER)
	line_label(paper, "Skeleton and ground plane", Vector2(20, 671), 15, HEADER)
	for column: int in range(config.size()):
		var setup: Array = config[column]
		var capture: Dictionary = samples[setup[0]]
		var early := _state_frame(capture, setup[1], 0.20)
		var peak := _peak_height(capture) if setup[0] == "airborne" else _state_frame(capture, setup[1], 0.48)
		var x := 20 + column * 359
		line_label(paper, setup[2], Vector2(x, 96), 17)
		var center := Vector2(427, 207)
		_tile(paper, _selection(capture, early), Rect2(x, 154, 346, 229), center, 0.73)
		_tile(paper, _selection(capture, peak), Rect2(x, 425, 346, 229), center, 0.73)
		_tile(paper, _selection(capture, peak), Rect2(x, 697, 346, 229), center, 0.73, true)
		line_label(paper, _moment(capture.rows[peak]), Vector2(x, 932), 13, SUBDUED)
	return board


func _reaction_board(title: String, cases: Array) -> SubViewport:
	var board := _page(Vector2i(1463, 725), title,
		"Native pose and floor alignment · same camera in artwork and skeleton panels")
	var paper: Control = board.get_node(^"Paper")
	line_label(paper, "Artwork", Vector2(20, 133), 15, HEADER)
	line_label(paper, "Skeleton and ground plane", Vector2(20, 412), 15, HEADER)
	for column: int in range(cases.size()):
		var selection: Dictionary = cases[column]
		var x := 20 + column * 359
		line_label(paper, selection.label, Vector2(x, 96), 17)
		var center := Vector2(375, 217)
		_tile(paper, selection, Rect2(x, 158, 346, 230), center, 0.64)
		_tile(paper, selection, Rect2(x, 438, 346, 230), center, 0.64, true)
		line_label(paper, _moment(selection.row), Vector2(x, 680), 14, SUBDUED)
	return board


func _yard_board(samples: Dictionary) -> SubViewport:
	var board := _page(Vector2i(1463, 1026), "Training Yard scenarios",
		"Actual two-character scene · both skeletons shown beside the combat frame")
	var paper: Control = board.get_node(^"Paper")
	var setups := [
		["yard-light", &"hit_reaction", true, "Normal hit and reaction"],
		["yard-heavy", &"grounded", true, "Heavy hit and knockdown"],
		["yard-cycle", &"get_up", true, "Knockdown and get up"],
		["yard-fatal", &"dead", true, "Fatal hit and death"],
		["yard-interrupt", &"hit_reaction", false, "Attack interruption"],
		["yard-cycle", &"idle", true, "Full cycle · recovery complete"],
	]
	for index: int in range(setups.size()):
		var setup: Array = setups[index]
		var capture: Dictionary = samples[setup[0]]
		var frame := _state_frame(capture, setup[1], 0.54, setup[2])
		if index == setups.size() - 1:
			frame = capture.rows.size() - 1
		var item := _selection(capture, frame)
		var x := 20 + (index % 3) * 480
		var y := 100 + (index / 3) * 450
		line_label(paper, setup[3], Vector2(x, y), 17, HEADER)
		var center := Vector2(338, 268)
		_tile(paper, item, Rect2(x, y + 31, 460, 182), center, 1.15)
		_tile(paper, item, Rect2(x, y + 221, 460, 182), center, 1.15, true)
		line_label(paper, _moment(item.row.target if setup[2] else item.row), Vector2(x, y + 409), 14, SUBDUED)
	return board


func _selection(capture: Dictionary, index: int, label: String = "") -> Dictionary:
	return {"folder": capture.folder, "index": index, "row": capture.rows[index], "label": label}


func _tile(paper: Control, choice: Dictionary, area: Rect2, center: Vector2, zoom: float, skeleton := false) -> Control:
	var frame := ColorRect.new()
	frame.position = area.position
	frame.size = area.size
	frame.clip_contents = true
	frame.color = STAGE
	paper.add_child(frame)
	var path: String = choice.folder.path_join("%04d.png" % choice.index)
	if not _textures.has(path):
		var image := Image.load_from_file(path)
		if image == null or image.is_empty():
			push_error("Missing native frame %s." % path)
			return frame
		_textures[path] = ImageTexture.create_from_image(image)
	var display := TextureRect.new()
	display.texture = _textures[path]
	display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	display.size = _textures[path].get_size() * zoom
	display.position = area.size * 0.5 - center * zoom
	display.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	frame.add_child(display)
	if skeleton:
		var projection := Transform2D(0.0, Vector2.ONE * zoom, 0.0, display.position)
		_draw_skeleton(frame, choice.row, projection)
		if choice.row.has("target"):
			_draw_skeleton(frame, choice.row.target, projection)
	return frame


func _draw_skeleton(frame: Control, row: Dictionary, projection: Transform2D) -> void:
	var overlay := OVERLAY.new()
	frame.add_child(overlay)
	overlay.update_view(row.pose, projection * row.transform, frame.size, &"leg_support")


func _attack_indices(capture: Dictionary, filter: StringName = &"") -> Array[int]:
	var matching: Array[int] = []
	var active: Array[int] = []
	for index: int in range(capture.rows.size()):
		var row: Dictionary = capture.rows[index]
		if row.state != &"attack" or (not filter.is_empty() and row.attack != filter):
			continue
		matching.append(index)
		if row.active:
			active.append(index)
	if active.is_empty():
		return [0, 0, 0, 0]
	var first := maxi(matching.front(), active.front() - 1)
	var strike := active[active.size() / 2]
	var follow := mini(active.back() + 2, matching.back())
	return [first, strike, follow, matching.back()]


func _state_frame(capture: Dictionary, state: StringName, fraction: float, target := false) -> int:
	var found: Array[int] = []
	for index: int in range(capture.rows.size()):
		var row: Dictionary = capture.rows[index].get("target", {}) if target else capture.rows[index]
		if row.get("state") == state:
			found.append(index)
	if found.is_empty():
		push_error("No %s samples in %s." % [state, capture.folder])
		return 0
	return found[roundi((found.size() - 1) * fraction)]


func _peak_height(capture: Dictionary) -> int:
	var highest := -1.0
	var best := 0
	for index: int in range(capture.rows.size()):
		var height: float = capture.rows[index].visual_height
		if height > highest:
			highest = height
			best = index
	return best


func _furthest_tip(capture: Dictionary) -> Vector2:
	var best := Vector2.ZERO
	for index: int in range(capture.rows.size()):
		var row: Dictionary = capture.rows[index]
		var blade: PackedVector2Array = row.get("blade", PackedVector2Array())
		if not row.active or blade.size() != 2:
			continue
		var frame: Transform2D = row.transform
		var tip := frame.affine_inverse() * blade[1]
		if tip.x > best.x:
			best = Vector2(tip.x, index)
	return best


func _highest_windup(capture: Dictionary, limit: int) -> int:
	var best := limit
	var highest := INF
	for index: int in range(limit + 1):
		var row: Dictionary = capture.rows[index]
		if row.state != &"attack":
			continue
		var hand: Dictionary = row.pose.hands.get(row.side, {})
		var wrist: Vector2 = hand.get("wrist", Vector2.INF)
		if wrist.y < highest:
			highest = wrist.y
			best = index
	return best


func _moment(row: Dictionary) -> String:
	return "%s · %d ms · height %.1f px" % [String(row.state).capitalize(), roundi(row.state_time * 1000), row.visual_height]
