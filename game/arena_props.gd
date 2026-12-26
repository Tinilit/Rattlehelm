extends RefCounted
## Static set dressing is sorted with the actors. A break immediately retires
## both the target and its floor footprint. Fragments are effects only.
signal ammo_collected(kind: StringName)
signal broken(material: StringName, at: Vector2, direction: Vector2)

const Sweep := preload("res://game/blade_sweep.gd")
const Flight := preload("res://game/ranged_trajectory.gd")
const Plan := preload("res://game/depth_room.gd")
const AmmoDrop := preload("res://game/ammo_drop.gd")
const GoldPile := preload("res://game/gold_pile.gd")
const CASK := preload("res://content/rooms/watch_gate/cask.svg")
const URN := preload("res://content/rooms/watch_gate/reliquary.svg")
const PLACEMENT := [Vector2(295, 499), Vector2(468, 622), Vector2(1116, 514), Vector2(1020, 618)]
const HALF_SIZE := Vector2(32, 13)
const HEIGHT := 123.0

var _room: Node2D
var _items: Array[Sprite2D] = []
var _gold: Dictionary[int, GoldPile] = {}
var _drops: Dictionary[int, AmmoDrop] = {}
var _barrel_rewards: Dictionary[int, StringName] = {}
var _plan: Plan
var _parked: Array[Node2D] = []
var _indoors := false


func setup(room: Node2D) -> void:
	_room = room
	_grow(PLACEMENT.size())


func _grow(count: int) -> void:
	for index in range(_items.size(), count):
		var sprite := Sprite2D.new()
		sprite.texture = CASK if index % 2 == 0 else URN
		sprite.scale = Vector2.ONE * 0.5
		sprite.offset = Vector2(0, -116)
		sprite.position = Vector2.ZERO
		sprite.hide()
		_room.add_child(sprite)
		_items.append(sprite)
		if sprite.texture == URN:
			var pile := GoldPile.new()
			pile.position = sprite.position
			pile.hide()
			_room.add_child(pile)
			_gold[index] = pile
		else:
			var supply := AmmoDrop.new()
			supply.hide()
			_room.add_child(supply)
			_drops[index] = supply


func set_effects_enabled(enabled: bool) -> void:
	for index in _gold:
		_gold[index].set_sound_enabled(enabled)


func reset(enabled: bool, plan: Plan, equipped: Array) -> void:
	# Side encounters have their own chest. Leave broken barrels, loose
	# rounds and gold exactly where the player left them on the street.
	if plan.indoors:
		if not _indoors:
			for nodes: Array in [_items, _drops.values(), _gold.values()]:
				for node: Node2D in nodes:
					if node.visible:
						_parked.append(node)
						node.hide()
		_indoors = true
		return
	if _indoors:
		for node in _parked:
			node.visible = enabled
		_parked.clear()
		_indoors = false
		return
	var placement := PackedVector2Array(PLACEMENT) if plan.number == 1 else plan.props
	_grow(placement.size())
	# Returning through the west door must not reroll or duplicate supplies.
	if enabled and plan != _plan:
		_plan = plan
		_barrel_rewards.clear()
		var rng := RandomNumberGenerator.new()
		rng.seed = plan.room_seed ^ 0xA660
		for index in range(0, placement.size(), 2):
			var kind := AmmoDrop.roll(rng, AmmoDrop.BARREL_CHANCE, equipped)
			if not kind.is_empty():
				_barrel_rewards[index] = kind
	for index in _drops:
		_drops[index].hide()
	for i in _items.size():
		var item := _items[i]
		item.visible = enabled and i < placement.size()
		if item.visible:
			item.position = placement[i]
			item.reset_physics_interpolation()
		item.modulate = Color.WHITE
	for index in _gold:
		_gold[index].position = _items[index].position
		_gold[index].reset()


func advance_loot(delta: float, player: Vector2, can_collect := true) -> int:
	for index in _drops:
		var drop := _drops[index]
		if drop.visible and drop.advance(delta, player, can_collect):
			_barrel_rewards.erase(index)
			ammo_collected.emit(drop.kind)
	var collected := 0
	for index in _gold:
		if _gold[index].visible:
			collected += _gold[index].advance(delta, player, can_collect)
	return collected


func gold_piles() -> int:
	var count := 0
	for index in _gold:
		if _gold[index].available():
			count += 1
	return count


func update_visibility(player: Vector2) -> void:
	for item in _items:
		if not item.visible:
			continue
		var offset := item.position - player
		var overlap := (1.0 - smoothstep(18.0, 66.0, absf(offset.x))) * (1.0 - smoothstep(35.0, HEIGHT, offset.y))
		item.modulate.a = 1.0 - 0.65 * overlap if offset.y > 0 else 1.0


func footprints() -> Array[Rect2]:
	var boxes: Array[Rect2] = []
	for item in _items:
		if item.visible:
			boxes.append(Rect2(item.position - HALF_SIZE, HALF_SIZE * 2.0))
	return boxes


func sweep(origin: Vector2, previous: PackedVector2Array, current: PackedVector2Array) -> bool:
	var hit := false
	for i in _items.size():
		var item := _items[i]
		var offset := item.global_position - origin
		if not item.visible or absf(offset.y) > 31:
			continue
		for h: float in [34.0, 66.0, 90.0]:
			if Sweep.circle_intersects(item.global_position - Vector2(0, h), 34.0, previous, current):
				hit = break_object(i, offset.normalized()) or hit
				break
	return hit


func contact(height: float, start: Vector2, end: Vector2, radius: float, end_height := INF) -> Dictionary:
	var best := INF
	var target := 0
	var lane_end := end + Vector2(0, end_height - height) if is_finite(end_height) else end
	for i in _items.size():
		var item := _items[i]
		if not item.visible:
			continue
		var origin := item.global_position
		var span := Flight.depth_span(start, lane_end, height, origin.y, 28.0)
		var rect := Rect2(origin - Vector2(33, HEIGHT), Vector2(66, HEIGHT)).grow(radius)
		var edge := Flight.ray_interval(start, end - start, rect)
		var t := maxf(edge.x, span.x)
		if t <= minf(edge.y, span.y) and t < best:
			best = t
			# Non-negative hit indices belong to the encounter.
			target = -1 - i
	return {&"fraction": best, &"target": target}


func crash(point: Vector2, direction: Vector2) -> void:
	for i in _items.size():
		if _items[i].visible and _items[i].position.is_equal_approx(point):
			break_object(i, direction)
			return


func break_object(index: int, direction: Vector2) -> bool:
	if index < 0 or index >= _items.size() or not _items[index].visible:
		return false
	var item := _items[index]
	item.hide()
	if _gold.has(index):
		_gold[index].drop()
	elif _barrel_rewards.has(index):
		_drops[index].drop(_barrel_rewards[index], item.position)
	broken.emit(&"wood" if item.texture == CASK else &"ceramic", item.global_position - Vector2(0, 62), direction)
	return true
