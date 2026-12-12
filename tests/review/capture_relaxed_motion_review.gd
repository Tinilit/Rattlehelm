extends "res://tests/review/capture_relaxed_grip_review.gd"
## Samples the live controller for paired Relaxed motion and coverage review.

const MOVEMENTS := ["idle", "walk", "run"]
const DUAL_CASES := [
	["dual-falchions", &"falchion", &"falchion", 1],
	["falchion-dagger", &"falchion", &"dagger", -1],
	["dagger-falchion", &"dagger", &"falchion", 1],
]


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() not in [2, 3] or args[0] not in ["baseline", "current"]:
		push_error("Expected baseline or current, a scratch directory and an optional capture group.")
		quit(ERR_INVALID_PARAMETER)
		return
	_output = args[1]
	var current := args[0] == "current"
	var group := args[2] if args.size() == 3 else "all"
	var run_only := group == "run"
	var result := DirAccess.make_dir_recursive_absolute(_output)
	if result == OK and group in ["all", "coverage", "run"]:
		result = await _capture_coverage(run_only)
	if result == OK and group in ["all", "motions", "run"]:
		result = await _capture_motion_clips(current, run_only)
	if result == OK and current and group in ["all", "transitions"]:
		result = await _capture_transitions()
	if result == OK and current and group in ["all", "yard"]:
		result = await _capture_training_yard()
	if result != OK:
		push_error("Relaxed motion review stopped with error %d." % result)
	quit(result)


func _mount_relaxed(near: StringName, far: StringName, facing: int) -> bool:
	_mount_lab(Vector2(378.0, FLOOR), 1.90, false)
	_rig.set_facing(facing)
	if not _rig.equip_hand(&"near", near) or not _rig.equip_hand(&"far", far):
		return false
	_motion = MOTION.new(_rig, &"relaxed")
	return true


func _capture_coverage(run_only: bool) -> Error:
	var folder := _folder("coverage")
	var samples := {}
	if run_only and FileAccess.file_exists(folder.path_join("metrics.json")):
		var previous: Variant = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("metrics.json")))
		if previous is Dictionary:
			samples = previous
	var movements := ["run"] if run_only else MOVEMENTS
	for near: StringName in ITEMS:
		for far: StringName in ITEMS:
			for facing: int in [1, -1]:
				var direction := "right" if facing > 0 else "left"
				var id := "%s-%s-%s" % [_label(near), _label(far), direction]
				for movement: String in movements:
					if not _mount_relaxed(near, far, facing):
						return ERR_INVALID_DATA
					_step_movement(movement, 0.47)
					var result := await _save_pose(folder, "%s-%s" % [id, movement], samples)
					if result != OK:
						return result
					_clear_stage()
	_write_json(folder.path_join("metrics.json"), samples)
	print("Coverage · %d state/loadout/facing poses" % samples.size())

	folder = _folder("run-phases")
	samples.clear()
	if not _mount_relaxed(&"falchion", &"dagger", 1):
		return ERR_INVALID_DATA
	_step_movement("run", 0.39)
	var last_phase: float = _motion.call(&"snapshot").phase
	var in_cycle := false
	var index := 0
	for tick in 160:
		_step_movement("run", STEP)
		var phase: float = _motion.call(&"snapshot").phase
		if phase < last_phase:
			in_cycle = true
		last_phase = phase
		if not in_cycle or phase + 0.0001 < float(index) / 16.0:
			continue
		var key := "run-%02d" % index
		var result := await _save_pose(folder, key, samples)
		if result != OK:
			return result
		for contact: Dictionary in _rig.diagnostics().contacts:
			samples[key]["%s_planted" % contact.side] = contact.planted
		index += 1
		if index == 16:
			break
	if index != 16:
		return ERR_INVALID_DATA
	_write_json(folder.path_join("metrics.json"), samples)
	_clear_stage()
	print("Run · %d native phase samples across the entire cycle" % index)
	return OK


func _capture_motion_clips(include_dual: bool, run_only: bool) -> Error:
	for movement: String in (["run"] if run_only else MOVEMENTS):
		var ticks := 360 if movement == "idle" else 240
		var result := await _capture_clip(movement, movement, &"falchion", &"dagger", 1, ticks)
		if result != OK:
			return result
	if not include_dual:
		print("Motion · 3 matched baseline clips")
		return OK
	for pair: Array in DUAL_CASES:
		for movement: String in (["run"] if run_only else ["walk", "run"]):
			var result := await _capture_clip("%s-%s" % [pair[0], movement], movement, pair[1], pair[2], pair[3], 144)
			if result != OK:
				return result
	print("Motion · Run clips refreshed" if run_only else "Motion · 3 matched clips and 6 dual-wield clips")
	return OK


