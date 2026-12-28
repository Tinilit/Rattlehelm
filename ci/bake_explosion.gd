extends SceneTree
## Run with a rendering driver from the project root after changing the
## explosion artwork. Only the resulting atlas is included in the Web export.
const Book := preload("res://game/spell_book.gd")
const Grenade := preload("res://game/grenade.gd")
const INK := Grenade.INK
const FIRE := Grenade.FIRE
const HOT := Grenade.HOT
const LIFE := Grenade.LIFE
const CELL := Grenade.CELL
const GRID := Grenade.GRID
const WIDTH := Grenade.WIDTH
var frame: int
var painter := Node2D.new()


func _initialize() -> void:
	_bake.call_deferred()


func _bake() -> void:
	var surface := SubViewport.new()
	surface.size = Vector2i.ONE * CELL
	surface.transparent_bg = true
	surface.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(surface)
	surface.add_child(painter)
	painter.position = Vector2.ONE * CELL / 2.0
	painter.scale = Vector2.ONE * CELL / WIDTH
	painter.draw.connect(func(): draw_blast(painter, Vector2.ZERO, LIFE * (frame + 0.5) / (GRID * GRID)))
	var atlas := Image.create_empty(CELL * GRID, CELL * GRID, false, Image.FORMAT_RGBA8)
	for i in GRID * GRID:
		frame = i
		painter.queue_redraw()
		await RenderingServer.frame_post_draw
		var tile := surface.get_texture().get_image()
		# The framebuffer has premultiplied alpha. Restore straight alpha for the sprite.
		for y in CELL:
			for x in CELL:
				var pixel := tile.get_pixel(x, y)
				if pixel.a > 0.0 and pixel.a < 1.0:
					tile.set_pixel(x, y, Color(pixel / pixel.a, pixel.a))
		atlas.blit_rect(tile, Rect2i(Vector2i.ZERO, surface.size), Vector2i(i % GRID, i / GRID) * CELL)
	quit(atlas.save_png("res://content/effects/explosion.png"))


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
