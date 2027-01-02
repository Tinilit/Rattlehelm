extends Node2D
## All particles share one draw list. Short-lived pictures of the player
## reference the equipped textures, never a second animated character.

const LowerLeg := preload("res://actors/ember_guard/guard_lower_leg.gd")
const DamageNumbers := preload("res://game/damage_numbers.gd")
const MAX_FLECKS := 240
const GHOST_LIFE := 0.13
const PALETTE := {
	&"blood": [Color("831a29"), Color("ec3742")],
	&"demon": [Color("871932"), Color("f95325"), Color("ffb742")],
	&"armour": [Color("ff991b"), Color("fffbd8")],
	&"dust": [Color("ab8470"), Color("e1bc99")],
	&"ceramic": [Color("d46c34"), Color("307080"), Color("ffcc82")],
	&"stone": [Color("53546b"), Color("777e95"), Color("a4a7bb"), Color("c4c2b7")],
	&"wood": [Color("aa5730"), Color("eeb46a"), Color("60362a")],
	&"lightning": [Color("80d6ff"), Color("fffaff")],
	&"fire": [Color("ff5726"), Color("fff579")],
}
# Pitch, decay in seconds, noise mix, sweep and gain. Short synthesized
# one-shots are cached once and played on a fixed bank of spatial voices.
const SOUNDS := {
	&"dash": [242, 0.21, 0.92, -175, 0.68],
	&"light": [156, 0.12, 0.38, -85, 0.67],
	&"heavy": [116, 0.27, 0.34, -77, 0.95],
	&"armour": [1580, 0.18, 0.27, -42, 0.34],
	&"wall": [203, 0.21, 0.72, -120, 0.72],
	&"collision": [135, 0.19, 0.54, -75, 0.78],
	&"execution": [173, 0.40, 0.41, -140, 1.0],
	&"spawn": [54, 0.54, 0.53, 157, 0.81],
	&"wood": [295, 0.30, 0.86, -223, 0.9],
	&"ceramic": [1160, 0.35, 0.45, -460, 0.6],
	&"stone": [215, 0.33, 0.79, -146, 0.95],
	&"fire": [93, 0.36, 0.7, -58, 0.89],
	&"lightning": [221, 0.24, 0.88, 490, 0.55],
}
static var _clips: Dictionary = {&"explosion": preload("res://content/audio/powder_blast.wav")}

class Fleck:
	var position: Vector2
	var velocity: Vector2
	var color: Color
	var left: float
	var duration: float
	var size: float
	var material: StringName

var numbers := DamageNumbers.new()
var _random := RandomNumberGenerator.new()
var _live: Array[Fleck] = []
var _free: Array[Fleck] = []
var _points := PackedVector2Array()
var _colors := PackedColorArray()
var _uv := PackedVector2Array()
var _indices := PackedInt32Array()
var _brush := GradientTexture2D.new()
var _voices: Array[AudioStreamPlayer2D] = []
var _next_voice := 0
var _sounds: Dictionary[StringName, Vector3] = {}
var _ghosts: Array[Dictionary] = []
var _next_ghost := 0.0
var _dash_start := Vector2.ZERO
var _dash_end := Vector2.ZERO
var _dash_fade := 0.0


func _ready() -> void:
	add_child(numbers)
	# A single white brush gives the dust a soft rim. Streaks sample its
	# centre strip and solid shards sample just the opaque centre pixel.
	_brush.width = 64
	_brush.height = 64
	_brush.fill = GradientTexture2D.FILL_RADIAL
	_brush.fill_from = Vector2(0.5, 0.5)
	_brush.fill_to = Vector2(1.0, 0.5)
	_brush.gradient = Gradient.new()
	_brush.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	_brush.gradient.offsets = PackedFloat32Array([0.74, 1.0])
	for i in MAX_FLECKS:
		var base := 4 * i
		for corner in [0, 1, 2, 0, 2, 3]:
			_indices.append(base + corner)
	for i in 10:
		var player := AudioStreamPlayer2D.new()
		player.volume_db = -13
		add_child(player)
		_voices.append(player)
	for kind: StringName in SOUNDS:
		if not _clips.has(kind):
			_clips[kind] = _synthesize(kind, SOUNDS[kind])


