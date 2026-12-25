extends Node2D
## A small, world-space execution cue. Kept outside the mirrored actor skeleton.


var button_label := "F"


func _draw() -> void:
	var diamond := PackedVector2Array([Vector2(0, -13), Vector2(11, 0), Vector2(0, 13), Vector2(-11, 0)])
	draw_colored_polygon(diamond, Color("4a121b"))
	diamond.append(diamond[0])
	draw_polyline(diamond, Color("ff995b"), 1.5, true)
	draw_string(ThemeDB.fallback_font, Vector2(-10, 4), button_label, HORIZONTAL_ALIGNMENT_CENTER, 20, 12,
		Color("fff0c6"))
