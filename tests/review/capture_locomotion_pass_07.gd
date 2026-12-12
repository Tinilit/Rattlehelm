extends SceneTree
## Native phase-aligned views of the same live gait in eight floor directions.

const GUARD := preload("res://actors/ember_guard/EmberGuard.tscn")
const MOTION := preload("res://actors/ember_guard/guard_motion.gd")
const GAIT := preload("res://actors/ember_guard/guard_locomotion.gd")
const AREA := preload("res://actors/ember_guard/guard_walkable_area.gd")
const STEP := 1.0 / 120.0
const HEADINGS: Array[Vector2] = [
	Vector2.RIGHT, Vector2.UP, Vector2.DOWN, Vector2(1, -1),
	Vector2.LEFT, Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1),
]
const LABELS := ["Right", "Up", "Down", "Up-right", "Left", "Up-left", "Down-left", "Down-right"]
const SUPPORT_PALETTE := [Color("e5ad59"), Color("73cad9")]
const SIZE := Vector2i(920, 452)
const FRAMES := 24


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or args.size() > 2:
		push_error("Expected an output directory and optionally combat or relaxed.")
		quit(ERR_INVALID_PARAMETER)
		return
	var stance := StringName(args[1]) if args.size() == 2 else &"combat"
	if stance not in [&"combat", &"relaxed"]:
		push_error("Expected combat or relaxed.")
		quit(ERR_INVALID_PARAMETER)
		return
	var output := args[0]
	var error := DirAccess.make_dir_recursive_absolute(output)
	if error == OK:
		error = await _capture(output, stance, false)
	if error == OK:
		error = await _capture(output, stance, true)
	quit(error)


func _capture(output: String, stance: StringName, running: bool) -> Error:
	var viewport := SubViewport.new()
	viewport.size = SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	root.add_child(viewport)
	var background := ColorRect.new()
	background.color = Color("e8e3d9")
	background.size = Vector2(SIZE)
	viewport.add_child(background)
	var stage := Node2D.new()
	viewport.add_child(stage)
	var area := AREA.new(Rect2(-3000, -3000, 6000, 6000))
	var rigs: Array[EmberGuard] = []
	var motions: Array[MOTION] = []
	var view_roots: Array[Node2D] = []
	var origins: Array[Vector2] = []
	var markers: Array[Array] = []
	var anchors: Array[Vector2] = []
	for index in HEADINGS.size():
		var origin := Vector2(112.0 + 230.0 * (index % 4), 183.0 + 226.0 * (index / 4))
		origins.append(origin)
		var floor_line := Line2D.new()
		floor_line.default_color = Color("9e9a88")
		floor_line.width = 1.0
		floor_line.points = PackedVector2Array([origin + Vector2(-100, 0), origin + Vector2(108, 0)])
		stage.add_child(floor_line)
		var label := Label.new()
		label.text = LABELS[index]
		label.position = origin + Vector2(-99.0, 10.0)
		label.add_theme_color_override(&"font_color", Color("364439"))
		stage.add_child(label)
		var camera_position := Node2D.new()
		stage.add_child(camera_position)
		view_roots.append(camera_position)
		var rig := GUARD.instantiate() as EmberGuard
		camera_position.add_child(rig)
		rig.equip_leg_set(&"diagnostic")
		rigs.append(rig)
		var motion := MOTION.new(rig, stance)
		motion.reset(1)
		for tick in 72:
			motion.advance_2d(STEP, HEADINGS[index], running, area)
		anchors.append(rig.position)
		motions.append(motion)
		var indicators: Array[Polygon2D] = []
		for side in 2:
			var marker := Polygon2D.new()
			marker.polygon = PackedVector2Array([Vector2(-4, 1), Vector2(4, 1), Vector2(4, 3), Vector2(-4, 3)])
			marker.color = SUPPORT_PALETTE[side]
			stage.add_child(marker)
			indicators.append(marker)
		markers.append(indicators)

	var mode := "run" if running else "walk"
	var duration := GAIT.duration(running)
	var phases: Array[Array] = []
	for frame in FRAMES:
		var row: Array[Dictionary] = []
		for index in motions.size():
			if frame > 0:
				motions[index].advance_2d(duration / FRAMES, HEADINGS[index], running, area)
			var rig := rigs[index]
			view_roots[index].position = origins[index] - rig.position + (rig.position - anchors[index]) * 0.09
			var diag := rig.diagnostics()
			var pins := []
			for side in 2:
				var contact: Dictionary = diag.contacts[side]
				var marker: Polygon2D = markers[index][side]
				marker.visible = contact.planted
				marker.global_position = rig.to_global(contact.support_point)
				pins.append({"side": contact.side, "planted": contact.planted,
					"x": contact.support_point.x, "y": contact.support_point.y})
			row.append({"heading": LABELS[index], "phase": motions[index].snapshot().phase, "contacts": pins})
		phases.append(row)
		await process_frame
		await RenderingServer.frame_post_draw
		var path := output.path_join("%s-%02d.png" % [mode, frame])
		var error := viewport.get_texture().get_image().save_png(path)
		if error != OK:
			viewport.queue_free()
			return error
	var samples := FileAccess.open(output.path_join("%s-phases.json" % mode), FileAccess.WRITE)
	if samples == null:
		viewport.queue_free()
		return FileAccess.get_open_error()
	samples.store_string(JSON.stringify(phases, " "))
	viewport.queue_free()
	return OK
