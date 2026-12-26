extends Button
## A single touch target with the same palette and face as the restart prompt.

const TITLE := preload("res://ui/fonts/DisplaySerif.ttf")
const BRASS := Color("f4bc6f")
const EMBER := Color("ff9560")


func _ready() -> void:
	focus_mode = FOCUS_NONE
	mouse_filter = MOUSE_FILTER_STOP
	toggle_mode = true
	accessibility_name = "Autoplay"
	var idle := _frame(Color("1b1619f5"), BRASS)
	var active := _frame(Color("501f18f5"), EMBER)
	for state in [&"normal", &"hover"]:
		add_theme_stylebox_override(state, idle)
	for state in [&"pressed", &"hover_pressed"]:
		add_theme_stylebox_override(state, active)
	set_anchors_preset(PRESET_BOTTOM_RIGHT)
	get_window().size_changed.connect(_fit)
	_fit()


func _frame(fill: Color, edge: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(3)
	style.set_corner_radius_all(15)
	style.shadow_color = Color("0e0809ad")
	style.shadow_offset = Vector2(0, 4)
	style.shadow_size = 6
	return style


func _fit() -> void:
	# The letterboxed 16:9 canvas occupies much less of a vertical screen.
	var screen := get_window().size
	var extent := Vector2(360, 148) if screen.y > screen.x else Vector2(242, 96)
	offset_right = -25
	offset_bottom = -22
	offset_left = offset_right - extent.x
	offset_top = offset_bottom - extent.y


func _draw() -> void:
	var k := size.x / 242.0
	var center := Vector2(43.0 * k, size.y * 0.5)
	var accent := EMBER if button_pressed else BRASS
	draw_circle(center, 23.0 * k, accent, true, -1, true)
	draw_set_transform(center, 0, Vector2.ONE * k)
	if button_pressed:
		draw_rect(Rect2(-10, -10, 20, 20), Color("401b16"))
	else:
		var play := PackedVector2Array([Vector2(-7, -13), Vector2(14, 0), Vector2(-7, 13)])
		draw_colored_polygon(play, Color("201715"))
		play.append(play[0])
		draw_polyline(play, Color("201715"), 1.0, true)
	draw_set_transform(Vector2.ZERO)
	var label := "Stop auto" if button_pressed else "Autoplay"
	var pixels := roundi(29.0 * k)
	var baseline := center.y + (TITLE.get_ascent(pixels) - TITLE.get_descent(pixels)) * 0.5
	draw_string(TITLE, Vector2(72.0 * k, baseline), label, HORIZONTAL_ALIGNMENT_CENTER,
		155.0 * k, pixels, Color("ffedd2"))
