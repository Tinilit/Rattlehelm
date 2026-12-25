extends Node2D
## All particles share one draw list. Short-lived pictures of the player
## reference the equipped textures, never a second animated character.

const MAX_FLECKS := 240
const GHOST_LIFE := 0.13
const PALETTE := {
	&"blood": [Color("831a29"), Color("ec3742")],
	&"demon": [Color("871932"), Color("f95325"), Color("ffb742")],
	&"armour": [Color("ff991b"), Color("fffbd8")],
	&"dust": [Color("ab8470"), Color("e1bc99")],
	&"ceramic": [Color("666575"), Color("9ba5b7"), Color("df9c55")],
	&"wood": [Color("aa5730"), Color("eeb46a"), Color("60362a")],
	&"lightning": [Color("80d6ff"), Color("fffaff")],
	&"ice": [Color("6bb8eb"), Color("a2fafa")],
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
	&"fire": [93, 0.36, 0.7, -58, 0.89],
	&"lightning": [221, 0.24, 0.88, 490, 0.55],
	&"ice": [879, 0.24, 0.40, 380, 0.32],
}
static var _clips: Dictionary = {}

class Fleck:
	var position: Vector2
	var velocity: Vector2
	var color: Color
	var left: float
	var duration: float
	var size: float
	var material: StringName

var _random := RandomNumberGenerator.new()
var _live: Array[Fleck] = []
var _free: Array[Fleck] = []
var _voices: Array[AudioStreamPlayer2D] = []
var _next_voice := 0
var _ghosts: Array[Dictionary] = []
var _next_ghost := 0.0
var _dash_start := Vector2.ZERO
var _dash_end := Vector2.ZERO
var _dash_fade := 0.0


func _ready() -> void:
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
	var bright := kind in [&"armour", &"ice", &"ceramic", &"lightning", &"wood"]
	for i in length:
		var t := float(i) / length
		var gain := (1.0 - t) * (1.0 - t) * minf(1, t * 90) * float(spec[4])
		if kind == &"dash" or kind == &"spawn":
			gain *= 3.0 * sin(t * PI)
		elif kind == &"wood" or kind == &"ceramic":
			gain *= 0.7 + 0.3 * cos(t * (27 + 43 * t))
		noise = lerpf(noise, _random.randf_range(-1, 1), 0.96 if bright else 0.24)
		phase += TAU * (float(spec[0]) + float(spec[3]) * sqrt(t)) / clip.mix_rate
		var tone := 0.7 * sin(phase) + 0.3 * sin(phase * (2.66 if bright else 1.43))
		var level := lerpf(tone, noise, spec[2]) * gain
		data.encode_s16(i * 2, roundi(clampf(level, -1, 1) * 32767))
	clip.data = data
	return clip


func clear() -> void:
	_free.append_array(_live)
	_live.clear()
	_ghosts.clear()
	_dash_fade = 0
	for voice in _voices:
		voice.stop()
	queue_redraw()


func burst(kind: StringName, point: Vector2, direction: Vector2) -> void:
	if _clips.has(kind):
		var voice := _voices[_next_voice]
		_next_voice = (_next_voice + 1) % _voices.size()
		voice.global_position = point
		voice.stream = _clips[kind]
		voice.pitch_scale = _random.randf_range(0.88, 1.12)
		voice.play()
	var center := to_local(point)
	match kind:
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
		&"ice", &"lightning", &"fire":
			_emit(kind, center, Vector2.ZERO, 20)
		_:
			if PALETTE.has(kind):
				_emit(kind, center, direction, 11)


func _emit(kind: StringName, at: Vector2, axis: Vector2, count: int) -> void:
	var colors: Array = PALETTE[kind]
	var debris := kind in [&"wood", &"ceramic"]
	var dust := kind == &"dust"
	for i in mini(count, MAX_FLECKS - _live.size()):
		var f: Fleck = _free.pop_back() if not _free.is_empty() else Fleck.new()
		f.material = kind
		f.color = colors[_random.randi_range(0, colors.size() - 1)]
		f.size = _random.randf_range(1.1, 2.6) * (3.1 if debris or dust else 1.0)
		var scatter := Vector2.from_angle(_random.randf() * TAU)
		f.position = at + scatter * _random.randf_range(0, 10)
		f.velocity = (scatter + axis.normalized() * 0.68) * _random.randf_range(72, 260)
		f.velocity.y -= 105 if debris else 35
		f.duration = _random.randf_range(0.13, 0.31) * (1.85 if debris else 1.0)
		if dust:
			f.velocity = Vector2(f.velocity.x * 0.4, -absf(f.velocity.y) * 0.25)
		f.left = f.duration
		_live.append(f)


func advance(delta: float, actor: EmberGuard, dashing: bool) -> void:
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
			_record_pose(actor)
			_emit(&"dust", _dash_end, _dash_start - _dash_end, 4)
	queue_redraw()


func _record_pose(actor: EmberGuard) -> void:
	var layers: Array[Dictionary] = []
	for part: Node2D in actor.get_node(^"PaintedParts").get_children():
		if not part.visible or not (part is Sprite2D or part is Polygon2D) or not part.texture:
			continue
		var layer := {&"matrix": global_transform.affine_inverse() * part.global_transform, &"texture": part.texture}
		if part is Sprite2D:
			layer.rect = part.get_rect()
		else:
			# Preserve the actual skinned boot mesh and texture coordinates.
			layer.points = part.polygon
			var coords: PackedVector2Array = part.uv
			for i in coords.size():
				coords[i] /= part.texture.get_size()
			layer.uv = coords
			var indices := PackedInt32Array()
			for triangle: PackedInt32Array in part.polygons:
				indices.append_array(triangle)
			layer.triangles = indices
		layers.append(layer)
	_ghosts.append({&"left": GHOST_LIFE, &"layers": layers})


func _draw() -> void:
	if _dash_fade > 0:
		for i in 3:
			var offset := Vector2(0, -66 - i * 14)
			draw_line(_dash_start.lerp(_dash_end, 0.19 * i) + offset, _dash_end + offset,
				Color(0.78, 0.92, 1.0, 0.30 * _dash_fade / GHOST_LIFE), 2 - 0.4 * i, true)
	for frame in _ghosts:
		var tint := Color(0.64, 0.86, 1.0, 0.30 * frame.left / GHOST_LIFE)
		for layer in frame.layers:
			draw_set_transform_matrix(layer.matrix)
			if layer.has(&"rect"):
				draw_texture_rect(layer.texture, layer.rect, false, tint)
			else:
				RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), layer.triangles,
					layer.points, PackedColorArray([tint]), layer.uv, PackedInt32Array(), PackedFloat32Array(),
					layer.texture.get_rid())
	draw_set_transform_matrix(Transform2D.IDENTITY)
	for f in _live:
		var fade := f.left / f.duration
		var color := Color(f.color, minf(1.0, 2.0 * fade))
		var pos := f.position
		match f.material:
			&"dust":
				draw_circle(pos, f.size * (1.5 - fade), Color(color, 0.52 * fade), true, -1, true)
			&"wood", &"ceramic":
				var axis := Vector2.from_angle(f.left * 18.0) * f.size
				var across := axis.orthogonal() * (0.28 if f.material == &"wood" else 0.6)
				draw_colored_polygon(PackedVector2Array([pos - axis, pos + across, pos + axis, pos - across]), color)
			_:
				draw_line(pos, pos - f.velocity * (0.032 * fade), color, f.size, true)
