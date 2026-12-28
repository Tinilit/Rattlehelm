extends SceneTree
## Check the bottle against the actual hand and head transforms in both facings.

const RIG := preload("res://actors/ember_guard/EmberGuard.tscn")
const Motion := preload("res://actors/ember_guard/guard_motion.gd")
const Drink := preload("res://actors/ember_guard/guard_drink.gd")

var _sips := 0
var _swallowed: StringName
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var rig := RIG.instantiate() as EmberGuard
	root.add_child(rig)
	var motion := Motion.new(rig)
	motion.configure_player(1.0, 0.1, 0.5, 400.0)
	motion.potion_drunk.connect(func() -> void:
		_sips += 1
		_swallowed = motion.drink_item())
	var items := rig.held_item_ids()
	items.append(&"")
	for item in items:
		var near := &"falchion" if item in EmberGuard.STAFFS else item
		rig.equip_hand(&"near", near)
		var far := &"falchion" if rig.two_handed_item().is_empty() and not item.is_empty() else &""
		if item in EmberGuard.STAFFS:
			far = item
		rig.equip_hand(&"far", far)
		for facing in [-1, 1]:
			motion.defer_paint = facing == -1
			motion.reset(facing)
			for potion: StringName in [&"healing_potion", &"mana_potion"]:
				_check_drink(motion, rig, near, far, potion)
	_check_mobile_drink(motion, rig)
	_check_interruptions(motion, rig)
	rig.free()
	print("Drinking checks across %d loadouts, both directions, %d failures." % [items.size(), _failures])
	quit(1 if _failures else 0)


func _check_drink(motion: Motion, rig: EmberGuard, near: StringName, far: StringName, potion: StringName) -> void:
	var before := _sips
	var label := "%s with %s / %s facing %d" % [potion, near, far, motion.facing()]
	_expect(motion.request_drink(potion) and motion.combat_state() == &"drink", "Start %s" % label)
	_expect(not motion.request_drink() and not motion.request_attack() and not motion.request_cast(&"lightning")
		and not motion.request_craft() and not motion.request_jump() and not motion.request_dash(Vector2.RIGHT)
		and not motion.request_shot() and not motion.snapshot().can_control, "Exclusive hand action %s" % label)
	motion.advance(Drink.SIP - 0.04, 0, false)
	motion.flush_paint()
	_expect(_sips == before, "No early sip %s" % label)
	var bottle := rig.get_part(&"near_hand").get_node(^"DrinkFlask") as Sprite2D
	var art := "mana-potion.svg" if potion == &"mana_potion" else "healing-potion.svg"
	_expect(bottle.texture.resource_path.get_file() == art and motion.drink_item() == potion,
		"Draw the selected bottle %s" % label)
	_expect(bottle.visible and not rig.get_part(&"near_item").visible and not rig.get_part(&"far_item").visible
		and rig.get_part(&"near_fingers").visible, "Stow weapons and wrap fingers around flask %s" % label)
	motion.advance(0.04, 0, false)
	_expect(_sips == before + 1 and _swallowed == potion, "Sip at the right instant %s" % label)
	var head := rig.get_part(&"head")
	var mouth := head.to_global(Drink.MOUTH / EmberGuard.ART.PARTS.head.units_per_px)
	_expect(mouth.distance_to(bottle.to_global(Drink.LIP_PX + bottle.offset)) < 0.05, "Flask reaches lips %s" % label)
	_expect(bottle.global_position.distance_to(rig.get_grip_point(&"near").global_position) < 0.05,
		"Flask stays in palm %s" % label)
	motion.advance(Drink.DURATION - Drink.SIP + 0.1, 0, false)
	motion.flush_paint()
	_expect(_sips == before + 1 and motion.combat_state() == &"idle" and not bottle.visible and motion.drink_item().is_empty(),
		"One sip and back to stance %s" % label)
	_expect(rig.held_item(&"near") == near and rig.held_item(&"far") == far
		and rig.get_part(&"near_item").visible == (not near.is_empty())
		and rig.get_part(&"far_item").visible == (not far.is_empty()), "Restore both hands %s" % label)


