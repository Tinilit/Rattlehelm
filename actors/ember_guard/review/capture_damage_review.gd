extends SceneTree
## Matched attack and reaction review from the live rig and state controller.

const GUARD := preload("res://actors/ember_guard/EmberGuard.tscn")
const MOTION := preload("res://actors/ember_guard/guard_motion.gd")
const YARD := preload("res://game/Main.tscn")
const PROFILE_PATH := "res://actors/ember_guard/guard_damage_profile.gd"
const BOARD_PATH := "res://actors/ember_guard/review/damage_review_boards.gd"
const POLISH_BOARD_PATH := "res://actors/ember_guard/review/final_combat_boards.gd"
const SIZE := Vector2i(768, 432)
const ZOOM := 1.6
const FLOOR := 352.0
const STEP := 1.0 / 60.0
const ATTACKS := [
	{"id": "horizontal", "move": &"horizontal", "ticks": 72},
	{"id": "reverse", "move": &"reverse", "ticks": 72},
	{"id": "overhead", "move": &"overhead", "ticks": 80},
	{"id": "thrust", "move": &"thrust", "ticks": 76},
]
const COMBAT := [
	{"id": "combo", "count": 3, "ticks": 126},
	{"id": "near", "move": &"horizontal", "side": &"near", "ticks": 72},
	{"id": "far", "move": &"horizontal", "side": &"far", "ticks": 72},
	{"id": "dual", "count": 3, "loadout": 4, "ticks": 126},
]
const REACTIONS := [
	{"id": "light", "reaction": &"hit_reaction", "ticks": 62},
	{"id": "stagger", "reaction": &"stagger", "ticks": 73},
	{"id": "ground", "reaction": &"ground_knockback", "ticks": 73},
	{"id": "airborne", "reaction": &"airborne_knockback", "ticks": 85},
	{"id": "knockdown", "reaction": &"knockdown", "ticks": 160},
	{"id": "fatal", "reaction": &"knockdown", "fatal": true, "ticks": 122},
]
const SCENARIOS := [
	{"id": "yard-light", "condition": &"light", "ticks": 72},
	{"id": "yard-heavy", "condition": &"knockdown", "ticks": 107},
	{"id": "yard-cycle", "condition": &"knockdown", "ticks": 175},
	{"id": "yard-fatal", "condition": &"fatal", "ticks": 125},
	{"id": "yard-interrupt", "condition": &"interrupt", "ticks": 90},
]
const POLISH_RECOVERY := [
	{"id": "knockdown", "reaction": &"knockdown", "ticks": 172},
	{"id": "dual-knockdown", "reaction": &"knockdown", "loadout": 4, "ticks": 172},
]
const POLISH_SCENARIOS := [
	{"id": "yard-cycle", "condition": &"knockdown", "ticks": 185, "native_yard": true},
	{"id": "yard-gameplay", "condition": &"gameplay", "ticks": 330, "native_yard": true, "hud": true},
]

var _view: SubViewport
var _world: Node2D
var _guard: EmberGuard
var _motion: RefCounted
var _target: EmberGuard
var _target_motion: RefCounted
var _yard: Node2D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() == 4 and args[0] in ["compose", "polish-compose"]:
		var script := load(BOARD_PATH if args[0] == "compose" else POLISH_BOARD_PATH) as Script
		if script == null or not script.can_instantiate():
			quit(ERR_CANT_OPEN)
			return
		var board: Node = script.new()
		root.add_child(board)
		quit(await board.call(&"save_review_set", args[1], args[2], args[3]))
		return
	if args.size() not in [2, 3] or args[0] not in ["baseline", "current", "attack", "reaction", "yard", "polish-before", "polish-current"]:
		push_error("Expected a capture mode and DIRECTORY [CASE], or compose/polish-compose BEFORE AFTER OUTPUT.")
		quit(ERR_INVALID_PARAMETER)
		return
	var cases: Array = ATTACKS.duplicate()
	match args[0]:
		"current": cases.append_array(COMBAT + REACTIONS + SCENARIOS)
		"attack": cases.append_array(COMBAT)
		"reaction": cases = REACTIONS
		"yard": cases = SCENARIOS
		"polish-before": cases.append_array(POLISH_RECOVERY)
		"polish-current": cases.append_array(POLISH_RECOVERY + [REACTIONS.back()] + POLISH_SCENARIOS)
	var found := false
	for example: Dictionary in cases:
		if args.size() == 3 and example.id != args[2]:
			continue
		found = true
		var error := await _capture(args[1], example)
		if error != OK:
			quit(error)
			return
	quit(OK if found else ERR_INVALID_PARAMETER)


