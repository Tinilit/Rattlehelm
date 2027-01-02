extends Sprite2D
## The raven balances on the fork of the staff. Its perch and the point
## where spells leave the pendant use the same coordinates as the grip.

const ID := &"lich_54"
const FIT := {id = 54, body = Vector2(76, 43), arm = Vector2(31, 29), leg = Vector2(27, 27),
	head = 65.0, hips = 15.0, hem = 71.0, lean = 9.0, drag = 0.0, pace = 0.97}
const SHEET := preload("res://actors/undead/raven-lich.png")
const CELLS := {
	head = Rect2i(42, 36, 324, 344), torso = Rect2i(392, 34, 362, 368),
	skirt = Rect2i(778, 21, 320, 420), arm = Rect2i(78, 400, 227, 329),
	forearm = Rect2i(425, 447, 235, 271), reach = Rect2i(737, 464, 286, 195),
	thigh = Rect2i(94, 737, 190, 275), shin = Rect2i(461, 744, 153, 263),
	boot = Rect2i(748, 792, 255, 179), hand = Rect2i(1281, 706, 186, 156),
	crow = Rect2i(1266, 348, 243, 242),
}
const STAFF_GRIP := Vector2(55, 503)
const GEM := Vector2(223, 184)
const PERCH := Vector2(195, 58)
const STAFF_SCALE := 0.158
var _tilt := 0.0


static func _piece(cell: Image) -> Texture2D:
	cell.generate_mipmaps()
	return ImageTexture.create_from_image(cell)


static func read_sheet() -> Dictionary:
	# Build individual textures just once for the pooled actors. Separate
	# mip chains keep neighbouring parts out of the small silhouettes.
	var atlas := SHEET.get_image()
	var art := {}
	for id in CELLS:
		art[id] = _piece(atlas.get_region(CELLS[id]))
	# The fork extends to the right above the two smaller cells.
	var staff := Image.create_empty(288, 1024, false, Image.FORMAT_RGBA8)
	staff.blit_rect(atlas, Rect2i(1146, 0, 288, 342), Vector2i.ZERO)
	staff.blit_rect(atlas, Rect2i(1146, 342, 115, 682), Vector2i(0, 342))
	art.staff = _piece(staff)
	return art


func _init(bird: Texture2D = null) -> void:
	name = "PerchedRaven"
	texture = bird
	centered = false
	offset = Vector2(-131, -185)
	scale = Vector2.ONE * 0.97
	position = PERCH - STAFF_GRIP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func spell_origin() -> Vector2:
	return (get_parent() as Sprite2D).to_global(GEM - STAFF_GRIP)


func balance() -> void:
	# Keep both feet on the twig even when the caster falls or turns.
	var staff := get_parent() as Sprite2D
	var down := staff.global_transform.affine_inverse().basis_xform(Vector2.DOWN)
	rotation = Vector2.DOWN.angle_to(down) + _tilt


func cast_pose(pose: Dictionary, near: Vector2, far: Vector2, swing: float, weight: float, charge: float) -> void:
	# Draw the staff up, extend the empty claw on release, then settle.
	var lift := smoothstep(0.0, 0.83, charge)
	var thrust := smoothstep(0.76, 1.0, charge)
	var staff_angle := -76.0 + swing * 1.3 - lift * 8.0 + thrust * 12.0
	pose.far_grip = far + Vector2(12 + swing * 2.0 + lift * 12.0 + thrust * 10.0, 25 - weight * 1.6 - lift * 24.0)
	pose.far_weapon_deg = staff_angle
	pose.far_wrist_alignment = 0.0
	pose.near_grip = near + Vector2(48 + swing * 2.2 - lift * 10 + thrust * 23, 12 + weight * 2 + lift * 13 - thrust * 18)
	pose.near_hand_deg = -4.0 + weight * 3.5 + lift * 13.0 - thrust * 16.0
	pose.near_wrist_alignment = 0.0
	pose.pelvis_deg -= lift * 3.0
	pose.torso_deg += -lift * 5.0 + thrust * 8.0
	pose.head_deg = -3.0 + weight * 1.8 - lift * 6.0 + thrust * 8.0
	_tilt = deg_to_rad(weight * 2.0 + thrust * 9.0)
