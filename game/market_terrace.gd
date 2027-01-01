extends Node2D
## Map the painted lip to the front of the landing area. This also lets the
## same tall object serve as a shorter single step without moving its top.
# Fraction of each image occupied by its lid, numbered as in content/platforms.
const SINGLE_TOP := [
	0.59, 0.20, 0.32, 0.27, 0.71, 0.38, 0.47, 0.34, 0.29, 0.25,
	0.19, 0.16, 0.21, 0.27, 0.13, 0.23, 0.20, 0.71, 0.24, 0.32,
]
# High and low pieces, respectively, for designs 21 through 48.
const PAIRED_TOP := [
	[0.19, 0.36], [0.47, 0.67], [0.08, 0.27], [0.18, 0.71], [0.23, 0.25],
	[0.12, 0.30], [0.45, 0.23], [0.54, 0.23], [0.16, 0.19], [0.14, 0.67],
	[0.06, 0.56], [0.15, 0.67], [0.10, 0.53], [0.09, 0.32], [0.10, 0.31],
	[0.09, 0.51], [0.10, 0.27], [0.45, 0.52], [0.12, 0.24], [0.10, 0.33],
	[0.46, 0.72], [0.45, 0.73], [0.40, 0.62], [0.40, 0.61],
	[0.41, 0.59], [0.41, 0.66], [0.41, 0.54], [0.41, 0.50],
]
# Tops with curved rims, hanging cloth or straps are painted together with
# their bases so the details continue across the lip.
const MARKET_HIGH := {
	22: Rect2(10, 22, 351, 389), 27: Rect2(369, 25, 348, 386),
	28: Rect2(729, 9, 331, 407), 38: Rect2(1073, 25, 363, 386),
}
const MARKET_LOW := {
	22: Rect2(37, 431, 293, 335), 24: Rect2(376, 436, 316, 322),
	30: Rect2(728, 428, 324, 329), 32: Rect2(1093, 421, 318, 343),
	31: Rect2(13, 781, 340, 292), 33: Rect2(371, 780, 331, 290),
	36: Rect2(723, 781, 344, 290), 38: Rect2(1094, 778, 331, 294),
}
# Cemetery art is painted from above. Each sheet holds four designs.
# Bounds exclude transparent margins so boots sit on the painted lid.
const CRYPT_RECTS := [
	[Rect2(39, 8, 548, 602), Rect2(23, 26, 574, 534)],
	[Rect2(654, 15, 573, 601), Rect2(647, 27, 589, 526)],
	[Rect2(16, 643, 584, 589), Rect2(11, 643, 602, 583)],
	[Rect2(632, 641, 613, 596), Rect2(634, 650, 613, 563)],
	[Rect2(51, 14, 525, 570), Rect2(14, 19, 598, 589)],
	[Rect2(678, 14, 525, 571), Rect2(647, 15, 579, 608)],
	[Rect2(44, 641, 539, 598), Rect2(17, 649, 594, 568)],
	[Rect2(671, 641, 539, 596), Rect2(639, 643, 597, 574)],
]
# The old market counters only have a few rows of texture above their
# front edge. Fit a matching, fully painted surface above the original base.
const PLANKS := Rect2(27, 127, 833, 263)
const STUDDED := Rect2(914, 127, 832, 263)
const BRACED := Rect2(27, 534, 833, 263)
const METAL := Rect2(914, 535, 832, 262)
const WORKTOPS := {
	2: STUDDED, 8: PLANKS, 11: STUDDED, 12: STUDDED, 15: METAL,
	23: PLANKS, 26: PLANKS, 30: BRACED, 31: PLANKS, 32: STUDDED,
	33: BRACED, 34: METAL, 35: STUDDED, 36: STUDDED, 37: PLANKS,
	39: BRACED, 40: PLANKS,
}
const LOW_WORKTOPS := {27: PLANKS, 28: BRACED, 29: PLANKS}
const BOOT_OVERLAP := 7.0
# Extra room for the far boot and the transparent top of the artwork.
# Extend only the rear edge so the front lip and the base stay aligned.
const BACK_MARGIN := 12.0
var _surface: Rect2
var _image: Texture2D
var _rise: float
var _lip: float
var _region: Rect2
var _worktop: Texture2D
var _cap: Rect2
var _design: int


