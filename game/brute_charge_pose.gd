extends RefCounted
## Charge in right-facing rig units. The feet run on the distance resolved by
## floor collisions. Only loading the hips and braking are driven by time.

const PROJECTION := GuardWalkableArea.GROUND_PROJECTION
const STEP := 74.0
const PLANT := 46.0
const ENTRY := 56.0
const STRIDE := 2.0 * STEP
const GUARD := EmberGuard.TWO_HANDED.GUARD


static func apply(pose: Dictionary, offset: Vector2, windup: float, brake: float) -> void:
	var progress := offset / PROJECTION
	var distance := progress.length()
	var direction := progress.normalized() * PROJECTION if distance > 0.0 else Vector2.RIGHT
	var load := smoothstep(0.0, 0.86, windup)
	var launch := smoothstep(0.70, 1.0, windup)
	var drive := smoothstep(0.0, 24.0, distance)
	var catch := sin(PI * smoothstep(0.0, 0.62, brake))
	var weight := load * (1.0 - smoothstep(0.19, 0.95, brake))
	var cycle := TAU * (distance - ENTRY) / STRIDE
	var plant := cos(2.0 * cycle - 1.7)
	var pump := sin(cycle)
	var hips := Vector2(-11.0 + 7.0 * launch, -44.0)
	hips = hips.lerp(Vector2(0.5 + pump, -49.0 + 3.5 * plant), drive)
	# Shorten the rise on an oblique pass to reach the lower foot.
	hips.y += (1.0 - plant) * 7.75 * absf(direction.y)
	hips += Vector2(4.0, 4.0) * catch
	# The head stays trained on the target as the shoulders absorb each step.
	pose.name = "Charge"
	pose.pelvis = pose.pelvis.lerp(hips, weight)
	pose.pelvis_deg = lerpf(pose.pelvis_deg, -3.0 + 3.0 * pump, weight)
	pose.torso_deg = lerpf(pose.torso_deg, 14.0 + 22.0 * launch + 3.0 * plant * drive + 4.0 * catch, weight)
	pose.neck_deg = lerpf(pose.neck_deg, 11.0 + 2.5 * pump * drive, weight)
	pose.head_deg = lerpf(pose.head_deg, 17.0 - 10.0 * launch - 1.5 * plant * drive, weight)
	var hilt := Vector2(29.0 + 8.0 * launch, -12.0)
	hilt += Vector2(9.0 + 3.0 * pump, -2.5 * plant) * drive + Vector2(6.0, -2.0) * catch
	pose.two_hand_hilt = pose.two_hand_hilt.lerp(hilt, weight)
	pose.two_hand_deg = lerpf(pose.two_hand_deg, 9.0 - 12.0 * launch + 3.0 * pump * drive, weight)
	if windup < 1.0:
		pose.near_foot_deg = lerpf(pose.near_foot_deg, 0.0, load)
		pose.far_foot_deg = lerpf(pose.far_foot_deg, 0.0, load)
		return
	var near := _foot(true, distance, direction)
	var far := _foot(false, distance, direction)
	if brake > 0.0:
		# Set the airborne boot down first, then take a short balancing step
		# with the planted one. Never drag both boots back to guard together.
		var near_first: bool = not near.planted and (far.planted or near.sole.y >= far.sole.y)
		_settle(near, GUARD.near_sole, GUARD.near_foot_deg, brake, near_first)
		_settle(far, GUARD.far_sole, GUARD.far_foot_deg, brake, not near_first)
	pose.near_sole = near.sole
	pose.far_sole = far.sole
	pose.near_floor_y = near.floor_y
	pose.far_floor_y = far.floor_y
	pose.near_foot_deg = near.pitch
	pose.far_foot_deg = far.pitch
	pose.near_planted = near.planted
	pose.far_planted = far.planted
	pose.support = "near" if near.planted else ("far" if far.planted else "air")


static func _foot(near: bool, distance: float, direction: Vector2) -> Dictionary:
	var stance: Vector2 = GUARD.near_sole if near else GUARD.far_sole
	var center := Vector2(-3.0 if near else 16.0, stance.y)
	var landing := center + direction * (PLANT * 0.5)
	var stride := fposmod(distance - ENTRY + (0.0 if near else STEP), STRIDE)
	var first := distance < (ENTRY if near else ENTRY + STEP)
	var start := stance if first else landing
	var support := (8.0 if near else 28.0) if first else PLANT
	var travel := distance if first else stride
	if travel <= support:
		var foot := start - travel * direction
		return {sole = foot, pitch = 0.0, planted = true, floor_y = foot.y}
	# Heel folds under the hips, the knee drives forward, then the boot
	# sweeps back at ground speed before the next contact.
	var swing := (ENTRY if near else ENTRY + STEP) if first else STRIDE
	var t := (travel - support) / (swing - support)
	var point := (start - support * direction).lerp(landing, smoothstep(0.0, 1.0, t))
	point -= direction * (swing - support) * t * (1.0 - t) * (1.0 - 2.0 * t)
	var fold := smoothstep(0.0, 0.16, t) * (1.0 - smoothstep(0.16, 0.49, t))
	var kick := smoothstep(0.53, 0.77, t) * (1.0 - smoothstep(0.78, 1.0, t))
	var lift := 9.0 * smoothstep(0.0, 0.17, t) * (1.0 - smoothstep(0.75, 1.0, t))
	lift += (4.0 if first and near else 10.5) * fold + 10.5 * kick
	lift *= 1.0 - 0.58 * absf(direction.y)
	lift += minf(0.0, point.y - stance.y) * smoothstep(0.0, 0.2, t) * (1.0 - smoothstep(0.78, 1.0, t))
	return {sole = point - Vector2(0, lift), pitch = 32.0 * fold - 14.0 * kick, planted = false, floor_y = point.y}


static func _settle(foot: Dictionary, target: Vector2, angle: float, brake: float, first: bool) -> void:
	var t := smoothstep(0.0, 0.50, brake) if first else smoothstep(0.5, 0.95, brake)
	var lift := minf(7.0, foot.sole.distance_to(target) * 0.3) if foot.planted else 0.0
	foot.sole = foot.sole.lerp(target, t) - Vector2(0, lift * sin(PI * t))
	foot.floor_y = lerpf(foot.floor_y, target.y, t)
	foot.pitch = lerpf(foot.pitch, angle, t)
	foot.planted = (foot.planted and t == 0.0) or t == 1.0
