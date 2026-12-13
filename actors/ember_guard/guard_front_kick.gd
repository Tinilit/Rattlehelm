extends RefCounted
## The support sole is anchored in the ground frame captured at input.

const STEP_START := .044
const SUPPORT_PLANT := .170
const CHAMBER := .257
const DRIVE := .334
const EXTENSION := .374
const RECOIL := .475
const FOOT_DOWN := .593
const DURATION := .740
const TIMING := {"duration": DURATION, "startup": .268, "active": Vector2(.268, EXTENSION),
	"combo": Vector2.ZERO, "trail": Vector2(-2, -1), "release": DURATION, "chain_at": DURATION}

# Ankle offsets as fractions of total leg length, measured from the fitted hip.
const TUCKED_ANKLE := Vector2(.37, .115)
const EXTENDED_ANKLE := Vector2(.936, -.255)

var side: StringName
var direction: int
var origin_x: float
var travel := 0.0
var wall := INF

var _rear: StringName
var _source: Dictionary
var _front_start: Dictionary
var _rear_start: Dictionary
var _plant := Vector2.INF


func _init(pose: Dictionary, legs: Dictionary, facing: int, start_x: float) -> void:
	_front_start = legs.far
	_rear_start = legs.near
	if legs.near.heel.x + legs.near.toe.x > legs.far.heel.x + legs.far.toe.x:
		_front_start = legs.near
		_rear_start = legs.far
	side = _front_start.side
	_rear = _rear_start.side
	direction = facing
	origin_x = start_x
	_source = pose.duplicate()
	_source.pelvis = legs.pelvis


static func drive_distance(time: float) -> float:
	return 13.0 * smoothstep(STEP_START, SUPPORT_PLANT, time) \
		+ 18.0 * smoothstep(CHAMBER - .027, DRIVE, time)


func sample(base: Dictionary, time: float) -> Dictionary:
	if time >= DURATION:
		return base
	var pose := base.duplicate()
	pose.fit_standing_knees = false
	pose.erase(&"target_near_knee_deg")
	pose.support = _rear

	var preparation := smoothstep(0.0, SUPPORT_PLANT, time)
	var chamber := smoothstep(SUPPORT_PLANT, CHAMBER, time)
	var thrust := smoothstep(CHAMBER, DRIVE, time) * (1.0 - smoothstep(EXTENSION, RECOIL, time))
	var lower := smoothstep(RECOIL, FOOT_DOWN, time)
	var settle := smoothstep(FOOT_DOWN, DURATION, time)
	var active_body := 1.0 - lower

	# Lower over the rear heel, then drive the hip while the chest counterbalances.
	var hips := Vector2(base.pelvis)
	var coil_x := clampf(_rear_start.point.x + 6.0, -19.0, -5.0)
	var transfer := smoothstep(0.0, STEP_START, time) * (1.0 - chamber)
	var braced := hips + Vector2(lerpf(-5.0, 12.0, thrust), 6.5 - 1.5 * thrust)
	var pelvis := (_source.pelvis as Vector2).lerp(braced, preparation)
	pelvis.x = lerpf(pelvis.x, coil_x - travel, .61 * transfer)
	pose.pelvis = pelvis.lerp(hips, lower)
	pose.pelvis_deg = lerpf(lerpf(_source.pelvis_deg, -6.0 - 4.0 * thrust, preparation), base.pelvis_deg, lower)
	pose.torso_deg = lerpf(lerpf(_source.torso_deg, -5.0 - 14.0 * thrust, preparation), base.torso_deg, lower)
	pose.neck_deg = lerpf(lerpf(_source.neck_deg, 2.0 + 7.0 * thrust, preparation), base.neck_deg, lower)
	pose.head_deg = lerpf(_source.head_deg, base.head_deg, preparation)
	pose.scarf_tail_deg = lerpf(_source.get(&"scarf_tail_deg", 0.0), -9.0 * thrust * active_body, preparation)
	if time >= CHAMBER and time < RECOIL:
		pose.expression = &"effort"

	var front_end: Vector2 = base[_key(side, "sole")]
	var rear_end: Vector2 = base[_key(_rear, "sole")]
	var rear_floor := float(_rear_start.floor_y)
	var front_floor := float(_front_start.floor_y)
	var step := smoothstep(STEP_START, SUPPORT_PLANT, time)
	# Step underneath the hip before driving from this fixed ground point.
	var step_room := clampf(travel / 13.0, 0.0, 1.0)
	var rear_step := Vector2(lerpf(_rear_start.point.x, travel + 5.0, step_room), rear_floor)
	if time >= SUPPORT_PLANT and not _plant.is_finite():
		_plant = rear_step
	var rear_sole := (_rear_start.point as Vector2).lerp(rear_step, step) if not _plant.is_finite() else _plant
	rear_sole -= Vector2(travel, sin(PI * step) * 8.0)
	# The support only takes its final adjustment once the striking foot is down.
	var rear_adjustment := absf(rear_end.x - rear_sole.x)
	var needs_step := rear_adjustment > .001
	rear_sole = rear_sole.lerp(rear_end, settle)
	rear_sole.y -= sin(PI * settle) * minf(rear_adjustment * .22, 7.5) if needs_step else 0.0
	var front_sole := _front_start.point as Vector2
	front_sole += Vector2(-travel, 0.0)
	front_sole.y = lerpf(front_sole.y, front_floor, smoothstep(0.0, STEP_START, time))
	front_sole = front_sole.lerp(front_end, lower)
	pose[_key(_rear, "sole")] = rear_sole
	pose[_key(_rear, "foot_deg")] = lerpf(lerpf(rad_to_deg(_rear_start.pitch), 0.0, step),
		base.get(_key(_rear, "foot_deg"), 0.0), settle)
	pose[_key(_rear, "planted")] = (time <= STEP_START and _rear_start.planted) or \
		(time >= SUPPORT_PLANT and (not needs_step or time <= FOOT_DOWN or time >= DURATION))
	pose[_key(side, "sole")] = front_sole
	pose[_key(side, "foot_deg")] = lerpf(lerpf(rad_to_deg(_front_start.pitch), -52.0 - 18.0 * thrust,
		chamber), base.get(_key(side, "foot_deg"), 0.0), lower)
	pose[_key(side, "planted")] = (time <= SUPPORT_PLANT and (time >= STEP_START or _front_start.planted)) or time >= FOOT_DOWN
	pose[_key(side, "leg_bend")] = -1.0
	pose[_key(_rear, "leg_bend")] = -1.0
	pose.kick_side = side
	pose.kick_ankle = TUCKED_ANKLE.lerp(EXTENDED_ANKLE, thrust)
	pose.kick_lift = chamber * active_body
	pose.kick_wall = wall

	_balance_arms(pose, base, preparation, lower, thrust)
	return pose


