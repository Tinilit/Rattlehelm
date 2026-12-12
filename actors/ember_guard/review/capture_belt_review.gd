extends SceneTree
## Renders the live rig and Training Yard for the belt-scrolling review.

const GUARD := preload("res://actors/ember_guard/EmberGuard.tscn")
const YARD := preload("res://game/Main.tscn")
const MOTION := preload("res://actors/ember_guard/guard_motion.gd")
const GAIT := preload("res://actors/ember_guard/guard_locomotion.gd")
const ATTACKS := preload("res://actors/ember_guard/guard_attack_poses.gd")
const OVERLAY := preload("res://actors/ember_guard/review/pose_overlay.gd")
const SIZE := Vector2i(768, 432)
const STEP := 1.0 / 120.0
const YARD_STEP := 1.0 / 60.0
const FLOOR := 358.0
const SIDES: Array[StringName] = [&"near", &"far"]
const SETS: Array[StringName] = [&"ember_guard", &"forest_scout", &"crimson_mercenary", &"iron_wanderer", &"desert_raider", &"diagnostic"]
const OVERHEAD_TIMES := [0.181, 0.203, 0.221, 0.250, 0.280]

var _viewport: SubViewport
var _stage: Node2D
var _rig: EmberGuard
var _motion: RefCounted
var _yard: Node2D
var _output: String


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2 or args.size() > 3 or args[0] not in ["baseline", "current"]:
		push_error("Expected baseline or current, an output directory and an optional capture group.")
		quit(ERR_INVALID_PARAMETER)
		return
	_output = args[1]
	var group := args[2] if args.size() == 3 else "all"
	var result := DirAccess.make_dir_recursive_absolute(_output)
	if result == OK and group in ["all", "run"]:
		result = await _capture_running(false)
		if result == OK:
			result = await _capture_phases()
		if result == OK and args[0] == "current":
			result = await _capture_running(true)
	if result == OK and group in ["all", "overhead"]:
		result = await _capture_overhead()
	if result == OK and args[0] == "current" and group in ["all", "equipment"]:
		result = await _capture_equipment()
	if result == OK and args[0] == "current" and group in ["all", "combat"]:
		result = await _capture_combat()
	if result == OK and args[0] == "current" and group in ["all", "yard"]:
		result = await _capture_yard()
	quit(result)


func _capture_running(transitions: bool) -> Error:
	var id := "run-transitions" if transitions else "run-travel"
	var folder := _folder(id)
	_mount_lab(Vector2(75.0, FLOOR), 1.42, true)
	var samples: Array[Dictionary] = []
	var count := 310 if transitions else 244
	var frame := 0
	for tick in count:
		var axis := 1.0
		var running := true
		if transitions:
			axis = 0.0 if tick < 22 or tick >= 274 else 1.0
			running = tick < 121 or tick >= 192
		_motion.call(&"advance", STEP, axis, running)
		var sample := _flat_pose(_rig.diagnostics())
		var timing: Dictionary = _motion.call(&"snapshot")
		sample.merge({"tick": tick + 1, "frame": frame, "state": timing.state, "phase": timing.phase, "position": _xy(_rig.position)})
		samples.append(sample)
		if tick % 4 == 0:
			var result := await _save_current(folder.path_join("%04d.png" % frame))
			if result != OK:
				return result
			frame += 1
	var last: Vector2 = _rig.position
	_write_json(folder.path_join("metrics.json"), samples)
	print("%s · %d frames · %.2f px travelled" % [id, frame, last.x])
	_clear_stage()
	return OK


