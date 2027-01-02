extends RefCounted
## One reload clock for planted and moving poses, with a separate reach, seat and rack per magazine.

const GUNS := preload("res://actors/ember_guard/guard_firearms.gd")
const LOWER := 0.31
const WORK := 0.46
const RISE := 0.30

var sides: Array[StringName] = []
var duration: float
var mobile := false


func _init(targets: Array[StringName]) -> void:
	sides = targets
	duration = LOWER + WORK * sides.size() + RISE


func side_at(time: float) -> StringName:
	return sides[clampi(floori((time - LOWER) / WORK), 0, sides.size() - 1)]


func sample(base: Dictionary, time: float) -> Dictionary:
	var pose := base.duplicate()
	var down := smoothstep(0.04, LOWER, time) * (1.0 - smoothstep(duration - RISE, duration, time))
	var tuck := smoothstep(0.02, LOWER - 0.04, time) * (1.0 - smoothstep(duration - RISE, duration - 0.04, time))
	var work := clampf((time - LOWER) / WORK - sides.find(side_at(time)), 0.0, 1.0)
	var draw := smoothstep(0.00, 0.30, work) * (1.0 - smoothstep(0.32, 0.52, work))
	var seat := smoothstep(0.33, 0.50, work) * (1.0 - smoothstep(0.54, 0.69, work))
	var rack := smoothstep(0.58, 0.78, work) * (1.0 - smoothstep(0.82, 1.00, work))

	# Stay upright after starting to move, even if the player briefly
	# stops. The moving pose gets its pelvis and feet from locomotion.
	var effort := down
	if not mobile:
		var forward := smoothstep(0.0, 0.14, time) * (1.0 - smoothstep(duration - 0.13, duration, time))
		var knee := smoothstep(0.14, LOWER, time) * (1.0 - smoothstep(duration - RISE, duration - 0.13, time))
		effort = knee
		# Plant the front boot before the back knee drops, then push up in reverse.
		pose.fit_standing_knees = false
		pose.far_sole = (base.far_sole as Vector2).lerp(Vector2(38, -2.2), forward) - Vector2(0, 5.5 * sin(PI * forward))
		pose.far_planted = forward == 0.0 or forward == 1.0
		pose.near_sole = (base.near_sole as Vector2).lerp(Vector2(-41, 0), knee) - Vector2(0, 1.25 * sin(PI * knee))
		pose.near_planted = knee == 0.0
		pose.near_foot_deg = 100.0 * knee
		pose.support = &"far" if knee > 0.0 else &"near"
		pose.pelvis = (base.pelvis as Vector2).lerp(Vector2(0, -33.4), down)
		pose.pelvis_deg = lerpf(base.pelvis_deg, 3.0, down)
	pose.torso_deg = lerpf(base.torso_deg, 13.0, down) + 4.0 * draw - 3.0 * seat
	pose.head_deg = lerpf(base.head_deg, 28.0, down) - 4.0 * rack
	pose.neck_deg = lerpf(base.neck_deg, 9.0, down)
	pose.expression = &"effort" if effort > 0.5 else &"neutral"

	if GUNS.is_long_gun(base.near_item):
		# Reload contacts are painted marks in the shared gun sprite frame.
		var gun: Dictionary = GUNS.ITEMS[base.near_item]
		var support: Vector2 = gun.grip_px.far
		pose.two_hand_hilt = (base.two_hand_hilt as Vector2).lerp(Vector2(13, -12), tuck) + Vector2(-4 * rack, 2 * draw - 3 * seat)
		pose.two_hand_deg = lerpf(base.two_hand_deg, -20.0, tuck) + 6 * draw - 8 * seat + 7 * rack
		var reach := smoothstep(0.16, LOWER, time) * (1.0 - smoothstep(duration - RISE, duration - 0.10, time))
		var grip := Vector2(1120, 437) + Vector2(16, 212) * draw - Vector2(116, 58) * seat
		var chamber := Vector2(847, 182)
		if base.near_item == GUNS.SHOTGUN:
			grip = GUNS.SHOTGUN_LOAD_GATE + Vector2(-110, 200) * draw
			chamber = GUNS.SHOTGUN_PUMP_REAR
		elif base.near_item == GUNS.CROSSBOW:
			# Draw the string back to the nut, then settle the quarrel along the rail.
			pose.two_hand_deg += 14.0 * tuck
			grip = gun.pivot_px + Vector2(29 - 24 * draw, -7) / gun.units_per_px
			chamber = gun.pivot_px + Vector2(14, -10) / gun.units_per_px
		elif base.near_item == GUNS.MUSKET:
			# Tip up the barrel, bring a single round to the breech and
			# cock the lock. Use the musket's own painting scale.
			pose.two_hand_deg -= 4.0 * tuck
			grip = gun.pivot_px + Vector2(24 - 6 * draw, -2 + 17 * draw - 2 * seat) / gun.units_per_px
			chamber = gun.pivot_px + Vector2(13, -8) / gun.units_per_px
		pose[&"long_gun_support_px"] = support.lerp(grip.lerp(chamber, rack), reach)
		return pose

	for hand: StringName in [&"near", &"far"]:
		if GUNS.ITEMS.has(base[hand + "_item"]):
			pose[hand + "_wrist_alignment"] = 1.0 - tuck
	var armed := side_at(time)
	var spare := &"far" if armed == &"near" else &"near"
	var other: StringName = base[spare + "_item"]
	var angle := -23.0 + 9.0 * draw - 10.0 * seat + 12.0 * rack
	var offset := Vector2(-4 * rack, -3 * seat)
	if other.is_empty():
		var gun: Vector2 = pose.pelvis + Vector2(29 if armed == &"near" else 32, -22) + offset
		var helper := gun + Vector2(-3, 12).rotated(deg_to_rad(angle))
		helper = helper.lerp(pose.pelvis + Vector2(9, 1), draw).lerp(gun + Vector2(3, -5), rack)
		pose[armed + "_grip"] = (base[armed + "_grip"] as Vector2).lerp(gun, tuck)
		pose[armed + "_weapon_deg"] = lerpf(base[armed + "_weapon_deg"], angle + float(base[armed + "_grip_axis_deg"]), tuck)
		pose[spare + "_grip"] = (base[spare + "_grip"] as Vector2).lerp(helper, tuck)
		pose[spare + "_hand_deg"] = lerpf(base[spare + "_hand_deg"], 19.0 - 23.0 * rack, tuck)
		pose[spare + "_wrist_alignment"] = 1.0 - tuck
		if tuck > 0.3:
			pose[spare + "_empty_style"] = &"support"
		return pose

	# With both hands occupied bring one gun at a time to the belt. Blend
	# the handoff so the second weapon glides into place without swapping poses.
	var handoff := smoothstep(LOWER + WORK - 0.09, LOWER + WORK + 0.09, time)
	for hand: StringName in [&"near", &"far"]:
		var near := hand == &"near"
		var active := float(armed == hand)
		if sides.size() == 2:
			active = 1.0 - handoff if near else handoff
		var hold := Vector2(-18, -6) if near else Vector2(46, -9)
		var low := 10.0 if near else -64.0
		if GUNS.ITEMS.has(base[hand + "_item"]):
			low = -65.0
			if near:
				hold = Vector2(0, -10)
		var ready := Vector2(23 if near else 32, -21) + offset
		ready = ready.lerp(Vector2(14, -8), draw)
		var target: Vector2 = pose.pelvis + hold.lerp(ready, active)
		pose[hand + "_grip"] = (base[hand + "_grip"] as Vector2).lerp(target, tuck)
		var bore := lerpf(low, angle + float(base[hand + "_grip_axis_deg"]), active)
		pose[hand + "_weapon_deg"] = lerpf(base[hand + "_weapon_deg"], bore, tuck)
	return pose
