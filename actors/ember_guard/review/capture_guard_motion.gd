extends SceneTree
## Renders the same controller and rig as the game at fixed physics and display steps.

const MOTION_PATH := "res://actors/ember_guard/guard_motion.gd"
const GUARD := preload("res://actors/ember_guard/EmberGuard.tscn")
const MAIN := preload("res://game/Main.tscn")
const CONTACT := preload("res://actors/ember_guard/review/motion_contact_sheet.gd")
const SIZE := Vector2i(768, 432)
const STEP := 1.0 / 60.0
const TICKS_PER_FRAME := 2
const FLOOR_Y := 358.0
const WORLD_SCALE := 1.6
const CLIPS := [
	{"name": "run-in-place", "mode": &"in_place", "seconds": 1.6},
	{"name": "run-travel", "mode": &"run", "seconds": 1.55},
	{"name": "run-training-yard", "mode": &"yard", "seconds": 1.85},
	{"name": "horizontal-slash", "mode": &"attack", "attack": &"horizontal", "sheet": true, "seconds": 1.2},
	{"name": "reverse-slash", "mode": &"attack", "attack": &"reverse", "sheet": true, "seconds": 1.2},
	{"name": "overhead-slash", "mode": &"attack", "attack": &"overhead", "sheet": true, "seconds": 1.35},
	{"name": "thrust", "mode": &"attack", "attack": &"thrust", "sheet": true, "seconds": 1.15},
	{"name": "three-hit-combo", "mode": &"combo", "count": 3, "seconds": 2.15},
	{"name": "near-hand-attack", "mode": &"attack", "attack": &"horizontal", "side": &"near", "seconds": 1.2},
	{"name": "far-hand-attack", "mode": &"attack", "attack": &"horizontal", "side": &"far", "seconds": 1.2},
	{"name": "alternating-dual-wield", "mode": &"combo", "count": 3, "dual": true, "seconds": 2.15},
	{"name": "run-attack-movement", "mode": &"transition", "attack": &"horizontal", "seconds": 2.1},
]

var _motion_script: Script
var _view: SubViewport
var _world: Node2D
var _game: Node2D
var _rig: Node2D
var _motion: RefCounted


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or args.size() > 2:
		push_error("Expected a capture directory and optional clip name.")
		quit(ERR_INVALID_PARAMETER)
		return
	_motion_script = load(MOTION_PATH) as Script
	if _motion_script == null:
		quit(ERR_CANT_OPEN)
		return
	var directory := args[0]
	var selected := args[1] if args.size() == 2 else ""
	var result := DirAccess.make_dir_recursive_absolute(directory)
	if result != OK:
		quit(result)
		return
	var matched := false
	for clip: Dictionary in CLIPS:
		if not selected.is_empty() and clip.name != selected:
			continue
		matched = true
		result = await _capture(clip, directory)
		if result != OK:
			quit(result)
			return
	if not matched:
		push_error("Unknown review clip '%s'." % selected)
	quit(OK if matched else ERR_INVALID_PARAMETER)


