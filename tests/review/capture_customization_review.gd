extends "res://actors/ember_guard/review/capture_belt_review.gd"
## Renders the live rig at deterministic times for the customization review.

const MOVES: Array[StringName] = [&"horizontal", &"reverse", &"overhead", &"thrust"]
const WEAPONS: Array[StringName] = [&"falchion", &"dagger"]
const GRIP_PHASES := [0.145, 0.25, 0.34, 0.37, 0.395, 0.43, 0.49, 0.60, 0.74]
const HEADS: Array[StringName] = [&"adventurer", &"veteran", &"rogue"]
const HAIRSTYLES: Array[StringName] = [&"bald", &"ember_guard", &"short_crop", &"swept_back",
	&"messy_adventurer", &"mohawk", &"long_hair"]
const EXPRESSIONS: Array[StringName] = [&"neutral", &"effort", &"pain", &"closed"]
const PLANE := preload("res://actors/ember_guard/guard_walkable_area.gd")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2 or args.size() > 3 or args[0] not in ["baseline", "current"]:
		push_error("Expected baseline or current, an output directory and an optional capture group.")
		quit(ERR_INVALID_PARAMETER)
		return
	var current := args[0] == "current"
	var group := args[2] if args.size() == 3 else "all"
	_output = args[1]
	var result := DirAccess.make_dir_recursive_absolute(_output)
	if result == OK and group in ["all", "run"]:
		result = await _capture_diagnostic_run()
	if result == OK and group in ["all", "depth"]:
		result = await _capture_depth_run()
	if result == OK and group in ["all", "grips"]:
		result = await _capture_grip_poses()
	if result == OK and group in ["all", "combat"]:
		result = await _capture_mixed_combos(current)
		if result == OK and current:
			result = await _capture_weapon_attacks()
	if result == OK and current and group in ["all", "heads"]:
		result = await _capture_appearance()
	if result == OK and current and group in ["all", "stances"]:
		result = await _capture_stances()
	if result == OK and current and group == "stance-transition":
		result = await _capture_stance_sequences(["stance-transition"])
	if result == OK and current and group in ["all", "workshop"]:
		result = await _capture_workshop()
	if result != OK:
		push_error("Customization capture stopped with error %d." % result)
	quit(result)


func _capture_diagnostic_run() -> Error:
	var folder := _folder("diagnostic-run")
	_mount_lab(Vector2(68.0, FLOOR), 1.45, true)
	if not _rig.equip_leg_set(&"diagnostic"):
		return ERR_INVALID_DATA
	_motion = MOTION.new(_rig)
	var samples: Array[Dictionary] = []
	for tick in 244:
		_motion.call(&"advance", STEP, 1.0, true)
		var pose := _flat_pose(_rig.diagnostics())
		var timing: Dictionary = _motion.call(&"snapshot")
		pose.merge({"tick": tick, "phase": timing.phase, "position": _xy(_rig.position)})
		samples.append(pose)
		if tick % 4 == 0:
			var result := await _save_current(folder.path_join("%04d.png" % (tick / 4)))
			if result != OK:
				return result
	_write_json(folder.path_join("metrics.json"), samples)
	_clear_stage()

	folder = _folder("diagnostic-phases")
	_mount_lab(Vector2(368.0, FLOOR), 1.85, false)
	if not _rig.equip_leg_set(&"diagnostic"):
		return ERR_INVALID_DATA
	var overlay := OVERLAY.new()
	_viewport.add_child(overlay)
	var base := _rig.motion_base_pose()
	samples.clear()
	for tick in 241:
		var phase := float(tick) / 240.0
		_rig.apply_motion_pose(base.merged(GAIT.sample(phase, true, true, false), true))
		var view := _rig.diagnostics()
		var pose := _flat_pose(view)
		pose.phase = phase
		for contact: Dictionary in view.contacts:
			pose["%s_heel" % contact.side] = _xy(contact.heel)
			pose["%s_toe" % contact.side] = _xy(contact.toe)
		samples.append(pose)
		if tick % 15 != 0 or tick == 240:
			continue
		overlay.hide()
		var result := await _save_current(folder.path_join("pose-%02d.png" % (tick / 15)))
		if result != OK:
			return result
		overlay.update_view(view, _rig.global_transform, Vector2(SIZE), &"leg_support")
		overlay.show()
		result = await _save_current(folder.path_join("overlay-%02d.png" % (tick / 15)))
		if result != OK:
			return result
	_write_json(folder.path_join("metrics.json"), samples)
	_clear_stage()
	print("Diagnostic run · 61 travelling frames, 16 pose images, 241 phase samples")
	return OK