func _synthesize(kind: StringName, spec: Array) -> AudioStreamWAV:
	var clip := AudioStreamWAV.new()
	clip.mix_rate = 16000
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	var data := PackedByteArray()
	var length := roundi(clip.mix_rate * float(spec[1]))
	data.resize(length * 2)
	var noise := 0.0
	var phase := 0.0
	var bright := kind in [&"armour", &"ceramic", &"lightning", &"wood"]
	for i in length:
		var t := float(i) / length
		var gain := (1.0 - t) * (1.0 - t) * minf(1, t * 90) * float(spec[4])
		if kind == &"dash" or kind == &"spawn":
			gain *= 3.0 * sin(t * PI)
		elif kind == &"wood" or kind == &"ceramic":
			gain *= 0.7 + 0.3 * cos(t * (27 + 43 * t))
		elif kind == &"stone":
			# A low crack followed by chips striking the paving in quick succession.
			var chips := maxf(0.0, cos(t * (49.0 + 57.0 * t)))
			gain *= 0.31 + 0.85 * chips * chips
		noise = lerpf(noise, _random.randf_range(-1, 1), 0.96 if bright else 0.24)
		phase += TAU * (float(spec[0]) + float(spec[3]) * sqrt(t)) / clip.mix_rate
		var tone := 0.7 * sin(phase) + 0.3 * sin(phase * (2.66 if bright else 1.43))
		var level := lerpf(tone, noise, spec[2]) * gain
		data.encode_s16(i * 2, roundi(clampf(level, -1, 1) * 32767))
	clip.data = data
	return clip


func clear() -> void:
	numbers.clear()
	_free.append_array(_live)
	_live.clear()
	_ghosts.clear()
	_dash_fade = 0
	_sounds.clear()
	for voice in _voices:
		voice.stop()
	queue_redraw()


func _play_sounds() -> void:
	# Simultaneous contacts of one material share a spatial voice.
	for kind: StringName in _sounds:
		var sum := _sounds[kind]
		var voice := _voices[_next_voice]
		_next_voice = (_next_voice + 1) % _voices.size()
		voice.global_position = Vector2(sum.x, sum.y) / sum.z
		voice.stream = _clips[kind]
		voice.pitch_scale = _random.randf_range(0.88, 1.12)
		voice.play()
	_sounds.clear()


func burst(kind: StringName, point: Vector2, direction: Vector2) -> void:
	if _clips.has(kind):
		_sounds[kind] = _sounds.get(kind, Vector3.ZERO) + Vector3(point.x, point.y, 1.0)
	if _live.size() == MAX_FLECKS and kind != &"dash":
		return
	var center := to_local(point)
	match kind:
		&"ember":
			_emit(&"fire", center, direction, 4)
		&"explosion":
			# The atlas already paints the main burst, smoke and embers.
			_emit(&"fire", center, Vector2.ZERO, 10)
		&"dash":
			_dash_start = center
			_next_ghost = 0
			_emit(&"dust", center, -direction, 12)
		&"execution":
			_emit(&"blood", center, direction, 22)
			_emit(&"fire", center, Vector2.ZERO, 20)
		&"collision", &"wall", &"spawn":
			_emit(&"dust" if kind != &"spawn" else &"fire", center, -direction, 12)
		&"bullet", &"heavy", &"light":
			_emit(&"armour", center, direction, 9 if kind == &"heavy" else 5)
		&"wood", &"ceramic":
			_emit(kind, center, direction, 24)
			_emit(&"dust", center, Vector2.UP, 12)
		&"stone":
			_emit(kind, center, direction, 18)
			_emit(&"dust", center, Vector2.UP, 9)
		&"lightning", &"fire":
			_emit(kind, center, Vector2.ZERO, 20)
		_:
			if PALETTE.has(kind):
				_emit(kind, center, direction, 11)


func _emit(kind: StringName, at: Vector2, axis: Vector2, count: int) -> void:
	var colors: Array = PALETTE[kind]
	var debris := kind in [&"wood", &"ceramic", &"stone"]
	var dust := kind == &"dust"
	var impulse := axis.normalized() * 0.68
	for i in mini(count, MAX_FLECKS - _live.size()):
		var f: Fleck = _free.pop_back() if not _free.is_empty() else Fleck.new()
		f.material = kind
		f.color = colors[_random.randi_range(0, colors.size() - 1)]
		f.size = _random.randf_range(1.1, 2.6) * (3.1 if debris or dust else 1.0)
		var scatter := Vector2.from_angle(_random.randf() * TAU)
		f.position = at + scatter * _random.randf_range(0, 10)
		f.velocity = (scatter + impulse) * _random.randf_range(72, 260)
		f.velocity.y -= 105 if debris else 35
		f.duration = _random.randf_range(0.13, 0.31) * (1.85 if debris else 1.0)
		if dust:
			f.velocity = Vector2(f.velocity.x * 0.4, -absf(f.velocity.y) * 0.25)
		elif kind == &"stone":
			f.velocity *= 0.66
			f.size *= 1.25
		f.left = f.duration
		_live.append(f)


func advance(delta: float, actor: EmberGuard, dashing: bool) -> void:
	numbers.advance(delta)
	if not _sounds.is_empty():
		_play_sounds()
	if not dashing and _live.is_empty() and _ghosts.is_empty() and _dash_fade <= 0:
		return
	for i in range(_live.size() - 1, -1, -1):
		var f := _live[i]
		f.left -= delta
		if f.left <= 0:
			_free.append(f)
			_live[i] = _live.back()
			_live.pop_back()
			continue
		f.position += f.velocity * delta
		if f.material != &"dust":
			f.velocity.y += 720.0 * delta
	for frame in _ghosts:
		frame.left -= delta
	while not _ghosts.is_empty() and _ghosts[0].left <= 0.0:
		_ghosts.pop_front()
	_dash_fade = maxf(0, _dash_fade - delta)
	if dashing:
		_dash_end = to_local(actor.global_position)
		_dash_fade = GHOST_LIFE
		_next_ghost -= delta
		if _next_ghost <= 0:
			_next_ghost = 0.038
			_ghosts.append({&"left": GHOST_LIFE, &"layers": capture_pose(actor, global_transform.affine_inverse())})
			_emit(&"dust", _dash_end, _dash_start - _dash_end, 4)
	queue_redraw()