func _capture(clip: Dictionary, directory: String) -> Error:
	var frames := directory.path_join(clip.name)
	var result := DirAccess.make_dir_recursive_absolute(frames)
	if result != OK:
		return result
	_mount_stage(clip)
	await RenderingServer.frame_post_draw
	var start_x := _rig.position.x
	var sample_count := roundi(float(clip.seconds) / STEP)
	var wants_sheet := bool(clip.get("sheet", false))
	var samples: Array[Dictionary] = []
	var live_blades: Array[Dictionary] = []
	if wants_sheet:
		_motion.connect(&"strike_sampled", func(_side: StringName, _serial: int,
				_previous: PackedVector2Array, current: PackedVector2Array) -> void:
			var live_state: Dictionary = _motion.call(&"snapshot")
			live_blades.append({"time": live_state.get("time", 0.0), "segment": current}))
	var events: Array[Dictionary] = []
	var states: Array[StringName] = []
	var previous_id := -1
	var accepted := 0
	var emitted_frames := 0
	for tick: int in range(sample_count + 1):
		var before: Dictionary = _motion.call(&"snapshot")
		if _wants_attack(clip, tick, accepted, before):
			var attack: StringName = clip.get("attack", &"")
			var side: StringName = clip.get("side", &"")
			if _motion.call(&"request_attack", attack, side):
				accepted += 1
		if tick > 0:
			_step(clip.mode, tick)
		var state: Dictionary = _motion.call(&"snapshot")
		var kind: StringName = state.get("state", &"")
		if states.is_empty() or states.back() != kind:
			states.append(kind)
		var serial := int(state.get("attack_id", -1))
		if kind == &"attack" and serial != previous_id:
			events.append({"attack": state.get("attack", &""), "side": state.get("attack_side", &""), "tick": tick})
			previous_id = serial
		var needs_frame := tick % TICKS_PER_FRAME == 0
		var sample := {}
		if wants_sheet and kind == &"attack":
			sample = _sample_attack(state)
			samples.append(sample)
		if needs_frame or not sample.is_empty():
			_rig.reset_physics_interpolation()
			await RenderingServer.frame_post_draw
			var image := _view.get_texture().get_image()
			if not sample.is_empty():
				sample["texture"] = ImageTexture.create_from_image(image)
			if needs_frame:
				result = image.save_png(frames.path_join("%04d.png" % emitted_frames))
				if result != OK:
					return result
				emitted_frames += 1
	var travel := _rig.position.x - start_x
	result = _verify_clip(clip, states, events, travel, samples)
	_view.queue_free()
	if result != OK:
		return result
	print("Captured %s · %d frames · %.1f px · %s · %s" % [clip.name, emitted_frames, travel, states, events])
	if wants_sheet:
		if live_blades.is_empty():
			push_error("%s had no emitted live blade events." % clip.name)
			return ERR_INVALID_DATA
		var sheet := CONTACT.new()
		root.add_child(sheet)
		result = await sheet.save_attack(clip.name, samples, live_blades, directory)
		sheet.queue_free()
	return result


func _mount_stage(clip: Dictionary) -> void:
	_view = SubViewport.new()
	_view.size = SIZE
	_view.disable_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	root.add_child(_view)
	_game = null
	if clip.mode == &"yard":
		_game = MAIN.instantiate() as Node2D
		_game.set("effects_enabled", false)
		_game.set("show_controls", false)
		_game.scale = Vector2.ONE * float(SIZE.x) / 1280.0
		_view.add_child(_game)
		_game.set_physics_process(false)
		_game.set_process_unhandled_input(false)
		_world = _game
		_rig = _game.get_node(^"EmberGuard") as Node2D
		_motion = _game.get("motion")
		return
	var paper := ColorRect.new()
	paper.color = Color("293340")
	paper.size = Vector2(SIZE)
	_view.add_child(paper)
	var ground := ColorRect.new()
	ground.color = Color("202a36")
	ground.position.y = FLOOR_Y
	ground.size = Vector2(float(SIZE.x), SIZE.y - FLOOR_Y)
	_view.add_child(ground)
	var line := ColorRect.new()
	line.color = Color("677789")
	line.position = Vector2(12, FLOOR_Y)
	line.size = Vector2(SIZE.x - 24, 1)
	_view.add_child(line)
	_world = Node2D.new()
	_world.scale = Vector2.ONE * WORLD_SCALE
	var travels: bool = clip.mode in [&"run", &"transition"]
	_world.position = Vector2(108.0 if travels else 356.0, FLOOR_Y)
	_view.add_child(_world)
	if travels:
		for x: int in range(-48, 432, 24):
			var mark := Line2D.new()
			mark.default_color = Color("596a7b")
			mark.width = 1.0
			mark.points = PackedVector2Array([Vector2(x, 0), Vector2(x, 4)])
			_world.add_child(mark)
	_rig = GUARD.instantiate() as Node2D
	_rig.set("show_ground_shadow", true)
	_world.add_child(_rig)
	if bool(clip.get("dual", false)):
		_rig.call(&"set_grip_pose", 4)
	elif clip.get("side", &"") == &"far":
		_rig.call(&"set_grip_pose", 1)
	_motion = _motion_script.new(_rig)


func _step(mode: StringName, tick: int) -> void:
	match mode:
		&"yard": _game.call(&"tick", STEP, 1.0, true)
		&"in_place": _motion.call(&"advance_in_place", STEP, true)
		&"run": _motion.call(&"advance", STEP, 1.0, true)
		&"transition":
			var running := tick < 64
			_motion.call(&"advance", STEP, 1.0 if running else 0.72, running)
		_: _motion.call(&"advance", STEP, 0.0, false)


