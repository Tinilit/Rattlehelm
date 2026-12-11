extends SceneTree
## Dumps matched native static cases or composes a review from two captures.

const GUARD := preload("res://actors/ember_guard/EmberGuard.tscn")
const MOTION := preload("res://actors/ember_guard/guard_motion.gd")
const YARD := preload("res://game/Main.tscn")
const BOARDS_PATH := "res://actors/ember_guard/review/integrated_leg_boards.gd"
const SIZE := Vector2i(1080, 924)
const ORIGIN := Vector2(454, 852)
const SCALE := 4.0
const STEP := 1.0 / 120.0
const CASES := [
	{"id": "guard", "label": "Default guard"},
	{"id": "idle-high", "label": "Idle study · high", "idle": -1.8},
	{"id": "idle-low", "label": "Idle study · low", "idle": 2.0},
	{"id": "walk-near", "label": "Near heel contact", "gait": &"walk", "phase": 0.02},
	{"id": "walk-pass-far", "label": "Far leg passing", "gait": &"walk", "phase": 0.34},
	{"id": "walk-far", "label": "Far heel contact", "gait": &"walk", "phase": 0.52},
	{"id": "walk-pass-near", "label": "Near leg passing", "gait": &"walk", "phase": 0.84},
	{"id": "run-near", "label": "Near contact", "gait": &"run", "phase": 0.02},
	{"id": "run-flight-first", "label": "First flight", "gait": &"run", "phase": 0.44},
	{"id": "run-far", "label": "Far contact", "gait": &"run", "phase": 0.52},
	{"id": "run-flight-second", "label": "Second flight", "gait": &"run", "phase": 0.94},
	{"id": "thrust-anticipation", "label": "Anticipation", "thrust": 0.0833333333},
	{"id": "thrust-strike", "label": "Strike", "thrust": 0.1333333333},
	{"id": "thrust-follow", "label": "Follow-through", "thrust": 0.2},
	{"id": "on-back", "label": "On the back", "diagnostic": 9},
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var result := ERR_INVALID_PARAMETER
	if args.size() in [2, 3] and args[0] == "sample":
		result = await _save_cases(args[1], args.size() == 3 and args[2] == "yard")
	elif args.size() == 4 and args[0] == "compose":
		var script := load(BOARDS_PATH) as Script
		if script != null:
			var board: Node = script.new()
			root.add_child(board)
			result = await board.call(&"save_review_set", args[1], args[2], args[3])
	else:
		push_error("Expected 'sample DIRECTORY [yard]' or 'compose BEFORE AFTER OUTPUT'.")
	quit(result)


func _save_cases(directory: String, include_yard: bool) -> Error:
	var result := DirAccess.make_dir_recursive_absolute(directory)
	if result != OK:
		return result
	var view := SubViewport.new()
	view.size = SIZE
	view.transparent_bg = true
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	root.add_child(view)
	var stage := Node2D.new()
	stage.scale *= SCALE
	view.add_child(stage)
	var frames := {}
	for example: Dictionary in CASES:
		var guard := GUARD.instantiate() as EmberGuard
		stage.add_child(guard)
		guard.set_grip_pose(0)
		var motion := _pose(guard, example)
		if example.has("gait") and motion.get("state") != example.gait:
			push_error("The %s case did not enter the expected gait." % example.id)
			view.queue_free()
			return ERR_INVALID_DATA
		if example.has("thrust") and motion.get("attack") != &"thrust":
			push_error("The %s case did not enter the near-hand thrust." % example.id)
			view.queue_free()
			return ERR_INVALID_DATA
		stage.position = ORIGIN - Vector2(guard.position.x * SCALE, 0.0)
		guard.reset_physics_interpolation()
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var image := view.get_texture().get_image()
		var used := image.get_used_rect()
		if not used.has_area() or not Rect2i(Vector2i.ONE, SIZE - Vector2i(2, 2)).encloses(used):
			push_error("Native case %s touches capture bounds %s." % [example.id, used])
			view.queue_free()
			return ERR_INVALID_DATA
		result = image.save_png(directory.path_join(example.id + ".png"))
		if result != OK:
			view.queue_free()
			return result
		var snapshot: Dictionary = guard.diagnostics()
		frames[example.id] = {"label": example.label, "motion": motion, "pose": snapshot}
		if example.id in ["guard", "run-flight-first"]:
			result = await _save_leg_paint(view, guard, directory, example.id, snapshot)
			if result != OK:
				view.queue_free()
				return result
		print(example.id, " · ", motion.get("phase", 0.0), " · ", motion.get("time", 0.0), " · ", used)
		stage.remove_child(guard)
		guard.free()
	view.queue_free()
	var metadata := FileAccess.open(directory.path_join("cases.dat"), FileAccess.WRITE)
	if metadata == null:
		return FileAccess.get_open_error()
	metadata.store_var({"frames": frames, "size": SIZE, "origin": ORIGIN, "scale": SCALE})
	metadata.close()
	return await _save_yard(directory) if include_yard else OK


func _pose(guard: EmberGuard, example: Dictionary) -> Dictionary:
	if example.has("diagnostic"):
		guard.set_polish_variant(1)
		guard.set_diagnostic_pose(int(example.diagnostic))
	elif example.has("idle"):
		var pose := guard.motion_base_pose()
		var shift := Vector2(0, example.idle)
		pose[&"fit_standing_knees"] = false
		pose.pelvis += shift
		pose.near_grip += shift
		pose.far_grip += shift
		pose.torso_deg -= float(example.idle) * 0.75
		guard.apply_motion_pose(pose)
	elif example.has("gait"):
		var motion := MOTION.new(guard)
		var previous := 0.0
		var warm := false
		for tick: int in range(300):
			motion.advance(STEP, 1.0, example.gait == &"run")
			var state := motion.snapshot()
			var phase: float = state.phase
			if tick > 16 and phase < previous:
				warm = true
			if warm and phase >= float(example.phase):
				return state
			previous = phase
		return {}
	elif example.has("thrust"):
		var motion := MOTION.new(guard)
		if not motion.request_attack(&"thrust", &"near"):
			return {}
		for tick: int in range(roundi(float(example.thrust) / STEP)):
			motion.advance(STEP, 0.0, false)
		return motion.snapshot()
	return {}


func _save_leg_paint(view: SubViewport, guard: EmberGuard, directory: String,
		id: String, snapshot: Dictionary) -> Error:
	var painted := {}
	for layer: Dictionary in snapshot["layers"]:
		var part: CanvasItem = (guard.call(&"get_painted_part", layer.id) if guard.has_method(&"get_painted_part")
			else guard.get_part(layer.id)) as CanvasItem
		if part != null:
			painted[layer.id] = part
	for side: StringName in [&"near", &"far"]:
		var names := ["%s_shin" % side, "%s_foot" % side, "%s_lower_leg" % side]
		for name: StringName in painted:
			painted[name].visible = String(name) in names
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var image := view.get_texture().get_image()
		if not image.get_used_rect().has_area():
			push_error("Native %s paint for %s is empty." % [side, id])
			return ERR_INVALID_DATA
		var result := image.save_png(directory.path_join("%s-%s.png" % [id, side]))
		if result != OK:
			return result
	return OK


func _save_yard(directory: String) -> Error:
	var yard := YARD.instantiate() as Node2D
	yard.set("effects_enabled", false)
	yard.set("show_controls", false)
	var view := SubViewport.new()
	view.size = Vector2i(1280, 720)
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	view.add_child(yard)
	yard.set_physics_process(false)
	yard.set_process_unhandled_input(false)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var result := view.get_texture().get_image().save_png(directory.path_join("training-yard.png"))
	view.queue_free()
	return result