func _capture(directory: String, example: Dictionary) -> Error:
	var folder := directory.path_join(example.id)
	var error := DirAccess.make_dir_recursive_absolute(folder)
	if error != OK:
		return error
	var setup := _stage(example)
	if setup != OK:
		return setup
	var rows: Array[Dictionary] = []
	var starts: Array[Dictionary] = []
	var accepted := 0
	var last_serial := -1
	var frame := 0
	var contact_count := [0]
	_motion.connect(&"strike_sampled", func(_side: StringName, _serial: int, _previous: PackedVector2Array,
			_current: PackedVector2Array) -> void: contact_count[0] += 1)
	await RenderingServer.frame_post_draw
	for tick: int in range(int(example.ticks) + 1):
		var before: Dictionary = _motion.call(&"snapshot")
		if _trigger_attack(example, tick, accepted, before):
			if _motion.call(&"request_attack", example.get("move", &""), example.get("side", &"")):
				accepted += 1
		if example.has("reaction") and tick == 12:
			var profile_resource := load(PROFILE_PATH) as Script
			if profile_resource == null:
				return ERR_CANT_OPEN
			var profile: Variant = profile_resource.call(&"preset", example.reaction)
			if profile == null:
				push_error("No damage profile for %s." % example.reaction)
				return ERR_INVALID_DATA
			_motion.call(&"receive_hit", profile, Vector2.LEFT, example.get("fatal", false))
		if _yard != null:
			_yard_step(example, tick)
		elif tick > 0:
			_motion.call(&"advance", STEP, 0.0, false)
		var state: Dictionary = _motion.call(&"snapshot")
		var serial := int(state.get("attack_id", -1))
		if state.get("state") == &"attack" and serial != last_serial:
			starts.append({"move": state.get("attack"), "side": state.get("attack_side"), "tick": tick})
			last_serial = serial
		if tick % 2 != 0:
			continue
		_guard.reset_physics_interpolation()
		if _target != null:
			_target.reset_physics_interpolation()
		await RenderingServer.frame_post_draw
		var image := _view.get_texture().get_image()
		error = image.save_png(folder.path_join("%04d.png" % frame))
		if error != OK:
			return error
		var row := _paint_sample(_guard, state, tick)
		if _target != null:
			row["target"] = _paint_sample(_target, _target_motion.call(&"snapshot"), tick)
		if example.get("hud", false):
			row["yard"] = _yard.call(&"snapshot")
		rows.append(row)
		frame += 1
	var saved := _finish_example(folder, example, rows, starts, int(contact_count[0]))
	_view.queue_free()
	return saved


func _stage(example: Dictionary) -> Error:
	_view = SubViewport.new()
	_view.size = Vector2i(1280, 720) if example.get("native_yard", false) else SIZE
	_view.disable_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	root.add_child(_view)
	_yard = null
	_target = null
	_target_motion = null
	if example.has("condition"):
		return _stage_yard(example)
	var background := ColorRect.new()
	background.size = Vector2(SIZE)
	background.color = Color("293340")
	_view.add_child(background)
	var floor := ColorRect.new()
	floor.position.y = FLOOR
	floor.size = Vector2(SIZE.x, SIZE.y - FLOOR)
	floor.color = Color("202a36")
	_view.add_child(floor)
	var line := ColorRect.new()
	line.position = Vector2(12, FLOOR)
	line.size = Vector2(SIZE.x - 24, 1)
	line.color = Color("677789")
	_view.add_child(line)
	_world = Node2D.new()
	_world.scale = Vector2.ONE * ZOOM
	_world.position = Vector2(478.0 if example.has("reaction") else 343.0, FLOOR)
	_view.add_child(_world)
	_guard = GUARD.instantiate() as EmberGuard
	_guard.show_ground_shadow = true
	_world.add_child(_guard)
	_guard.set_grip_pose(int(example.get("loadout", 1 if example.get("side") == &"far" else 0)))
	_motion = MOTION.new(_guard)
	return OK


