extends SceneTree

const RIG := preload("res://actors/ember_guard/EmberGuard.tscn")
const POSES := preload("res://actors/ember_guard/guard_attack_poses.gd")
const MOTION := preload("res://actors/ember_guard/guard_motion.gd")
const DAMAGE := preload("res://actors/ember_guard/guard_damage_profile.gd")
const SIDES: Array[StringName] = [&"near", &"far"]
const WEAPONS: Array[StringName] = [&"falchion", &"dagger"]
const RESERVE: Array[StringName] = [&"", &"falchion", &"dagger"]
const ATTACKS: Array[StringName] = [&"horizontal", &"reverse", &"overhead", &"thrust"]
const HEAD_LAYERS: Array[StringName] = [&"helmet_rear", &"head", &"beard", &"moustache", &"hair_front", &"helmet"]
const STEP := 1.0 / 120.0
const PHASE_SAMPLES := 120

var _errors: Array = []
var _frames := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var rig: EmberGuard = RIG.instantiate()
	root.add_child(rig)
	rig.equip_hairstyle(&"long_hair")
	rig.equip_beard(&"full")
	rig.equip_moustache(&"handlebar")
	_check_standard_attacks(rig)
	_check_headgear(rig)
	for facing: int in [-1, 1]:
		_check_staged_motion(rig, facing, false)
		_check_staged_motion(rig, facing, true)
		_check_relaxed_depth(rig, facing)
		_check_air_strikes(rig, facing)
	for body: StringName in [&"ember_guard", &"smith"]:
		rig.set_body_type(body)
		rig.equip_armor(&"forge")
		for facing: int in [-1, 1]:
			_check_offhand_recovery(rig, facing)
	print("Attack render depth: %d native frames, %d failures" % [_frames, _errors.size()])
	for error: Array in _errors.slice(0, 20):
		push_error(str(error))
	rig.free()
	quit(0 if _errors.is_empty() else 1)


func _check_standard_attacks(rig: EmberGuard) -> void:
	for facing: int in [-1, 1]:
		rig.set_facing(facing)
		for side: StringName in SIDES:
			var spare := &"far" if side == &"near" else &"near"
			for weapon: StringName in WEAPONS:
				rig.equip_hand(side, weapon)
				for reserve: StringName in RESERVE:
					rig.equip_hand(spare, reserve)
					for attack: StringName in ATTACKS:
						_check_attack(rig, [facing, side, weapon, reserve], side, attack)


func _check_headgear(rig: EmberGuard) -> void:
	var helmets := rig.helmet_ids()
	rig.equip_hand(&"near", &"falchion")
	rig.equip_hand(&"far", &"dagger")
	for helmet: StringName in helmets:
		if not rig.equip_helmet(helmet):
			_errors.append(["Cannot equip helmet", helmet])
			continue
		var equipped_armor: StringName = rig.helmet_info(helmet).armor_id
		if not rig.equip_armor(equipped_armor):
			_errors.append(["Cannot equip armor", equipped_armor])
		for facing: int in [-1, 1]:
			rig.set_facing(facing)
			for side: StringName in SIDES:
				for attack: StringName in ATTACKS:
					_check_attack(rig, [helmet, equipped_armor, facing, side], side, attack)
	rig.equip_helmet(&"")
	rig.equip_armor(&"ember_guard")


func _check_attack(rig: EmberGuard, context: Array, side: StringName, attack: StringName) -> void:
	var family := rig.held_profile(side)
	var speed := rig.held_tempo(side)
	var timing := POSES.profile(attack, side, family, speed)
	var base := rig.motion_base_pose()
	var previous: int = 1
	var switches := 0
	for index: int in PHASE_SAMPLES + 1:
		var phase := float(index) / PHASE_SAMPLES
		var time: float = timing.duration * phase
		rig.apply_motion_pose(POSES.sample(attack, side, time, base, family, speed))
		var stage := _arm_depth(rig, side)
		_frames += 1
		if stage == 0 or not _grips_remain_ordered(rig):
			_errors.append([context, attack, phase, "Cuff or grip crossed the head separately"])
			return
		if side == &"near" and (stage != 1 or not _far_behind(rig, &"torso")):
			_errors.append([context, attack, phase, "Main strike or far reserve left its layer"])
			return
		if stage != previous:
			switches += 1
			previous = stage
		var active: Vector2 = timing.active
		if time >= lerpf(active.x, active.y, 0.25) and time < active.y and stage != 1:
			_errors.append([context, attack, phase, "Striking arm remained behind the helmet during contact"])
			return
		if side == &"far" and time > active.y and not _far_behind(rig, &"torso"):
			_errors.append([context, attack, phase, "Offhand crossed the torso after contact"])
			return
	var expected := 0
	if side == &"far":
		expected = 3 if attack in [&"horizontal", &"overhead"] else 1
	if switches != expected:
		_errors.append([context, attack, switches, "Unexpected depth changes or failure to restore guard"])


