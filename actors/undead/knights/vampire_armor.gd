extends RefCounted
## Closed tournament armor (#97) and the bat guard's mail (#92).
## The paintings share the Smith rest pose, including shoulder pressure,
## the two hand sockets and the articulated boot mesh.
const Smith := preload("res://actors/ember_guard/smith_rig.gd")
const IDS := [&"vampire_92", &"vampire_97"]
const MAIL := preload("res://actors/undead/knights/bat-guard.png")
const LANCE := preload("res://actors/undead/knights/blood-lance.png")
const LIMBS := preload("res://actors/undead/knights/limbs.png")
const BOOT := preload("res://actors/undead/knights/greave.png")
const ARMS := preload("res://actors/undead/knights/arsenal.png")
const GLOVE := preload("res://actors/undead/knights/gauntlet.gdshader")
static var glove := ShaderMaterial.new()
static var _suits := {}
static var _shield := {
	texture = _cell(ARMS, Rect2(480, 288, 568, 732)),
	units_per_px = 0.142, pivot_px = Vector2(282, 325), end_px = Vector2(282, 18),
	brace = kneel,
	profile = &"none",
}
static var _blade := {
	texture = _cell(ARMS, Rect2(0, 0, 1536, 294)),
	units_per_px = 0.057, pivot_px = Vector2(242, 161), end_px = Vector2(1490, 160),
	hit_from_px = Vector2(420, 161), profile = &"sword",
}


static func _static_init() -> void:
	glove.shader = GLOVE


static func kneel(pose: Dictionary) -> void:
	# The front foot takes the weight before the knee folds onto the floor.
	# Only the shield's grip travels forward. Leave the sword behind its rim.
	var lift: float = pose.get(&"shield_lift", 0.0)
	pose.shield_grip = Vector2(30, 30).lerp(Vector2(47, 19), lift)
	if lift <= 0.0 or pose.has(&"hands_free"):
		return
	var step := smoothstep(0.0, 0.78, lift)
	var sink := smoothstep(0.12, 1.0, lift)
	pose.tabard_fold = sink
	pose.fit_standing_knees = false
	pose.support = &"far"
	pose.far_sole = pose.far_sole.lerp(Vector2(37, -2), step) - Vector2(0, 4.0 * sin(PI * step))
	pose.far_planted = step >= 1.0
	pose.near_sole = pose.near_sole.lerp(Vector2(-40, 0), sink)
	pose.near_foot_deg = 99.0 * sink
	pose.near_planted = false
	pose.pelvis = pose.pelvis.lerp(Vector2(-1, -30.5), sink)
	pose.torso_deg = lerpf(pose.torso_deg, 10.0, sink)
	pose.head_deg = lerpf(pose.head_deg, 4.0, sink)
	pose.pelvis_deg = lerpf(pose.pelvis_deg, 1.0, sink)


static func _cell(sheet: Texture2D, bounds: Rect2) -> AtlasTexture:
	var cell := AtlasTexture.new()
	cell.atlas = sheet
	cell.region = bounds
	cell.filter_clip = true
	return cell


static func weapons(necro: bool) -> Dictionary:
	var items := {&"oak_buckler": _shield}
	if necro:
		items[&"falchion"] = _blade
	return items


static func suit(id: StringName) -> Dictionary:
	if not _suits.has(id):
		_suits[id] = _fit(id == &"vampire_92")
	return _suits[id]


