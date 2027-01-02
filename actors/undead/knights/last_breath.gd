extends Node2D
## The wood stays with the cuirass after the hero has let go. The dying
## knight owns the breath and the stake even if the attacker leaves.

const Stake := preload("res://actors/ember_guard/guard_stake.gd")
const Reactions := preload("res://actors/ember_guard/guard_reaction_poses.gd")
const EXHALE := 0.13
const EXPOSED := Stake.FINAL_EXPOSED
static var _mist: GradientTexture2D
var voice := AudioStreamPlayer2D.new()
var elapsed := 0.0
var _chest: Sprite2D
var _helmet: Sprite2D
var _rest_angle := 0.0
var _size := 1.0
var _plumes := PackedVector2Array()


func attach(rig: EmberGuard, size_factor: float) -> void:
	_chest = rig.get_part(&"torso")
	_helmet = rig.get_part(&"head")
	_rest_angle = _chest.global_rotation
	_size = size_factor
	rig.add_child(self)
	voice.stream = preload("res://content/audio/knight_exhale.wav")
	voice.bus = &"SFX"
	voice.volume_db = -11.0
	add_child(voice)
	if _mist == null:
		_mist = GradientTexture2D.new()
		_mist.width = 64
		_mist.height = 64
		_mist.fill = GradientTexture2D.FILL_RADIAL
		_mist.fill_from = Vector2(0.5, 0.5)
		_mist.fill_to = Vector2(1, 0.5)
		_mist.gradient = Gradient.new()
		_mist.gradient.colors = PackedColorArray([Color("d6eafc95"), Color("a1c4eb00")])


func advance(step: float, heart: Vector2) -> bool:
	var start := elapsed < EXHALE and elapsed + step >= EXHALE
	elapsed += step
	var tilt := angle_difference(_rest_angle, _chest.global_rotation)
	global_transform = Transform2D(tilt, heart).scaled_local(Vector2.ONE * _size)
	var helmet := _helmet.get_rect()
	var mouth := _helmet.to_global(helmet.position + helmet.size * Vector2(0.75, 0.65))
	while _plumes.size() < 12 and elapsed >= EXHALE + 0.055 * _plumes.size():
		_plumes.append(mouth)
	queue_redraw()
	return start


func opacity() -> float:
	return 1.0 - smoothstep(Reactions.LAST_BREATH - 0.36, Reactions.LAST_BREATH, elapsed)


func _draw() -> void:
	if elapsed >= 0.09:
		var grip := Vector2(0, Stake.CAP_HEIGHT - EXPOSED)
		draw_set_transform(grip)
		Stake.draw_shaft(self, EXPOSED - Stake.CAP_HEIGHT)
		draw_set_transform(Vector2.ZERO)
	for i in _plumes.size():
		var age := (elapsed - EXHALE - 0.055 * i) / 0.84
		if age >= 1.0:
			continue
		var radius := Vector2(5.0, 7.0).lerp(Vector2(17, 16), age)
		var drift := Vector2(sin(5.0 * age + 0.4 * i) * 7.0, -56.0) * age
		var center := to_local(_plumes[i]) + drift
		var alpha := 0.63 * smoothstep(0.0, 0.1, age) * (1.0 - age) * (1.0 - i / 15.0)
		draw_texture_rect(_mist, Rect2(center - radius, 2.0 * radius), false, Color(1, 1, 1, alpha))