func _check_staged_motion(rig: EmberGuard, facing: int, interrupted: bool) -> void:
	rig.set_facing(facing)
	rig.equip_hand(&"near", &"falchion")
	rig.equip_hand(&"far", &"dagger")
	var motion := MOTION.new(rig, &"relaxed")
	var first := &"overhead" if interrupted else &"horizontal"
	if not motion.request_attack(first, &"near"):
		_errors.append([facing, first, "Attack could not start"])
		return
	var observed: Array[StringName] = []
	var observed_sides: Array[StringName] = []
	var reacted := false
	for tick in (420 if interrupted else 240):
		var sample := motion.snapshot()
		if not _grips_remain_ordered(rig) or _arm_depth(rig, &"near") == 0 or _arm_depth(rig, &"far") == 0:
			_errors.append([facing, first, sample.state, tick, "Depth split in live playback"])
			return
		if sample.state == &"attack":
			var attack: StringName = sample.attack
			var side: StringName = sample.attack_side
			if side == &"near" and (_arm_depth(rig, &"near") != 1 or not _far_behind(rig, &"torso")):
				_errors.append([facing, first, tick, "Main/Off handoff inherited the other hand's depth"])
				return
			if attack not in observed:
				observed.append(attack)
				observed_sides.append(side)
				if not interrupted and observed.size() < 3:
					motion.request_attack()
			if interrupted and tick >= 17:
				reacted = motion.receive_hit(DAMAGE.preset(&"knockdown"), facing * Vector2.RIGHT)
		elif sample.state == &"idle":
			motion.advance(STEP * 12.0, 0.0, false)
			break
		_frames += 1
		motion.advance(STEP, 0.0, false)
	var final := motion.snapshot()
	if final.state != &"idle" or _arm_depth(rig, &"near") != 1 or not _far_behind(rig, &"torso"):
		_errors.append([facing, first, "Default guard did not return after playback", final.state])
	if interrupted and not reacted:
		_errors.append([facing, first, "Knockdown did not interrupt windup"])
	elif not interrupted and (observed != [&"horizontal", &"reverse", &"overhead"]
			or observed_sides != [&"near", &"far", &"near"]):
		_errors.append([facing, first, "Expected the live alternating combo", observed, observed_sides])


func _check_offhand_recovery(rig: EmberGuard, facing: int) -> void:
	rig.set_facing(facing)
	rig.equip_hand(&"far", &"falchion")
	for mode: StringName in [&"idle", &"walk", &"run", &"interrupted"]:
		var moving := mode in [&"walk", &"run"]
		var axis := float(facing) if moving else 0.0
		var running := mode == &"run"
		rig.equip_hand(&"near", &"dagger" if moving else &"")
		var motion := MOTION.new(rig, &"relaxed")
		motion.configure_player(1.35, 0.18, 0.60, 640)
		motion.auto_relax_after = 1.0
		motion.advance(0.3, axis, running)
		if not motion.request_attack(&"horizontal", &"far", facing):
			_errors.append([mode, facing, "Offhand strike could not start"])
			return
		var interrupted := false
		var contact := false
		var guarded := false
		var relaxed := false
		for tick in 276:
			motion.advance(STEP, axis, running)
			var sample := motion.snapshot()
			if sample.attacking and sample.time <= sample.profile.active.y:
				if sample.active:
					contact = contact or _arm_depth(rig, &"far") == 1
					if mode == &"interrupted" and contact:
						interrupted = motion.receive_hit(DAMAGE.preset(&"hit_reaction"), facing * Vector2.RIGHT)
				continue
			_frames += 1
			if not _far_behind(rig, &"torso") or not _grips_remain_ordered(rig):
				_errors.append([rig.body_type(), mode, facing, tick, sample.state, "Offhand popped in front during recovery"])
				return
			if not sample.attacking and not sample.stance_transitioning:
				guarded = guarded or sample.stance == &"combat"
				relaxed = relaxed or sample.stance == &"relaxed"
		if not contact or not guarded or not relaxed or interrupted != (mode == &"interrupted"):
			_errors.append([rig.body_type(), mode, facing, "Incomplete recovery", contact, guarded, relaxed, interrupted])