func _balance_arms(pose: Dictionary, base: Dictionary, entry: float, lower: float, thrust: float) -> void:
	if base.has(&"two_hand_hilt"):
		var source: Vector2 = _source.get(&"two_hand_hilt", base.two_hand_hilt)
		var hilt := Vector2(30.0 + 2.0 * thrust, -8.0 + 3.0 * thrust)
		pose.two_hand_hilt = source.lerp(hilt, entry).lerp(base.two_hand_hilt, lower)
		pose.two_hand_deg = lerpf(lerpf(_source.get(&"two_hand_deg", base.two_hand_deg),
			-39.0 + 8.0 * thrust, entry), base.two_hand_deg, lower)
		var wrist: Vector2 = _source.get(&"two_hand_wrist_roll", base.two_hand_wrist_roll)
		pose.two_hand_wrist_roll = wrist.lerp(Vector2(30.0 - 9.0 * thrust, -29.0 - 8.0 * thrust), entry) \
			.lerp(base.two_hand_wrist_roll, lower)
		return
	for hand: StringName in [&"near", &"far"]:
		var grip_key := _key(hand, "grip")
		var angle_key := _key(hand, "weapon_deg")
		var wrist_key := _key(hand, "wrist_alignment")
		var rest: Vector2 = base[grip_key]
		var counterbalance := Vector2(-11.0, 5.0) if hand == side else Vector2(5.5, -1.5)
		pose[grip_key] = (_source[grip_key] as Vector2).lerp(rest + counterbalance * thrust, entry).lerp(rest, lower)
		var angle: float = base.get(angle_key, base.weapon_deg)
		pose[angle_key] = lerpf(lerpf(_source.get(angle_key, _source.weapon_deg),
			angle + (9.0 if hand == side else -8.0) * thrust, entry), angle, lower)
		pose[wrist_key] = lerpf(_source.get(wrist_key, 0.0), base.get(wrist_key, 0.0), entry)


static func _key(which: StringName, field: String) -> StringName:
	return StringName("%s_%s" % [which, field])