func _capture_phases() -> Error:
	var folder := _folder("run-phases")
	_mount_lab(Vector2(368.0, FLOOR), 1.8, false)
	var overlay := OVERLAY.new()
	_viewport.add_child(overlay)
	var samples: Array[Dictionary] = []
	var base := _rig.motion_base_pose()
	for index in 241:
		var phase := float(index) / 240.0
		_rig.apply_motion_pose(base.merged(GAIT.sample(phase, true, true, false), true))
		var view := _rig.diagnostics()
		var entry := _flat_pose(view)
		entry.phase = phase
		samples.append(entry)
		if index % 15 != 0 or index == 240:
			continue
		overlay.hide()
		var result := await _save_current(folder.path_join("pose-%02d.png" % (index / 15)))
		if result != OK:
			return result
		overlay.update_view(view, _rig.global_transform, Vector2(SIZE), &"leg_support")
		overlay.show()
		result = await _save_current(folder.path_join("overlay-%02d.png" % (index / 15)))
		if result != OK:
			return result
	_write_json(folder.path_join("metrics.json"), samples)
	print("Run cycle · 16 posed phases and 241 measured samples")
	_clear_stage()
	return OK


func _capture_overhead() -> Error:
	var folder := _folder("overhead")
	var samples: Array[Dictionary] = []
	for side: StringName in SIDES:
		for facing: int in [1, -1]:
			_mount_lab(Vector2(368.0, FLOOR), 1.75, false)
			_rig.set_facing(facing)
			_rig.equip_hand(&"near", &"falchion" if side == &"near" else &"")
			_rig.equip_hand(&"far", &"falchion" if side == &"far" else &"")
			_motion = MOTION.new(_rig)
			if not _motion.call(&"request_attack", &"overhead", side):
				return ERR_INVALID_DATA
			var elapsed := 0.0
			for index in OVERHEAD_TIMES.size():
				var moment: float = OVERHEAD_TIMES[index]
				_motion.call(&"advance", moment - elapsed, 0.0, false)
				elapsed = moment
				var name := "%s-%s-%02d" % [side, "right" if facing > 0 else "left", index]
				var timing: Dictionary = _motion.call(&"snapshot")
				var paint := _rig.diagnostics()
				var ids := [StringName("%s_upper_arm" % side), StringName("%s_forearm" % side),
					StringName("%s_hand" % side), StringName("%s_item" % side),
					StringName("%s_thumb" % side), StringName("%s_fingers" % side), &"head"]
				var layers := {}
				for layer: Dictionary in paint.layers:
					if layer.id in ids:
						layers[String(layer.id)] = layer.z
				samples.append({"file": name, "side": String(side), "facing": facing, "time": timing.time,
					"active": timing.active, "layers": layers, "tip": _xy(_rig.weapon_segment(side)[1])})
				var result := await _save_current(folder.path_join(name + ".png"))
				if result != OK:
					return result
			_clear_stage()
	_write_json(folder.path_join("metrics.json"), samples)
	print("Overhead · matched times, both hands and facings")
	return OK


func _capture_equipment() -> Error:
	var all_sets := _folder("equipment")
	for id: StringName in SETS:
		var folder := all_sets.path_join(String(id))
		DirAccess.make_dir_recursive_absolute(folder)
		_mount_lab(Vector2(354.0, FLOOR), 1.9, false)
		if not _rig.call(&"equip_leg_set", id):
			push_error("Cannot select lower-body set %s on the live rig." % id)
			return ERR_INVALID_DATA
		var result := await _save_current(folder.path_join("guard.png"))
		if result != OK:
			return result
		_motion = MOTION.new(_rig)
		for tick in 216:
			_motion.call(&"advance_in_place", STEP, true)
			if tick % 4 == 0:
				result = await _save_current(folder.path_join("%04d.png" % (tick / 4)))
				if result != OK:
					return result
		_clear_stage()
		print("Equipment · %s guard and run" % id)
	return OK


