extends Node2D
## The art includes a shallow top and a vertical face in the same sprite.
## Split at the lip so widening the landing surface doesn't stretch the legs
## of a table or change the apparent height of the jump.
# Fraction of each image occupied by its lid, numbered as in content/platforms.
const SINGLE_TOP := [
	0.59, 0.24, 0.38, 0.27, 0.71, 0.38, 0.47, 0.40, 0.29, 0.25,
	0.19, 0.16, 0.21, 0.27, 0.13, 0.23, 0.20, 0.71, 0.24, 0.32,
]
# High and low pieces, respectively, for designs 21 through 48.
const PAIRED_TOP := [
	[0.19, 0.36], [0.16, 0.24], [0.12, 0.27], [0.18, 0.20], [0.23, 0.25],
	[0.14, 0.30], [0.17, 0.23], [0.14, 0.23], [0.22, 0.29], [0.14, 0.24],
	[0.12, 0.29], [0.15, 0.30], [0.10, 0.24], [0.12, 0.32], [0.13, 0.31],
	[0.12, 0.19], [0.13, 0.27], [0.12, 0.25], [0.12, 0.24], [0.13, 0.33],
	[0.10, 0.24], [0.10, 0.26], [0.11, 0.22], [0.13, 0.21], [0.10, 0.23],
	[0.10, 0.38], [0.11, 0.25], [0.11, 0.19],
]
const BOOT_OVERLAP := 7.0
# Extra room for the far boot and the transparent top of the artwork.
# Extend only the rear edge so the front lip and the base stay aligned.
const BACK_MARGIN := 12.0
var _surface: Rect2
var _image: Texture2D
var _rise: float
var _lip: float
var _finial: float


func place(box: Rect2, design: int, height: float) -> void:
	var size := "low" if height < 50 else "high"
	if design <= SINGLE_TOP.size():
		size = "solo"
		_lip = SINGLE_TOP[design - 1]
	else:
		_lip = PAIRED_TOP[design - 21][int(size == "low")]
	_image = load("res://content/platforms/%d_%s.png" % [design, size])
	# The brass knob on the round urn sits above the walkable lid.
	_finial = 38.0 if design == 46 and size == "low" else 0.0
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	# The back edge is the sort line. Match GuardWalkableArea's boot overlap
	# so the hero is in front even on the very first row of the platform.
	var width := box.size.x + 24
	position = Vector2(box.get_center().x, box.position.y - BOOT_OVERLAP)
	_surface = Rect2(-width * 0.5, -height, width, box.size.y + 2 * BOOT_OVERLAP)
	_rise = height
	show()
	queue_redraw()


func _draw() -> void:
	var base := _surface.end.y + _rise
	draw_set_transform(Vector2(0, base - 6), 0, Vector2(_surface.size.x * 0.52, 13))
	draw_circle(Vector2.ZERO, 1.0, Color("160f2068"), true, -1, true)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	var src := _image.get_size()
	var seam := roundf(src.y * _lip)
	var lid := _surface.grow_side(SIDE_TOP, BACK_MARGIN)
	if _finial > 0:
		var knob_height := _finial * lid.size.x / src.x
		draw_texture_rect_region(_image, Rect2(lid.position.x, lid.position.y - knob_height, lid.size.x, knob_height),
			Rect2(0, 0, src.x, _finial), Color("f9f2ea"))
	draw_texture_rect_region(_image, lid, Rect2(0, _finial, src.x, seam - _finial), Color("f9f2ea"))
	var face := Rect2(_surface.position.x, _surface.end.y, _surface.size.x, _rise)
	draw_texture_rect_region(_image, face, Rect2(0, seam, src.x, src.y - seam), Color("e4dae1"))