func _capture_depth_run() -> Error:
	var folder := _folder("depth-run")
	_mount_lab(Vector2(368.0, FLOOR), 1.9, false)
	if not _rig.equip_leg_set(&"diagnostic"):
		return ERR_INVALID_DATA
	_motion = MOTION.new(_rig)
	var area := PLANE.new(Rect2(-135.0, -65.0, 270.0, 560.0))
	var samples: Array[Dictionary] = []
	for tick in 244:
		_motion.call(&"advance_2d", STEP, Vector2.DOWN, true, area)
		_stage.position.y = FLOOR - _rig.position.y * _stage.scale.y
		var pose := _flat_pose(_rig.diagnostics())
		var timing: Dictionary = _motion.call(&"snapshot")
		pose.merge({"tick": tick, "phase": timing.phase, "position": _xy(_rig.position)})
		samples.append(pose)
		var result := await _save_current(folder.path_join("%04d.png" % tick))
		if result != OK:
			return result
	_write_json(folder.path_join("metrics.json"), samples)
	_clear_stage()
	print("Run toward the camera · %d native 120 Hz frames" % samples.size())
	return OK


func _capture_grip_poses() -> Error:
	var folder := _folder("grips")
	var samples: Array[Dictionary] = []
	for move: StringName in MOVES:
		for weapon: StringName in WEAPONS:
			for side: StringName in SIDES:
				for facing: int in [1, -1]:
					_mount_lab(Vector2(368.0, FLOOR), 1.9, false)
					_rig.set_facing(facing)
					if not _set_weapons(weapon if side == &"near" else &"", weapon if side == &"far" else &""):
						return ERR_INVALID_DATA
					_motion = MOTION.new(_rig)
					if not _motion.call(&"request_attack", move, side):
						return ERR_INVALID_DATA
					var duration: float = _motion.call(&"snapshot").profile.duration
					var previous := 0.0
					for index in GRIP_PHASES.size():
						var target: float = duration * GRIP_PHASES[index]
						_motion.call(&"advance", target - previous, 0.0, false)
						previous = target
						var name := "%s-%s-%s-%s-%02d" % [move, weapon, side, "right" if facing > 0 else "left", index]
						var sample := _combat_frame(side)
						sample.file = name
						samples.append(sample)
						var result := await _save_current(folder.path_join(name + ".png"))
						if result != OK:
							return result
					_clear_stage()
	_write_json(folder.path_join("metrics.json"), samples)
	print("Grips · %d matched poses across four attacks, both weapons, hands and facings" % samples.size())
	return OK


func _capture_mixed_combos(current: bool) -> Error:
	for facing: int in [1, -1]:
		var folder := _folder("combo-" + ("right" if facing > 0 else "left"))
		_mount_lab(Vector2(368.0, FLOOR), 1.9, false)
		_rig.set_facing(facing)
		if not _set_weapons(&"falchion" if facing > 0 else &"dagger", &"dagger" if facing > 0 else &"falchion"):
			return ERR_INVALID_DATA
		_motion = MOTION.new(_rig)
		var starts: Array[Dictionary] = []
		var samples: Array[Dictionary] = []
		var started := func(move: StringName, side: StringName, serial: int) -> void:
			starts.append({"move": String(move), "side": String(side), "serial": serial, "item": String(_rig.held_item(side))})
		_motion.connect(&"attack_started", started)
		var requests := 0
		for tick in 192:
			var timing: Dictionary = _motion.call(&"snapshot")
			if tick == 13 or (requests > 0 and requests < 3 and starts.size() == requests
					and timing.state == &"attack" and timing.queued_attack == &"" and float(timing.time) >= 0.080):
				if not _motion.call(&"request_attack"):
					return ERR_INVALID_DATA
				requests += 1
			_motion.call(&"advance", STEP, 0.0, false)
			if tick % 4 != 0:
				continue
			timing = _motion.call(&"snapshot")
			if timing.state == &"attack":
				var sample := _combat_frame(timing.attack_side)
				sample.frame = tick / 4
				samples.append(sample)
			var result := await _save_current(folder.path_join("%04d.png" % (tick / 4)))
			if result != OK:
				return result
		_motion.disconnect(&"attack_started", started)
		if starts.size() != 3 or starts.map(func(event: Dictionary) -> String: return event.side) != ["near", "far", "near"]:
			push_error("Mixed combo did not alternate hands: %s." % [starts])
			return ERR_INVALID_DATA
		_write_json(folder.path_join("metrics.json"), {"starts": starts, "samples": samples})
		_clear_stage()
		print("Mixed combo · %s · %s" % ["current" if current else "baseline", starts])
	return OK