func _capture_combat() -> Error:
	var variants := [
		{"id": "main-hand", "move": &"horizontal", "side": &"near", "ticks": 134},
		{"id": "off-hand", "move": &"reverse", "side": &"far", "ticks": 130},
		{"id": "dual-combo", "move": &"", "side": &"", "ticks": 245},
	]
	for clip: Dictionary in variants:
		var folder := _folder(clip.id)
		_mount_lab(Vector2(350.0, FLOOR), 1.7, false)
		if not _rig.equip_hand(&"far", &"dagger"):
			return ERR_INVALID_DATA
		_motion = MOTION.new(_rig)
		var starts: Array[Dictionary] = []
		var strikes: Array[Dictionary] = []
		var started := func(move: StringName, side: StringName, serial: int) -> void:
			starts.append({"move": String(move), "side": String(side), "serial": serial, "item": String(_rig.held_item(side))})
		var sampled := func(side: StringName, serial: int, _previous: PackedVector2Array, current: PackedVector2Array) -> void:
			strikes.append({"side": String(side), "serial": serial, "time": _motion.call(&"snapshot").time,
				"from": _xy(current[0]), "to": _xy(current[1])})
		_motion.connect(&"attack_started", started)
		_motion.connect(&"strike_sampled", sampled)
		var requests := 0
		for tick in int(clip.ticks):
			var state: Dictionary = _motion.call(&"snapshot")
			if tick == 14 or (clip.id == "dual-combo" and requests > 0 and requests < 3 and starts.size() == requests
					and state.state == &"attack" and state.queued_attack == &"" and float(state.time) >= 0.084):
				if _motion.call(&"request_attack", clip.move, clip.side):
					requests += 1
			_motion.call(&"advance", STEP, 0.0, false)
			if tick % 4 == 0:
				var result := await _save_current(folder.path_join("%04d.png" % (tick / 4)))
				if result != OK:
					return result
		_motion.disconnect(&"attack_started", started)
		_motion.disconnect(&"strike_sampled", sampled)
		if starts.size() != (3 if clip.id == "dual-combo" else 1) or strikes.is_empty():
			push_error("Capture did not emit the required player attacks for %s." % clip.id)
			return ERR_INVALID_DATA
		_write_json(folder.path_join("metrics.json"), {"started": starts, "strikes": strikes})
		print("Combat · %s · %s" % [clip.id, starts])
		_clear_stage()
	return OK


