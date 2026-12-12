extends SceneTree

const GUARD := preload("res://actors/ember_guard/EmberGuard.tscn")
const YARD := preload("res://game/Main.tscn")
const Motion := preload("res://actors/ember_guard/guard_motion.gd")
const HEADS := [&"adventurer", &"veteran", &"rogue"]
const STYLES := [&"ember_guard", &"short_crop", &"swept_back", &"messy_adventurer", &"mohawk", &"long_hair", &"bald"]
const EXPRESSIONS := [&"neutral", &"effort", &"pain", &"closed"]

var _passed := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_check_appearance()
	await _check_live_workshop()
	print("Ember Guard appearance checks: %d passed, %d failed." % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _check_appearance() -> void:
	var guard := GUARD.instantiate() as EmberGuard
	root.add_child(guard)
	var head := guard.get_part(&"head")
	var rear := guard.get_part(&"hair_rear")
	var front := guard.get_part(&"hair_front")
	_expect(guard.head_ids() == HEADS and guard.hairstyle_ids() == STYLES and guard.hair_color_ids().size() >= 6,
		"The catalog supplies three skulls, six hair silhouettes, bald and a hair palette")
	var skulls: Dictionary[Texture2D, bool] = {}
	var hairstyles: Dictionary[Array, bool] = {}
	var stance := guard.motion_base_pose()
	var baseline: Dictionary = guard.diagnostics()
	for head_id: StringName in HEADS:
		guard.equip_head(head_id)
		guard.apply_motion_pose(stance)
		skulls[head.texture] = true
		var registration := guard.head_registration()
		for hairstyle: StringName in STYLES:
			guard.equip_hairstyle(hairstyle)
			if head_id == HEADS[0]:
				hairstyles[[rear.texture, front.texture]] = true
			var poses: Dictionary[Texture2D, bool] = {}
			var hair_textures := [rear.texture, front.texture]
			var anchored := true
			for expression: StringName in EXPRESSIONS:
				stance[&"expression"] = expression
				guard.apply_motion_pose(stance)
				poses[head.texture] = true
				var view := guard.diagnostics()
				anchored = anchored and view.expression == expression and view.joints == baseline.joints \
					and guard.head_registration() == registration and [rear.texture, front.texture] == hair_textures \
					and _attached(head, rear, false) and _attached(head, front, true)
			var painted := rear.visible or front.visible
			_expect(anchored and poses.size() == EXPRESSIONS.size() and painted == (hairstyle != &"bald"),
				"%s with %s holds the same skull and hair through all expressions" % [head_id, hairstyle])
		stance[&"expression"] = &"neutral"
	_expect(skulls.size() == HEADS.size() and hairstyles.size() == STYLES.size(),
		"Each face and hair silhouette has its own registration data and paint")
	guard.equip_head(&"veteran")
	guard.equip_hairstyle(&"long_hair")
	guard.equip_hair_color(&"auburn")
	var layer_transforms := _under_head(head, rear, front)
	var motion := Motion.new(guard, &"relaxed")
	var follows := true
	for facing in [-1, 1]:
		motion.reset(facing)
		for index in 90:
			motion.advance_in_place(1.0 / 120.0, true)
			var current := _under_head(head, rear, front)
			follows = follows and current[0].is_equal_approx(layer_transforms[0]) \
				and current[1].is_equal_approx(layer_transforms[1])
	_expect(follows and guard.equipped_hair_color() == &"auburn" and (rear.material != null or front.material != null),
		"Long hair follows the running head in both directions with its own palette")
	guard.free()


func _attached(head: Sprite2D, sprite: Sprite2D, foreground: bool) -> bool:
	if not sprite.visible:
		return true
	return sprite.texture != null and sprite.global_transform.is_equal_approx(head.global_transform) \
		and (sprite.get_index() > head.get_index()) == foreground


func _under_head(head: Sprite2D, rear: Sprite2D, front: Sprite2D) -> Array[Transform2D]:
	var world_to_head := head.global_transform.affine_inverse()
	return [world_to_head * rear.global_transform, world_to_head * front.global_transform]


func _check_live_workshop() -> void:
	var yard := YARD.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	await process_frame
	var guard := yard.guard as EmberGuard
	var stand = yard.equipment_stand
	var initial_stance: StringName = yard.snapshot().stance
	_press_pad(JOY_BUTTON_BACK)
	_expect(initial_stance == &"relaxed" and yard.snapshot().stance == &"combat",
		"The player starts relaxed and the gamepad stance control switches to Combat")
	guard.position = stand.position + Vector2(86, 27)
	yard.tick(1.0 / 60.0, Vector2.ZERO, false)
	_press_pad(JOY_BUTTON_LEFT_SHOULDER)
	await process_frame
	var focused := root.gui_get_focus_owner()
	_press_pad(JOY_BUTTON_DPAD_DOWN)
	_expect(stand.is_open() and not yard.set_training_stance(&"relaxed")
		and focused == stand.get_node(^"%MainHand") and root.gui_get_focus_owner() == stand.get_node(^"%OffHand"),
		"The gamepad opens the Workshop near its stand and navigates independent equipment rows")
	var equipped: bool = stand.select_item(&"head", &"rogue") and stand.select_item(&"hairstyle", &"swept_back") \
		and stand.select_item(&"hair_color", &"silver") and stand.select_item(&"legs", &"forest_scout") \
		and stand.select_item(&"near", &"dagger") and stand.select_item(&"far", &"falchion")
	var preview: bool = stand.set_preview_mode(&"run")
	_expect(equipped and preview and stand.preview_mode() == &"run" and guard.equipped_head() == &"rogue" \
		and guard.equipped_hairstyle() == &"swept_back" and guard.equipped_hair_color() == &"silver" \
		and guard.equipped_leg_set() == &"forest_scout" and guard.held_item(&"near") == &"dagger" \
		and guard.held_item(&"far") == &"falchion" and yard.snapshot().state == &"idle",
		"The Workshop immediately dresses the live guard and previews run without moving the player")
	_press_pad(JOY_BUTTON_B)
	_expect(not stand.is_open() and stand.try_open() and stand.preview_mode() == &"run" and guard.equipped_head() == &"rogue" \
		and not stand.select_item(&"head", &"unknown") and guard.equipped_head() == &"rogue",
		"The gamepad can close the Workshop, and reopening preserves choices and rejects an unknown module")
	yard.free()


func _press_pad(button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = true
	root.push_input(event)
	event = event.duplicate() as InputEventJoypadButton
	event.pressed = false
	root.push_input(event)


func _expect(ok: bool, description: String) -> void:
	if ok:
		_passed += 1
		print("PASS ", description)
	else:
		_failed += 1
		push_error("FAIL %s" % description)
