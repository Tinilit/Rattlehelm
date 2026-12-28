extends SceneTree

const GUARD := preload("res://actors/ember_guard/EmberGuard.tscn")
const YARD := preload("res://game/Main.tscn")
const MOTION := preload("res://actors/ember_guard/guard_motion.gd")
const ITEMS := preload("res://actors/ember_guard/guard_two_handed.gd")
const KICK := preload("res://actors/ember_guard/guard_front_kick.gd")
const DAMAGE := preload("res://actors/ember_guard/guard_damage_profile.gd")
const COMBAT := preload("res://game/combat_contact.gd")
const STEP := 1.0 / 120.0
const GRIP_PIXELS := {
	&"greatsword": [Vector2(179, 150), Vector2(370, 150)],
	&"battle_axe": [Vector2(399.65909, 270), Vector2(595, 270)],
}
const GROUND_ATTACKS := [&"heavy"]

var _failures := 0
var _greatsword_frames: Dictionary[int, Array] = {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for weapon: StringName in GRIP_PIXELS:
		_check_weapon(weapon)
	_check_transitions()
	_check_heavy_sweep()
	_check_swing_turns()
	_check_backward_jump()
	_check_front_kick()
	_check_stumble()
	await _check_input()
	await _check_rooms(&"greatsword", 75.0)
	await _check_rooms(&"battle_axe", 85.0)
	await _check_crypt_kick()
	print("Close combat verification: %d failures." % _failures)
	quit(0 if _failures == 0 else 1)


func _check_weapon(weapon: StringName) -> void:
	var rig := GUARD.instantiate() as EmberGuard
	root.add_child(rig)
	var motion := MOTION.new(rig, &"relaxed")
	motion.front_kick_enabled = true
	rig.equip_hand(&"far", &"dagger")
	_check(rig.equip_hand(&"near", weapon) and rig.held_item(&"far").is_empty()
		and not rig.equip_hand(&"far", &"falchion") and rig.two_handed_item() == weapon,
		"%s occupies both slots while painting one item" % weapon)
	_check(rig.held_item_ids() == [&"falchion", &"dagger", &"ruby_staff", &"crystal_staff", &"emerald_staff", &"greatsword", &"battle_axe",
		&"pistol", &"smg", &"rifle", &"shotgun", &"tesla", &"grenade_launcher", &"flamethrower", &"hand_launcher", &"railgun",
		&"sawed_off", &"oak_buckler", &"griffin_shield", &"ram_shield"],
		"The catalog offers melee weapons, three staves, ten firearms and three shields")
	var art: Dictionary = ITEMS.ITEMS[weapon]
	var pixels: Image = art.texture.get_image()
	_check(pixels.get_pixelv(Vector2i(art.pivot_px)).a > .9 and pixels.get_pixelv(Vector2i(art.grip_px.near)).a > .9
		and pixels.get_pixelv(Vector2i(art.hit_from_px)).a > .9 and pixels.get_pixelv(Vector2i(art.hit_to_px)).a > .9
		and art.hit_from_px.x > art.grip_px.far.x and art.hit_to_px.x <= art.end_px.x,
		"%s places both contacts on the painted head and both hands on the haft" % weapon)
	if weapon == &"battle_axe":
		_check(art.hit_from_px.y > art.pivot_px.y and art.reverse_from_px.y < art.pivot_px.y
			and pixels.get_pixelv(Vector2i(art.reverse_from_px)).a > .9
			and pixels.get_pixelv(Vector2i(art.reverse_to_px)).a > .9
			and rig.weapon_segment(&"near", &"reverse") != rig.weapon_segment(&"near"),
			"Battle Axe paints and uses a cutting edge on each side of the shaft")
		_check(pixels.get_pixelv(Vector2i(art.thrust_from_px)).a > .9
			and pixels.get_pixelv(Vector2i(art.thrust_to_px)).a > .9,
			"The shared thrust uses steel at the front of the axe head")
	var wrist_spacing := (art.grip_px.near as Vector2).distance_to(art.grip_px.far) * float(art.units_per_px)
	_check(absf(wrist_spacing - 17.19) < .001, "%s uses the Greatsword's exact spacing between hands" % weapon)
	var worst := 0.0
	var same_arm_pattern := true
	var depth_correct := true
	var arm_error := 0.0
	var elbow_step := 0.0
	var emitted := {}
	rig.equip_hairstyle(&"long_hair")
	rig.equip_beard(rig.beard_ids()[1])
	rig.equip_moustache(rig.moustache_ids()[1])
	for facing: int in [-1, 1]:
		rig.equip_helmet(&"" if facing < 0 else &"plate_helmet")
		motion.reset(facing)
		var frames: Array[PackedVector2Array] = []
		for stance: StringName in [&"relaxed", &"combat"]:
			motion.set_stance(stance)
			for frame in 104:
				if frame < 24:
					motion.advance(STEP, 0.0, false)
				else:
					motion.advance_in_place(STEP, frame > 64)
				worst = maxf(worst, _grip_error(rig))
				same_arm_pattern = same_arm_pattern and _uses_sword_arm_pattern(rig)
				frames.append(_rig_frame(rig))
		for attack: StringName in GROUND_ATTACKS:
			motion.reset(facing)
			_check(motion.request_attack(attack), "%s starts %s" % [weapon, attack])
			var timeline := motion.snapshot()
			_check(timeline.profile == ITEMS.profile(attack), "%s uses the Greatsword clock for %s" % [weapon, attack])
			var take_sample := func(side: StringName, _serial: int, _previous: PackedVector2Array, current: PackedVector2Array):
				var live := motion.snapshot()
				if side == &"near" and current == rig.weapon_segment(side, live.attack) and live.active:
					emitted[attack] = true
			motion.strike_sampled.connect(take_sample)
			var previous: Dictionary = rig.diagnostics().joints
			var contact_bend := 0.0
			var finish_bend := 0.0
			for frame in ceili(float(timeline.profile.duration) / STEP) + 2:
				motion.advance(STEP, 0.0, false)
				worst = maxf(worst, _grip_error(rig))
				depth_correct = depth_correct and _grip_depth_correct(rig)
				var joints: Dictionary = rig.diagnostics().joints
				same_arm_pattern = same_arm_pattern and _uses_sword_arm_pattern(rig, joints)
				var strike_time := (frame + 1) * STEP
				if strike_time >= .625 and strike_time <= .92:
					var bend := _wrist_bend(rig, joints)
					finish_bend = maxf(finish_bend, bend)
					if strike_time >= .65 and strike_time <= timeline.profile.active.y:
						contact_bend = maxf(contact_bend, bend)
				arm_error = maxf(arm_error, _arm_error(rig, joints))
				elbow_step = max(elbow_step, (joints.near_forearm as Vector2).distance_to(previous.near_forearm),
					(joints.far_forearm as Vector2).distance_to(previous.far_forearm))
				previous = joints
				frames.append(_rig_frame(rig, joints))
			_check(contact_bend > 0.0 and contact_bend < 42.0 and finish_bend < 62.0,
				"%s keeps the wrists open at forward contact and through the finish (facing %d; %.2f / %.2f degrees)"
					% [weapon, facing, contact_bend, finish_bend])
			motion.strike_sampled.disconnect(take_sample)
		motion.reset(facing)
		_check(motion.request_jump(), "%s can jump" % weapon)
		for frame in 16:
			motion.advance(STEP, 0.0, false)
			frames.append(_rig_frame(rig))
		_check(motion.request_attack() and motion.snapshot().attack == &"heavy"
			and motion.snapshot().profile == ITEMS.profile(&"heavy", true),
			"%s uses the same heavy attack in the air with its shorter clock" % weapon)
		for frame in 105:
			motion.advance(STEP, 0.0, false)
			worst = maxf(worst, _grip_error(rig))
			same_arm_pattern = same_arm_pattern and _uses_sword_arm_pattern(rig)
			frames.append(_rig_frame(rig))
			depth_correct = depth_correct and _grip_depth_correct(rig)
		motion.reset(facing)
		_check(motion.request_jump(Vector2(-facing, 0), true), "%s can jump backward with both hands attached" % weapon)
		for frame in 100:
			motion.advance(STEP, 0.0, false)
			worst = maxf(worst, _grip_error(rig))
			same_arm_pattern = same_arm_pattern and _uses_sword_arm_pattern(rig)
			frames.append(_rig_frame(rig))
		motion.reset(facing)
		_check(motion.request_attack(&"kick"), "%s can kick with both hands attached" % weapon)
		for frame in 100:
			motion.advance(STEP, 0.0, false)
			worst = maxf(worst, _grip_error(rig))
			same_arm_pattern = same_arm_pattern and _uses_sword_arm_pattern(rig)
			frames.append(_rig_frame(rig))
		motion.reset(facing)
		_check(motion.receive_hit(DAMAGE.preset(&"knockdown"), Vector2(facing, 0)), "%s can be hit" % weapon)
		for frame in 175:
			motion.advance(STEP, 0.0, false)
			worst = maxf(worst, _grip_error(rig))
			frames.append(_rig_frame(rig))
		if weapon == &"greatsword":
			_greatsword_frames[facing] = frames
		else:
			_check(_matches_greatsword_frames(frames, _greatsword_frames[facing]),
				"%s matches Greatsword joints and sockets through locomotion and every action, facing %d" % [weapon, facing])
	_check(worst < 0.09 and rig.get_part(&"far_item").texture == null,
		"%s keeps both palms registered through movement, attacks and falls (max error %.3f)" % [weapon, worst])
	_check(same_arm_pattern, "%s keeps both elbow bends and the palm axis from the Greatsword pattern" % weapon)
	_check(depth_correct, "The far arm stays behind the torso and its exposed fingers wrap over the shared shaft")
	_check(arm_error < .02, "Both shoulder chains keep their arm and wrist lengths (max error %.3f)" % arm_error)
	if weapon != &"greatsword":
		_check(elbow_step < 10.0, "%s elbows stay continuous through the windup and recovery (max step %.2f)" % [weapon, elbow_step])
	_check(emitted.size() == GROUND_ATTACKS.size(), "%s samples each real weapon edge only in its strike window" % weapon)
	motion.reset()
	var sequence: Array[StringName] = []
	motion.attack_started.connect(func(id: StringName, _hand: StringName, _serial: int): sequence.append(id))
	var heavy_only := motion.attack_available(&"heavy", &"near") and motion.attack_available(&"heavy", &"far")
	for attack: StringName in [&"horizontal", &"reverse", &"overhead", &"thrust", &"air_cut"]:
		heavy_only = heavy_only and not motion.attack_available(attack) and not motion.request_attack(attack)
	var primary := motion.request_attack(&"", &"near")
	motion.advance(.77, 0.0, false)
	var unqueued: bool = not motion.request_attack(&"", &"far") and motion.snapshot().queued_attack.is_empty()
	motion.advance(.40, 0.0, false)
	var secondary := motion.request_attack(&"", &"far")
	_check(heavy_only and primary and secondary and unqueued and sequence == [&"heavy", &"heavy"],
		"%s has one independent heavy strike for both hands and no combo or thrust" % weapon)
	_check(rig.equip_hand(&"near", &"falchion") and rig.equip_hand(&"far", &"dagger")
		and rig.two_handed_item().is_empty()
		and rig.get_part(&"far_fingers").material == null and rig.get_part(&"far_thumb").material == null,
		"%s restores independent slots and the one-handed paint layers" % weapon)
	rig.free()


func _grip_error(rig: EmberGuard) -> float:
	var sprite := rig.get_part(&"near_item")
	# Independently trace the physical pixels, including across a mirrored rig.
	var pixels: Array = GRIP_PIXELS[rig.two_handed_item()]
	var near := sprite.to_global(sprite.offset + (pixels[0] as Vector2))
	var far := sprite.to_global(sprite.offset + (pixels[1] as Vector2))
	return max(near.distance_to(rig.get_grip_point(&"near").global_position),
		far.distance_to(rig.get_grip_point(&"far").global_position),
		near.distance_to(rig.two_hand_socket(&"near")), far.distance_to(rig.two_hand_socket(&"far")))


func _grip_depth_correct(rig: EmberGuard) -> bool:
	var blade := rig.get_part(&"near_item").get_index()
	for layer: StringName in [&"head", &"hair_rear", &"hair_front", &"helmet", &"helmet_rear",
			&"beard", &"moustache", &"near_hand", &"far_hand", &"near_thumb"]:
		var paint := rig.get_part(layer)
		if paint.visible and paint.get_index() >= blade:
			return false
	var torso := rig.get_part(&"torso")
	for layer: StringName in [&"far_upper_arm", &"far_pauldron", &"far_forearm", &"far_bracer", &"far_hand"]:
		if rig.get_part(layer).get_index() >= torso.get_index():
			return false
	for layer: StringName in [&"far_fingers", &"far_thumb"]:
		var paint := rig.get_part(layer)
		var mask := paint.material as ShaderMaterial
		if paint.get_index() <= blade or mask == null or mask.get_shader_parameter(&"torso_texture") != torso.texture:
			return false
	return rig.get_part(&"near_fingers").get_index() > blade


func _uses_sword_arm_pattern(rig: EmberGuard, joints: Dictionary = {}) -> bool:
	if joints.is_empty():
		joints = rig.diagnostics().joints
	var shaft := rig.to_local(rig.two_hand_socket(&"far")) - rig.to_local(rig.two_hand_socket(&"near"))
	for side: StringName in [&"near", &"far"]:
		var shoulder: Vector2 = joints[StringName("%s_upper_arm" % side)]
		var elbow: Vector2 = joints[StringName("%s_forearm" % side)]
		var wrist: Vector2 = joints[StringName("%s_hand" % side)]
		var palm := rig.to_local(rig.two_hand_socket(side)) - wrist
		if (wrist - shoulder).cross(elbow - shoulder) <= 0.0:
			return false
		if absf(rad_to_deg(palm.angle_to(shaft)) + 81.8) > .1:
			return false
	return true


func _rig_frame(rig: EmberGuard, joints: Dictionary = {}) -> PackedVector2Array:
	if joints.is_empty():
		joints = rig.diagnostics().joints
	var frame := PackedVector2Array(joints.values())
	frame.append(rig.to_local(rig.two_hand_socket(&"near")))
	frame.append(rig.to_local(rig.two_hand_socket(&"far")))
	return frame


func _matches_greatsword_frames(frames: Array[PackedVector2Array], reference: Array) -> bool:
	if frames.size() != reference.size():
		return false
	for index in frames.size():
		var expected: PackedVector2Array = reference[index]
		for point in expected.size():
			if frames[index][point].distance_to(expected[point]) > .005:
				return false
	return true


func _wrist_bend(rig: EmberGuard, joints: Dictionary) -> float:
	var largest := 0.0
	for side: StringName in [&"near", &"far"]:
		var elbow: Vector2 = joints[StringName("%s_forearm" % side)]
		var wrist: Vector2 = joints[StringName("%s_hand" % side)]
		var palm := rig.to_local(rig.two_hand_socket(side)) - wrist
		largest = maxf(largest, absf(rad_to_deg((wrist - elbow).angle_to(palm))))
	return largest


func _arm_error(rig: EmberGuard, joints: Dictionary) -> float:
	var error := 0.0
	for hand: StringName in [&"near", &"far"]:
		var shoulder: Vector2 = joints[StringName(str(hand) + "_upper_arm")]
		var elbow: Vector2 = joints[StringName(str(hand) + "_forearm")]
		var wrist: Vector2 = joints[StringName(str(hand) + "_hand")]
		var contact := rig.to_local(rig.get_grip_point(hand).global_position)
		error = max(error, absf(shoulder.distance_to(elbow) - 23.0),
			absf(elbow.distance_to(wrist) - 22.0), absf(wrist.distance_to(contact) - 8.0))
	return error


func _blade_trace(rig: EmberGuard) -> PackedVector2Array:
	var path := PackedVector2Array([rig.to_local(rig.two_hand_socket(&"near"))])
	for point: Vector2 in rig.weapon_segment(&"near"):
		path.append(rig.to_local(point))
	return path


func _trace(rig: EmberGuard, motion: MOTION, frames: int, axis: float = 0.0, running: bool = false) -> Vector2:
	var worst := Vector2.ZERO
	var previous := _blade_trace(rig)
	for frame in frames:
		motion.advance(STEP, axis, running)
		var current := _blade_trace(rig)
		worst.x = maxf(worst.x, current[0].distance_to(previous[0]))
		worst.y = maxf(worst.y, current[2].distance_to(previous[2]))
		previous = current
	return worst


func _check_transitions() -> void:
	var rig := GUARD.instantiate() as EmberGuard
	root.add_child(rig)
	rig.equip_hand(&"near", &"greatsword")
	var motion := MOTION.new(rig)
	for facing: int in [-1, 1]:
		motion.reset(facing)
		motion.set_stance(&"combat")
		motion.advance(.24, 0.0, false)
		var pose := rig.diagnostics()
		var feet: Array = pose.contacts
		var grip := _blade_trace(rig)[0]
		_check(feet[1].point.x - feet[0].point.x > 30.0 and pose.knees.near > 15.0 and pose.knees.near < 50.0
			and grip.y > pose.joints.neck.y + 20.0, "Greatsword uses the authored staggered stance at facing %d" % facing)
		motion.set_stance(&"relaxed")
		var calm := _trace(rig, motion, 26)
		motion.set_stance(&"combat")
		calm = calm.max(_trace(rig, motion, 26))
		_trace(rig, motion, 65, float(facing), true)
		var braking := _trace(rig, motion, 32)
		motion.request_jump(Vector2(-facing, 0), true)
		var retreat := _trace(rig, motion, 100)
		motion.front_kick_enabled = true
		motion.request_attack(&"kick")
		var kick := _trace(rig, motion, 66)
		motion.receive_hit(DAMAGE.preset(&"hit_reaction"), Vector2(-facing, 0))
		var hit := _trace(rig, motion, 81)
		motion.request_attack(&"horizontal")
		motion.advance(.15, 0.0, false)
		motion.request_attack()
		var chain := _trace(rig, motion, 130)
		motion.request_jump()
		var jump := _trace(rig, motion, 18)
		_check(motion.request_attack(), "The Greatsword can cut during the traced jump")
		var air := _trace(rig, motion, 105)
		_check(calm.x < 3.5 and calm.y < 8.0 and braking.x < 6.0 and braking.y < 12.0
			and retreat.y < 11.0 and kick.y < 15.0 and hit.y < 15.0 and chain.y < 28.0
			and jump.y < 14.0 and air.y < 28.0,
			"Continuous sword motion through stance, braking, backward jump, kick, hit, combo and airborne transitions at facing %d (%s)" %
			[facing, [calm, braking, retreat, kick, hit, chain, jump, air]])
	rig.free()


func _check_heavy_sweep() -> void:
	var rig := GUARD.instantiate() as EmberGuard
	root.add_child(rig)
	rig.equip_hand(&"near", &"greatsword")
	var motion := MOTION.new(rig)
	for facing: int in [-1, 1]:
		motion.reset(facing)
		motion.request_attack(&"heavy")
		var previous: Vector2 = _blade_trace(rig)[-1]
		var previous_joints: Dictionary = rig.diagnostics().joints
		var initial_shoulders: Vector2 = previous_joints.far_upper_arm - previous_joints.near_upper_arm
		var shoulder_turn := 0.0
		var previous_axis := _blade_axis(rig)
		var unwrapped := rad_to_deg(previous_axis.angle())
		var extreme := unwrapped
		var total := unwrapped
		var continuous := true
		var heel_positions := rig.kick_entry()
		var planted := true
		var above_ground := true
		for frame in 130:
			motion.advance(STEP, 0.0, false)
			var tip := _blade_trace(rig)[-1]
			var axis := _blade_axis(rig)
			unwrapped += rad_to_deg(previous_axis.angle_to(axis))
			extreme = minf(extreme, unwrapped)
			total = maxf(total, unwrapped - extreme)
			var legs := rig.kick_entry()
			planted = planted and legs.near.heel.distance_to(heel_positions.near.heel) < .06 \
				and legs.far.heel.distance_to(heel_positions.far.heel) < .06
			var joints: Dictionary = rig.diagnostics().joints
			var shoulders: Vector2 = joints.far_upper_arm - joints.near_upper_arm
			shoulder_turn = maxf(shoulder_turn, rad_to_deg(initial_shoulders.angle_to(shoulders)))
			continuous = continuous and tip.distance_to(previous) < 22.0 \
				and joints.near_forearm.distance_to(previous_joints.near_forearm) < 11.0 \
				and joints.far_forearm.distance_to(previous_joints.far_forearm) < 11.0
			above_ground = above_ground and tip.y < -12.0
			previous = tip
			previous_axis = axis
			previous_joints = joints
		_check(total >= 200.0 and total <= 220.0 and shoulder_turn > 29.0 and continuous and above_ground and planted,
			"Heavy swing keeps a %.1f-degree arc, %.1f-degree shoulder turn, continuous elbows, clear blade and fixed boots (facing %d, motion %s, feet %s, blade %s)" %
			[total, shoulder_turn, facing, continuous, planted, above_ground])
		motion.request_attack(&"heavy")
		motion.advance(.36, 0.0, false)
		var interrupted_at := _blade_trace(rig)[-1]
		_check(motion.receive_hit(DAMAGE.preset(&"hit_reaction"), Vector2(-facing, 0)), "A hit interrupts the heavy windup")
		var interrupted := _trace(rig, motion, 28)
		_check(_blade_trace(rig)[-1].distance_to(interrupted_at) > 40.0 and interrupted.y < 24.0
			and motion.snapshot().attack.is_empty() and not motion.snapshot().trail,
			"A heavy interruption recovers from the painted sword pose and clears the strike (max tip step %.1f)" % interrupted.y)
	rig.free()


func _check_swing_turns() -> void:
	var rig := GUARD.instantiate() as EmberGuard
	root.add_child(rig)
	var motion := MOTION.new(rig)
	motion.request_attack()
	motion.aim_at(Vector2(-250, -90))
	motion.advance(.1, 0.0, false)
	_check(motion.facing() == 1, "An AI swing keeps its authored direction")
	motion.configure_player(1.0, .16, .8, 600.0)
	var starts: Array[int] = []
	var samples: Array[Dictionary] = []
	motion.strike_started.connect(func(_attack: StringName, _side: StringName, serial: int):
		starts.append(serial))
	var record := func(side: StringName, serial: int, previous: PackedVector2Array, current: PackedVector2Array):
		samples.append({&"serial": serial, &"facing": motion.facing(), &"reset": previous == current,
			&"painted": current == rig.weapon_segment(side, motion.attack_name())})
	motion.strike_sampled.connect(record)
	for weapon: StringName in [&"falchion", &"dagger", &"greatsword", &"battle_axe"]:
		var hand := &"far" if weapon == &"dagger" else &"near"
		rig.equip_hand(&"near", weapon if hand == &"near" else &"")
		if hand == &"far":
			rig.equip_hand(hand, weapon)
		for facing: int in [-1, 1]:
			motion.reset(facing)
			starts.clear()
			samples.clear()
			var target := Vector2(220 * facing, -92)
			motion.aim_at(target)
			var started := motion.request_attack(&"", hand)
			var serial := motion.attack_id()
			var window: Vector2 = motion.snapshot().profile.active
			motion.advance(window.x * .5, 0.0, false)
			motion.aim_at(Vector2(-target.x, target.y))
			motion.advance(window.x * .5, 0.0, false)
			var turned: bool = started and motion.facing() == -facing and samples.size() == 1 \
				and samples[0].facing == -facing and is_equal_approx(motion.snapshot().time, window.x)
			motion.aim_at(target)
			motion.hitstop(STEP)
			motion.advance(STEP, 0.0, false)
			turned = turned and motion.facing() == -facing and samples.size() == 1
			motion.advance(STEP * 2, 0.0, false)
			turned = turned and samples.size() >= 3 and samples[1].reset and samples[1].facing == facing \
				and not samples.back().reset
			var next := samples.size()
			motion.aim_at(Vector2(-target.x, target.y))
			motion.advance(window.y - window.x, 0.0, false)
			turned = turned and samples.size() > next and samples[next].reset and samples[next].facing == -facing
			for sample in samples:
				turned = turned and sample.serial == serial and sample.painted
			_check(turned and starts == [serial] and motion.attack_id() == serial,
				"%s turns in windup and twice in contact without sweeping across the player or restarting (facing %d)" % [weapon, facing])

	rig.equip_hand(&"near", &"falchion")
	motion.reset(1)
	starts.clear()
	var queued := motion.request_attack() and motion.request_attack()
	motion.advance(.12, 1.0, true)
	motion.aim_at(Vector2(-280, -91))
	motion.advance(.59, 1.0, true)
	_check(queued and motion.facing() == -1 and rig.position.x > 0.0 and starts.size() == 2 \
		and starts[1] == starts[0] + 1, "A buffered follow-up keeps its own strike and forward travel after turning")
	motion.reset(1)
	motion.request_jump(Vector2.RIGHT, true)
	motion.advance(.15, 1.0, true)
	var airborne := motion.request_attack()
	motion.aim_at(rig.position + Vector2(-260, -145))
	motion.advance(.09, 1.0, true)
	_check(airborne and motion.facing() == -1 and motion.snapshot().air_plane_velocity.x > 0.0,
		"Turning a jumping attack preserves momentum")
	motion.reset(1)
	motion.request_attack(&"kick")
	motion.aim_at(rig.position + Vector2(-260, -90))
	motion.advance(.28, 0.0, false)
	_check(motion.facing() == 1 and motion.attack_name() == &"kick", "The front kick keeps its locked direction")
	motion.strike_sampled.disconnect(record)
	rig.free()


func _blade_axis(rig: EmberGuard) -> Vector2:
	var blade := rig.weapon_segment(&"near")
	return rig.to_local(blade[1]) - rig.to_local(blade[0])


func _check_backward_jump() -> void:
	var rig := GUARD.instantiate() as EmberGuard
	root.add_child(rig)
	var motion := MOTION.new(rig)
	for facing: int in [-1, 1]:
		rig.position = Vector2(100, 0)
		motion.reset(facing)
		motion.aim_at(rig.position + Vector2(facing * 240, -90))
		_check(motion.request_jump(Vector2(-facing, 0), true) and motion.snapshot().jump_phase == &"preparation",
			"Backward movement uses ordinary jump preparation")
		motion.advance(.38, float(-facing), true)
		_check(motion.snapshot().facing == facing and motion.snapshot().visual_height > 40.0
			and (rig.position.x - 100.0) * facing < -35.0 and motion.request_attack(),
			"Backward jumps preserve aim and allow airborne attacks")
		_check(motion.receive_hit(DAMAGE.preset(&"hit_reaction"), Vector2(-facing, 0))
			and motion.snapshot().state == &"airborne_knockback", "A backward jump stays vulnerable")
	rig.position = Vector2(11, 0)
	motion.reset(1)
	motion.request_jump(Vector2.LEFT, true)
	motion.advance(.92, 0, false, Vector2(10, 100))
	_check(is_equal_approx(rig.position.x, 10.0) and motion.snapshot().state == &"idle",
		"The retreat stops at the wall and completes recovery")
	rig.free()


func _check_front_kick() -> void:
	var rig := GUARD.instantiate() as EmberGuard
	root.add_child(rig)
	var motion := MOTION.new(rig)
	_check(not motion.attack_available(&"kick") and not motion.request_attack(&"kick"),
		"The dormant kick cannot start by default")
	motion.front_kick_enabled = true
	var samples: Array[PackedVector2Array] = []
	var precise := [true]
	var record := func(side: StringName, _id: int, previous: PackedVector2Array, current: PackedVector2Array):
		var snap := motion.snapshot()
		precise[0] = precise[0] and snap.active and not snap.trail and snap.attack_item.is_empty() \
			and side == snap.attack_side and current == rig.kick_segment(side) \
			and (samples.is_empty() or previous == samples.back())
		samples.append(current)
	motion.strike_sampled.connect(record)

	for direction: int in [-1, 1]:
		for weapon: StringName in [&"falchion", &"greatsword"]:
			rig.equip_hand(&"near", weapon)
			# Frame 56 of a run has the camera-near foot in front. Guard and walk lead with far here.
			for start: float in [0.0, .29, 56.0 * STEP, .56, .67]:
				rig.position = Vector2.ZERO
				motion.reset(direction)
				if start > 0.0:
					motion.advance(start, direction, start >= .46)
				var initial := rig.kick_entry()
				var lead := &"near" if initial.near.heel.x + initial.near.toe.x \
					> initial.far.heel.x + initial.far.toe.x else &"far"
				var rear := &"near" if lead == &"far" else &"far"
				var origin := rig.position.x
				samples.clear()
				precise[0] = true
				var entry := rig.kick_segment(lead)
				var accepted := motion.request_attack(&"kick", &"", -direction)
				var continuous := rig.kick_segment(lead) == entry
				var anchored := true
				var rear_contact := Vector2.INF
				var near_socket_error := 0.0
				for frame in 94:
					motion.advance(STEP, -direction if frame < 85 else 0.0, false)
					var snap := motion.snapshot()
					if snap.attack != &"kick":
						break
					continuous = continuous and snap.attack_side == lead and snap.facing == direction
					if snap.time > KICK.SUPPORT_PLANT + STEP and snap.time < KICK.FOOT_DOWN:
						var sole: Dictionary = rig.kick_entry()[rear]
						var point := rig.to_global(sole.heel)
						if not rear_contact.is_finite():
							rear_contact = point
						anchored = anchored and sole.planted and point.distance_to(rear_contact) < .05
					if weapon == &"greatsword":
						var hands: Dictionary = rig.diagnostics().hands
						for hand: StringName in [&"near", &"far"]:
							near_socket_error = maxf(near_socket_error,
								rig.to_global(hands[hand].grip).distance_to(rig.two_hand_socket(hand)))
				var reach := _kick_reach(samples, origin, direction)
				var context := "%s, facing %d, entry %.3fs (%s)" % [weapon, direction, start, lead]
				_check(accepted and continuous and (start != 0.0 or lead == &"far")
					and (start != 56.0 * STEP or lead == &"near"), "Locks the leading boot: " + context)
				_check(anchored and near_socket_error < .1, "Holds the rear heel and grips: " + context)
				_check(precise[0] and reach > 83.0 and is_equal_approx((rig.position.x - origin) * direction, 31.0),
					"Sweeps the real sole after collision-aware travel: %s, %.2f units" % [context, reach])
		var room := Rect2(-400, -100, 434, 200) if direction > 0 else Rect2(-34, -100, 434, 200)
		var area := GuardWalkableArea.new(room)
		rig.position = Vector2.ZERO
		motion.reset(direction)
		samples.clear()
		motion.request_attack(&"kick")
		motion.advance_2d(.84, Vector2.ZERO, false, area)
		var edge_reach := _kick_reach(samples, 0.0, direction)
		_check(area.contains(rig.position) and is_equal_approx(rig.position.x * direction, 19.0)
			and edge_reach > 20.0 and edge_reach <= 34.05 and motion.snapshot().state == &"idle",
			"Root and boot stop at the wall facing %d (contact %.2f)" % [direction, edge_reach])

	samples.clear()
	var start := rig.position.x
	motion.request_attack(&"kick")
	motion.advance(.25, 0.0, false)
	var interrupted_at := rig.position.x
	_check(motion.receive_hit(DAMAGE.preset(&"hit_reaction"), Vector2.LEFT), "Damage interrupts the chamber")
	motion.advance(.72, 0.0, false)
	_check(samples.is_empty() and motion.snapshot().attack.is_empty()
		and is_equal_approx(rig.position.x, interrupted_at) and not is_equal_approx(start, interrupted_at),
		"An interrupted kick loses its remaining drive and never emits a strike")
	motion.strike_sampled.disconnect(record)
	rig.free()


func _kick_reach(samples: Array[PackedVector2Array], origin: float, direction: int) -> float:
	var reach := -INF
	for pair: PackedVector2Array in samples:
		for point: Vector2 in pair:
			reach = maxf(reach, (point.x - origin) * direction)
	return reach


func _check_stumble() -> void:
	var rig := GUARD.instantiate() as EmberGuard
	root.add_child(rig)
	var motion := MOTION.new(rig)
	var ai := SkeletonSwordsman.new()
	for facing: int in [1, -1]:
		for weapon: StringName in [&"falchion", &"greatsword"]:
			rig.equip_hand(&"near", weapon)
			rig.equip_leg_set(&"plate" if weapon == &"greatsword" else &"leather")
			for wall_gap: float in [INF, 13.0, 0.0]:
				rig.position = Vector2(220, 130)
				motion.reset(-facing if wall_gap == 0.0 else facing)
				var attack := &"heavy" if weapon == &"greatsword" else &"horizontal"
				var attacking := motion.request_attack(attack)
				motion.advance(0.49 if attack == &"heavy" else 0.18, 0.0, false)
				var start := rig.position
				var solids: Array[Rect2] = []
				if is_finite(wall_gap):
					var wall_edge := start.x - (wall_gap + 15.0) * facing
					var wall_left := wall_edge - 20.0 if facing > 0 else wall_edge
					solids.append(Rect2(wall_left, 50, 20, 150))
				var area := GuardWalkableArea.new(Rect2(0, 0, 500, 280), solids)
				var effect := COMBAT.attack_effect(rig, &"far", &"kick", &"hit_reaction")
				var hit := COMBAT.apply_hit(motion, 46, effect.kind, Vector2(-facing, 0), effect.scale, effect.pause)
				var locked: bool = attacking and hit.get(&"amount") == 5 and motion.snapshot().attack.is_empty()
				var grounded := true
				var clear := true
				var steps := 0
				var drift := 0.0
				var grip_error := 0.0
				var speed := absf(motion.snapshot().knockback_velocity)
				var slows := speed > 300.0
				var last := rig.kick_entry()
				var last_position := rig.position
				for frame in 110:
					var state := motion.snapshot()
					if state.state != &"stumbling_back":
						break
					var order := ai.intent(STEP, Vector2(facing * 60, 0), state, 0.0, true)
					locked = locked and order.state == &"damage_reaction" and order.attack.is_empty() \
						and not motion.request_attack() and state.facing == facing
					motion.advance_2d(STEP, Vector2.ZERO, false, area)
					state = motion.snapshot()
					grounded = grounded and is_zero_approx(state.visual_height)
					var next_speed := absf(state.knockback_velocity)
					slows = slows and next_speed <= speed + 0.001
					speed = next_speed
					clear = clear and area.contains(rig.position) and absf(rig.position.x - last_position.x) < 2.8
					if weapon == &"greatsword":
						grip_error = maxf(grip_error, _grip_error(rig))
					var feet := rig.kick_entry()
					for side: StringName in [&"near", &"far"]:
						steps += int(feet[side].planted and not last[side].planted)
						if feet[side].planted and last[side].planted:
							var shift: Vector2 = (feet[side].heel - last[side].heel) * Vector2(facing, 1.0) \
								+ rig.position - last_position
							drift = maxf(drift, shift.length())
					last = feet
					last_position = rig.position
				var distance := (start.x - rig.position.x) * facing
				var recovery: bool = motion.snapshot().state == &"idle" and motion.request_attack()
				var placed := absf(distance - wall_gap) < 0.02 if is_finite(wall_gap) \
					else distance > 72.0 and distance < 80.0 and steps == 3
				_check(locked and recovery and grounded and slows and clear and drift < 0.15 \
					and grip_error < 0.1 and placed and (wall_gap != 0.0 or steps == 0),
					"Kick interrupts %s facing %d, wall gap %.1f, travels %.2f, steps %d, boot drift %.3f, grip error %.3f" %
					[weapon, facing, wall_gap, distance, steps, drift, grip_error])
	rig.free()


func _check_input() -> void:
	var yard := YARD.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	await process_frame
	yard.set_training_target(&"opponent")
	yard.guard.equip_hand(&"near", &"")
	yard.guard.equip_hand(&"far", &"")
	yard.opponent.position = yard.guard.position + Vector2(48, 0)
	Input.action_press(&"yard_down")
	_mouse(MOUSE_BUTTON_LEFT)
	Input.action_release(&"yard_down")
	_check(not yard.motion.snapshot().attacking, "Down + primary is not a dedicated kick binding")
	yard.request_attack(&"kick")
	var extended := false
	for frame in 63:
		yard.tick(STEP, Vector2.ZERO, false)
		if yard.motion.snapshot().active and yard.guard.diagnostics().knees[yard.motion.snapshot().attack_side] < 35.0:
			extended = true
	_check(extended, "The boot extends from the chamber before it retracts")
	_check(yard.snapshot().opponent_health == 95, "Boot contact does five damage exactly once")
	_check(yard.snapshot().opponent_state == &"stumbling_back", "Swept boot contact triggers stumbling in the Yard")
	for facing: int in [1, -1]:
		yard.reset_training()
		yard.guard.equip_hand(&"near", &"greatsword")
		yard.motion.reset(facing)
		yard.opponent.position = yard.guard.position + Vector2(107.0 * facing, 0)
		yard.request_attack(&"kick")
		yard.tick(.91, Vector2.ZERO, false)
		_check(yard.snapshot().opponent_health == 95,
			"Greatsword-equipped kick hits once at the extended distance, facing %d" % facing)
	for facing: int in [1, -1]:
		yard.reset_training()
		yard.motion.reset(facing)
		yard.opponent.position = yard.guard.position + Vector2(101.0 * facing, 0)
		_mouse(MOUSE_BUTTON_RIGHT)
		_check(yard.motion.snapshot().attack == &"heavy", "Right click starts a single Greatsword heavy strike")
		yard.tick(.53, Vector2.ZERO, false)
		_check(yard.snapshot().opponent_health == 100, "The rear windup does no damage")
		for frame in 90:
			yard.tick(STEP, Vector2.ZERO, false)
		_check(yard.snapshot().opponent_health == 52 and yard.motion.snapshot().attack.is_empty(),
			"The active heavy arc cuts the sparring guard once and ends without a chain (facing %d, health %d)" %
			[facing, yard.snapshot().opponent_health])
	for weapon: StringName in GRIP_PIXELS:
		for facing: int in [1, -1]:
			yard.reset_training()
			yard.set_loadout(weapon)
			yard.motion.reset(facing)
			_mouse(MOUSE_BUTTON_MIDDLE)
			_check(yard.motion.snapshot().attack.is_empty(), "%s ignores thrust input" % weapon)
			for button: MouseButton in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
				yard.reset_training()
				yard.motion.reset(facing)
				_mouse(button)
				_check(yard.motion.snapshot().attack == &"heavy", "%s mouse button %d starts the shared heavy attack"
					% [weapon, button])
	yard.reset_training()
	yard.guard.equip_hand(&"near", &"")
	yard.motion.aim_at(yard.guard.global_position + Vector2(200, -95))
	Input.action_press(&"yard_left")
	var jump := InputEventAction.new()
	jump.action = &"yard_jump"
	jump.pressed = true
	root.push_input(jump)
	Input.action_release(&"yard_left")
	var origin: Vector2 = yard.guard.position
	yard.tick(0.38, Vector2.LEFT, true)
	_check(yard.motion.snapshot().jump_phase == &"apex" and yard.motion.facing() == 1
		and yard.guard.position.x < origin.x - 45, "Backward Space follows a full jump while facing the aim")
	yard.reset_training()
	yard.set_training_speed(1.0)
	yard.set_debug_panel_visible(true, true)
	_mouse(MOUSE_BUTTON_LEFT)
	_check(yard.motion.snapshot().state == &"idle", "Mouse input in menu navigation cannot score a strike")
	yard.set_debug_panel_visible(false)
	yard.guard.position = Vector2(510, 523)
	yard.tick(STEP, Vector2.ZERO, false)
	var workshop = yard.equipment_stand
	yard._unlock_advanced_gear()
	var opened: bool = workshop.try_open() and workshop.select_item(&"near", &"greatsword")
	_mouse(MOUSE_BUTTON_RIGHT)
	var occupied := workshop.get_node(^"%OffHand") as OptionButton
	var preview := workshop.get_node(^"%PreviewFigure/Viewport/EmberGuard") as EmberGuard
	var picker := workshop.get_node(^"%PreviewMode") as OptionButton
	var labels: Array[String] = []
	for index in picker.item_count:
		labels.append(picker.get_item_text(index))
	_check(opened and labels.count("Heavy Attack") == 1 and "Off-hand Attack" not in labels
		and not workshop.set_preview_mode(&"thrust") and workshop.set_preview_mode(&"off_attack")
		and workshop.set_preview_mode(&"air_attack"),
		"Greatsword previews its heavy strike on the ground and in the air")
	workshop.select_item(&"near", &"")
	_check(not workshop.set_preview_mode(&"thrust") and workshop.preview_mode() == &"relaxed_idle",
		"The Workshop removes unavailable attacks and resets their previews")
	for weapon: StringName in [&"battle_axe"]:
		_check(workshop.select_item(&"near", weapon) and preview.two_handed_item() == weapon
			and not workshop.set_preview_mode(&"thrust") and workshop.set_preview_mode(&"air_attack"),
			"%s Workshop preview uses the shared heavy strike in the air" % weapon)
	workshop.select_item(&"near", &"greatsword")
	_check(opened and occupied.disabled and preview.two_handed_item() == &"greatsword"
		and yard.motion.snapshot().state == &"idle", "Workshop reserves the support slot and previews without attacking")
	_check("Front Kick" not in labels and not workshop.set_preview_mode(&"kick")
		and workshop.set_preview_mode(&"craft"), "The Workshop offers crafting and omits the disabled kick")
	yard.queue_free()


func _check_rooms(weapon: StringName, distance: float) -> void:
	# Hit a live sparring guard and then the first active swordsman through the shared sweep system.
	var yard := YARD.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	await process_frame
	yard.set_training_target(&"opponent")
	_check(yard.set_loadout(weapon), "%s has a Training Tools loadout" % weapon)
	yard.opponent.position = yard.guard.position + Vector2(distance, 0)
	yard.request_attack(&"heavy", &"near", 1.0)
	yard.tick(.94, Vector2.ZERO, false)
	_check(yard.snapshot().opponent_health < 100, "%s contacts the Yard guard" % weapon)
	yard.reset_training()
	yard.guard.position = Vector2(1109, 548)
	if not yard.request_passage():
		_check(false, "Reach the Crypt with %s equipped" % weapon)
		yard.free()
		return
	yard._encounter.critical_chance = 0.0
	var target := yard.get_node(^"Demon1") as EmberGuard
	# Start the slow windup outside the demon's opener and let it move into the arc.
	yard.guard.position = target.position - Vector2(113.0, 0)
	yard.request_attack(&"heavy", &"near", 1.0)
	for frame in 105:
		yard.tick(STEP, Vector2.ZERO, false)
	var victim: Dictionary = yard.snapshot().encounter[0]
	_check(victim.health < victim.health_max, "%s scores against a live Crypt demon" % weapon)
	if weapon == &"greatsword":
		_check(victim.health > 0, "A fiend survives a noncritical heavy greatsword hit")
	yard.free()


func _mouse(button: MouseButton) -> void:
	var event := InputEventMouseButton.new()
	event.position = Vector2(600, 400)
	event.button_index = button
	event.pressed = true
	root.push_input(event)
	event = event.duplicate() as InputEventMouseButton
	event.pressed = false
	root.push_input(event)


func _check_crypt_kick() -> void:
	var yard := YARD.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	await process_frame
	yard.guard.position = Vector2(1109, 548)
	if not yard.request_passage():
		_check(false, "Enter the Crypt to kick a live demon")
		yard.free()
		return
	yard._encounter.critical_chance = 0.0
	var target := yard.get_node(^"Demon1") as EmberGuard
	yard.guard.position = target.position - Vector2(92, 0)
	yard.motion.front_kick_enabled = true
	yard.request_attack(&"kick")
	var start := target.position
	var reacted := false
	var stunned := true
	for frame in 91:
		yard.tick(STEP, Vector2.ZERO, false)
		var enemy: Dictionary = yard.snapshot().encounter[0]
		if enemy.state == &"stumbling_back":
			reacted = true
			stunned = stunned and enemy.health == enemy.health_max - 5 and enemy.attack.is_empty() and enemy.facing == -1
	_check(reacted and stunned and target.position.x > start.x + 20.0,
		"Contact with a live Crypt demon interrupts it and holds it back for five damage")
	yard.free()


func _check(ok: bool, message: String) -> void:
	if ok:
		print("PASS ", message)
	else:
		_failures += 1
		push_error(message)
