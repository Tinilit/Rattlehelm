extends SceneTree
## Play the same controller used by the yard. Measure the animated Smith bones
## and painted contacts, including blended frames, in both directions.

const GUARD := preload("res://actors/ember_guard/EmberGuard.tscn")
const MOTION := preload("res://actors/ember_guard/guard_motion.gd")
const SMITH := preload("res://actors/ember_guard/smith_rig.gd")
const DAMAGE := preload("res://actors/ember_guard/guard_damage_profile.gd")
const SWEEP := preload("res://game/blade_sweep.gd")
const DT := 1.0 / 60.0

var rig: EmberGuard
var motion: MOTION
var facing: int
var failures := {}
var strikes: Array[StringName] = []
var releases: Array[StringName] = []
var samples := 0
var searches := 0
var drinks := 0
var max_grip_error := 0.0
var max_sole_error := 0.0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		var key := "Smith %d %s" % [facing, label]
		if not failures.has(key):
			failures[key] = true
			push_error("%s at frame %d" % [key, samples])


func _run() -> void:
	rig = GUARD.instantiate()
	rig.show_scarf = false
	root.add_child(rig)
	motion = MOTION.new(rig)
	motion.configure_player(1.35, 0.18, 0.6, 920.0)
	motion.combo_kick_chance = 0.0
	motion.strike_started.connect(func(id, _hand, _serial): strikes.append(id))
	motion.spell_released.connect(func(id, origin, direction, _remaining):
		_check(origin.is_finite() and direction == facing, "finite release in the aimed direction")
		releases.append(id))
	motion.search_taken.connect(func(): searches += 1)
	motion.potion_drunk.connect(func(): drinks += 1)
	_check(rig.set_body_type(&"smith") and rig.get_node("Skeleton") is SMITH, "switch to the Smith skeleton")
	for armored: bool in [false, true]:
		_check(rig.equip_armor(&"bone" if armored else &"")
			and rig.equip_leg_set(&"frostfang" if armored else &""), "Switch outfit for motion checks")
		for direction: int in [-1, 1]:
			facing = direction
			_move()
			_melee()
			_ranged()
			_actions()
			_falls()
	_check_armor_idle()
	_check_boot_fit()
	rig.free()
	print("Smith motion: %d frames, %d failures. Max grip error %.5f px, sole error %.5f px." % [
		samples, failures.size(), max_grip_error, max_sole_error])
	quit(int(not failures.is_empty()))


func _check_armor_idle() -> void:
	# Midpoints across the painted cuffs just above their curved openings.
	var cuff_centers := {&"hauberk": Vector2(189, 320), &"scale": Vector2(229, 303)}
	for kit: StringName in [&"hauberk", &"scale", &"blacksteel"]:
		_check(rig.equip_armor(kit) and rig.equip_leg_set(kit), "Equip %s for idle" % kit)
		for direction: int in [-1, 1]:
			facing = direction
			_equip(&"")
			_check(motion.set_stance(&"relaxed"), "Relax in %s" % kit)
			_frames(18)
			# At rest the near cuff follows the hip and the far sleeve
			# clears the torso. Keep checking through a breath and a stop.
			var previous: Dictionary = rig.diagnostics().joints
			for repaint in 3:
				rig.apply_motion_pose(motion._pose)
				_check(rig.diagnostics().joints == previous, "%s idle repaint does not accumulate arm motion" % kit)
			for frame in 190:
				var run := frame >= 138 and frame < 166
				_frames(1, run, run)
				var j: Dictionary = rig.diagnostics().joints
				if cuff_centers.has(kit):
					var cuff := rig.get_part(&"near_bracer")
					var center := rig.to_local(cuff.to_global(cuff.offset + cuff_centers[kit]))
					var axis := Geometry2D.get_closest_point_to_segment(center, j.near_forearm, j.near_hand)
					_check(center.distance_to(axis) < .15, "%s cuff stays centered above the wrist" % kit)
				if frame < 138 or frame >= 180:
					var near: float = j.near_upper_arm.x - j.near_forearm.x
					var far: float = j.far_forearm.x - j.far_upper_arm.x
					_check(near > 5.0 and near < 8.0 and far > 9.5 and far < 12.5,
						"%s relaxed elbows follow the breastplate" % kit)
				for id: StringName in [&"near_forearm", &"near_hand", &"far_forearm", &"far_hand"]:
					var step: float = previous[id].distance_to(j[id])
					_check(step < (0.2 if frame < 138 else 12.0), "%s continuous %s" % [kit, id])
				previous = j
	rig.equip_armor(&"")