func _capture_clip(id: String, movement: String, near: StringName, far: StringName, facing: int, ticks: int) -> Error:
	if not _mount_relaxed(near, far, facing):
		return ERR_INVALID_DATA
	var folder := _folder(id)
	_step_movement(movement, 0.32 if movement != "idle" else 0.07)
	for tick in ticks:
		_step_movement(movement, STEP)
		if tick % 2 != 0:
			continue
		var result := await _save_current(folder.path_join("%04d.png" % (tick / 2)))
		if result != OK:
			return result
	_clear_stage()
	return OK


func _step_movement(movement: String, delta: float) -> void:
	if movement == "idle":
		_motion.call(&"advance", delta, 0.0, false)
	else:
		_motion.call(&"advance_in_place", delta, movement == "run")


func _capture_transitions() -> Error:
	if not _mount_relaxed(&"falchion", &"dagger", 1):
		return ERR_INVALID_DATA
	var folder := _folder("transitions")
	var samples: Array[Dictionary] = []
	for tick in 680:
		if tick in [336, 414] and not _motion.call(&"toggle_stance"):
			return ERR_INVALID_DATA
		if tick == 555 and not _motion.call(&"request_attack", &"horizontal", &"near"):
			return ERR_INVALID_DATA
		if tick >= 60 and tick < 151:
			_step_movement("walk", STEP)
		elif (tick >= 151 and tick < 270) or (tick >= 472 and tick < 555):
			_step_movement("run", STEP)
		else:
			_step_movement("idle", STEP)
		if tick % 2 != 0:
			continue
		var timing: Dictionary = _motion.call(&"snapshot")
		samples.append({"tick": tick, "state": timing.state, "stance": timing.stance,
			"transitioning": timing.stance_transitioning, "active": timing.active})
		var result := await _save_current(folder.path_join("%04d.png" % (tick / 2)))
		if result != OK:
			return result
	_write_json(folder.path_join("metrics.json"), samples)
	_clear_stage()
	print("Transitions · Idle to Walk to Run, stance toggles, and Run to Attack")
	return OK


func _capture_training_yard() -> Error:
	_mount_viewport(Vector2i(1280, 720))
	_yard = YARD.instantiate() as Node2D
	_viewport.add_child(_yard)
	_yard.set_physics_process(false)
	_yard.set_process_input(false)
	_yard.set_process_unhandled_input(false)
	_rig = _yard.get(&"guard") as EmberGuard
	if _rig == null:
		return ERR_UNAVAILABLE
	var stand := _yard.get(&"equipment_stand") as Node2D
	for tick in 110:
		_yard.call(&"tick", YARD_STEP, _axis_to(Vector2(508, 530)), tick < 65)
	if stand == null or not stand.call(&"try_open") or not stand.call(&"select_item", &"far", &"dagger"):
		return ERR_INVALID_DATA
	stand.call(&"close")
	var folder := _folder("training-yard")
	var samples: Array[Dictionary] = []
	for tick in 322:
		var axis := Vector2.ZERO
		if tick >= 25 and tick < 106:
			axis = _axis_to(Vector2(624, 548))
		elif tick >= 112 and tick < 202:
			axis = _axis_to(Vector2(793, 525))
		elif tick >= 253 and tick < 310:
			axis = _axis_to(Vector2(692, 562))
		var running := (tick >= 112 and tick < 202) or tick >= 253
		_yard.call(&"tick", YARD_STEP, axis, running)
		if tick == 106:
			var still := await _save_current(_output.path_join("training-yard.png"))
			if still != OK:
				return still
		if tick % 2 != 0:
			continue
		var timing: Dictionary = _yard.call(&"snapshot")
		samples.append({"state": timing.state, "stance": timing.stance, "facing": timing.facing, "position": _xy(_rig.position)})
		var result := await _save_current(folder.path_join("%04d.png" % (tick / 2)))
		if result != OK:
			return result
	_write_json(folder.path_join("metrics.json"), samples)
	_clear_stage()
	print("Training Yard · live Workshop equipment and actual movement")
	return OK