func _wants_attack(clip: Dictionary, tick: int, accepted: int, current: Dictionary) -> bool:
	var mode: StringName = clip.mode
	if mode not in [&"attack", &"combo", &"transition"]:
		return false
	if accepted == 0:
		return tick >= (30 if mode == &"transition" else 11)
	return (mode == &"combo" and accepted < int(clip.count) and current.get("state", &"") == &"attack"
		and current.get("queued_attack", &"") == &"" and float(current.get("time", 0.0)) > 0.08)


func _sample_attack(state: Dictionary) -> Dictionary:
	var side: StringName = state.get("attack_side", &"near")
	var segment: PackedVector2Array = _rig.call(&"weapon_segment", side)
	var pose: Dictionary = _rig.call(&"diagnostics")
	return {
		"time": float(state.get("time", 0.0)),
		"active": bool(state.get("active", false)), "profile": state.get("profile", {}),
		"pose": pose, "side": side, "segment": segment, "transform": _rig.global_transform,
		"grip_paint": _sample_grip_paint(pose, side),
	}


func _sample_grip_paint(pose: Dictionary, side: StringName) -> Array[Dictionary]:
	var hand: Dictionary = pose["hands"][side]
	var ids := [hand["back_layer"], hand["item_layer"], hand["front_layer"], hand["thumb_layer"],
		StringName("%s_upper_arm" % side), StringName("%s_forearm" % side),
		StringName("%s_bracer" % side), StringName("%s_pauldron" % side)]
	var paint: Array[Dictionary] = []
	for record: Dictionary in pose["layers"]:
		if record.id not in ids:
			continue
		var sprite := _rig.call(&"get_part", record.id) as Sprite2D
		if sprite != null and sprite.texture != null:
			paint.append({"texture": sprite.texture, "transform": sprite.global_transform,
				"offset": sprite.offset, "centered": sprite.centered, "flip_h": sprite.flip_h,
				"flip_v": sprite.flip_v, "modulate": sprite.self_modulate})
	return paint


func _verify_clip(clip: Dictionary, states: Array[StringName], events: Array[Dictionary],
		travel: float, samples: Array[Dictionary]) -> Error:
	var expected_count := int(clip.get("count", 1 if clip.mode in [&"attack", &"transition"] else 0))
	if events.size() != expected_count:
		push_error("%s started %d attacks, expected %d." % [clip.name, events.size(), expected_count])
		return ERR_INVALID_DATA
	if clip.has("attack") and events[0].attack != clip.attack:
		push_error("%s started a different attack: %s." % [clip.name, events[0].attack])
		return ERR_INVALID_DATA
	if clip.has("side") and events[0].side != clip.side:
		push_error("%s started on the wrong hand: %s." % [clip.name, events[0].side])
		return ERR_INVALID_DATA
	if clip.mode == &"combo":
		var order := [&"horizontal", &"reverse", &"overhead"]
		for index: int in range(events.size()):
			if events[index].attack != order[index]:
				push_error("%s broke the attack sequence at position %d." % [clip.name, index])
				return ERR_INVALID_DATA
	if clip.mode in [&"in_place", &"run", &"yard", &"transition"] and not states.has(&"run"):
		push_error("%s did not enter the production run state." % clip.name)
		return ERR_INVALID_DATA
	if (clip.mode == &"in_place" and absf(travel) > 0.01) or (clip.mode in [&"run", &"yard"] and travel < 40.0):
		push_error("%s has incorrect root travel: %.2f." % [clip.name, travel])
		return ERR_INVALID_DATA
	if clip.mode == &"transition" and states.back() not in [&"run", &"walk"]:
		push_error("%s did not resume movement after attacking." % clip.name)
		return ERR_INVALID_DATA
	if bool(clip.get("dual", false)):
		for index: int in range(1, events.size()):
			if events[index - 1].side == events[index].side:
				push_error("%s did not alternate hands." % clip.name)
				return ERR_INVALID_DATA
	if bool(clip.get("sheet", false)) and not samples.any(func(sample: Dictionary) -> bool: return sample.active):
		push_error("%s had no active damage sample." % clip.name)
		return ERR_INVALID_DATA
	return OK