func _check_boot_fit() -> void:
	for kit: StringName in [&"hauberk", &"scale", &"blacksteel"]:
		_check(rig.equip_leg_set(kit), "Equip %s boots" % kit)
		for side: StringName in EmberGuard.SIDES:
			var art := rig.leg_registration(side)
			var paint := rig.get_lower_leg(side).texture.get_image()
			var shaft := paint.get_region(Rect2i(0, 0, paint.get_width(), ceili(art.end_px.y) + 1))
			_check(shaft.get_used_rect().end.x + 1 == art.shaft_right_px,
				"%s %s cuff ends one texel beyond the paint" % [kit, side])
			var sole := Vector2i(art.sole_px)
			_check(paint.get_pixelv(Vector2i(art.pivot_px)).a > .7
				and paint.get_pixelv(sole).a > .5 and paint.get_pixelv(sole + Vector2i(0, 3)).a < .5,
				"%s %s trouser covers knee and sole sits on ground" % [kit, side])
		for direction: int in [-1, 1]:
			facing = direction
			_equip(&"dagger")
			for step in 12:
				_frames(3, true, true)
				var joints: Dictionary = rig.diagnostics().joints
				for side: StringName in EmberGuard.SIDES:
					var art := rig.leg_registration(side)
					var layer := rig.get_lower_leg(side).get_parent() as Node2D
					var knee := _to_rig_point(layer, rig.lower_leg_point(side, art.pivot_px))
					var ankle := _to_rig_point(layer, rig.lower_leg_point(side, art.end_px))
					_check(knee.distance_to(joints[side + "_shin"]) < .01
						and ankle.distance_to(joints[side + "_foot"]) < .01, "%s %s boot seams" % [kit, side])
	rig.equip_leg_set(&"")


func _to_rig_point(layer: Node2D, point: Vector2) -> Vector2:
	return rig.to_local(layer.to_global(point))


func _equip(near: StringName, far: StringName = &"") -> void:
	rig.position = Vector2(400, 500)
	_check(rig.equip_hand(&"near", near) and rig.equip_hand(&"far", far), "equip %s / %s" % [near, far])
	motion.reset(facing)
	motion.reset_ammo()
	motion.set_stance(&"combat")
	strikes.clear()
	releases.clear()
	_frames(15)
	for boot: Dictionary in rig.diagnostics().contacts:
		_check(boot.planted, "%s planted in combat stance" % boot.side)


func _frames(count: int, move := false, run := false) -> void:
	for i in count:
		motion.advance(DT, float(facing) if move else 0.0, run)
		var pose := rig.diagnostics()
		var joints: Dictionary = pose.joints
		var state := motion.combat_state()
		var weapon := rig.two_handed_item()
		samples += 1
		_check(pose.contacts.size() == 2, "both boot contacts available")
		for side: StringName in EmberGuard.SIDES:
			var arm: Vector2 = joints[side + "_upper_arm"]
			var elbow: Vector2 = joints[side + "_forearm"]
			var wrist: Vector2 = joints[side + "_hand"]
			var hip: Vector2 = joints[side + "_thigh"]
			var knee: Vector2 = joints[side + "_shin"]
			var ankle: Vector2 = joints[side + "_foot"]
			_check(absf(arm.distance_to(elbow) - SMITH.ARM.x) < .02
				and absf(elbow.distance_to(wrist) - SMITH.ARM.y) < .02
				and absf(wrist.distance_to(pose.hands[side].grip) - EmberGuard.HAND) < .02
				and absf(hip.distance_to(knee) - SMITH.LEG.x) < .02
				and absf(knee.distance_to(ankle) - SMITH.LEG.y) < .02, "%s limb lengths in %s" % [side, state])
			# The supporting socket follows the loading hand to the magazine.
			if not weapon.is_empty():
				var gap := rig.two_hand_socket(side).distance_to(rig.get_grip_point(side).global_position)
				max_grip_error = maxf(max_grip_error, gap)
				_check(gap < .06, "%s %s grip in %s" % [weapon, side, state])
		if state in [&"walk", &"run", &"idle", &"attack", &"cast", &"drink", &"craft", &"loot", &"reload"]:
			for boot: Dictionary in pose.contacts:
				if boot.planted:
					var delta := absf(boot.support_point.y - boot.floor_y)
					max_sole_error = maxf(max_sole_error, delta)
					_check(delta < .1, "%s planted sole in %s" % [boot.side, state])