func _trigger_attack(example: Dictionary, tick: int, accepted: int, current: Dictionary) -> bool:
	if example.has("reaction") or example.has("condition"):
		return false
	if accepted == 0:
		return tick >= 10
	return (accepted < int(example.get("count", 1)) and current.get("state") == &"attack"
		and current.get("queued_attack") == &"" and float(current.get("time", 0.0)) > 0.08)


func _paint_sample(actor: EmberGuard, state: Dictionary, tick: int) -> Dictionary:
	var side: StringName = state.get("attack_side", &"")
	return {
		"pose": actor.diagnostics(), "transform": actor.global_transform,
		"state": state.get("state", &""), "state_time": state.get("state_time", state.get("time", 0.0)),
		"attack": state.get("attack", &""), "side": state.get("attack_side", &""),
		"attack_time": state.get("time", 0.0), "active": state.get("active", false),
		"profile": state.get("profile", {}), "tick": tick,
		"visual_height": state.get("visual_height", 0.0), "position": actor.position,
		"blade": actor.weapon_segment(side) if not side.is_empty() else PackedVector2Array(),
	}


func _finish_example(folder: String, example: Dictionary, rows: Array[Dictionary],
		starts: Array[Dictionary], contacts: int) -> Error:
	var states := _compact_states(rows, false)
	var target_states := _compact_states(rows, true)
	if example.has("reaction") and states.size() < 2:
		push_error("%s captured no damage transition." % example.id)
		return ERR_INVALID_DATA
	if not example.has("reaction") and not example.has("condition") and starts.size() != int(example.get("count", 1)):
		push_error("%s captured the wrong number of attacks: %s." % [example.id, starts])
		return ERR_INVALID_DATA
	if example.get("condition") == &"gameplay":
		var sides: Array = starts.map(func(start: Dictionary) -> StringName: return start.side)
		if not [&"near", &"far"].all(func(side: StringName) -> bool: return side in sides):
			push_error("The Training Yard gameplay clip did not use both equipped hands.")
			return ERR_INVALID_DATA
		if not states.any(func(entry: Dictionary) -> bool: return entry.state == &"walk") or not states.any(func(entry: Dictionary) -> bool: return entry.state == &"run"):
			push_error("The Training Yard gameplay clip did not walk and run.")
			return ERR_INVALID_DATA
		if not rows.any(func(row: Dictionary) -> bool:
			return row.active and row.yard.get("hitboxes_visible", false) and row.yard.get("skeleton_visible", false)):
			push_error("The Training Yard gameplay clip has no active diagnostic frame.")
			return ERR_INVALID_DATA
	elif example.has("condition"):
		var expected: StringName = &"hit_reaction" if example.condition in [&"light", &"interrupt"] else &"grounded"
		if example.condition == &"fatal":
			expected = &"dead"
		var entries := states if example.condition == &"interrupt" else target_states
		if not entries.any(func(entry: Dictionary) -> bool: return entry.state == expected):
			push_error("%s did not actually reach %s: %s." % [example.id, expected, entries])
			return ERR_INVALID_DATA
		if example.condition == &"interrupt" and contacts != 0:
			push_error("Attack interruption emitted live blade samples.")
			return ERR_INVALID_DATA
		if example.id == "yard-cycle" and target_states.back().state != &"idle":
			push_error("The full Training Yard cycle did not return the opponent to idle.")
			return ERR_INVALID_DATA
	var data := FileAccess.open(folder.path_join("capture.dat"), FileAccess.WRITE)
	if data == null:
		return FileAccess.get_open_error()
	data.store_var(rows)
	data.close()
	var report := FileAccess.open(folder.path_join("summary.json"), FileAccess.WRITE)
	if report == null:
		return FileAccess.get_open_error()
	var final: Dictionary = rows.back()
	var summary := {"frames": rows.size(), "states": states, "target_states": target_states,
		"attack_starts": starts, "contact_samples": contacts, "final_x": final.position.x}
	report.store_string(JSON.stringify(summary, "\t"))
	print(example.id, " · ", summary)
	return OK


