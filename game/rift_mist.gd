extends Node2D
## Grave light, moving vapour and embers for one connected opening.
## The encounter clock drives all three, including the final fade.

const STEP := 8.0
const MARGIN := 40.0
const FADE_TIME := 1.3
const MIST := """
shader_type canvas_item;
render_mode blend_add, unshaded;
uniform sampler2D smoke : repeat_enable, filter_linear;
uniform float cell;
uniform float elapsed;

void fragment() {
	// The distance map follows the whole shaft, including its inside
	// bends. Keep a faint reflection outside the rim on the flagstones.
	float depth = texture(TEXTURE, UV).r * 128.0 - 40.0;
	float bank = smoothstep(-34.0, 2.0, depth);
	float inside = smoothstep(0.0, 23.0, depth);
	vec2 p = cell * UV / TEXTURE_PIXEL_SIZE;
	float t = elapsed;
	vec2 current = vec2(
		texture(smoke, p / 345.0 + vec2(0.017, 0.054) * t).r,
		texture(smoke, p / 185.0 + vec2(0.41 - 0.026 * t, 0.095 * t)).r
	) - 0.5;
	// Warp the rising layers by different amounts so that the bright
	// threads curl around, then pull away from, the low heavy clouds.
	vec2 flow = vec2(0.009, 0.105) * t + current * vec2(0.19, 0.085);
	float cloud = texture(smoke, p / vec2(221.0, 315.0) + flow).r;
	float strand = texture(smoke, p / vec2(126.0, 204.0) + flow * 1.47).r;
	float billow = smoothstep(0.27, 0.85, cloud + current.y * 0.32);
	float curl = 1.0 - smoothstep(0.0, 0.145, abs(strand + 0.39 * current.x - 0.59));
	float glow = 0.52 + 0.14 * sin(t * 1.85) + current.x * 0.65;
	vec3 stones = vec3(0.05, 0.53, 0.17) * glow * bank * (1.0 - inside);
	vec3 pool = vec3(0.012, 0.125, 0.074) + billow * vec3(0.036, 0.42, 0.15);
	vec3 wisp = vec3(0.34, 0.55, 0.22) * curl * billow;
	COLOR = vec4(stones + inside * (pool + wisp), COLOR.a);
}
"""
static var _shader: Shader
static var _noise: ImageTexture
static var _ember: GradientTexture2D
var _fog: Sprite2D
var _paint := ShaderMaterial.new()
var _sources := PackedVector2Array()
var _clock := 0.0
var _fuel := 0.0
var _eruption := 0.0


func setup(rows: Array[Rect2]) -> void:
	_sources.clear()
	_eruption = 0.0
	visible = not rows.is_empty()
	if not visible:
		return
	if _shader == null:
		_make_textures()
	if _fog == null:
		_fog = Sprite2D.new()
		_paint.shader = _shader
		_paint.set_shader_parameter(&"smoke", _noise)
		_paint.set_shader_parameter(&"cell", STEP)
		_fog.material = _paint
		_fog.centered = false
		_fog.show_behind_parent = true
		_fog.texture_filter = TEXTURE_FILTER_LINEAR
		add_child(_fog)
	var box := rows[0]
	for row in rows:
		box = box.merge(row)
		for i in ceili(row.size.x / 44.0):
			var fraction := fposmod(i * 0.618 + row.position.y * 0.023, 1.0)
			_sources.append(row.position + row.size * Vector2(0.13 + 0.74 * fraction, 0.89 - fraction * 0.74))
	_clock = fposmod(box.position.x, 53.0)
	_fuel = 1.0
	var area := box.grow(MARGIN)
	_fog.position = area.position
	_fog.texture = _distance_map(rows, area)
	_fog.scale = Vector2.ONE * STEP
	advance(0.0, true)


func erupt() -> void:
	_eruption = 1.0
	queue_redraw()