static func capture_pose(actor: EmberGuard, canvas_inverse: Transform2D) -> Array[Dictionary]:
	var layers: Array[Dictionary] = []
	for part: Node2D in actor.get_node(^"PaintedParts").get_children():
		if not part.visible or not (part is Sprite2D or part is LowerLeg) or not part.texture:
			continue
		var layer := {&"matrix": canvas_inverse * part.global_transform, &"texture": part.texture}
		if part is Sprite2D:
			layer.rect = part.get_rect()
		else:
			# Preserve the actual skinned boot mesh and texture coordinates.
			layer.points = part.polygon
			layer.uv = part.normalized_uv
			layer.triangles = part.indices
		layers.append(layer)
	return layers


static func paint_pose(canvas: Node2D, layers: Array[Dictionary], tint: Color) -> void:
	for layer in layers:
		canvas.draw_set_transform_matrix(layer.matrix)
		if layer.has(&"rect"):
			canvas.draw_texture_rect(layer.texture, layer.rect, false, tint)
		else:
			RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), layer.triangles,
				layer.points, PackedColorArray([tint]), layer.uv, PackedInt32Array(), PackedFloat32Array(),
				layer.texture.get_rid())
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)


func _draw() -> void:
	if _dash_fade > 0:
		for i in 3:
			var offset := Vector2(0, -66 - i * 14)
			draw_line(_dash_start.lerp(_dash_end, 0.19 * i) + offset, _dash_end + offset,
				Color(0.78, 0.92, 1.0, 0.30 * _dash_fade / GHOST_LIFE), 2 - 0.4 * i, true)
	for frame in _ghosts:
		var tint := Color(0.64, 0.86, 1.0, 0.30 * frame.left / GHOST_LIFE)
		paint_pose(self, frame.layers, tint)
	if not _live.is_empty():
		_draw_flecks()


func _draw_flecks() -> void:
	# One quad per live fleck, in the same order as the simulation.
	var vertices := _live.size() * 4
	_points.resize(vertices)
	_colors.resize(vertices)
	_uv.resize(vertices)
	var i := 0
	for f in _live:
		var fade := f.left / f.duration
		var color := Color(f.color, minf(1.0, 2.0 * fade))
		var pos := f.position
		match f.material:
			&"dust":
				var radius := f.size * (1.5 - fade) * 1.2
				var diagonal := Vector2(radius, radius)
				var other := Vector2(radius, -radius)
				_points[i] = pos - diagonal
				_points[i + 1] = pos + other
				_points[i + 2] = pos + diagonal
				_points[i + 3] = pos - other
				_uv[i] = Vector2.ZERO
				_uv[i + 1] = Vector2.RIGHT
				_uv[i + 2] = Vector2.ONE
				_uv[i + 3] = Vector2.DOWN
				color.a = 0.52 * fade
			&"wood", &"ceramic", &"stone":
				var axis := Vector2.from_angle(f.left * 18.0) * f.size
				var across := axis.orthogonal() * (0.28 if f.material == &"wood" else 0.6)
				_points[i] = pos - axis
				_points[i + 1] = pos + across
				_points[i + 2] = pos + axis
				_points[i + 3] = pos - across
				if f.material == &"stone":
					_points[i + 1] += axis * 0.48
					_points[i + 3] -= axis * 0.30 + across * 0.45
				for j in 4:
					_uv[i + j] = Vector2(0.5, 0.5)
			_:
				# Include the antialiased ends of the original line.
				var axis := f.velocity.normalized()
				var start := pos + axis * 0.4
				var end := pos - f.velocity * (0.032 * fade) - axis * 0.4
				var side := axis.orthogonal() * f.size * 0.72
				_points[i] = start - side
				_points[i + 1] = start + side
				_points[i + 2] = end + side
				_points[i + 3] = end - side
				_uv[i] = Vector2(0.33, 0)
				_uv[i + 1] = Vector2(0.33, 1)
				_uv[i + 2] = Vector2(0.67, 1)
				_uv[i + 3] = Vector2(0.67, 0)
		for j in 4:
			_colors[i + j] = color
		if f.material == &"stone":
			_colors[i + 1] = color.lightened(0.33)
			_colors[i + 3] = color.darkened(0.5)
		i += 4
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), _indices.slice(0, _live.size() * 6),
		_points, _colors, _uv, PackedInt32Array(), PackedFloat32Array(), _brush.get_rid())
