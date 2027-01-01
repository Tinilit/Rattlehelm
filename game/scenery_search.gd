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
# Painted world coordinates in each district. Two outdoor sites, then two
# indoor ones. Use the curb projection for the prompt, the art for the glint.
const SITES := {
	"herbs": [Vector2(279, 353), Vector2(1584, 327), Vector2(622, 372), Vector2(771, 267)],
	"nets": [Vector2(266, 402), Vector2(1482, 412), Vector2(659, 264), Vector2(1241, 315)],
	"coal": [Vector2(497, 391), Vector2(1304, 435), Vector2(669, 416), Vector2(1594, 399)],
	"linen": [Vector2(494, 408), Vector2(1600, 362), Vector2(728, 400), Vector2(1336, 400)],
	"ink": [Vector2(403, 410), Vector2(1517, 398), Vector2(362, 371), Vector2(1203, 411)],
	"hops": [Vector2(386, 349), Vector2(1364, 423), Vector2(725, 367), Vector2(1321, 347)],
	"roots": [Vector2(588, 327), Vector2(1276, 412), Vector2(390, 388), Vector2(1262, 252)],
	"staves": [Vector2(809, 360), Vector2(1433, 386), Vector2(638, 394), Vector2(1234, 392)],
	"fiddle": [Vector2(629, 363), Vector2(1628, 359), Vector2(663, 369), Vector2(1296, 369)],
	"thicket": [Vector2(425, 328), Vector2(1293, 339), Vector2(467, 292), Vector2(1584, 410)],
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
	elif plan.smithy:
		# Tool pail and anvil in the smithy's alternate crop, clear of the armor stand.
		_sites = PackedVector2Array([Vector2(94, 408), Vector2(663, 351)])
	elif plan.scenery >= 0:
		var id: String = Plan.DISTRICTS[plan.scenery].id
		var sites: Array = SITES[id]
		var start := 2 if plan.indoors else 0
		_sites = PackedVector2Array([sites[start], sites[start + 1]])
		if plan.has_portal:
			# The painting moves with the doorway to clear the boss chest.
			for i in 2:
				_sites[i].x += plan.house.x - Plan.HOUSE_X
		if plan.indoors:
			# The original measurements are on a 2172-wide painting offset by -54.
			# Both searchable objects in the herbalist painting share the left wall.
			for i in 2:
				var panel := 0 if id == "herbs" else i
				_sites[i].x += 54 + panel * plan.width * 0.5 - Backdrop.HOME_CUTS[id][panel]
	elif plan.indoors:
		_sites = PackedVector2Array([Vector2(110, 438), Vector2(792, 424)])
	elif plan.theme % 2 != 0:
		var shift := plan.house.x - Plan.YARD_HOUSE.x
		_sites = PackedVector2Array([Vector2(550 + shift, 439), Vector2(742 + shift, 364)])
	else:
		var apples := 1277 if absf(plan.well.x - 1460) < 180 else 1318
		_sites = PackedVector2Array([Vector2(868, 412), Vector2(apples, 373)])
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