func _compact_states(rows: Array[Dictionary], target: bool) -> Array[Dictionary]:
	var states: Array[Dictionary] = []
	for index: int in range(rows.size()):
		var row: Dictionary = rows[index].get("target", {}) if target else rows[index]
		if row.is_empty():
			continue
		if states.is_empty() or states.back().state != row.state:
			states.append({"state": row.state, "frame": index})
	return states


func _stage_yard(example: Dictionary) -> Error:
	_yard = YARD.instantiate() as Node2D
	_yard.scale = Vector2.ONE * float(_view.size.x) / 1280.0
	_yard.set("show_controls", bool(example.get("hud", false)))
	_view.add_child(_yard)
	_yard.set_physics_process(false)
	_yard.set_process_unhandled_input(false)
	if not _yard.has_method(&"set_training_target"):
		push_error("The Training Yard sparring scene API is unavailable.")
		return ERR_UNAVAILABLE
	_yard.call(&"set_training_target", &"straw" if example.condition == &"gameplay" else &"opponent")
	_yard.call(&"set_loadout", &"axe" if example.condition == &"knockdown" else &"near")
	var preset: StringName = example.condition
	if preset in [&"light", &"interrupt", &"gameplay"]:
		preset = &"hit_reaction"
	elif preset == &"fatal":
		preset = &"death"
	_yard.call(&"set_reaction_preset", preset)
	_guard = _yard.get("guard") as EmberGuard
	_motion = _yard.get("motion")
	_target = _yard.get("opponent") as EmberGuard
	_target_motion = _yard.get("opponent_motion")
	if _guard == null or _target == null or _motion == null or _target_motion == null:
		return ERR_UNAVAILABLE
	_guard.position.x = 480.0 if example.condition == &"gameplay" else 560.0
	_target.position.x = 707.0 if example.condition == &"gameplay" else 639.0
	if example.condition == &"gameplay":
		var practice := _yard.get_node(^"PracticeTarget") as Node2D
		practice.position.x = 688.0
	if example.condition == &"fatal":
		_yard.call(&"set_training_health", &"opponent", 1)
	return OK


func _yard_step(example: Dictionary, tick: int) -> void:
	if example.condition == &"gameplay":
		_gameplay_step(tick)
		return
	if tick == 10:
		_yard.call(&"request_attack", &"overhead" if example.condition == &"knockdown" else &"horizontal", &"near")
	if example.condition == &"interrupt" and tick == 15:
		_yard.call(&"apply_training_hit", &"player", &"hit_reaction", Vector2.LEFT)
	if tick > 0:
		_yard.call(&"tick", STEP, 0.0, false)


func _gameplay_step(tick: int) -> void:
	match tick:
		89:
			_yard.call(&"set_loadout", &"dual")
			_yard.call(&"request_attack", &"horizontal", &"near")
		101: _yard.call(&"request_attack", &"reverse", &"far")
		184:
			_yard.call(&"set_training_target", &"opponent")
			_yard.call(&"set_debug_panel_visible", true)
			_yard.call(&"set_hitboxes_visible", true)
			_yard.call(&"set_skeleton_visible", true)
		202: _yard.call(&"request_attack", &"thrust", &"near")
		274:
			_yard.call(&"reset_training", &"both")
			_yard.call(&"set_skeleton_visible", false)
			_yard.call(&"set_hitboxes_visible", false)
			_yard.call(&"set_debug_panel_visible", false)
	if tick == 0:
		return
	var axis := 0.0
	if tick < 40 or (tick >= 150 and tick < 179):
		axis = 0.75
	if tick >= 40 and tick < 80:
		axis = 1.0
	if tick >= 132 and tick < 150:
		axis = -0.8
	_yard.call(&"tick", STEP, axis, tick >= 40 and tick < 80)