func _check_mobile_drink(motion: Motion, rig: EmberGuard) -> void:
	var other := RIG.instantiate() as EmberGuard
	root.add_child(other)
	var control := Motion.new(other)
	control.configure_player(1.0, 0.1, 0.5, 400.0)
	var area := GuardWalkableArea.new(Rect2(-600, -400, 1200, 800))
	var bottle := rig._potion
	for running in [false, true]:
		for facing in [-1, 1]:
			var axis := Vector2(1.0, 0.35).normalized()
			for actor: EmberGuard in [rig, other]:
				actor.position = Vector2.ZERO
				actor.equip_hand(&"far", &"")
				actor.equip_hand(&"near", &"rifle" if running else &"dagger")
			for walker: Motion in [motion, control]:
				walker.reset(facing)
				walker.aim_at(Vector2(facing * 520, -98))
				walker.advance_2d(0.3, axis, running, area)
			var start := _sips
			var stride := &"run" if running else &"walk"
			var correct := motion.request_drink(&"mana_potion" if running else &"healing_potion")
			var foot_error := 0.0
			for i in 66:
				for walker: Motion in [motion, control]:
					walker.advance_2d(1.0 / 60.0, axis, running, area)
					walker.flush_paint()
				correct = correct and rig.position.distance_to(other.position) < 0.02 \
					and motion.snapshot().locomotion_state == stride and motion.facing() == facing
				var boots := rig.kick_entry()
				var reference := other.kick_entry()
				for side in EmberGuard.SIDES:
					foot_error = maxf(foot_error, boots[side].point.distance_to(reference[side].point))
				if i == 29:
					var mouth := rig.get_part(&"head").to_global(Drink.MOUTH / EmberGuard.ART.PARTS.head.units_per_px)
					_expect(bottle.visible and mouth.distance_to(bottle.to_global(Drink.LIP_PX + bottle.offset)) < 0.05,
						"The flask still reaches the lips while moving")
			_expect(correct and foot_error < 0.02 and _sips == start + 1 and motion.combat_state() == stride,
				"Drink keeps %s motion and boot contacts facing %d (error %.3f)" % [stride, facing, foot_error])
	other.free()
	motion.reset()
	var before := _sips
	var origin := rig.position
	_expect(motion.request_drink(), "Start a drink at rest")
	motion.advance(0.1, 0, false)
	motion.advance(0.25, 1, true, Vector2(origin.x, origin.x + 12))
	_expect(is_equal_approx(rig.position.x, origin.x + 12) and motion.drink_item() != &"",
		"Start running during a drink and stop at a wall")
	motion.advance(0.20, 0, false)
	_expect(_sips == before + 1 and motion.snapshot().locomotion_state == &"idle",
		"Stopping the feet does not restart the sip")
	motion.advance(0.5, -1, false)
	_expect(motion.combat_state() == &"walk" and motion.facing() == -1 and rig.position.x < origin.x
		and _sips == before + 1, "Walk back in the opposite direction and finish the same bottle")


func _check_interruptions(motion: Motion, rig: EmberGuard) -> void:
	var before := _sips
	rig.equip_hand(&"near", &"oak_buckler")
	motion.reset()
	_expect(not motion.request_drink(&"iron") and motion.drink_item().is_empty(), "Reject unknown drinks")
	motion.set_blocking(true)
	_expect(not motion.request_drink(), "Cannot drink behind a raised shield")
	motion.set_blocking(false)
	_expect(motion.request_cast(&"lightning") and not motion.request_drink(), "Cannot interrupt spell with potion")
	motion.reset()
	motion.advance(0.3, 1.0, true)
	_expect(motion.request_drink(&"mana_potion"), "Can drink during a run")
	motion.advance(0.4, 1.0, true)
	_expect(motion.receive_hit(GuardDamageProfile.new(), Vector2.LEFT), "Damage interrupts the drink")
	motion.advance(1.1, 0, false)
	_expect(_sips == before and not rig._potion.visible and motion.drink_item().is_empty(), "Hit before sip leaves potion unused")
	motion.request_drink(&"mana_potion")
	motion.advance(0.4, 0, false)
	motion.reset()
	motion.advance(1.1, 0, false)
	_expect(_sips == before and not rig._potion.visible and motion.drink_item().is_empty(), "Reset cancels the pending sip")
	motion.request_drink()
	motion.advance(1.1, 0, false)
	_expect(_sips == before + 1 and _swallowed == &"healing_potion", "One long frame crossing every boundary still gives one healing sip")


func _expect(ok: bool, message: String) -> void:
	if not ok:
		_failures += 1
		push_error(message)
