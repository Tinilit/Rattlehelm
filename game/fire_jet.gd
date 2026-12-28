extends RefCounted
## Shared flame bands, tongues and cinders. Caller supplies the jet's local
## transform and a height curve parameterized from mouth to maximum reach.
const AURA := preload("res://actors/demon/art/aura.png")
const RANGE := 310.0
const FLAME := [Color("9c2c14"), Color("ed4c0f"), Color("ff9311"), Color("ffe248"), Color("fff6bb")]


static func draw(canvas: Node2D, length: float, reach: float, t: float, drop: Callable, inlet := 7.0) -> void:
	for i in 5:
		var u := (i + 0.5) / 5.0
		var p := Vector2(length * u, drop.call(length * u / reach))
		var size := Vector2(90, 55 + 72 * u)
		canvas.draw_texture_rect(AURA, Rect2(p - size, size * 2), false, Color(1, 0.27, 0.04, 0.7 if inlet >= 7.0 else 0.27 + 0.44 * u))
	# Each band is monotone along the jet. The curling tips travel outward.
	for layer in FLAME.size():
		var edge := PackedVector2Array()
		var band := length * (1.0 - 0.065 * layer)
		for side: int in [-1, 1]:
			for i in 33:
				var u := (i if side < 0 else 32 - i) / 32.0
				var x := band * u
				var a := x * 0.072 - t * 25 + side * 2.3 + layer * 0.4
				var r := (lerpf(inlet, 7.0, smoothstep(0, 55, x)) + 42 * x / RANGE) * (1.0 - 0.16 * layer)
				r *= (1.0 + 0.14 * sin(a) + 0.11 * sin(a * 2.1)) * (1.0 - smoothstep(0.74, 1.0, u))
				var curl := sin(x * 0.05 - t * 17) * 8 * u - (26 + 14 * sin(t * 17 + layer)) * pow(u, 5)
				edge.append(Vector2(x, drop.call(x / reach) + curl + side * (r + 0.5)))
		canvas.draw_colored_polygon(edge, FLAME[layer])
		# Ragged tongues peel away from the core and curl up as they cool.
		if layer < 4:
			for i in 3:
				var u := fposmod(1.65 * t + i * 0.32 + layer * 0.04, 1.0)
				var x := band * u
				var side := 1 if i == 1 else -1
				var scale := (0.2 + u) * sin(u * PI) * length / reach
				var origin := Vector2(x, drop.call(x / reach) + side * scale * (27 - layer * 4))
				var tip := origin + Vector2(68 + 16 * sin(t * 19 + i), 24 * side - 12) * scale
				var wave := Vector2(0, side * 9 * scale)
				if scale > 0.02:
					canvas.draw_colored_polygon(PackedVector2Array([
						origin - wave, origin + wave, origin.lerp(tip, 0.42) + wave * 0.8,
						tip, origin.lerp(tip, 0.58) - wave, origin.lerp(tip, 0.32) - wave * 1.8,
					]), FLAME[layer + 1])
	for i in 23:
		var u := fposmod(i * 0.482 + t * 1.67, 1)
		var x := u * length
		var y: float = drop.call(x / reach) - u * (28 + 13 * (i % 5)) + 7 * sin(8 * u + i)
		canvas.draw_line(Vector2(x, y), Vector2(x + 4, y - 3), FLAME[2 + i % 3], 2.5, true)