func _capture_yard() -> Error:
	_mount_viewport(Vector2i(1280, 720))
	_yard = YARD.instantiate() as Node2D
	_viewport.add_child(_yard)
	_yard.set_physics_process(false)
	_yard.set_process_input(false)
	_yard.set_process_unhandled_input(false)
	_rig = _yard.get(&"guard") as EmberGuard
	_motion = _yard.get(&"motion")
	var stand := _yard.get(&"equipment_stand") as Node2D
	if _rig == null or _motion == null or stand == null:
		push_error("Training Yard requires the live guard, controller and equipment stand.")
		return ERR_UNAVAILABLE
	var original := _rig.position
	var movement := func(tick: int) -> Error:
		var axis := Vector2.ZERO
		var running := false
		if tick >= 8 and tick < 36:
			axis = Vector2.UP
		elif tick >= 36 and tick < 64:
			axis = Vector2.DOWN
		elif tick >= 64:
			axis = _axis_to(Vector2(508, 530))
			running = tick < 107
		_yard.call(&"tick", YARD_STEP, axis, running)
		return OK
	var result := await _yard_frames("yard-movement", 155, movement)
	if result != OK:
		return result
	result = await _save_current(_output.path_join("equipment-stand.png"))
	if result != OK:
		return result
	var menu := func(tick: int) -> Error:
		match tick:
			5:
				if not stand.call(&"try_open"):
					push_error("Guard stopped outside the equipment interaction range at %s." % _rig.position)
					return ERR_INVALID_DATA
			28:
				if not stand.call(&"select_item", &"legs", &"forest_scout"):
					return ERR_INVALID_DATA
			46:
				if not stand.call(&"select_item", &"far", &"dagger"):
					return ERR_INVALID_DATA
		_yard.call(&"tick", YARD_STEP, Vector2.ZERO, false)
		return OK
	result = await _yard_frames("yard-equipment", 102, menu)
	if result != OK:
		return result
	result = await _save_current(_output.path_join("equipment-interface.png"))
	if result != OK:
		return result
	stand.call(&"close")
	_yard.call(&"set_training_target", &"opponent")
	_yard.call(&"set_reaction_preset", &"hit_reaction")
	var attacks: Array[Dictionary] = []
	var damage: Array[Dictionary] = []
	var observed_states: Array[String] = []
	var on_attack := func(move: StringName, side: StringName, serial: int) -> void:
		attacks.append({"move": String(move), "side": String(side), "item": String(_rig.held_item(side)), "serial": serial})
	var on_damage := func(target: StringName, kind: StringName, _direction: Vector2, amount: int, fatal: bool) -> void:
		damage.append({"target": String(target), "kind": String(kind), "amount": amount, "fatal": fatal})
	_motion.connect(&"attack_started", on_attack)
	_yard.connect(&"damage_event", on_damage)
	var fighting := func(tick: int) -> Error:
		var axis := _axis_to(Vector2(686, 548)) if tick < 104 else Vector2.ZERO
		match tick:
			108:
				if not _yard.call(&"request_attack", &"horizontal", &"near", 1.0):
					return ERR_INVALID_DATA
			153:
				if not _yard.call(&"request_attack", &"reverse", &"far", 1.0):
					return ERR_INVALID_DATA
			202, 211, 230:
				if not _yard.call(&"request_attack", &"", &"", 1.0):
					return ERR_INVALID_DATA
		_yard.call(&"tick", YARD_STEP, axis, tick < 67)
		return OK
	result = await _yard_frames("yard-combat", 290, fighting)
	if result != OK:
		return result
	result = await _save_current(_output.path_join("training-yard.png"))
	if result != OK:
		return result
	var recovery := func(tick: int) -> Error:
		var axis := Vector2.ZERO
		if tick == 5 and not _yard.call(&"apply_training_hit", &"player", &"knockdown", Vector2.LEFT):
			return ERR_INVALID_DATA
		if tick >= 140 and tick < 221:
			axis = _axis_to(Vector2(508, 530))
		if tick == 223 and not stand.call(&"try_open"):
			return ERR_INVALID_DATA
		if tick == 245 and not stand.call(&"select_item", &"legs", &"crimson_mercenary"):
			return ERR_INVALID_DATA
		_yard.call(&"tick", YARD_STEP, axis, tick >= 140 and tick < 202)
		var state := String(_motion.call(&"snapshot").state)
		if observed_states.is_empty() or observed_states[-1] != state:
			observed_states.append(state)
		return OK
	result = await _yard_frames("yard-recovery", 273, recovery)
	if result != OK:
		return result
	_yard.disconnect(&"damage_event", on_damage)
	_motion.disconnect(&"attack_started", on_attack)
	var expected_moves := ["horizontal", "reverse", "horizontal", "reverse", "overhead"]
	var expected_sides := ["near", "far", "near", "far", "near"]
	var moves := attacks.map(func(event: Dictionary) -> String: return event.move)
	var sides := attacks.map(func(event: Dictionary) -> String: return event.side)
	if moves != expected_moves or sides != expected_sides or damage.size() < 2 \
			or not observed_states.has("get_up") or _rig.equipped_leg_set() != &"crimson_mercenary":
		push_error("Incomplete full Training Yard review: %s · %s · %s" % [attacks, damage, observed_states])
		return ERR_INVALID_DATA
	_write_json(_output.path_join("yard-proof.json"), {"start": _xy(original), "end": _xy(_rig.position),
		"attacks": attacks, "damage": damage, "recovery": observed_states,
		"final_set": String(_rig.equipped_leg_set()), "near": String(_rig.held_item(&"near")), "far": String(_rig.held_item(&"far"))})
	print("Training Yard · real equipment, five attacks using both hands, damage and rekit · %s" % [observed_states])
	_clear_stage()
	return OK


