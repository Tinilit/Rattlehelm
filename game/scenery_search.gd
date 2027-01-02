extends Node2D
## Search sites belong to the painting. Interact at the curb directly
## below a glint. The player's feet never need to leave the walkable floor.

const Backdrop := preload("res://game/depth_backdrop.gd")
const GuildHall := preload("res://game/guild_hall.gd")
const Plan := preload("res://game/depth_room.gd")
const REACH := Vector2(82, 60)
const RESOURCES := [&"ingot", &"powder", &"casings", &"sage", &"mint", &"yarrow"]
# Enough for one of each staff if the party searches all four streets.
# The room seed swaps the two sites. Empty entries use the ordinary roll.
const EARLY_SUPPLIES := [
	[&"ingot", &""], [&"sage", &""], [&"ingot", &"ruby"], [&"ingot", &"crystal"],
]
# Positions in the artwork, before fitting it to the curb. The two maps
# use separate references so changing the room framing also moves the glints.
const STREET_SIZE := Vector2(1902, 827)
const STREET_SITES := {
	"lantern-row": [Vector2(657, 679), Vector2(1494, 601)],
	"smithy": [Vector2(590, 571), Vector2(1399, 651)],
	"herbs": [Vector2(465, 653), Vector2(1512, 604)],
	"nets": [Vector2(594, 669), Vector2(1352, 607)],
	"coal": [Vector2(523, 641), Vector2(1572, 657)],
	"linen": [Vector2(465, 585), Vector2(1385, 608)],
	"ink": [Vector2(425, 613), Vector2(1534, 682)],
	"hops": [Vector2(440, 625), Vector2(1691, 640)],
	"roots": [Vector2(506, 511), Vector2(1317, 678)],
	"staves": [Vector2(611, 557), Vector2(1308, 596)],
	"fiddle": [Vector2(424, 664), Vector2(1477, 613)],
	"thicket": [Vector2(405, 478), Vector2(1557, 576)],
}
const HOME_SIZE := Vector2(1921, 819)
const HOME_SITES := {
	"hearth": [Vector2(385, 581), Vector2(1791, 378)],
	"herbs": [Vector2(271, 570), Vector2(554, 425)],
	"nets": [Vector2(389, 475), Vector2(1382, 658)],
	"coal": [Vector2(519, 321), Vector2(1409, 314)],
	"linen": [Vector2(584, 619), Vector2(1410, 646)],
	"ink": [Vector2(391, 543), Vector2(1431, 384)],
	"hops": [Vector2(426, 517), Vector2(1418, 497)],
	"roots": [Vector2(344, 530), Vector2(1422, 352)],
	"staves": [Vector2(493, 510), Vector2(1810, 625)],
	"fiddle": [Vector2(405, 453), Vector2(1801, 291)],
	"thicket": [Vector2(168, 441), Vector2(1421, 452)],
}
# The trader occupies the right bay. Use another item to the left of
# the arch in his houses, leaving the entire approach clear for trading.
const SHOP_ALTERNATES := {
	"hearth": Vector2(89, 682), "nets": Vector2(150, 706),
	"coal": Vector2(95, 649), "linen": Vector2(86, 660),
	"ink": Vector2(148, 538), "hops": Vector2(180, 712),
	"roots": Vector2(136, 535), "staves": Vector2(138, 520),
	"fiddle": Vector2(165, 716), "thicket": Vector2(453, 227),
}
const GLINT := [
	Vector2(0, -10), Vector2(2, -2), Vector2(8, 0), Vector2(2, 2),
	Vector2(0, 10), Vector2(-2, 2), Vector2(-8, 0), Vector2(-2, -2),
]

var _plan: Plan
var _sites := PackedVector2Array()
var _square_taken := 0
var _square_seed := randi()
var _clock := 0.0
var _highlight := -1


func start_run() -> void:
	_square_seed = randi()
	_square_taken = 0