func _combat_frame(side: StringName) -> Dictionary:
	var timing: Dictionary = _motion.call(&"snapshot")
	var view := _rig.diagnostics()
	var z := {}
	for layer: Dictionary in view.layers:
		z[String(layer.id)] = layer.z
	var hand: Dictionary = view.hands[side]
	var other: Dictionary = view.hands[&"far" if side == &"near" else &"near"]
	var segment := _rig.weapon_segment(side)
	return {"move": String(timing.attack), "side": String(side), "weapon": String(hand.item),
		"phase": timing.phase, "time": timing.time, "active": timing.active, "facing": timing.facing,
		"grip": _xy(_rig.to_global(hand.grip)), "wrist": _xy(_rig.to_global(hand.wrist)),
		"support_grip": _xy(_rig.to_global(other.grip)), "head": _xy(_rig.to_global(view.joints.head)),
		"grip_style": String(hand.pose), "thumb_order": String(hand.thumb_order),
		"weapon_tip": _xy(segment[1]) if segment.size() == 2 else [], "layers": z}


func _set_weapons(near: StringName, far: StringName) -> bool:
	return _rig.equip_hand(&"near", near) and _rig.equip_hand(&"far", far)


func _capture_appearance() -> Error:
	var folder := _folder("appearance")
	_mount_lab(Vector2(368.0, 414.0), 2.27, false)
	if not _set_weapons(&"", &""):
		return ERR_INVALID_DATA
	var base := _rig.motion_base_pose()
	for head in HEADS:
		if not _rig.call(&"equip_head", head):
			return ERR_INVALID_DATA
		for hair in HAIRSTYLES:
			if not _rig.call(&"equip_hairstyle", hair):
				return ERR_INVALID_DATA
			_rig.apply_motion_pose(base)
			var result := await _save_current(folder.path_join("%s-%s.png" % [head, hair]))
			if result != OK:
				return result
		for expression in EXPRESSIONS:
			_rig.apply_motion_pose(base.merged({&"expression": expression}, true))
			var result := await _save_current(folder.path_join("%s-expression-%s.png" % [head, expression]))
			if result != OK:
				return result
	if _rig.has_method(&"hair_color_ids"):
		if not _rig.call(&"equip_head", &"adventurer") or not _rig.call(&"equip_hairstyle", &"long_hair"):
			return ERR_INVALID_DATA
		_rig.apply_motion_pose(base)
		var colors: Array[Array] = []
		for color: StringName in _rig.call(&"hair_color_ids"):
			if not _rig.call(&"equip_hair_color", color):
				return ERR_INVALID_DATA
			var info: Dictionary = _rig.call(&"hair_color_info", color)
			colors.append([String(color), String(info.get(&"label", color))])
			var result := await _save_current(folder.path_join("color-%s.png" % color))
			if result != OK:
				return result
		if not colors.is_empty():
			_write_json(folder.path_join("colors.json"), colors)
	_clear_stage()
	print("Appearance · 21 head and hairstyle combinations, 12 expressions at one camera")
	return OK


func _capture_stances() -> Error:
	var folder := _folder("stances")
	var slots: Array[StringName] = [&"", &"falchion", &"dagger"]
	for near in slots:
		for far in slots:
			_mount_lab(Vector2(368.0, FLOOR), 1.9, false)
			if not _set_weapons(near, far):
				return ERR_INVALID_DATA
			_motion = MOTION.new(_rig)
			for stance: StringName in [&"combat", &"relaxed"]:
				if _motion.call(&"get_stance") != stance and not _motion.call(&"set_stance", stance):
					return ERR_INVALID_DATA
				_motion.call(&"advance", 0.38, 0.0, false)
				var name := "%s_%s_%s" % [stance, "empty" if near.is_empty() else near, "empty" if far.is_empty() else far]
				var result := await _save_current(folder.path_join(name + ".png"))
				if result != OK:
					return result
			_clear_stage()
	print("Stances · 9 configurations per mode")
	return await _capture_stance_sequences(["relaxed-movement", "stance-transition"])