static func _fit(mail: bool) -> Dictionary:
	var parts := Smith.PARTS.duplicate()
	var sheet := MAIL if mail else LANCE
	var helmet := _cell(sheet, Rect2(64, 32, 520, 508))
	parts.head = {
		texture = helmet, units_per_px = 0.113 if mail else 0.107,
		pivot_px = Vector2(268, 427) if mail else Vector2(274, 430),
		end_px = Vector2(270, 200),
		contact_outline_px = [Vector2(74, 186), Vector2(143, 74), Vector2(255, 44),
			Vector2(370, 72), Vector2(452, 200), Vector2(438, 448), Vector2(120, 395)],
	}
	# Convert the original shoulder and neck sockets to the new paint space.
	var origin := Vector2(306, 571) if mail else Vector2(319, 561)
	var scale := Vector2(0.125, 0.092) if mail else Vector2(0.108, 0.100)
	var chest := {
		texture = _cell(sheet, Rect2(0, 540, 610, 650)), pivot_px = origin,
		units_per_px = scale.y, width_scale = scale.x / scale.y, sockets_px = {},
		contact_outline_px = [Vector2(110,130), Vector2(220,50), Vector2(410,50),
			Vector2(540,170), Vector2(539,565), Vector2(104,565)],
	}
	for socket in Smith.PARTS.torso.sockets_px:
		var delta: Vector2 = Smith.PARTS.torso.sockets_px[socket] - Smith.PARTS.torso.pivot_px
		chest.sockets_px[socket] = origin + delta * Smith.UNIT / scale
	chest.end_px = chest.sockets_px.neck
	parts.torso = chest
	parts.neck = Smith.PARTS.neck.merged({texture = null}, true)
	# Only the front of the belt is visible. The tabard follows the pelvis.
	parts.belt = {
		texture = _cell(sheet, Rect2(610, 564, 632, 684)),
		units_per_px = 0.113 if mail else 0.112,
		pivot_px = Vector2(297, 221) if mail else Vector2(318, 317),
	}
	var cap := _cell(sheet, Rect2(625, 56, 580, 460))
	parts.near_pauldron = {
		texture = cap, units_per_px = 0.085 if mail else 0.110,
		pivot_px = Vector2(290, 284) if mail else Vector2(302, 283),
	}
	parts.far_pauldron = {
		texture = cap, units_per_px = 0.072 if mail else 0.088,
		pivot_px = Vector2(234, 251) if mail else Vector2(234, 266),
	}
	var sleeve := _cell(LIMBS, Rect2(724, 604, 348, 602) if mail else Rect2(170, 30, 340, 526))
	var cuff := _cell(LIMBS, Rect2(728, 40, 344, 520))
	var thigh := _cell(LIMBS, Rect2(176, 590, 350, 620))
	for side in ["near", "far"]:
		parts[side + "_upper_arm"] = {
			texture = sleeve, pivot_px = Vector2(168, 114),
			end_px = Vector2(168, 452) if mail else Vector2(164, 407), width_scale = 1.18,
		}
		parts[side + "_forearm"] = {
			texture = cuff, pivot_px = Vector2(166, 89), end_px = Vector2(168, 437), width_scale = 1.38,
		}
		parts[side + "_thigh"] = {
			texture = thigh, pivot_px = Vector2(173, 138), end_px = Vector2(173, 482), width_scale = 1.32,
		}
		parts[side + "_lower_leg"] = _greave(side == "near")
	return parts


static func _greave(near: bool) -> Dictionary:
	# Keep ankle-to-ground and toe balance equal to Smith's normal stance.
	var rest: Dictionary = Smith.PARTS.near_lower_leg if near else Smith.PARTS.far_lower_leg
	var scale := 0.052
	var ankle := Vector2(378, 1148)
	var sole: Vector2 = ankle + (rest.sole_px - rest.end_px) * Smith.UNIT / scale
	return {
		texture = BOOT, units_per_px = scale, level_cuff = true,
		pivot_px = Vector2(486, 284), end_px = ankle,
		sole_px = sole, heel_px = Vector2(240, 1428), toe_px = Vector2(808, 1420),
		sole_outline_px = [Vector2(240, 1428), Vector2(330, 1443), Vector2(514, 1446), Vector2(707, 1441), Vector2(808, 1420)],
		contact_outline_px = [Vector2(240, 182), Vector2(710, 128), Vector2(800, 1396), Vector2(300, 1437)],
		shaft_width = 1.32,
	}