func configure(plan: Plan) -> void:
	_plan = plan
	_highlight = -1
	if plan == null:
		_sites = PackedVector2Array(GuildHall.SITES)
	elif plan.church:
		# The altar and priest each have their own interaction on F.
		_sites.clear()
	elif plan.church_house and not plan.cemetery:
		_sites = PackedVector2Array([Vector2(plan.house.x - 162, 431), Vector2(plan.house.x + 155, 436)])
	elif plan.cemetery:
		if plan.indoors:
			# Leave the door and the shopkeeper free for their own F interactions.
			_sites = PackedVector2Array([Vector2(103, 391), Vector2(311, 398)])
		else:
			_sites = PackedVector2Array([Vector2(394, 434), Vector2(808, 427)])
	else:
		var painting := Backdrop.painting(plan)
		var wall := Backdrop.wall(plan)
		var reference := HOME_SIZE if plan.indoors else STREET_SIZE
		var points: Array = HOME_SITES[painting] if plan.indoors else STREET_SITES[painting]
		_sites.clear()
		for i in points.size():
			var point: Vector2 = points[i]
			if plan.merchant and i == 1:
				point = SHOP_ALTERNATES.get(painting, point)
			_sites.append((wall.position + point * wall.size / reference).round())
	queue_redraw()


func _spent(index: int) -> bool:
	var taken := _square_taken if _plan == null else _plan.searches_taken
	return (taken & (1 << index)) != 0


func _closest(feet: Vector2) -> int:
	var nearest := -1
	var best := 1.0
	for i in _sites.size():
		if _spent(i):
			continue
		var offset := feet - Vector2(_sites[i].x, 491)
		var distance := (offset / REACH).length_squared()
		if distance <= best:
			nearest = i
			best = distance
	return nearest


func nearby(feet: Vector2) -> bool:
	return _closest(feet) >= 0


func facing(feet: Vector2, fallback: int) -> int:
	var i := _closest(feet)
	if i < 0:
		return 0
	var dx := _sites[i].x - feet.x
	return fallback if absf(dx) < 1.0 else signi(roundi(dx))


func take(feet: Vector2) -> Dictionary:
	var i := _closest(feet)
	if i < 0:
		return {}
	if _plan == null:
		_square_taken |= 1 << i
	else:
		_plan.searches_taken |= 1 << i
	queue_redraw()
	if _plan != null and _plan.number in range(1, EARLY_SUPPLIES.size() + 1):
		var slot := i ^ (_plan.room_seed & 1)
		var supply: StringName = EARLY_SUPPLIES[_plan.number - 1][slot]
		if not supply.is_empty():
			return {"id": supply, "amount": 2 if supply == &"ingot" else 1}
	# Local rolls keep room generation and combat crits independent of visits.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(_square_seed if _plan == null else _plan.room_seed, i))
	var gem := rng.randf()
	if gem < 0.05:
		return {"id": &"ruby" if gem < 0.025 else &"crystal", "amount": 1}
	var id: StringName = RESOURCES[rng.randi_range(0, RESOURCES.size() - 1)]
	return {"id": id, "amount": rng.randi_range(1, 4 if id == &"casings" else 2)}


func advance(delta: float, feet: Vector2, enabled: bool) -> void:
	visible = enabled
	if not enabled:
		return
	var previous := _clock
	_clock += delta
	var index := _closest(feet)
	if index != _highlight or int(_clock * 15) != int(previous * 15):
		_highlight = index
		queue_redraw()


func _draw() -> void:
	for i in _sites.size():
		if _spent(i):
			continue
		var size := 1.0 + 0.24 * sin(_clock * 4.5 + i * PI)
		draw_set_transform(_sites[i], 0, Vector2.ONE * size)
		draw_circle(Vector2.ZERO, 14, Color("ffae351d"))
		draw_circle(Vector2.ZERO, 9, Color("ffb1324d"))
		draw_colored_polygon(PackedVector2Array(GLINT), Color("fff5b8"))
		if _highlight == i:
			draw_arc(Vector2.ZERO, 13, 0, TAU, 28, Color("ffdb75"), 1.5, true)
