extends Node2D
## One reusable drop per breakable. Collection is immediate, including
## while the coins are still tumbling out of a point-blank smash.

const REACH := Vector2(40, 24)
const COLLECT_TIME := 0.32
const COINS := [
	Vector2(-7, -2), Vector2(-8, -6), Vector2(-7, -10), Vector2(-7, -14),
	Vector2(9, 0), Vector2(9, -4), Vector2(10, -8),
	Vector2(-19, 3), Vector2(-2, 6), Vector2(21, 4),
]
const GLINTS := [Vector2(-12, -17), Vector2(14, -11), Vector2(-4, 2)]

static var _coin: ImageTexture
static var _chime: AudioStreamWAV
static var _shine: GradientTexture2D
var _sound := AudioStreamPlayer2D.new()
var _sound_enabled := true
var _age := 0.0
var _taken_at := -1.0
var _target := Vector2.ZERO


static func icon() -> ImageTexture:
	if not _coin:
		_coin = _mint_coin()
	return _coin


func _ready() -> void:
	if not _chime:
		icon()
		_chime = _coin_jingle()
		_shine = GradientTexture2D.new()
		_shine.width = 32
		_shine.height = 32
		_shine.fill = GradientTexture2D.FILL_RADIAL
		_shine.fill_from = Vector2(0.5, 0.5)
		_shine.fill_to = Vector2(1.0, 0.5)
		_shine.gradient = Gradient.new()
		_shine.gradient.colors = PackedColorArray([Color("ffe991be"), Color("ffac2600")])
	_sound.stream = _chime
	_sound.volume_db = -12
	add_child(_sound)


func set_sound_enabled(enabled: bool) -> void:
	_sound_enabled = enabled
	if not enabled:
		_sound.stop()


func reset() -> void:
	_sound.stop()
	hide()


func drop() -> void:
	_age = 0.0
	_taken_at = -1.0
	z_index = 0
	show()
	queue_redraw()


func available() -> bool:
	return visible and _taken_at < 0.0


func advance(delta: float, player: Vector2, can_collect: bool) -> int:
	_age += delta
	var offset := player - position
	var collected := 0
	if available() and can_collect and (offset / REACH).length_squared() <= 1.0:
		_taken_at = _age
		collected = COINS.size()
		z_index = 1
		if _sound_enabled:
			_sound.play()
	if _taken_at >= 0.0:
		_target = offset - Vector2(0, 64)
		if _age - _taken_at >= COLLECT_TIME:
			hide()
	queue_redraw()
	return collected


func _draw() -> void:
	var taken := _taken_at >= 0.0
	var age := _taken_at if taken else _age
	var flight := (_age - _taken_at) / COLLECT_TIME if taken else 0.0
	draw_set_transform(Vector2(0, 4), 0, Vector2(1, 0.25))
	draw_circle(Vector2.ZERO, 31.0, Color(0.09, 0.06, 0.11, 0.53 * (1.0 - flight)))
	for i in COINS.size():
		var landing: Vector2 = COINS[i]
		var fall_time := 0.31 + 0.025 * (i % 4)
		var t := minf(1.0, age / fall_time)
		var p := Vector2(0, -60).lerp(landing, t)
		p += Vector2(sin(4.2 * i) * 14, -12 - 7 * (i % 5)) * (4.0 * t * (1.0 - t))
		var bounce := clampf((age - fall_time) / 0.14, 0.0, 1.0)
		p.y -= 6.0 * sin(PI * bounce)
		var tilt := (1.0 - t) * PI * (1 if i % 2 else -1)
		var size := 1.0
		if taken:
			var lift := smoothstep(0.018 * i, 0.80 + 0.02 * i, flight)
			p = p.lerp(_target, lift) + Vector2(landing.x, -27) * sin(PI * lift)
			size = 1.0 - lift
			tilt += PI * lift
		draw_set_transform(p, tilt, Vector2.ONE * size)
		draw_texture_rect(_coin, Rect2(-10, -6, 20, 12), false)
	if taken:
		_glint(_target, sin(PI * flight) * 1.65)
	elif age > 0.34:
		var phase := (age - 0.34) * 1.85
		_glint(GLINTS[int(phase) % GLINTS.size()], sin(PI * fmod(phase, 1.0)))


func _glint(at: Vector2, intensity: float) -> void:
	draw_set_transform(at, 0.0, Vector2.ONE * intensity)
	draw_texture_rect(_shine, Rect2(-15, -15, 30, 30), false)
	draw_colored_polygon(PackedVector2Array([
		Vector2(0, -9), Vector2(1.5, -1.5), Vector2(7, 0), Vector2(1.5, 1.5),
		Vector2(0, 9), Vector2(-1.5, 1.5), Vector2(-7, 0), Vector2(-1.5, -1.5)
	]), Color("fffad0"))


static func _mint_coin() -> ImageTexture:
	# Paint one bevelled coin at double resolution for all stacks and flights.
	var paint := Image.create_empty(40, 24, false, Image.FORMAT_RGBA8)
	for y in 24:
		for x in 40:
			var p := Vector2(x - 19.5, y - 8.0) / Vector2(19, 7.5)
			var rim := Vector2(p.x, minf(0.0, p.y) + maxf(0.0, p.y - 0.90)).length()
			if rim > 1.0:
				continue
			var tint := Color("51221b")
			if p.length() < 0.87:
				tint = Color("fff394") if p.length() > 0.70 else Color("ffc538")
				if absf(p.x) + absf(p.y) < 0.39:
					tint = Color("fffdd5")
			elif rim < 0.90 and p.y > 0:
				tint = Color("bd5718") if x % 6 == 0 else Color("e98918")
				if x in [9, 10, 11, 25]:
					tint = Color("ffdc51")
			paint.set_pixel(x, y, tint)
	return ImageTexture.create_from_image(paint)


static func _coin_jingle() -> AudioStreamWAV:
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = 22050
	var pcm := PackedByteArray()
	var samples := roundi(clip.mix_rate * 0.24)
	pcm.resize(2 * samples)
	for i in samples:
		var t := float(i) / clip.mix_rate
		var clink := sin(TAU * 1863 * t) * exp(-37 * t)
		var second := maxf(0.0, t - 0.054)
		clink += (sin(TAU * 2750 * second) + 0.4 * sin(TAU * 4163 * second)) * exp(-30 * second)
		pcm.encode_s16(i * 2, roundi(clink * 13000))
	clip.data = pcm
	return clip
