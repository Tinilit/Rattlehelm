extends SceneTree

const MAIN := preload("res://game/Main.tscn")
const BOOK := preload("res://game/spell_book.gd")
const CAST := preload("res://actors/ember_guard/guard_cast.gd")
const DAMAGE := preload("res://actors/ember_guard/guard_damage_profile.gd")
const PISTOL := preload("res://actors/ember_guard/guard_pistol.gd")
const STEP := 1.0 / 120.0

var _failures := 0
var _released: Array[Dictionary] = []
var _impacts: Array[Vector2] = []
var _yard: Node2D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_yard = MAIN.instantiate()
	root.add_child(_yard)
	_yard.set_physics_process(false)
	_yard.set_combat_effects(false)
	_yard.learn_lightning()
	await process_frame
	# The release rays, magazine handoff and grip art below are registered
	# to Ember Guard. Exercise the offhand on both bodies.
	_yard.guard.set_body_type(&"ember_guard")
	_yard.motion.spell_released.connect(_record)
	_yard.sound_event.connect(func(id: StringName, at: Vector2) -> void:
		if id in [&"spell_impact", &"pistol_impact"]:
			_impacts.append(at))

	_reset()
	var rig: EmberGuard = _yard.guard
	rig.equip_hand(&"near", &"falchion")
	var hand_layers := [&"near_hand", &"near_thumb", &"near_fingers"]
	var blade_grip := _hand_paint(rig, hand_layers)
	var grip_rotation: float = rig.get_grip_point(&"near").get_parent().rotation
	rig.equip_hand(&"near", &"pistol")
	_check(rig.equip_hand(&"far", &"pistol") and rig.equip_hand(&"far", &"dagger")
		and rig.held_item(&"near") == &"pistol" and rig.equip_hand(&"far", &""),
		"The offhand can swap between a pistol, blade and empty hand without disturbing the main pistol")
	_check(_hand_paint(rig, hand_layers) == blade_grip
		and is_equal_approx(rig.get_grip_point(&"near").get_parent().rotation, grip_rotation),
		"The pistol uses the same palm, thumb, fingers and socket rotation as the falchion")
	for offset: Vector2 in [Vector2(250, -150), Vector2(240, -45), Vector2(-240, -151),
			Vector2(3, -230), Vector2(-3, 85), Vector2(60, -83)]:
		var target := rig.global_position + offset
		_yard.motion.aim_at(target)
		_yard.tick(0.37, Vector2.ZERO, false)
		_check(_lowered(rig, &"near") and _yard.request_pistol(), "Aiming alone leaves the pistol lowered at %s" % offset)
		_yard.tick(STEP, Vector2.ZERO, false)
		var origin := rig.to_global(PISTOL.AIM_ORIGIN)
		var expected := Vector2(origin.x, target.y) if offset.x * _yard.motion.facing() < 0.0 else target
		_check(not _released.is_empty() and _follows_aim(_released.back().direction, origin, expected),
			"The muzzle follows the aim direction at %s" % offset)
		_check(_registered_grip(rig), "The pistol handle stays on the one-handed grip axis at %s" % offset)
		_check(_pistol_offhand_behind_torso(rig), "The pistol offhand stays behind the torso at %s" % offset)
	_check(_yard.motion.facing() == 1, "The aim turns the actor only when the cursor clears the margin")
	_reset()
	# A held Tesla trigger has no ballistic recoil to mask a shift in the arm.
	# Use the inanimate target so automatic tracking cannot steer the wrist.
	_yard.set_training_target(&"straw")
	_yard.set_loadout(&"tesla")
	var aim_origin := rig.to_global(PISTOL.AIM_ORIGIN)
	var direction := Vector2(1.0, -0.2).normalized()
	_yard.motion.aim_at(aim_origin + direction * 180.0)
	_yard.motion.set_trigger(&"near", true)
	_yard.tick(0.17, Vector2.ZERO, false)
	var wrist: Vector2 = rig.diagnostics().joints.near_hand
	for distance: float in [100.0, 75.0, 50.0, 22.0, 8.0, 0.0, 1.0, 18.0]:
		_yard.motion.aim_at(aim_origin + direction * distance)
		_yard.tick(STEP, Vector2.ZERO, false)
		var current_wrist: Vector2 = rig.diagnostics().joints.near_hand
		_check(wrist.distance_to(current_wrist) < 0.06 and direction.dot(rig.pistol_direction()) > 0.9999,
			"Moving the cursor along the aim to %.0f pixels keeps the wrist steady" % distance)
	_yard.motion.aim_at(aim_origin + Vector2(-5.0, 3.0))
	_yard.tick(STEP, Vector2.ZERO, false)
	_check(direction.dot(rig.pistol_direction()) > 0.9999 and _yard.motion.facing() == 1,
		"Crossing the aim origin inside the dead zone keeps the last direction")

	_reset()
	_yard.opponent.position = rig.position + Vector2(184, 52)
	var chest: Sprite2D = _yard.opponent.get_part(&"torso")
	var target := chest.to_global(chest.get_rect().get_center())
	var window_size := root.size
	root.size = Vector2i(1056, 640)
	await process_frame
	# Apply the panned, zoomed camera's canvas transform explicitly. A
	# headless viewport can defer Camera2D updates until a rendered frame.
	var view := root.canvas_transform
	root.canvas_transform = Transform2D(Vector2(1.28, 0), Vector2(0, 1.28), Vector2(-280, -180))
	var viewport_position := _yard.get_canvas_transform() * target
	_click(viewport_position, MOUSE_BUTTON_LEFT)
	_yard.tick(0.58, Vector2.ZERO, false)
	_check(_released.size() == 1 and _follows_aim(_released[0].direction, _released[0].aim_origin, target)
		and _yard.snapshot().opponent_health == 81,
		"A low-FPS click uses the camera-transformed aim direction and hits a new depth")
	root.canvas_transform = view
	root.size = window_size

	_reset()
	var backward_target := rig.global_position + Vector2(330, -100)
	_yard.motion.aim_at(backward_target)
	var before := rig.position
	_yard.tick(0.14, Vector2.LEFT, false)
	var ready: bool = _yard.request_pistol()
	_yard.tick(STEP, Vector2.LEFT, false)
	var duplicate_blocked: bool = not _yard.request_pistol()
	for frame in 4:
		_yard.tick(STEP, Vector2.LEFT, false)
	var during: Dictionary = _yard.motion.snapshot()
	var muzzle_rises: bool = not _released.is_empty() and rig.pistol_direction().y < _released[0].direction.y
	_check(_pistol_offhand_behind_torso(rig), "The pistol offhand stays behind the torso during recoil")
	_yard.tick(5.0 * STEP, Vector2.LEFT, false)
	_check(_yard.request_spell() and not _yard.request_spell(), "A separate hand can cast once during pistol recoil")
	_yard.tick(0.25, Vector2.LEFT, false)
	_check(ready and duplicate_blocked and muzzle_rises and during.pistol_recoil > 0.0 and during.facing == 1
		and rig.position.x < before.x - 12.0 and _lowered(rig, &"near"),
		"The player backpedals, fires once, recoils and lowers the gun during a spell")

	for loadout: StringName in [&"near", &"greatsword"]:
		for side: float in [1.0, -1.0]:
			_reset()
			_yard.set_loadout(loadout)
			var walk_target := rig.global_position + Vector2(250.0 * side, -105.0)
			_yard.motion.aim_at(walk_target)
			_yard.tick(0.16, Vector2.ZERO, false)
			var idle_facing: int = _yard.motion.facing()
			var start_x := rig.position.x
			_yard.tick(0.24, Vector2(-side, 0.0), false)
			var walking: Dictionary = _yard.motion.snapshot()
			var started_attack: bool = _yard.request_attack(&"", &"", -side)
			_check(idle_facing == int(side) and walking.state == &"walk" and walking.facing == int(side)
				and (start_x - rig.position.x) * side > 12.0 and started_attack and _yard.motion.facing() == int(side),
				"%s faces the cursor while idle, backpedaling and starting a melee attack" % loadout)

	for kind: StringName in [&"pistol", &"lightning"]:
		_reset()
		var wall: float = _yard._floor.wall_x(1)
		rig.position = Vector2(206, 577)
		_yard.opponent.position = Vector2(wall - 85.0, rig.position.y)
		var normal_view := root.canvas_transform
		root.canvas_transform = Transform2D(Vector2(2, 0), Vector2(0, 2), Vector2(-200, -600))
		var outside := not root.get_visible_rect().has_point(_yard.get_canvas_transform() * _yard.opponent.position)
		var cursor := rig.global_position + Vector2(162, -93)
		if kind == &"pistol":
			chest = _yard.opponent.get_part(&"torso")
			var origin := rig.to_global(PISTOL.AIM_ORIGIN)
			cursor = origin + origin.direction_to(chest.to_global(chest.get_rect().get_center())) * 162.0
		_yard.motion.aim_at(cursor)
		var started: bool = _yard.request_pistol() if kind == &"pistol" else _yard.request_spell()
		_yard.tick(0.28, Vector2.ZERO, false)
		_yard.motion.aim_at(rig.global_position + Vector2(-140, -204))
		_yard.tick(3.4, Vector2.ZERO, false)
		var damage: int = BOOK.projectile(kind).damage
		_check(outside and started and _released.size() == 1 and _release_matches_aim(kind, cursor)
			and _yard.snapshot().opponent_health == 100 - damage,
			"%s travels beyond the cursor, camera and old range with its release aim fixed" % kind)
		root.canvas_transform = normal_view
		_reset()
		_yard.opponent.position = rig.position + Vector2(-150, -30)
		cursor = rig.global_position + Vector2(310, -96)
		_yard.motion.aim_at(cursor)
		if kind == &"pistol":
			_yard.request_pistol()
		else:

			_yard.request_spell()
		_yard.tick(3.4, Vector2.ZERO, false)
		_check(_impacts.size() == 1 and absf(_impacts[0].x - (wall - BOOK.projectile(kind).radius)) < 0.4,
			"%s hits the far terrain boundary when it misses every target" % kind)
		_reset()
		_yard.opponent.position = rig.position + Vector2(172, -46)
		chest = _yard.opponent.get_part(&"torso")
		target = chest.to_global(chest.get_rect().get_center())
		_yard.motion.aim_at(target)
		if kind == &"pistol":
			_yard.request_pistol()
		else:

			_yard.request_spell()
		_yard.tick(1.05, Vector2.ZERO, false)
		_check(_released.size() == 1 and _release_matches_aim(kind, target)
			and _yard.snapshot().opponent_health == 100 - damage,
			"%s follows the cursor into depth and hits the aimed chest" % kind)

	_reset()
	var east: float = _yard._floor.wall_x(1)
	rig.position.x = east - 16.0
	_yard.opponent.position = rig.position + Vector2(72, 0)
	_yard.motion.aim_at(rig.position + Vector2(350, -90))
	_yard.request_pistol()
	_yard.tick(0.5, Vector2.ZERO, false)
	_check(_impacts.size() == 1 and _impacts[0].x < east and _yard.snapshot().opponent_health == 100,
		"A muzzle through a near wall cannot create a bullet outside it")

	_reset()
	Input.action_press(&"yard_down")
	_click(Vector2(770, 475), MOUSE_BUTTON_LEFT)
	Input.action_release(&"yard_down")
	_yard.tick(0.2, Vector2.DOWN, false)
	_check(not _yard.motion.snapshot().attacking and _released.size() == 1 and _released[0].kind == &"pistol",
		"S+LMB keeps the ordinary primary shot while moving down")
	_reset()
	_click(Vector2(770, 475), MOUSE_BUTTON_RIGHT)
	_check(not _yard.motion.snapshot().attacking and not _yard.motion.snapshot().shot_pending, "RMB leaves the pistol at ready")
	_yard.request_spell()
	_check(_yard.request_pistol() and not _yard.request_attack(&"kick"),
		"A cast leaves the firing hand free while the kick is still blocked")
	_yard.tick(0.15, Vector2.ZERO, false)
	_check(rig.get_part(&"far_hand").get_index() > rig.get_part(&"torso").get_index(),
		"Casting with a pistol brings the open casting palm in front of the torso")

	_reset()
	_yard.set_training_stance(&"relaxed")
	_yard.tick(0.18, Vector2.ZERO, false)
	var began: bool = _yard.request_pistol()
	_yard.tick(0.03, Vector2.ZERO, false)
	_yard.motion.receive_hit(DAMAGE.preset(&"hit_reaction"), Vector2.LEFT)
	_yard.tick(0.5, Vector2.ZERO, false)
	_check(began and _released.is_empty(), "An interruption during the raise cancels the unreleased round")

	_reset()
	_yard.opponent.position = rig.position + Vector2(274, 0)
	chest = _yard.opponent.get_part(&"torso")
	_yard.motion.aim_at(chest.to_global(chest.get_rect().get_center()))
	_yard.request_pistol()
	_yard.tick(0.028, Vector2.ZERO, false)
	_yard.motion.receive_hit(DAMAGE.preset(&"hit_reaction"), Vector2.LEFT)
	_yard.tick(0.55, Vector2.ZERO, false)
	_check(_released.size() == 1 and _yard.snapshot().opponent_health == 81,
		"An interruption after release leaves the existing round in flight")

	rig.set_body_type(&"smith")
	_check_both_hands(rig)
	_check_musket(rig)
	_check_crossbow(rig)
	rig.set_body_type(&"ember_guard")
	_check_both_hands(rig)
	_check_musket(rig)
	_check_crossbow(rig)
	_check_automatics(rig)
	_check_shotgun(rig)
	_check_tesla(rig)
	_check_gunshots()
	_reset()
	_yard.set_debug_panel_visible(true)
	await process_frame
	var panel: Control = _yard.get_node(^"%DebugPanel")
	_click(panel.get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
	_yard.tick(0.33, Vector2.ZERO, false)
	_check(_released.is_empty(), "A click in Training Tools does not shoot")
	_check_chest(rig)
	_yard.free()
	# Render the last subpixel frame of two muzzle flashes. At this age
	# triangulating the scaled vertices in world space produced engine errors.
	var effects := preload("res://game/spell_effects.gd").new()
	root.add_child(effects)
	for y in [441, 442]:
		effects.muzzle_flash(BOOK.GUNS.SMG, Vector2(730, y), Vector2.from_angle(0.22))
	effects.advance(0.071)
	await process_frame
	await process_frame
	effects.free()
	print("Ranged combat verification: %d failures." % _failures)
	quit(0 if _failures == 0 else 1)


func _check_both_hands(rig: EmberGuard) -> void:
	for facing: int in [1, -1]:
		_reset()
		_yard.set_loadout(&"dual_pistols")
		_yard.motion.aim_at(rig.to_global(PISTOL.AIM_ORIGIN) + Vector2(250 * facing, 0))
		_yard.tick(0.2, Vector2.ZERO, false)
		_check(_lowered(rig, &"near") and _handgun_rest(rig, &"far"), "Dual pistols rest with the offhand in guard")
		_yard.request_pistol(&"near")
		_yard.request_pistol(&"far")
		_yard.tick(STEP, Vector2.ZERO, false)
		_check(absf(rig.pistol_origin(&"far").y - rig.pistol_origin().y) > 9.0
			and rig.pistol_direction(&"far").dot(rig.pistol_direction()) > 0.9999,
			"Level aim separates both barrels while keeping their shots parallel")
		var target := rig.global_position + Vector2(200 * facing, -136)
		_yard.motion.aim_at(target)
		_yard.tick(0.4, Vector2.ZERO, false)
		_released.clear()
		var direction := rig.to_global(PISTOL.AIM_ORIGIN).direction_to(target)
		var steady := true
		for offset: Vector2 in [Vector2(30, -158), Vector2(-21, -60), Vector2(37, -2), Vector2(-37, -2), Vector2(0, -104), Vector2(-19, -106)]:
			_yard.motion.aim_at(rig.global_position + offset)
			_yard.tick(STEP, Vector2.ZERO, false)
			for side: StringName in EmberGuard.SIDES:
				steady = steady and _handgun_rest(rig, side)
		_check(steady and _yard.motion.facing() == facing, "Moving the pointer across the body preserves offhand guard facing %d" % facing)
		var mouse := _yard.get_canvas_transform() * target
		_click(mouse, MOUSE_BUTTON_RIGHT)
		_click(mouse, MOUSE_BUTTON_LEFT)
		_yard.tick(STEP, Vector2.ZERO, false)
		_check(_released.size() == 2 and _released[0].direction.dot(direction) > 0.9999
			and _released[1].direction.dot(direction) > 0.9999 and _released[0].from.distance_to(_released[0].far_muzzle) < 0.04
			and _released[1].from.distance_to(_released[1].near_muzzle) < 0.04
			and not _yard.request_pistol(&"near") and not _yard.request_pistol(&"far"),
			"RMB and LMB fire independently from the two actual muzzles facing %d" % facing)
		_yard.tick(0.04, Vector2.ZERO, false)
		_check(_extended(rig, &"near") and _extended(rig, &"far"), "Recoil keeps both elbows extended")
		_yard.tick(0.36, Vector2.ZERO, false)

		_yard.request_spell()
		_yard.tick(0.18, Vector2.ZERO, false)
		var cast_heading := rig.spell_direction()
		_yard.motion.aim_at(rig.global_position + Vector2(36 * facing, -4))
		_yard.tick(0.05, Vector2.ZERO, false)
		_check(_extended(rig, &"far") and rig.spell_direction().dot(direction) > 0.9999,
			"Moving the cursor to the front boot keeps the casting arm steady")
		_yard.motion.aim_at(rig.global_position + Vector2(-17 * facing, -91))
		_yard.tick(0.04, Vector2.ZERO, false)
		_check(_extended(rig, &"far") and _lowered(rig, &"near")
			and _released.size() == 3 and _released[2].kind == &"lightning"
			and rig.spell_direction().dot(direction) > 0.9999 and cast_heading.dot(direction) > 0.99,
			"Casting from dual pistols holds a steady open hand over a close cursor")
		_yard.tick(0.39, Vector2.ZERO, false)
		_check(rig.get_part(&"far_item").global_position.distance_to(rig.get_grip_point(&"far").global_position) < 0.05,
			"The casting hand regrips its own pistol")
	_reset()
	_yard.set_loadout(&"dual")
	_yard.tick(0.36, Vector2.ZERO, false)
	_click(Vector2(846, 450), MOUSE_BUTTON_LEFT)
	_yard.tick(0.09, Vector2.ZERO, false)
	var reserve: Dictionary = rig.diagnostics().joints
	for side: StringName in EmberGuard.SIDES:
		_reset()
		var main := side == &"near"
		_yard.set_loadout(&"pistol_falchion" if main else &"falchion_pistol")
		var blade := &"far" if main else &"near"
		_click(Vector2(846, 450), MOUSE_BUTTON_LEFT if main else MOUSE_BUTTON_RIGHT)
		_yard.tick(0.36, Vector2.ZERO, false)
		_click(Vector2(846, 450), MOUSE_BUTTON_RIGHT if main else MOUSE_BUTTON_LEFT)
		_yard.tick(0.09, Vector2.ZERO, false)
		var current: Dictionary = rig.diagnostics().joints
		var same_guard := _lowered(rig, side) if main else (
			(current.far_forearm as Vector2).distance_to(reserve.far_forearm) < 0.05
			and (current.far_hand as Vector2).distance_to(reserve.far_hand) < 0.05)
		_check(_released.size() == 1 and _yard.motion.snapshot().attack_side == blade
			and rig.weapon_segment(side).is_empty() and same_guard,
			"Mixed loadout keeps the %s pistol in reserve while swinging the %s falchion" % [side, blade])


func _handgun_rest(rig: EmberGuard, side: StringName) -> bool:
	if side == &"near":
		return _lowered(rig, side)
	var joints: Dictionary = rig.diagnostics().joints
	var upper: Vector2 = joints.far_forearm - joints.far_upper_arm
	var forearm: Vector2 = joints.far_hand - joints.far_forearm
	return upper.angle_to(forearm) < -deg_to_rad(45.0) and forearm.x > 12.0


func _lowered(rig: EmberGuard, side: StringName) -> bool:
	var joints: Dictionary = rig.diagnostics().joints
	return joints[str(side) + "_hand"].y > joints[str(side) + "_upper_arm"].y + 24.0


func _extended(rig: EmberGuard, side: StringName) -> bool:
	var joints: Dictionary = rig.diagnostics().joints
	var shoulder: Vector2 = joints[str(side) + "_upper_arm"]
	var wrist: Vector2 = joints[str(side) + "_hand"]
	return shoulder.distance_to(wrist) > EmberGuard.UPPER_ARM + EmberGuard.FOREARM - 0.06


func _holds_long_gun(rig: EmberGuard, weapon: StringName = &"rifle") -> bool:
	var support := rig.get_part(&"far_hand")
	if support.texture != EmberGuard.GRIP_ART.HANDS.far.rifle_support.palm.texture \
			or not support.visible or support.get_index() < rig.get_part(&"near_item").get_index() \
			or rig.get_part(&"far_fingers").visible or rig.get_part(&"far_thumb").visible:
		return false
	if rig.two_handed_item() != weapon or not rig.held_item(&"far").is_empty() \
			or not rig.get_part(&"near_item").visible or rig.get_part(&"far_item").visible:
		return false
	for side: StringName in EmberGuard.SIDES:
		if rig.get_grip_point(side).global_position.distance_to(rig.two_hand_socket(side)) > 0.05:
			return false
	return true


func _check_gunshots() -> void:
	_reset()
	_yard.set_combat_effects(true)
	_yard._recent_reports.clear()
	var gain := 0.0
	for i in 5:
		var level: float = _yard._report_gain_db(100 + i)
		gain += db_to_linear(level)
		_check(is_zero_approx(level) if i < 2 else level < 0.0, "Only overlapping extra shots are ducked")
	_check(gain < 3.2 and is_zero_approx(_yard._report_gain_db(129)),
		"Five synchronized pistols stay below peak and the next shot plays at full volume")
	var clips := {}
	var muzzle: Vector2 = _yard.guard.global_position + Vector2(80, -90)
	for kind: StringName in [&"pistol", &"smg", &"rifle", &"shotgun", &"grenade_launcher", &"hand_launcher"]:
		_yard._play_spell(kind, 1, muzzle)
		_yard._play_spell(kind, 2, muzzle + Vector2.RIGHT * 120)
	for voice: AudioStreamPlayer2D in _yard._shot_voices:
		if voice.playing and voice.global_position == muzzle:
			clips[voice.stream] = clips.get(voice.stream, 0) + 1
	_check(clips.size() == 5 and clips.get(_yard.PISTOL_SHOT, 0) == 2
		and _yard.GUNSHOTS.smg.clip == _yard.GUNSHOTS.pistol.clip,
		"Pistol and SMG share a recording but have independent overlapping voices")
	_yard.set_combat_effects(false)
	_yard._play_spell(&"smg", 1, muzzle)
	_check(not _yard._shot_voices.any(func(voice): return voice.playing),
		"Muting effects stops every report and suppresses new shots")


func _check_crossbow(rig: EmberGuard) -> void:
	_reset()
	var bow := BOOK.GUNS.CROSSBOW
	_check(_yard.set_loadout(bow) and rig.two_handed_item() == bow and not rig.equip_hand(&"far", &"dagger"),
		"Crossbow leaves no free hand on %s" % rig.body_type())
	_yard.opponent.position = rig.position + Vector2(370, 0)
	var target := rig.to_global(PISTOL.AIM_ORIGIN) + Vector2(370, 0)
	_yard.motion.aim_at(target)
	_yard.tick(0.25, Vector2.ZERO, false)
	_mouse_button(_yard.get_canvas_transform() * target, MOUSE_BUTTON_LEFT, true)
	var fitted := true
	for frame in 35:
		_yard.tick(STEP, Vector2.ZERO, false)
		for side in EmberGuard.SIDES:
			fitted = fitted and rig.two_hand_socket(side).distance_to(rig.get_grip_point(side).global_position) < 0.05
	_mouse_button(_yard.get_canvas_transform() * target, MOUSE_BUTTON_LEFT, false)
	_check(fitted and _released.size() == 1 and _released[0].kind == bow and _yard.motion.ammo(&"near").loaded == 0,
		"The trigger and forward grip stay seated through one bolt release on %s" % rig.body_type())
	_check(_yard.snapshot().opponent_health == 100 - BOOK.BOLT.damage, "Ordinary targets take one crossbow hit")


func _check_musket(rig: EmberGuard) -> void:
	_reset()
	var id := BOOK.GUNS.MUSKET
	_check(_yard.set_loadout(id) and rig.two_handed_item() == id and not rig.equip_hand(&"far", &"dagger")
		and rig.get_part(&"near_item").texture != BOOK.GUNS.ITEMS[BOOK.GUNS.RIFLE].texture,
		"The musket uses its own art and both hands on %s" % rig.body_type())
	_yard.opponent.position = rig.position + Vector2(370, 0)
	var target := rig.to_global(PISTOL.AIM_ORIGIN) + Vector2(370, 0)
	_yard.motion.aim_at(target)
	_yard.tick(0.25, Vector2.ZERO, false)
	var muzzle := rig.pistol_origin()
	_mouse_button(_yard.get_canvas_transform() * target, MOUSE_BUTTON_LEFT, true)
	var peak := 0.0
	var fitted := true
	for frame in 35:
		_yard.tick(STEP, Vector2.ZERO, false)
		peak = maxf(peak, rig.pistol_origin().distance_to(muzzle))
		for side in EmberGuard.SIDES:
			fitted = fitted and rig.two_hand_socket(side).distance_to(rig.get_grip_point(side).global_position) < 0.05
	_mouse_button(_yard.get_canvas_transform() * target, MOUSE_BUTTON_LEFT, false)
	_check(fitted and peak > 4.0 and _released.size() == 1 and _released[0].kind == id
		and _released[0].from.distance_to(muzzle) < 0.1 and _yard.motion.ammo(&"near").loaded == 0,
		"One aimed musket shot keeps both hands attached through recoil on %s" % rig.body_type())
	_check(BOOK.is_bullet(id) and _yard.snapshot().opponent_health == 20 and BOOK.projectile(id).reaction == &"knockdown",
		"The musket delivers a single heavy knockdown hit beyond shotgun range")


func _check_shotgun(rig: EmberGuard) -> void:
	_reset()
	var equipped: bool = _yard.set_loadout(&"shotgun")
	_yard.tick(.10, Vector2.ZERO, false)
	var weapon := rig.get_part(&"near_item")
	_check(equipped and _holds_long_gun(rig, &"shotgun") and weapon.texture.resource_path.ends_with("/shotgun.svg")
		and not rig.equip_hand(&"far", &"pistol") and not _yard.request_attack(&"heavy")
		and not _yard.motion.set_trigger(&"near", true), "The shotgun has its own art and two-handed, tap-only controls")

	var sound: Array[StringName] = []
	var record_sound := func(id: StringName, _at: Vector2) -> void:
		if id in [&"shotgun_shot", &"shotgun_reload"]:
			sound.append(id)
	_yard.sound_event.connect(record_sound)
	_yard.opponent.position = rig.position + Vector2(400, 0)
	var target := rig.to_global(PISTOL.AIM_ORIGIN) + Vector2(330, 0)
	_yard.motion.aim_at(target)
	_yard.tick(.25, Vector2.ZERO, false)
	_click(_yard.get_canvas_transform() * target, MOUSE_BUTTON_LEFT)
	_yard.tick(STEP, Vector2.ZERO, false)
	var directions := {}
	for pellet: Dictionary in _yard._magic._shots:
		if pellet.kind == &"shotgun":
			directions[roundi(rad_to_deg((pellet.direction as Vector2).angle()) * 100)] = true
	_check(_released.size() == 1 and directions.size() == BOOK.SHOTGUN_SPREAD.size()
		and _yard.motion.ammo(&"near").loaded == 2 and not _yard.request_pistol(),
		"One input releases seven distinct pellets, consumes one shell and starts the pump cadence")
	var fitted := true
	var moved_support := false
	for frame in 48:
		_yard.tick(STEP, Vector2.ZERO, false)
		fitted = fitted and _holds_long_gun(rig, &"shotgun")
		var socket := weapon.to_local(rig.two_hand_socket(&"far")) - weapon.offset
		moved_support = moved_support or socket.x < BOOK.GUNS.SUPPORT.x - 20.0
	_check(fitted and moved_support and _yard._magic._shots.is_empty() and _yard.snapshot().opponent_health == 100,
		"The support hand follows the pump and pellet flight ends before a distant guard")
	var reload := InputEventKey.new()
	reload.keycode = KEY_R
	reload.physical_keycode = KEY_R
	reload.pressed = true
	root.push_input(reload, true)
	var is_reloading: bool = _yard.motion.is_reloading()
	_yard.tick(.3, Vector2.ZERO, false)
	var before_fill: Dictionary = _yard.motion.ammo(&"near")
	_yard.tick(1.1, Vector2.ZERO, false)
	var filled: Dictionary = _yard.motion.ammo(&"near")
	_check(is_reloading and not _yard.motion.is_reloading() and before_fill.loaded == 2
		and filled.loaded == 3 and filled.reserve == before_fill.reserve - 1 and _holds_long_gun(rig, &"shotgun")
		and sound == [&"shotgun_shot", &"shotgun_reload"], "R reloads one used shell with a dedicated sound")
	_yard.sound_event.disconnect(record_sound)

	for facing: int in [-1, 1]:
		_reset()
		_yard.set_loadout(&"shotgun")
		_yard.opponent.position = rig.position + Vector2(118 * facing, 0)
		var torso: Sprite2D = _yard.opponent.get_part(&"torso")
		var impact := torso.to_global(torso.get_rect().get_center())
		_yard.motion.aim_at(impact)
		_yard.tick(.25, Vector2.ZERO, false)
		var fired: bool = _yard.request_pistol()
		_yard.tick(.48, Vector2.ZERO, false)
		var damage: int = 100 - _yard.snapshot().opponent_health
		_check(fired and _released.size() == 1 and damage > BOOK.projectile(&"shotgun").damage
			and damage <= BOOK.SHOTGUN_SPREAD.size() * BOOK.projectile(&"shotgun").damage,
			"Multiple pellets deal real bounded damage to a close guard facing %d (damage %d)" % [facing, damage])


func _check_automatics(rig: EmberGuard) -> void:
	for facing: int in [1, -1]:
		_reset()
		_yard.set_loadout(&"rifle")
		var target := rig.global_position + PISTOL.AIM_ORIGIN + Vector2(220 * facing, 0)
		var mouse := _yard.get_canvas_transform() * target
		_yard.motion.aim_at(target)
		_yard.tick(0.25, Vector2.ZERO, false)
		_check(_holds_long_gun(rig) and not rig.equip_hand(&"far", &"smg")
			and rig.weapon_segment(&"near").is_empty() and not _yard.request_attack(&"heavy")
			and not _yard.request_attack(&"thrust"), "The rifle reserves both hands and cannot swing as a blade")
		_click(mouse, MOUSE_BUTTON_RIGHT)
		_yard.tick(0.12, Vector2.ZERO, false)
		_check(_released.is_empty(), "The rifle has no off-hand trigger")
		_mouse_button(mouse, MOUSE_BUTTON_LEFT, true)
		var at_rest := rig.pistol_origin()
		var fitted := true
		var recoil := 0.0
		var focused := true
		for frame in 120:
			_yard.tick(STEP, Vector2.ZERO, false)
			fitted = fitted and _holds_long_gun(rig)
			focused = focused and rig.diagnostics().expression == &"effort"
			recoil = maxf(recoil, at_rest.distance_to(rig.pistol_origin()))
		_mouse_button(mouse, MOUSE_BUTTON_LEFT, false)
		_yard.tick(STEP, Vector2.ZERO, false)
		_check(focused and rig.diagnostics().expression == &"neutral",
			"The rifle keeps its effort face between rounds until trigger release")
		_yard.tick(0.24, Vector2.ZERO, false)
		var aligned := true
		for shot in _released:
			aligned = aligned and shot.kind == &"rifle" and shot.from.distance_to(at_rest) < 0.1 \
				and shot.direction.dot(Vector2(facing, 0)) > 0.9999
		var remaining: Dictionary = _yard.motion.ammo(&"near")
		_check(fitted and recoil > 2.0 and aligned and _released.size() == 8
			and remaining.loaded == 22 and remaining.reserve == 120
			and rig.pistol_origin().distance_to(at_rest) < 0.1,
			"Rifle fires eight rounds in a second and both grips follow recoil facing %d" % facing)
		if facing == 1:
			_check(_yard.snapshot().opponent_health < 100, "Rifle bullets damage the target")
		_yard.set_training_stance(&"relaxed")
		for axis in [Vector2.ZERO, Vector2.RIGHT, Vector2.LEFT]:
			_yard.tick(0.28, axis, axis.x < 0.0)
			fitted = fitted and _holds_long_gun(rig)
		_yard.tick(0.2, Vector2.ZERO, false)
		_released.clear()
		var lowered := rig.pistol_direction()
		_click(_yard.get_canvas_transform() * (rig.global_position + PISTOL.AIM_ORIGIN + Vector2(220 * facing, 0)), MOUSE_BUTTON_LEFT)
		_yard.tick(STEP, Vector2.ZERO, false)
		_check(_released.is_empty() and absf(lowered.angle_to(rig.pistol_direction())) < 0.04,
			"Raising the rifle from relaxed keeps the first frame continuous")
		_yard.tick(0.3, Vector2.ZERO, false)
		_check(_released.size() == 1 and _released[0].direction.dot(Vector2(facing, 0)) > 0.9999,
			"A tap from relaxed fires once after raising the stock")
		for offset in [Vector2(0, -220), Vector2(20, 40), Vector2(210, -165)]:
			_yard.motion.aim_at(rig.global_position + offset * Vector2(facing, 1))
			for frame in 25:
				_yard.tick(0.01, Vector2.ZERO, false)
				fitted = fitted and _holds_long_gun(rig)
		_check(fitted, "Rifle grip survives carry, walk, run and steep angles facing %d" % facing)
		_check(_yard.request_spell(), "Casting with the rifle is allowed")
		_yard.tick(0.7, Vector2.ZERO, false)
		_check(_holds_long_gun(rig), "The casting hand returns to the fore-end")

	_reset()
	_yard.set_loadout(&"dual_smgs")
	var reports: Array[Vector2] = []
	var record_report := func(id: StringName, at: Vector2) -> void:
		if id == &"smg_shot":
			reports.append(at)
	_yard.sound_event.connect(record_report)
	var pointer := _yard.get_canvas_transform() * (rig.global_position + Vector2(230, -104))
	_mouse_button(pointer, MOUSE_BUTTON_RIGHT, true)
	_mouse_button(pointer, MOUSE_BUTTON_LEFT, true)
	_yard.tick(0.45, Vector2.ZERO, false)
	_mouse_button(pointer, MOUSE_BUTTON_LEFT, false)
	_yard.tick(0.3, Vector2.ZERO, false)
	_check(_released.size() == 13 and _released.back().kind == &"smg" and rig.diagnostics().expression == &"effort"
		and _lowered(rig, &"near") and _extended(rig, &"far"),
		"Releasing one SMG lowers just that arm, with the other still firing at full extension")
	_yard.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_yard.tick(0.28, Vector2.ZERO, false)
	_mouse_button(pointer, MOUSE_BUTTON_RIGHT, false)
	_check(_released.size() == 13 and rig.diagnostics().expression == &"neutral", "Focus loss stops automatic fire and effort")
	_check(_yard.request_jump(), "Dual SMGs can jump with both triggers released")
	_yard.tick(0.22, Vector2.ZERO, false)
	_mouse_button(pointer, MOUSE_BUTTON_RIGHT, true)
	_yard.tick(0.27, Vector2.ZERO, false)
	_check(_released.size() == 16 and rig.diagnostics().expression == &"effort" and _extended(rig, &"far"),
		"An off-hand SMG can start a burst in midair")
	_mouse_button(pointer, MOUSE_BUTTON_RIGHT, false)
	_yard.tick(0.4, Vector2.ZERO, false)
	_check(_released.size() == 16 and rig.diagnostics().expression == &"neutral",
		"Releasing in flight stops the burst through touchdown")
	_yard.sound_event.disconnect(record_report)
	_check(reports == _released.map(func(shot): return shot.from),
		"One SMG report per round from the firing hand, with none after release")
	_reset()
	_yard.set_loadout(&"falchion_smg")
	_mouse_button(pointer, MOUSE_BUTTON_RIGHT, true)
	_yard.tick(0.25, Vector2.ZERO, false)
	_yard.motion.receive_hit(DAMAGE.preset(&"hit_reaction"), Vector2.LEFT)
	_yard.tick(0.9, Vector2.ZERO, false)
	_mouse_button(pointer, MOUSE_BUTTON_RIGHT, false)
	_check(_released.size() == 3 and _yard.request_selected_attack(&"near"), "Damage interrupts a burst and the main blade still works")
	_reset()
	_mouse_button(pointer, MOUSE_BUTTON_LEFT, true)
	_yard.tick(0.86, Vector2.ZERO, false)
	_mouse_button(pointer, MOUSE_BUTTON_LEFT, false)
	_check(_released.size() == 1 and _released[0].kind == &"pistol", "Holding the standard pistol still fires a single round")


func _check_tesla(rig: EmberGuard) -> void:
	for side: StringName in EmberGuard.SIDES:
		for facing: int in [1, -1]:
			_reset()

			if side == &"near":
				_yard.set_loadout(&"tesla")
			else:
				_yard.set_loadout(&"near")
				rig.equip_hand(side, &"tesla")
			var aim := rig.global_position + PISTOL.AIM_ORIGIN + Vector2(320 * facing, 0)
			_yard.opponent.position = rig.position + Vector2(200 * facing, 0)
			_yard.motion.aim_at(aim)
			_yard.tick(0.22, Vector2.ZERO, false)
			var body := rig.get_part(StringName(side + "_item"))
			var palm := rig.get_part(StringName(side + "_hand")).get_index()
			var thumb := rig.get_part(StringName(side + "_thumb")).get_index()
			var fingers := rig.get_part(StringName(side + "_fingers")).get_index()
			var order := thumb < body.get_index() and body.get_index() < palm and palm < fingers
			if side == &"far":
				order = palm < body.get_index() and body.get_index() < fingers and fingers < thumb
			var handle := body.to_global(body.offset + Vector2(356, 595))
			_check(order and handle.distance_to(rig.get_grip_point(side).global_position) < 0.05,
				"Tesla grip wraps the wood from the %s side facing %d" % [side, facing])
			_check(_handgun_rest(rig, side), "The Tesla emitter rests until fired")
			var button := MOUSE_BUTTON_LEFT if side == &"near" else MOUSE_BUTTON_RIGHT
			var cursor: Vector2 = _yard.get_canvas_transform() * aim
			_mouse_button(cursor, button, true)
			_yard.tick(STEP, Vector2.ZERO, false)
			var beam: Dictionary = _yard._magic.arc(side)
			var muzzle := rig.pistol_origin(side)
			_check(_released.size() == 1 and _released[0].kind == &"tesla" and not beam.is_empty()
				and _yard._magic._shots.is_empty() and beam.start.distance_to(muzzle) < 0.05
				and _impacts.size() == 1 and _impacts[0].is_equal_approx(beam.end)
				and _yard.snapshot().opponent_health == 100 - _yard.ARC_DAMAGE,
				"Tesla %s fires from the emitter and strikes once facing %d" % [side, facing])
			var continuous := true
			# Move away from the solid Workshop rack, clear of the muzzle.
			for frame in 100:
				_yard.tick(STEP, Vector2.DOWN, false)
				var live: Dictionary = _yard._magic.arc(side)
				continuous = continuous and not live.is_empty() and live.start.distance_to(rig.pistol_origin(side)) < 0.05
			_check(continuous and _yard._magic._beams.is_empty() and not rig.pistol_origin(side).is_equal_approx(muzzle),
				"One live arc tracks the moving emitter between damage ticks")
			_mouse_button(cursor, button, false)
			_check(not _yard._magic.channel_active(side), "Trigger release immediately ends the Tesla arc")
			_yard.tick(0.12, Vector2.ZERO, false)
			_check(_handgun_rest(rig, side), "The released Tesla arm returns to its own resting pose")
			_yard.tick(0.38, Vector2.ZERO, false)
			_check(_released.size() == 5 and _yard.request_spell()
				and _yard.motion.snapshot().spell == &"lightning", "Tesla ticks stop on release and preserve the learned palm spell")
	_reset()
	_yard.set_loadout(&"tesla")
	rig.equip_hand(&"far", &"tesla")
	_yard.motion.aim_at(rig.position + Vector2(420, -104))
	_yard.tick(0.25, Vector2.ZERO, false)
	for hand in EmberGuard.SIDES:
		_yard.motion.set_trigger(hand, true)
	_yard.tick(0.14, Vector2.ZERO, false)
	_check(_yard._magic.channel_active(&"near") and _yard._magic.channel_active(&"far")
		and _yard._magic.arc(&"near").start.distance_to(_yard._magic.arc(&"far").start) > 2.0,
		"Two Tesla Guns draw independent arcs")
	_yard.motion.set_trigger(&"near", false)
	_yard.tick(0.05, Vector2.ZERO, false)
	_check(not _yard._magic.channel_active(&"near") and _yard._magic.channel_active(&"far"),
		"Releasing the main trigger preserves off-hand lightning")
	_yard._release_inputs()
	_check(not _yard._magic.channel_active(&"far"), "Losing focus immediately stops the other emitter")
	_reset()
	_yard.set_loadout(&"tesla")
	var east: float = _yard._floor.wall_x(1)
	rig.position.x = east - 22.0
	_yard.motion.aim_at(rig.position + Vector2(220, -104))
	_yard.tick(0.25, Vector2.ZERO, false)
	_yard.request_selected_attack()
	_yard.tick(STEP, Vector2.ZERO, false)
	_check(_impacts.size() == 1 and _impacts[0].x < rig.position.x and _yard.motion.facing() == -1
		and _yard.snapshot().opponent_health == 100 - _yard.ARC_DAMAGE and not _yard._magic.channel_active(&"near"),
		"Aiming beyond the east wall still turns Tesla toward the nearest enemy inside the room")


func _holds_reward(rig: EmberGuard, reward: StringName) -> bool:
	var info := rig.held_item_info(reward)
	if not info.two_handed:
		var sprite := rig.get_part(&"near_item")
		return rig.held_item(&"near") == reward and rig.two_handed_item().is_empty() \
			and sprite.visible and sprite.texture == info.icon \
			and sprite.global_position.distance_to(rig.get_grip_point(&"near").global_position) < 0.05
	if BOOK.GUNS.is_long_gun(reward):
		return _holds_long_gun(rig, reward)
	if rig.two_handed_item() != reward or not rig.get_part(&"near_item").visible \
			or rig.get_part(&"far_item").visible or not rig.held_item(&"far").is_empty():
		return false
	for side: StringName in EmberGuard.SIDES:
		if rig.get_grip_point(side).global_position.distance_to(rig.two_hand_socket(side)) > 0.05:
			return false
	return true


func _check_chest(rig: EmberGuard) -> void:
	_reset()
	var former_spot := Vector2(280, 494)
	rig.position = former_spot
	_check(_yard._active_chest() == null and not _yard.request_chest()
		and _yard._floor.move(former_spot - Vector2(80, 0), Vector2(160, 0)) == former_spot + Vector2(80, 0),
		"The starting square has no chest interaction or obstacle at the old location")
	_check(not _yard.request_interaction() and not _yard.contracts.visible, "The former board location is clear")

	# Exercise handoffs in an actual street without a patrol interrupting the pickup.
	var plan = _yard.Stage.Plan.new(1, 42)
	plan.enemies.clear()
	_yard._stage.plan = plan
	_yard._set_room(true)
	_check(_yard._in_crypt, "Enter Lantern Row")
	var chest: Node2D = _yard._active_chest()
	_check(chest.reward() in chest.LOOT.BASIC_REWARDS, "The first street has an early weapon")
	_yard._unlock_advanced_gear()
	var claimed: Array[StringName] = []
	for trial in chest.LOOT.REWARDS.size():
		var facing := 1 if trial % 2 == 0 else -1
		chest.place_room_chest(plan.chest_position, chest.LOOT.REWARDS[trial])
		rig.position = plan.entry
		_yard.inventory.pack.remove(&"near")
		_yard._on_equipment_changed(&"near", &"")
		_check(not _yard.request_chest(), "Out of reach the chest stays closed")
		rig.position = chest.global_position + Vector2(-66 * facing, 4)
		chest.update_context(rig.position, true, true)
		_check(chest._hint.text.begins_with("RT "), "Gamepad chest hint uses the right trigger")
		chest.update_context(rig.position, true)
		_check(chest._hint.text.begins_with("F "), "Keyboard chest hint uses F")
		var interact := InputEventKey.new()
		interact.physical_keycode = KEY_F
		interact.pressed = true
		root.push_input(interact, true)
		interact.pressed = false
		root.push_input(interact, true)
		_yard.tick(0.40, Vector2.ZERO, false)
		_check(not _yard.equipment_stand.get_node(^"Interaction").visible,
			"The Workshop prompt stays clear of the chest animation")
		_check(_yard.motion.snapshot().state == &"loot" and _yard.motion.facing() == facing and not chest.is_open()
			and rig.diagnostics().joints.near_shin.y > -16.0 and not _yard.request_spell()
			and not _yard.request_attack() and not _yard.request_chest(), "F kneels before opening, facing %d" % facing)
		_yard.tick(0.19, Vector2.ZERO, false)
		_check(chest.is_open() and chest.has_loot() and rig.held_item(&"far").is_empty(), "The lid opens before the weapon leaves")
		var reward: StringName = chest.reward()
		claimed.append(reward)
		_yard.tick(0.14, Vector2.ZERO, false)
		var shared: bool = rig.held_item_info(reward).two_handed
		var trigger := chest.global_position + Vector2((-30 if shared else -25) * facing, -42)
		var palm := rig.get_grip_point(&"far").global_position
		_yard.tick(0.02, Vector2.ZERO, false)
		_check(not chest.has_loot() and _holds_reward(rig, reward)
			and rig.get_grip_point(&"near").global_position.distance_to(trigger) < 0.4
			and rig.get_grip_point(&"far").global_position.distance_to(palm) < 0.6,
			"Lift %s without snapping at the handoff, facing %d" % [reward, facing])
		_yard.tick(0.60, Vector2.ZERO, false)
		_check(_yard.motion.snapshot().state == &"idle" and _holds_reward(rig, reward)
			and not _yard.request_chest(), "Standing up keeps the reward fitted and prevents a second claim")
		_yard.tick(0.31, Vector2(-facing, 0), false)
		_check(not chest.has_loot(), "A claimed street chest stays empty after walking away")
	var weapons := rig.held_item_ids().filter(func(id): return rig.held_item_info(id).profile != &"none")
	_check(weapons.size() == claimed.size() and weapons.all(func(id): return claimed.count(id) == 1),
		"The street pickup supports every one-handed and two-handed weapon")
	for loadout: StringName in [&"oak_buckler", &"far", &"falchion_staff", &"dagger"]:
		chest.place_room_chest(plan.chest_position, &"dagger")
		_yard.set_loadout(loadout)
		var before := [rig.held_item(&"near"), rig.held_item(&"far")]
		var prior: int = _yard.inventory.pack.owned_count(&"dagger")
		rig.position = chest.global_position + Vector2(66, 4)
		_yard.request_chest()
		_yard.tick(0.75, Vector2.ZERO, false)
		_check(not rig.get_part(&"near_item").visible and not rig.get_part(&"far_item").visible
			and _yard.inventory.pack.owned_count(&"dagger") == prior + 1,
			"Collect with both hands visually free even on a duplicate with %s" % loadout)
		_yard.tick(0.60, Vector2.ZERO, false)
		_check([rig.held_item(&"near"), rig.held_item(&"far")] == before,
			"Both slots stay unchanged with %s" % loadout)
	chest.place_room_chest(plan.chest_position, &"dagger")
	_yard.set_loadout(&"greatsword")
	rig.position = chest.global_position + Vector2(0, 30)
	_yard.request_chest()
	_yard.tick(2.65, Vector2.ZERO, false)
	_check(_yard.motion.snapshot().state == &"idle" and _yard._floor.contains(rig.position)
		and _holds_reward(rig, &"greatsword") and not chest.has_loot(),
		"An approach from the front takes the reward while preserving the two-handed grip")
	chest.place_room_chest(plan.chest_position, &"dagger")
	_yard.set_loadout(&"dual")
	rig.position = chest.global_position + Vector2(66, 4)
	_yard.request_chest()
	_yard.tick(0.55, Vector2.ZERO, false)
	_yard.motion.receive_hit(DAMAGE.preset(&"hit_reaction"), Vector2.LEFT)
	_yard.tick(0.81, Vector2.ZERO, false)
	_check(chest.has_loot() and rig.held_item(&"far") == &"falchion" and rig.get_part(&"far_item").visible,
		"An interrupted pickup restores the weapons and leaves the loot available")


func _reset() -> void:
	_yard.set_debug_panel_visible(false)
	_yard.reset_training()
	_yard.set_training_target(&"opponent")
	_yard.guard.position = Vector2(595, 548)
	_yard.opponent.position = Vector2(807, 548)
	_yard.set_loadout(&"pistol")
	_yard.set_training_stance(&"combat")
	_yard.tick(0.2, Vector2.ZERO, false)
	_released.clear()
	_impacts.clear()


func _record(kind: StringName, from: Vector2, facing: int, _remaining: float) -> void:
	_released.append({&"kind": kind, &"from": from, &"facing": facing, &"direction": _yard.motion.ranged_direction(kind),
		&"near_muzzle": _yard.guard.pistol_origin(&"near"), &"far_muzzle": _yard.guard.pistol_origin(&"far"),
		&"aim_origin": _yard.guard.to_global(PISTOL.AIM_ORIGIN)})


func _release_matches_aim(kind: StringName, target: Vector2) -> bool:
	var shot := _released[0]
	if kind == &"pistol":
		return _follows_aim(shot.direction, shot.aim_origin, target)
	return _crosshair_hit(shot.from, shot.direction, target, 0.8)


func _follows_aim(direction: Vector2, origin: Vector2, target: Vector2) -> bool:
	return direction.dot(origin.direction_to(target)) > 0.9998


func _crosshair_hit(origin: Vector2, axis: Vector2, target: Vector2, tolerance: float) -> bool:
	var offset := target - origin
	return absf(axis.cross(offset)) <= tolerance and axis.dot(offset) >= 0.0


func _hand_paint(rig: EmberGuard, layers: Array) -> Array:
	var paint: Array = []
	for id: StringName in layers:
		var part := rig.get_part(id)
		paint.append([part.texture, part.offset])
	return paint


func _pistol_offhand_behind_torso(rig: EmberGuard) -> bool:
	var torso := rig.get_part(&"torso").get_index()
	for id: StringName in [&"far_upper_arm", &"far_pauldron", &"far_forearm", &"far_bracer", &"far_hand"]:
		if rig.get_part(id).get_index() >= torso:
			return false
	return true


func _registered_grip(rig: EmberGuard) -> bool:
	var socket := rig.get_grip_point(&"near")
	var item := rig.get_part(&"near_item")
	var center := item.to_global(item.offset + PISTOL.PAINT.pivot_px)
	var axis := (item.to_global(item.offset + PISTOL.PAINT.end_px) - center).normalized()
	var thumb := rig.get_part(&"near_thumb")
	var fingers := rig.get_part(&"near_fingers")
	return center.distance_to(socket.global_position) < 0.04 and axis.dot(socket.global_transform.x.normalized()) > 0.9999 \
		and thumb.get_index() < item.get_index() and item.get_index() < fingers.get_index()


func _click(at: Vector2, button: MouseButton) -> void:
	_mouse_button(at, button, true)
	_mouse_button(at, button, false)


func _mouse_button(at: Vector2, button: MouseButton, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.position = at
	event.pressed = pressed
	root.push_input(event, true)


func _check(ok: bool, message: String) -> void:
	if ok:
		print("PASS ", message)
	else:
		_failures += 1
		push_error(message)