func _yard_frames(id: String, ticks: int, update: Callable) -> Error:
	var folder := _folder(id)
	var samples: Array[Dictionary] = []
	for tick in ticks:
		var result: Error = update.call(tick)
		if result != OK:
			return result
		if tick % 2 != 0:
			continue
		var state: Dictionary = _yard.call(&"snapshot")
		samples.append({"tick": tick, "state": state.state, "phase": state.phase, "position": _xy(_rig.position),
			"leg_set": String(_rig.equipped_leg_set()), "near": String(_rig.held_item(&"near")), "far": String(_rig.held_item(&"far"))})
		result = await _save_current(folder.path_join("%04d.png" % (tick / 2)))
		if result != OK:
			return result
	_write_json(folder.path_join("metrics.json"), samples)
	return OK


func _axis_to(target: Vector2) -> Vector2:
	var displacement := target - _rig.position
	return Vector2.ZERO if displacement.length() < 1.6 else displacement.normalized()


func _mount_lab(origin: Vector2, magnification: float, marks: bool) -> void:
	_mount_viewport(SIZE)
	var background := ColorRect.new()
	background.color = Color("293340")
	background.size = Vector2(SIZE)
	_viewport.add_child(background)
	var floor := ColorRect.new()
	floor.color = Color("232d39")
	floor.position.y = FLOOR
	floor.size = Vector2(float(SIZE.x), SIZE.y - FLOOR)
	_viewport.add_child(floor)
	var line := ColorRect.new()
	line.color = Color("768597")
	line.position.y = FLOOR
	line.size = Vector2(float(SIZE.x), 1.0)
	_viewport.add_child(line)
	_stage = Node2D.new()
	_stage.position = origin
	_stage.scale = Vector2.ONE * magnification
	_viewport.add_child(_stage)
	if marks:
		for x: int in range(-48, 500, 24):
			var mark := Line2D.new()
			mark.default_color = Color("65768a")
			mark.width = 1.0
			mark.points = PackedVector2Array([Vector2(x, 0), Vector2(x, 5)])
			_stage.add_child(mark)
	_rig = GUARD.instantiate() as EmberGuard
	_rig.show_ground_shadow = true
	_stage.add_child(_rig)
	_motion = MOTION.new(_rig)


func _mount_viewport(size: Vector2i) -> void:
	_viewport = SubViewport.new()
	_viewport.size = size
	_viewport.disable_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	root.add_child(_viewport)


func _clear_stage() -> void:
	_viewport.queue_free()
	_viewport = null
	_stage = null
	_rig = null
	_motion = null
	_yard = null


func _save_current(path: String) -> Error:
	_rig.reset_physics_interpolation()
	await RenderingServer.frame_post_draw
	var image := _viewport.get_texture().get_image()
	return image.save_png(path) if not image.is_empty() else ERR_CANT_CREATE


func _flat_pose(view: Dictionary) -> Dictionary:
	var points := {"pelvis": _xy(view.joints.pelvis)}
	for side: StringName in SIDES:
		var prefix := String(side)
		points[prefix + "_knee"] = _xy(view.joints[StringName(prefix + "_shin")])
		points[prefix + "_ankle"] = _xy(view.joints[StringName(prefix + "_foot")])
		points[prefix + "_grip"] = _xy(view.hands[side].grip)
	for contact: Dictionary in view.contacts:
		var prefix := String(contact.side)
		points[prefix + "_sole"] = _xy(contact.support_point)
		points[prefix + "_planted"] = contact.planted
		points[prefix + "_floor"] = contact.floor_y
	return points


func _xy(point: Vector2) -> Array[float]:
	return [point.x, point.y]


func _folder(id: String) -> String:
	var path := _output.path_join(id)
	DirAccess.make_dir_recursive_absolute(path)
	return path


func _write_json(path: String, data: Variant) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(data, ""))
