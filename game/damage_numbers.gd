extends Node2D
## One draw list for every accepted hit, including overlapping cleaves and bursts.

const FONT := preload("res://ui/fonts/DisplaySerif.ttf")
const SIZE := 24
const LIMIT := 40
const LIFETIME := 0.74
const INK := Color("180f17")
const BONE := Color("fff1cd")
const GOLD := Color("ffc14b")
const RED := Color("ff5951")


class Hit:
	var text: String
	var color: Color
	var center: Vector2
	var width: float
	var age: float


var _live: Array[Hit] = []
var _pool: Array[Hit] = []


func clear() -> void:
	_pool.append_array(_live)
	_live.clear()
	queue_redraw()


func add(amount: int, at: Vector2, player := false) -> void:
	if amount <= 0 or not at.is_finite():
		return
	if _live.size() == LIMIT:
		_pool.append(_live.pop_front())
	var hit: Hit = _pool.pop_back() if not _pool.is_empty() else Hit.new()
	hit.text = ("−" if player else "") + str(amount)
	hit.color = RED if player else (GOLD if amount >= 20 else BONE)
	hit.width = FONT.get_string_size(hit.text, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x
	hit.center = _place(to_local(at), hit.width)
	hit.age = 0.0
	_live.append(hit)
	queue_redraw()


# Nearby hits fan out at birth and then rise at the same speed. No frame
# needs to search other actors, and a reused enemy slot cannot move a number.
func _place(anchor: Vector2, width: float) -> Vector2:
	var step := maxf(38.0, width + 14.0)
	for row in 5:
		for column in [0, 1, -1]:
			var point := anchor + Vector2(step * column, -32.0 * row)
			var free := true
			for other in _live:
				var gap := (point - other.center).abs()
				if gap.y < 29.0 and gap.x < (width + other.width) * 0.5 + 9.0:
					free = false
					break
			if free:
				return point
	return anchor


func advance(delta: float) -> void:
	if _live.is_empty():
		return
	for hit in _live:
		hit.age += delta
		hit.center.y -= delta * 101.0
	while not _live.is_empty() and _live.front().age >= LIFETIME:
		_pool.append(_live.pop_front())
	queue_redraw()


func _draw() -> void:
	for hit in _live:
		var alpha := 1.0 - smoothstep(0.47, LIFETIME, hit.age)
		var pop := 1.0 + 0.17 * (1.0 - smoothstep(0.04, 0.17, hit.age))
		var baseline := Vector2(-hit.width * 0.5, 8)
		draw_set_transform_matrix(Transform2D(Vector2(pop, 0), Vector2(-0.14, pop), hit.center.round()))
		draw_string_outline(FONT, baseline, hit.text, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, 4, Color(INK, alpha))
		draw_string(FONT, baseline + Vector2(0, 2), hit.text, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE,
			Color(0.5, 0.13, 0.05, alpha))
		draw_string(FONT, baseline, hit.text, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, Color(hit.color, alpha))