func _capture_stance_sequences(sequences: Array[String]) -> Error:
	for sequence in sequences:
		var folder := _folder(sequence)
		_mount_lab(Vector2(368.0, FLOOR), 1.9, false)
		if not _set_weapons(&"falchion", &"dagger"):
			return ERR_INVALID_DATA
		_motion = MOTION.new(_rig)
		if not _motion.call(&"set_stance", &"relaxed"):
			return ERR_INVALID_DATA
		_motion.call(&"advance", 0.4, 0.0, false)
		var samples: Array[Dictionary] = []
		for tick in (448 if sequence == "relaxed-movement" else 305):
			if sequence == "relaxed-movement" and tick >= 144 and tick < 384:
				_motion.call(&"advance_in_place", STEP, tick >= 264)
			else:
				if sequence == "stance-transition":
					if tick in [35, 110] and not _motion.call(&"toggle_stance"):
						return ERR_INVALID_DATA
					if tick == 204 and not _motion.call(&"request_attack", &"horizontal", &"near"):
						return ERR_INVALID_DATA
				_motion.call(&"advance", STEP, 0.0, false)
			if tick % 4 == 0:
				var timing: Dictionary = _motion.call(&"snapshot")
				samples.append({"time": float(tick) * STEP, "state": timing.state, "stance": timing.stance,
					"transitioning": timing.stance_transitioning, "active": timing.active})
				var result := await _save_current(folder.path_join("%04d.png" % (tick / 4)))
				if result != OK:
					return result
		_write_json(folder.path_join("metrics.json"), samples)
		_clear_stage()
	print("Stance motion · %s" % [sequences])
	return OK


func _capture_weapon_attacks() -> Error:
	var variants := [[&"horizontal", &"near"], [&"reverse", &"far"], [&"overhead", &"near"],
		[&"overhead", &"far"], [&"thrust", &"far"]]
	for weapon in WEAPONS:
		for clip: Array in variants:
			var move: StringName = clip[0]
			var side: StringName = clip[1]
			var folder := _folder("attack-%s-%s-%s" % [weapon, move, side])
			_mount_lab(Vector2(368.0, FLOOR), 1.9, false)
			if side == &"far":
				_rig.set_facing(-1)
			if not _set_weapons(weapon if side == &"near" else &"", weapon if side == &"far" else &""):
				return ERR_INVALID_DATA
			_motion = MOTION.new(_rig)
			var active_frames := 0
			for tick in 115:
				if tick == 18 and not _motion.call(&"request_attack", move, side):
					return ERR_INVALID_DATA
				_motion.call(&"advance", STEP, 0.0, false)
				if tick % 4 != 0:
					continue
				if _motion.call(&"snapshot").active:
					active_frames += 1
				var result := await _save_current(folder.path_join("%04d.png" % (tick / 4)))
				if result != OK:
					return result
			if active_frames == 0:
				return ERR_INVALID_DATA
			_clear_stage()
	print("Combat · ten live single-weapon examples")
	return OK


func _capture_workshop() -> Error:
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
	for tick in 130:
		_yard.call(&"tick", YARD_STEP, _axis_to(Vector2(508, 530)), tick < 75)
	if stand == null or not stand.call(&"try_open"):
		return ERR_INVALID_DATA
	for slot: Array in [[&"head", &"veteran"], [&"hairstyle", &"long_hair"], [&"legs", &"forest_scout"],
			[&"near", &"falchion"], [&"far", &"dagger"]]:
		if not stand.call(&"select_item", slot[0], slot[1]):
			return ERR_INVALID_DATA
	for tick in 6:
		await physics_frame
	await RenderingServer.frame_post_draw
	var folder := _folder("workshop")
	var result := await _save_current(folder.path_join("interface.png"))
	if result != OK:
		return result
	if stand.has_method(&"set_preview_mode") and stand.call(&"set_preview_mode", &"off_attack"):
		for tick in 14:
			await physics_frame
		result = await _save_current(folder.path_join("off-hand-preview.png"))
	_clear_stage()
	print("Workshop · current customization applied through the live stand")
	return result
