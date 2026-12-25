extends "res://actors/ember_guard/review/capture_belt_review.gd"
## Captures painted skeleton modules in the actual shared motion controller.

const SWORDSMAN := preload("res://game/skeleton_swordsman.gd")
const DAMAGE := preload("res://actors/ember_guard/guard_damage_profile.gd")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		push_error("Expected a scratch output directory.")
		quit(ERR_INVALID_PARAMETER)
		return
	_output = args[0]
	var result := DirAccess.make_dir_recursive_absolute(_output)
	if result == OK:
		result = EmberGuard.ART.FALCHION.texture.get_image().save_png(_output.path_join("falchion.png"))
	if result != OK:
		quit(result)
		return
	var checks := {}
	for sample: String in ["idle-right", "idle-left", "walk", "run", "horizontal", "overhead",
			"stagger", "knockdown", "get-up", "death"]:
		_mount_lab(Vector2(364.0, FLOOR), 1.92, false)
		if not SWORDSMAN.skin(_rig):
			push_error("Could not load the skeleton's painted parts.")
			quit(ERR_INVALID_DATA)
			return
		if sample == "idle-left":
			_rig.set_facing(-1)
		_motion = MOTION.new(_rig)
		if not _apply_sample(sample):
			push_error("Could not reach skeleton sample %s." % sample)
			quit(ERR_INVALID_DATA)
			return
		var snapshot: Dictionary = _motion.call(&"snapshot")
		checks[sample] = {"state": snapshot.state, "phase": snapshot.phase, "height": snapshot.visual_height}
		result = await _save_current(_output.path_join(sample + ".png"))
		if result != OK:
			quit(result)
			return
		_clear_stage()
	_write_json(_output.path_join("metrics.json"), checks)
	print("Skeleton Swordsman · ten native rig and controller samples")
	quit()


func _apply_sample(sample: String) -> bool:
	match sample:
		"walk", "run":
			_motion.call(&"advance_in_place", 0.36, sample == "run")
			return _motion.call(&"snapshot").state == StringName(sample)
		"horizontal", "overhead":
			if not _motion.call(&"request_attack", StringName(sample), &"near"):
				return false
			_motion.call(&"advance", 0.20 if sample == "horizontal" else 0.236, 0.0, false)
			return _motion.call(&"snapshot").state == &"attack"
		"stagger":
			if not _motion.call(&"receive_hit", DAMAGE.preset(&"stagger"), Vector2.LEFT):
				return false
			_motion.call(&"advance", 0.16, 0.0, false)
			return _motion.call(&"snapshot").state == &"stagger"
		"knockdown", "get-up", "death":
			if not _motion.call(&"receive_hit", DAMAGE.preset(&"knockdown"), Vector2.LEFT, sample == "death"):
				return false
			var desired := &"dead" if sample == "death" else (&"grounded" if sample == "knockdown" else &"get_up")
			for tick in 360:
				_motion.call(&"advance", STEP, 0.0, false)
				if _motion.call(&"snapshot").state == desired:
					_motion.call(&"advance", 0.18 if sample == "get-up" else 0.06, 0.0, false)
					return true
			return false
		_:
			_motion.call(&"advance", 0.12, 0.0, false)
	return true
