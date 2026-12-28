extends RefCounted
## The shock front, damage falloff and scenery use the same on-screen radius.
const Book := preload("res://game/spell_book.gd")
const LIFE := 0.56
const NO_TARGET := -2147483648
const INK := Color("301821")
const HOT := Color("fffac3")
const FIRE := Color("ff8629")


static func damage(distance: float, direct: bool) -> int:
	if direct:
		return Book.GRENADE.damage
	if distance > Book.BLAST_RADIUS:
		return 0
	var fade := smoothstep(46.0, Book.BLAST_RADIUS, distance)
	return roundi(lerpf(Book.GRENADE.damage, 24.0, fade))


static func draw_round(canvas: Node2D, start: Vector2, tip: Vector2, axis: Vector2) -> void:
	var travel := start.distance_to(tip)
	canvas.draw_set_transform(tip, axis.angle())
	for i in range(8, 0, -1):
		var offset := i * 8.0
		if offset > travel:
			continue
		var puff := Vector2(-offset, sin((travel - offset) * 0.18) * 2.0)
		canvas.draw_circle(puff, 3.0 + i, Color("ffd291", 0.38 - i * .04), true, -1, true)
	var tail := Vector2(-minf(33.0, travel), 0)
	canvas.draw_line(tail, Vector2.ZERO, FIRE, 5, true)
	canvas.draw_line(tail * 0.68, Vector2.ZERO, HOT, 2, true)
	canvas.draw_circle(Vector2.ZERO, 11, Color("ffab3144"), true, -1, true)
	canvas.draw_circle(Vector2.ZERO, 7.5, INK, true, -1, true)
	canvas.draw_circle(Vector2.ZERO, 5.7, Color("c94816"), true, -1, true)
	canvas.draw_circle(Vector2(2,-1), 4, HOT, true, -1, true)
	canvas.draw_line(Vector2(-4,-5), Vector2(-4,5), Color("ffc64b"), 2.5, true)
	canvas.draw_set_transform(Vector2.ZERO)


static func draw_blast(canvas: Node2D, center: Vector2, age: float) -> void:
	var t := age / LIFE
	var front := 1.0 - pow(1.0 - minf(t * 2.5, 1.0), 3)
	var light := 1.0 - smoothstep(0.05, 0.49, t)
	var fade := 1.0 - smoothstep(0.25, 1.0, t)
	var radius := Book.BLAST_RADIUS * front
	if light > 0.0:
		canvas.draw_circle(center, radius, Color(FIRE, light * .16))
		# Broken ripples trace the leading edge of the pressure wave.
		for i in 5:
			var a := i * TAU / 5 + 0.22 * t
			canvas.draw_arc(center, radius, a, a + 1.05, 14, Color(HOT, light * .57), 1 + light * 3, true)
	# Overlapping curls of smoke. Light the edges facing the flash.
	for i in 12:
		var axis := Vector2.from_angle(i * 2.4)
		var drift := Vector2(0, -t * (42 + 7 * (i % 4)))
		var p := center + axis * (12.0 + (i % 4) * 14.0) * (front + t) + drift
		var size := (16 + 6 * (i % 4)) * (0.45 + front * 0.65) * (1.0 - 0.55 * t)
		var tint := Color("473441").lerp(Color("a83012"), light)
		var rim := Color("71555a").lerp(Color("ffb11e"), light)
		for curl in 3:
			var offset := axis.rotated((curl - 1) * 1.9) * size * 0.44
			var r := size * (0.72 - 0.08 * curl)
			canvas.draw_circle(p + offset, r + 1.6, Color(INK, fade * .79), true, -1, true)
			canvas.draw_circle(p + offset, r, Color(tint, fade), true, -1, true)
			canvas.draw_circle(p + offset - axis * r * .30, r * .67, Color(rim, fade * .81), true, -1, true)
	if light > 0.0:
		# Nested jagged silhouettes contract into the cooling smoke.
		var fire := PackedVector2Array()
		for i in 34:
			var ray := Vector2.from_angle(i * TAU / 34 + 0.048 * sin(i * 7.7))
			var reach := 0.26 if i % 2 else 0.72 + 0.30 * sin(i * 13.0)
			fire.append(ray * (17.0 + radius * reach) * sqrt(light))
		canvas.draw_colored_polygon(Transform2D(0, center) * fire, Color("da3710", light))
		canvas.draw_colored_polygon(Transform2D(0, center).scaled_local(Vector2.ONE * .84) * fire, Color("ffad16", light))
		canvas.draw_colored_polygon(Transform2D(0, center).scaled_local(Vector2.ONE * .64) * fire, Color(HOT, light))
	for i in 27:
		var ray := Vector2.from_angle(i * 2.4)
		var spark := center + ray * (radius * .44 + t * (65 + i % 7 * 17)) + Vector2.DOWN * 105 * t * t
		canvas.draw_line(spark - ray * (4 + i % 5 * 3) * fade, spark, Color(FIRE, fade), 2.8 * fade, true)
		canvas.draw_circle(spark, 1.45 * fade, Color(HOT, fade), true, -1, true)
