extends SceneTree
## Match the actual pose inputs and camera across the baseline and current rig.

const RIG := preload("res://actors/ember_guard/EmberGuard.tscn")
const FIT := preload("res://actors/ember_guard/guard_polish_poses.gd")
const ATTACK := preload("res://actors/ember_guard/guard_attack_poses.gd")
const GAIT := preload("res://actors/ember_guard/guard_locomotion.gd")
const REACTION := preload("res://actors/ember_guard/guard_reaction_poses.gd")
const CAMERA := Vector2(408.0, 465.0)
const ZOOM := 2.7
const SIZE := Vector2i(816, 502)
const CASES: Array[StringName] = [&"guard", &"walk", &"run", &"wide", &"thrust", &"knockdown", &"get_up", &"unbelted"]
const VIEWS: Array[StringName] = [&"three_quarter", &"profile"]

var _guard: EmberGuard
var _viewport: SubViewport


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or args[0] not in ["before", "after"]:
		push_error("Expected before or after and a common scratch directory.")
		quit(ERR_INVALID_PARAMETER)
		return
	var before := args[0] == "before"
	var folder := args[1].path_join(args[0])
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		quit(ERR_CANT_CREATE)
		return
	_viewport = SubViewport.new()
	_viewport.size = SIZE
	_viewport.transparent_bg = true
	_viewport.disable_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	root.add_child(_viewport)
	_guard = RIG.instantiate()
	_viewport.add_child(_guard)
	_guard.position = CAMERA
	_guard.scale *= ZOOM
	var sample_path := args[1].path_join("matched-poses.dat")
	var sample_file := FileAccess.open(sample_path, FileAccess.WRITE if before else FileAccess.READ)
	if sample_file == null:
		quit(FileAccess.get_open_error())
		return
	var poses := _make_samples() if before else sample_file.get_var() as Dictionary
	if before:
		sample_file.store_var(poses)
	sample_file.close()
	var checks := {}
	for index in VIEWS.size():
		var view: StringName = VIEWS[index]
		var fit := 1 + index
		_guard.set_polish_variant(fit)
		for pose in CASES:
			_guard.call(&"_set_pose", poses[view][pose], FIT.FITTINGS[fit])
			_guard.set_equipment_visible(&"belt", pose != &"unbelted")
			for kit in _guard.leg_set_ids():
				if not _guard.equip_leg_set(kit):
					push_error("Could not equip %s." % kit)
					quit(ERR_INVALID_DATA)
					return
				var name := "%s-%s-%s" % [view, pose, kit]
				_guard.reset_physics_interpolation()
				await RenderingServer.frame_post_draw
				await RenderingServer.frame_post_draw
				var image := _viewport.get_texture().get_image()
				if not image.get_used_rect().has_area() or image.save_png(folder.path_join(name + ".png")) != OK:
					quit(ERR_CANT_CREATE)
					return
				var snapshot := _guard.diagnostics()
				checks[name] = {"pelvis": (snapshot.joints.pelvis as Vector2)*ZOOM+CAMERA,
					"near_hip": (snapshot.joints.near_thigh as Vector2)*ZOOM+CAMERA,
					"far_hip": (snapshot.joints.far_thigh as Vector2)*ZOOM+CAMERA,
					"floor_y": CAMERA.y, "paint": _guard.module_spec(&"pelvis").texture.resource_path}
	FileAccess.open(folder.path_join("captures.json"), FileAccess.WRITE).store_string(JSON.stringify(checks))
	print("Native matched pelvis samples: %d" % checks.size())
	quit()


func _make_samples() -> Dictionary:
	var matched := {}
	var base := _guard.motion_base_pose()
	for index in VIEWS.size():
		var view: StringName = VIEWS[index]
		var fit := 1 + index
		var fit_pose := FIT.FITTINGS[fit]
		var anchor := base.merged(fit_pose, true) if index == 1 else base
		matched[view] = {
			&"guard": anchor,
			&"walk": anchor.merged(GAIT.sample(0.18, false, true, false), true),
			&"run": anchor.merged(GAIT.sample(0.40, true, true, false), true),
			&"wide": anchor.merged(FIT.DIAGNOSTICS[6], true),
			&"thrust": ATTACK.sample(&"thrust", &"near", 0.145, anchor),
			&"knockdown": REACTION.sample(&"knockdown", 0.59, anchor, -1.0, 1.0),
			&"get_up": REACTION.sample(&"get_up", 0.55, anchor, -1.0, 1.0),
			&"unbelted": anchor,
		}
	return matched