func place(box: Rect2, design: int, height: float) -> void:
	var size := "low" if height < 50 else "high"
	if design <= SINGLE_TOP.size():
		size = "solo"
		_lip = SINGLE_TOP[design - 1]
	else:
		_lip = PAIRED_TOP[design - 21][int(size == "low")]
	var market := MARKET_LOW if size == "low" else MARKET_HIGH
	if design >= 41:
		var sheet := 41 if design < 45 else 45
		_image = load("res://content/platforms/crypt_%d_%s.png" % [sheet, size])
		_region = CRYPT_RECTS[design - 41][int(size == "low")]
	elif market.has(design):
		_image = load("res://content/platforms/market_props.png")
		_region = market[design]
	else:
		_image = load("res://content/platforms/%d_%s.png" % [design, size])
		_region = Rect2(Vector2.ZERO, _image.get_size())
		# The apothecary sprite has stray pixels from the adjacent cell.
		if design == 36:
			_region = _region.grow_side(SIDE_LEFT, -11)
	_design = design
	_cap = (LOW_WORKTOPS if size == "low" else WORKTOPS).get(design, Rect2())
	_worktop = load("res://content/platforms/worktops.png") if _cap.has_area() else null
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	# The near edge occludes boots beside the platform. Sort just behind
	# the first walkable row in front of it, keeping the artwork in place.
	var width := box.size.x + 24
	var depth := box.size.y + 2 * BOOT_OVERLAP
	position = Vector2(box.get_center().x, box.end.y + BOOT_OVERLAP - 0.01)
	_surface = Rect2(-width * 0.5, -height - depth + 0.01, width, depth)
	_rise = height
	show()
	queue_redraw()


func _draw() -> void:
	var base := _surface.end.y + _rise
	draw_set_transform(Vector2(0, base - 6), 0, Vector2(_surface.size.x * 0.52, 13))
	draw_circle(Vector2.ZERO, 1.0, Color("160f2068"), true, -1, true)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	var seam := roundf(_region.size.y * _lip)
	var lid := _surface.grow_side(SIDE_TOP, BACK_MARGIN)
	var top := Rect2(_region.position, Vector2(_region.size.x, seam))
	var face := Rect2(_surface.position.x, _surface.end.y, _surface.size.x, _rise)
	if _worktop:
		# Keep the top centered over the foothold. Cart handles and the
		# horns of the anvils can extend beyond the sides of the base.
		match _design:
			8, 31: lid = lid.grow_individual(-lid.size.x * 0.08, 0, -lid.size.x * 0.08, 0)
			11: face = face.grow_side(SIDE_RIGHT, face.size.x * 0.26)
			15, 34:
				# The upper anvil has a second step just 14px to its left.
				face = face.grow_side(SIDE_LEFT, 14 if _design == 34 else face.size.x * 0.17)
				lid = lid.grow_side(SIDE_LEFT, -(lid.size.x - face.size.x * 0.78))
			29: lid = lid.grow_individual(-lid.size.x * 0.13, 0, -lid.size.x * 0.13, 0)
			36: lid = lid.grow_side(SIDE_LEFT, -lid.size.x * 0.045)
			40: face = face.grow_side(SIDE_RIGHT, face.size.x * 0.17)
	draw_texture_rect_region(_image, face, _region.grow_side(SIDE_TOP, -seam), Color.WHITE, false, false)
	if _worktop:
		draw_texture_rect_region(_worktop, lid.grow_side(SIDE_BOTTOM, 2), _cap)
		return
	# On shallow village sprites, keep the rear ink outline thin even when
	# the top is enlarged. Sample across the joins for continuous filtering.
	if seam < lid.size.y and _design not in [1, 4, 9, 10, 13, 14, 23, 24, 25, 26, 28, 30, 32, 34, 35, 39, 40]:
		var rim := minf(7, seam * 0.2)
		draw_texture_rect_region(_image, Rect2(lid.position, Vector2(lid.size.x, 2.5)),
			Rect2(top.position, Vector2(top.size.x, rim)), Color.WHITE, false, false)
		lid = lid.grow_side(SIDE_TOP, -2.5)
		top = top.grow_side(SIDE_TOP, -rim)
	draw_texture_rect_region(_image, lid, top, Color.WHITE, false, false)
