extends "res://actors/ember_guard/review/capture_belt_review.gd"
## Captures held-item poses and joint registrations without changing the live rig.

const ITEMS: Array[StringName] = [&"", &"falchion", &"dagger"]
const ACTIVE_PAIRS := [[&"falchion", &""], [&"falchion", &"dagger"], [&"dagger", &"falchion"]]


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		push_error("Expected a scratch output directory.")
		quit(ERR_INVALID_PARAMETER)
		return
	_output = args[0]
	var result := DirAccess.make_dir_recursive_absolute(_output)
	if result == OK:
		result = await _capture_loadouts()
	if result == OK:
		result = await _capture_yard_idle()
	if result != OK:
		push_error("Relaxed grip capture stopped with error %d." % result)
	quit(result)


func _capture_loadouts() -> Error:
	var folder := _folder("poses")
	var samples := {}
	for near: StringName in ITEMS:
		for far: StringName in ITEMS:
			for facing: int in [1, -1]:
				_mount_lab(Vector2(368.0, FLOOR), 1.95, false)
				_rig.set_facing(facing)
				if not _rig.equip_hand(&"near", near) or not _rig.equip_hand(&"far", far):
					return ERR_INVALID_DATA
				_motion = MOTION.new(_rig, &"relaxed")
				_motion.call(&"advance", 0.36, 0.0, false)
				var key := "%s-%s-%s" % [_label(near), _label(far), "right" if facing > 0 else "left"]
				var result := await _save_pose(folder, key + "-idle", samples)
				if result != OK:
					return result
				if [near, far] in ACTIVE_PAIRS:
					for running: bool in [false, true]:
						_motion = MOTION.new(_rig, &"relaxed")
						_motion.call(&"advance", 0.36, 0.0, false)
						for index in 2:
							_motion.call(&"advance_in_place", 0.26 if index == 0 else 0.21, running)
							var name := "%s-%s-%d" % [key, "run" if running else "walk", index]
							result = await _save_pose(folder, name, samples)
							if result != OK:
								return result
				_clear_stage()
	_write_json(folder.path_join("metrics.json"), samples)
	print("Relaxed grip capture · %d poses across nine loadouts and both facings" % samples.size())
	return OK


func _save_pose(folder: String, name: String, samples: Dictionary) -> Error:
	var view := _rig.diagnostics()
	var timing: Dictionary = _motion.call(&"snapshot")
	var result := {"state": timing.state, "stance": timing.stance, "phase": timing.phase,
		"facing": timing.facing, "hands": {}}
	var layers := {}
	for layer: Dictionary in view.layers:
		layers[String(layer.id)] = layer.z
	result.layers = layers
	for side: StringName in SIDES:
		var hand: Dictionary = view.hands[side]
		var forearm: Vector2 = view.joints[StringName("%s_forearm" % side)]
		var shoulder: Vector2 = view.joints[StringName("%s_upper_arm" % side)]
		var in_hand := {}
		if not hand.item.is_empty():
			var item_id := StringName("%s_item" % side)
			var segment := _rig.weapon_segment(side)
			var part := _rig.get_part(item_id)
			if segment.size() != 2 or part == null or not part.visible:
				return ERR_INVALID_DATA
			var socket := _rig.get_grip_point(side).global_position
			in_hand = {"socket": _xy(socket), "item_origin": _xy(part.global_position),
				"blade": [_xy(segment[0]), _xy(segment[1])],
				"order": [layers[String(hand.back_layer)], layers[String(hand.thumb_layer)],
					layers[String(hand.item_layer)], layers[String(hand.front_layer)]]}
		var wrist_axis: Vector2 = hand.grip - hand.wrist
		var forearm_axis: Vector2 = hand.wrist - forearm
		result.hands[String(side)] = {"item": String(hand.item), "style": String(hand.pose),
			"anatomy": String(hand.anatomical_hand), "thumb_order": String(hand.thumb_order),
			"shoulder": _xy(_rig.to_global(shoulder)), "elbow": _xy(_rig.to_global(forearm)),
			"wrist": _xy(_rig.to_global(hand.wrist)), "grip": _xy(_rig.to_global(hand.grip)),
			"wrist_angle": rad_to_deg(forearm_axis.angle_to(wrist_axis)), "weapon": in_hand}
	samples[name] = result
	return await _save_current(folder.path_join(name + ".png"))


func _capture_yard_idle() -> Error:
	_mount_viewport(Vector2i(1280, 720))
	_yard = YARD.instantiate() as Node2D
	_viewport.add_child(_yard)
	_yard.set_physics_process(false)
	_rig = _yard.get(&"guard") as EmberGuard
	if _rig == null:
		return ERR_UNAVAILABLE
	for tick in 22:
		_yard.call(&"tick", YARD_STEP, Vector2.ZERO, false)
	var state: Dictionary = _yard.call(&"snapshot")
	if state.stance != &"relaxed" or state.state != &"idle" \
			or _rig.held_item(&"near") != &"falchion" or not _rig.held_item(&"far").is_empty():
		return ERR_INVALID_DATA
	var result := await _save_current(_output.path_join("training-yard.png"))
	_clear_stage()
	return result


func _label(item: StringName) -> String:
	return "empty" if item.is_empty() else String(item)
