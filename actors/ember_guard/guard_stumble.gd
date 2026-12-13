extends RefCounted
## A quick catch step, a longer second step, and a short recovery step.
## Foot anchors are measured from the impact origin in facing-local rig units.

const SIDES := [&"near", &"far"]
const STEPS := [Vector2(0.0, 0.15), Vector2(0.17, 0.39), Vector2(0.47, 0.83)]
const LIFTS := [7.5, 6.0, 4.0]

var origin: Vector2
var travel := Vector2.ZERO
var destination := Vector2.ZERO

var _feet: Dictionary
var _first: StringName
var _other: StringName
var _step := 0


func _init(root_position: Vector2, entry: Dictionary) -> void:
	origin = root_position
	_feet = {&"near": entry.near.duplicate(), &"far": entry.far.duplicate()}
	_first = &"near" if _feet.near.point.x < _feet.far.point.x else &"far"
	if _feet.near.planted != _feet.far.planted:
		_first = &"far" if _feet.near.planted else &"near"
	_other = &"far" if _first == &"near" else &"near"


func apply(pose: Dictionary, base: Dictionary, phase: float) -> void:
	while _step < STEPS.size() and phase >= STEPS[_step].y:
		var side := _side()
		var landing := _landing(base, side)
		_feet[side] = {&"point": landing, &"floor_y": landing.y, &"planted": true,
			&"pitch": deg_to_rad(_pitch(base, side))}
		_step += 1
	for side: StringName in SIDES:
		var foot: Dictionary = _feet[side]
		var sole: Vector2 = foot.point
		var floor_y: float = foot.floor_y
		var planted: bool = foot.planted
		var pitch := rad_to_deg(foot.pitch)
		if _step < STEPS.size() and side == _side() and phase >= STEPS[_step].x:
			var timing: Vector2 = STEPS[_step]
			var amount := smoothstep(timing.x, timing.y, phase)
			var landing := _landing(base, side)
			var stride := (landing - Vector2(sole.x, floor_y)).length()
			if stride > 0.01 or not planted:
				var lift := minf(LIFTS[_step], stride * 0.4) * sin(PI * amount)
				sole = sole.lerp(landing, amount) - Vector2(0.0, lift)
				floor_y = lerpf(floor_y, landing.y, amount)
				pitch = lerpf(pitch, _pitch(base, side), amount) + lift * 1.45
				planted = false
		pose[StringName("%s_sole" % side)] = sole - travel
		pose[StringName("%s_floor_y" % side)] = floor_y - travel.y
		pose[StringName("%s_foot_deg" % side)] = pitch
		pose[StringName("%s_planted" % side)] = planted
	if phase < 1.0:
		pose[&"fit_standing_knees"] = false
		pose.erase(&"target_near_knee_deg")


func _side() -> StringName:
	return _other if _step == 1 else _first


func _landing(base: Dictionary, side: StringName) -> Vector2:
	var neutral: Vector2 = base[StringName("%s_sole" % side)]
	return neutral + destination * (0.53 if _step == 0 else 1.0)


func _pitch(base: Dictionary, side: StringName) -> float:
	return base.get(StringName("%s_foot_deg" % side), 0.0)