func _check_relaxed_depth(rig: EmberGuard, facing: int) -> void:
	rig.set_facing(facing)
	rig.equip_hand(&"near", &"falchion")
	for weapon: StringName in RESERVE:
		rig.equip_hand(&"far", weapon)
		var motion := MOTION.new(rig, &"relaxed")
		for running: bool in [false, true]:
			for tick in 60:
				if not _far_behind(rig, &"far_thigh") or not _grips_remain_ordered(rig):
					_errors.append([facing, weapon, running, tick, "Relaxed far assembly crossed the thigh"])
					return
				_frames += 1
				motion.advance_in_place(STEP, running)
		if not motion.request_jump(Vector2(facing, 0.0), true):
			_errors.append([facing, weapon, "Relaxed jump could not start"])
			return
		for tick in 150:
			if not _far_behind(rig, &"far_thigh") or not _grips_remain_ordered(rig):
				_errors.append([facing, weapon, tick, "Relaxed far assembly crossed the thigh during jump"])
				return
			_frames += 1
			motion.advance(STEP, float(facing), true)
			if not motion.is_jumping():
				break


func _check_air_strikes(rig: EmberGuard, facing: int) -> void:
	rig.set_facing(facing)
	rig.equip_helmet(&"plate_helmet")
	rig.equip_armor(&"plate")
	for side: StringName in SIDES:
		var spare := &"near" if side == &"far" else &"far"
		for weapon: StringName in WEAPONS:
			rig.equip_hand(side, weapon)
			rig.equip_hand(spare, &"dagger" if weapon == &"falchion" else &"falchion")
			_check_air_strike(rig, facing, side, weapon)
	rig.equip_helmet(&"")
	rig.equip_armor(&"ember_guard")


func _check_air_strike(rig: EmberGuard, facing: int, side: StringName, weapon: StringName) -> void:
	var motion := MOTION.new(rig, &"relaxed")
	motion.request_jump(Vector2(facing, 0.0), true)
	var started := false
	var landed := false
	var front := false
	for tick in 140:
		var sample := motion.snapshot()
		if not started and sample.jump_phase == &"fall":
			started = motion.request_attack(&"overhead", side)
			sample = motion.snapshot()
		if sample.attacking:
			var arm_depth := _arm_depth(rig, side)
			if arm_depth == 0 or not _grips_remain_ordered(rig) \
					or (side == &"near" and (arm_depth != 1 or not _far_behind(rig, &"torso"))):
				_errors.append([facing, side, weapon, tick, "Air strike separated cuff, grip or reserve layers"])
				return
			landed = landed or sample.locomotion_state == &"landing"
			front = front or (bool(sample.active) and arm_depth == 1)
		elif started and sample.state == &"idle":
			break
		_frames += 1
		motion.advance(STEP, float(facing), true)
	if not started or not landed or not front:
		_errors.append([facing, side, weapon, started, landed, front, "Air-to-landing strike depth not exercised"])


func _far_behind(rig: EmberGuard, id: StringName) -> bool:
	var reference := rig.get_part(id).get_index()
	var shoulder := rig.get_part(&"far_pauldron").get_index()
	var upper := rig.get_part(&"far_upper_arm").get_index()
	var group := _arm_group(rig, &"far")
	# Smith's shoulder cap sits over its sleeve. Both stay behind the cuff.
	return (shoulder < upper or rig.body_type() == &"smith") \
		and maxi(shoulder, upper) < group.front() and group.back() < reference


func _arm_depth(rig: EmberGuard, side: StringName) -> int:
	var min_head := rig.get_part(&"head").get_index()
	var max_head := min_head
	for id: StringName in HEAD_LAYERS:
		var paint := rig.get_part(id)
		if paint != null and paint.visible:
			min_head = mini(min_head, paint.get_index())
			max_head = maxi(max_head, paint.get_index())
	var group := _arm_group(rig, side)
	if group.front() > max_head:
		return 1
	if group.back() < min_head:
		return -1
	return 0


func _grips_remain_ordered(rig: EmberGuard) -> bool:
	for side: StringName in SIDES:
		if rig.held_item(side).is_empty():
			continue
		var group := _arm_group(rig, side)
		for index in range(1, group.size()):
			if group[index - 1] >= group[index]:
				return false
	return true


func _arm_group(rig: EmberGuard, side: StringName) -> Array[int]:
	var parts := ["forearm", "bracer", "hand", "thumb", "item", "fingers"] if side == &"near" 		else ["forearm", "bracer", "hand", "item", "fingers", "thumb"]
	var result: Array[int] = []
	for part: String in parts:
		result.append(rig.get_part(StringName("%s_%s" % [side, part])).get_index())
	return result
