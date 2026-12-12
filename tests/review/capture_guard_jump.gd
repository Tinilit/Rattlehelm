extends "res://actors/ember_guard/review/capture_belt_review.gd"
## Samples the generated rig during jump phases and the normal Training Yard route.

const CONTACT_TIMES := [0.0583, 0.1000, 0.2500, 0.3813, 0.5500, 0.7167]
const CONTACT_NAMES := ["preparation", "takeoff", "rise", "apex", "fall", "landing"]


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() not in [1, 2]:
		push_error("Expected a scratch output directory and an optional contact or yard mode.")
		quit(ERR_INVALID_PARAMETER)
		return
	_output = args[0]
	var group := args[1] if args.size() == 2 else "all"
	var result := DirAccess.make_dir_recursive_absolute(_output)
	if result == OK and group in ["all", "contact"]:
		result = await _capture_contact_sheet()
	if result == OK and group in ["all", "yard"]:
		result = await _capture_gameplay()
	if result != OK:
		push_error("Jump capture stopped with error %d." % result)
	quit(result)


func _capture_contact_sheet() -> Error:
	_mount_lab(Vector2(366.0, FLOOR), 1.55, false)
	_rig.equip_hand(&"near", &"falchion")
	_rig.equip_hand(&"far", &"dagger")
	_motion = MOTION.new(_rig, &"relaxed")
	_motion.call(&"advance", 0.34, 0.0, false)
	if not _motion.call(&"request_jump"):
		return ERR_INVALID_DATA
	var samples := []
	var previous := 0.0
	for index in CONTACT_TIMES.size():
		var time: float = CONTACT_TIMES[index]
		_motion.call(&"advance", time - previous, 0.0, false)
		var timing: Dictionary = _motion.call(&"snapshot")
		if timing.jump_phase != CONTACT_NAMES[index]:
			return ERR_INVALID_DATA
		previous = time
		var result := await _save_current(_output.path_join("%d-%s.png" % [index, CONTACT_NAMES[index]]))
		if result != OK:
			return result
		samples.append({"phase": timing.jump_phase, "time": time, "height": timing.visual_height,
			"ground": _xy(_rig.position), "near_knee": _rig.diagnostics().knees.near,
			"far_knee": _rig.diagnostics().knees.far})
	_write_json(_output.path_join("contact.json"), samples)
	_clear_stage()
	return OK


func _capture_gameplay() -> Error:
	_mount_viewport(Vector2i(1280, 720))
	_yard = YARD.instantiate() as Node2D
	_viewport.add_child(_yard)
	_yard.set_physics_process(false)
	_yard.set_process_input(false)
	_yard.set_process_unhandled_input(false)
	_rig = _yard.get(&"guard") as EmberGuard
	if _rig == null or not _yard.has_method(&"request_jump"):
		return ERR_UNAVAILABLE
	if not _yard.call(&"set_loadout", &"mixed"):
		return ERR_INVALID_DATA
	_rig.position = Vector2(800.0, 578.0)
	var axis := Vector2(1.0, -0.29).normalized()
	for tick in 16:
		_yard.call(&"tick", YARD_STEP, axis, true)
	if not _yard.call(&"request_jump", axis, true):
		return ERR_INVALID_DATA
	var phases: Array[StringName] = []
	var to_capture: Array[StringName] = [&"takeoff", &"apex", &"landing"]
	for tick in 58:
		_yard.call(&"tick", YARD_STEP, axis, true)
		var motion: RefCounted = _yard.get(&"motion")
		var phase: StringName = motion.call(&"snapshot").jump_phase
		if phase in to_capture and phase not in phases:
			phases.append(phase)
			var result := await _save_current(_output.path_join("yard-%s.png" % phase))
			if result != OK:
				return result
	_clear_stage()
	return OK if phases.size() == to_capture.size() else ERR_INVALID_DATA