func advance(delta: float, lit: bool) -> void:
	if _sources.is_empty() or (_fuel == 0.0 and not lit):
		return
	_fuel = move_toward(_fuel, 1.0 if lit else 0.0, delta / FADE_TIME)
	modulate.a = smoothstep(0.0, 1.0, _fuel)
	visible = not is_zero_approx(_fuel)
	if not visible:
		_fuel = 0.0
		return
	_clock += delta
	_eruption = maxf(0.0, _eruption - delta * 1.4)
	_paint.set_shader_parameter(&"elapsed", _clock)
	queue_redraw()


func _draw() -> void:
	for i in _sources.size():
		var phase := fposmod(_clock * (0.39 + 0.054 * (i % 5)) + 0.38197 * i, 1.0)
		var sway := 9.0 * sin(phase * 5.0 + i * 2.3) + 4.0 * sin(phase * 8.0 + _clock)
		var point := _sources[i] + Vector2(sway, -phase * (43.0 + (i % 4) * 12.0))
		var size := Vector2(19, 23) * (0.85 + 0.15 * sin(i + 4.5 * _clock))
		draw_texture_rect(_ember, Rect2(point - size * 0.5, size), false, Color(1, 1, 1, sin(PI * phase)))
		if _eruption > 0:
			var origin := _sources[i]
			var flash := Vector2(64, 86) * (1.4 - 0.55 * _eruption)
			draw_texture_rect(_ember, Rect2(origin - flash, flash * 2), false, Color(1, 1, 1, _eruption * _eruption))


static func _make_textures() -> void:
	_shader = Shader.new()
	_shader.code = MIST
	var gas := FastNoiseLite.new()
	gas.frequency = 0.035
	gas.fractal_octaves = 3
	_noise = ImageTexture.create_from_image(gas.get_seamless_image(128, 128))
	_ember = GradientTexture2D.new()
	_ember.width = 48
	_ember.height = 48
	_ember.fill = GradientTexture2D.FILL_RADIAL
	_ember.fill_from = Vector2(0.5, 0.5)
	_ember.fill_to = Vector2(1.0, 0.5)
	_ember.gradient = Gradient.new()
	_ember.gradient.offsets = PackedFloat32Array([0, 0.1, 0.19, 0.4, 1])
	_ember.gradient.colors = PackedColorArray([Color("efffcf"), Color("c1ff82"), Color("72ff69a2"), Color("3cff5944"), Color("21dc7500")])


# Positive distance to the banks inside, negative outside. Build this once
# per pit at low resolution instead of testing every row per fragment.
static func _distance_map(rows: Array[Rect2], area: Rect2) -> ImageTexture:
	var size := Vector2i((area.size / STEP).ceil())
	var data := PackedByteArray()
	data.resize(size.x * size.y)
	var bands := PackedVector3Array()
	for y in size.y:
		var py := area.position.y + (y + 0.5) * STEP
		var end_gap := maxf(0.0, minf(py - area.position.y, area.end.y - py) - MARGIN)
		bands.clear()
		for row in rows:
			var dy := maxf(0.0, maxf(row.position.y - py, py - row.end.y))
			if dy < MARGIN:
				bands.append(Vector3(row.position.x, row.end.x, dy * dy))
		for x in size.x:
			var px := area.position.x + (x + 0.5) * STEP
			var inside := end_gap * end_gap
			var outside := MARGIN * MARGIN
			for band in bands:
				var dx := maxf(band.x - px, px - band.y)
				var distance := dx * dx + band.z
				inside = minf(inside, distance if dx < 0 else band.z)
				outside = minf(outside, distance if dx > 0 else band.z)
			var value := sqrt(inside) - sqrt(outside)
			data[y * size.x + x] = clampi(roundi((value + MARGIN) * 255.0 / 128.0), 0, 255)
	return ImageTexture.create_from_image(Image.create_from_data(size.x, size.y, false, Image.FORMAT_R8, data))