func _move() -> void:
	_equip(&"greatsword")
	_check(motion.set_stance(&"relaxed"), "relax")
	_frames(24)
	_frames(60, true)
	_check(motion.combat_state() == &"walk", "walking")
	_frames(45, true, true)
	_check(motion.combat_state() == &"run", "running")
	_check(motion.request_jump(Vector2(facing, 0), true), "running jump")
	_frames(18, true, true)
	_check(motion.visual_height() > 10 and motion.request_jump(Vector2(facing, 0), true), "double jump")
	_frames(65)
	_check(not motion.is_jumping() and motion.request_dash(Vector2(facing, 0)), "dash after landing")
	var before := rig.position
	_frames(30)
	_check((rig.position.x - before.x) * facing > 90 and not motion.is_dashing(), "dash displacement")


func _melee() -> void:
	for weapon: StringName in [&"greatsword", &"battle_axe"]:
		_equip(weapon)
		_check(motion.request_attack(&"heavy"), "start %s" % weapon)
		_frames(18)
		var prop := rig.get_part(&"near_item")
		var before := prop.global_transform
		for body: StringName in [&"ember_guard", &"smith"]:
			_check(rig.set_body_type(body) and prop == rig.get_part(&"near_item") and prop.is_visible_in_tree(),
				"%s keeps the same weapon during a swing" % body)
			for side: StringName in EmberGuard.SIDES:
				_check(rig.two_hand_socket(side).distance_to(rig.get_grip_point(side).global_position) < .06,
					"%s keeps the %s grip across a body switch" % [body, side])
		_check(prop.global_transform.is_equal_approx(before), "same weapon pose on return to Smith")
		_frames(72)
		_check(strikes == [&"heavy"] and motion.attack_name().is_empty(), "complete %s" % weapon)
	_equip(&"falchion", &"dagger")
	_check(motion.request_attack(), "start combo")
	for i in 3:
		if i < 2:
			_check(motion.request_attack(), "queue next attack")
		var active := motion.attack_name()
		for t in 60:
			_frames(1)
			if motion.attack_name() != active:
				break
	_check(strikes == MOTION.COMBO, "complete all three combo hits")


func _ranged() -> void:
	for gun: StringName in [&"rifle", &"pistol"]:
		_equip(gun)
		for side: StringName in EmberGuard.SIDES:
			var art := rig.leg_registration(side)
			var layer := rig.get_lower_leg(side).get_parent() as Node2D
			var sole := layer.to_global(rig.lower_leg_point(side, art.sole_px))
			var toe := layer.to_global(rig.lower_leg_point(side, art.toe_px + Vector2.UP * 16.0))
			_check(SWEEP.lightning_contact(rig, sole).distance_to(sole) < 0.1, "lightning reaches %s sole" % side)
			_check(is_finite(SWEEP.spell_fraction(rig, toe - Vector2.RIGHT, toe + Vector2.RIGHT, 0, 0, 0, true)),
				"bullet reaches %s boot" % side)
		if gun == &"rifle":
			_frames(25, true, true)
			_check(motion.request_jump(Vector2(facing, 0), true), "jump with rifle")
			_frames(9, true, true)
			_check(motion.visual_height() > 0.0, "fire while airborne")
		motion.aim_at(rig.position + Vector2(facing * 300, -115))
		_check(motion.request_shot(), "start shot")
		_frames(48)
		var ammo := motion.ammo(&"near")
		_check(releases.size() == 1 and ammo.loaded < ammo.capacity and motion.request_reload(), "shot and reload")
		_frames(105, gun == &"pistol")
		_check(not motion.is_reloading() and motion.ammo(&"near").loaded == ammo.capacity, "finish reload")
	for staff: StringName in EmberGuard.STAFFS:
		_equip(&"dagger", staff)
		var spell := rig.staff_spell()
		_check(motion.request_cast(spell), "cast %s" % spell)
		_frames(135)
		_check(releases.has(spell) and motion.combat_state() == &"idle", "finish %s" % spell)


func _actions() -> void:
	_equip(&"dagger")
	var start := drinks
	_check(motion.request_drink(), "drink")
	_frames(100)
	_check(drinks == start + 1 and motion.request_craft(), "craft after drinking")
	_frames(130)
	start = searches
	_check(motion.request_search(facing), "search after crafting")
	_frames(125)
	_check(searches == start + 1 and motion.combat_state() == &"idle", "collect and stand")


func _falls() -> void:
	_equip(&"greatsword")
	for fatal in [false, true]:
		_check(motion.receive_hit(DAMAGE.preset(&"knockdown"), Vector2(-facing, 0), fatal), "knockdown")
		var states := {}
		for i in 170:
			_frames(1)
			states[motion.combat_state()] = true
		if fatal:
			_check(states.has(&"dying") and motion.combat_state() == &"dead", "fatal fall")
		else:
			_check(states.has_all([&"knockdown", &"grounded", &"get_up", &"idle"]), "fall and get up")
