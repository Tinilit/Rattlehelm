extends RefCounted
## Static set dressing is sorted with the actors. A break immediately retires
## both the target and its floor footprint. Fragments are effects only.
signal powder_ignited(at: Vector2, shooter: int)
signal ammo_collected(kind: StringName, count: int)
signal broken(material: StringName, at: Vector2, direction: Vector2)

const Combat := preload("res://game/combat_contact.gd")
const Flame := preload("res://game/flame_stream.gd")
const Sweep := preload("res://game/blade_sweep.gd")
const Flight := preload("res://game/ranged_trajectory.gd")
const Plan := preload("res://game/depth_room.gd")
const AmmoDrop := preload("res://game/ammo_drop.gd")
const GoldPile := preload("res://game/gold_pile.gd")
const Search := preload("res://game/scenery_search.gd")
const CRATE := preload("res://content/rooms/watch_gate/crate.png")
const CASK := preload("res://content/rooms/watch_gate/cask.svg")
const POWDER := preload("res://content/rooms/watch_gate/powder-keg.svg")
const URN := preload("res://content/rooms/watch_gate/reliquary.png")
const STONE := preload("res://content/contracts/memorials.png")
const SHADOW := preload("res://actors/demon/art/aura.png")
const CONTAINERS := [CASK, URN, CRATE, URN]
# Upper row: cracked headstones. Lower row: permanent stone monuments.
const CARVINGS := [
	Rect2(74, 70, 256, 345), Rect2(455, 51, 242, 365),
	Rect2(827, 40, 262, 379), Rect2(1208, 97, 267, 318),
	Rect2(52, 514, 277, 471), Rect2(438, 504, 267, 483),
	Rect2(824, 500, 270, 487), Rect2(1223, 504, 248, 483),
]
const CARVING_HEIGHTS := [99, 103, 106, 92, 156, 164, 162, 152]
const PLACEMENT := [Vector2(295, 499), Vector2(468, 622), Vector2(1116, 514), Vector2(1020, 618)]
const HALF_SIZE := Vector2(32, 13)
# Model sizes are relative to the authored half-resolution hit silhouettes.
# The same factor drives drawing, movement and projectile collision.
const SIZE := {CASK: 0.86, POWDER: 0.86, URN: 0.74, CRATE: 0.78, STONE: 0.82}
const HEIGHT := 123.0
const HITBOX := Rect2(-33, -HEIGHT, 66, HEIGHT)
# Painted bodies relative to the floor anchor, excluding the ground shadows.
# The hoops and staves extend past the narrower footprint used for movement.
const SHOT_ZONES := {
	CASK: [Rect2(-44, -93, 88, 65), Rect2(-39, -115, 78, 110), Rect2(-26, -123, 52, 123)],
	URN: [Rect2(-39, -79, 78, 42), Rect2(-33, -95, 66, 69), Rect2(-25, -125, 50, 124)],
	CRATE: [Rect2(-45, -101, 76, 101), Rect2(-29, -118, 73, 105)],
	STONE: [Rect2(-35, -94, 70, 94), Rect2(-22, -118, 44, 118), Rect2(-43, -15, 86, 15)],
}
const SPELL_ZONES := [HITBOX]


class Prop extends Sprite2D:
	var shade: Sprite2D

	func container(art: Texture2D) -> void:
		region_enabled = false
		texture = art
		texture_filter = CanvasItem.TEXTURE_FILTER_PARENT_NODE
		scale = Vector2.ONE * 0.5 * SIZE[art]
		offset = Vector2(0, -116)
		if shade:
			shade.hide()

	func stone(cell: int) -> void:
		texture = STONE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		region_enabled = true
		region_filter_clip_enabled = true
		region_rect = CARVINGS[cell]
		scale = Vector2.ONE * CARVING_HEIGHTS[cell] / region_rect.size.y
		offset = Vector2(0, -0.5 * region_rect.size.y + 15)
		if not shade:
			shade = Sprite2D.new()
			shade.texture = SHADOW
			shade.show_behind_parent = true
			shade.modulate = Color("100c1ce8")
			add_child(shade)
		shade.scale = Vector2(1.7, 0.37) * region_rect.size.x / SHADOW.get_size()
		shade.show()


var search := Search.new()
var _room: Node2D
var _items: Array[Prop] = []
# Kept outside the loot and targeting lists, including Auto's breakable search.
var _monuments: Array[Prop] = []
var _gold: Dictionary[int, GoldPile] = {}
var _gold_owner: Dictionary[int, int] = {}
var _drops: Dictionary[int, AmmoDrop] = {}
var _barrel_rewards: Dictionary[int, StringName] = {}
var _plan: Plan
var _collected_gold := 0
var _parked: Array[Node2D] = []
var _indoors := false


func setup(room: Node2D) -> void:
	_room = room
	_room.add_child(search)
	search.configure(null)
	_grow(PLACEMENT.size())


func _grow(count: int) -> void:
	for index in range(_items.size(), count):
		var sprite := Prop.new()
		sprite.container(CONTAINERS[index % 4])
		sprite.hide()
		_room.add_child(sprite)
		_items.append(sprite)
		var pile := GoldPile.new()
		pile.hide()
		_room.add_child(pile)
		_gold[index] = pile
		if sprite.texture != URN:
			var supply := AmmoDrop.new()
			supply.hide()
			_room.add_child(supply)
			_drops[index] = supply


func set_effects_enabled(enabled: bool) -> void:
	for index in _gold:
		_gold[index].set_sound_enabled(enabled)


func reset(enabled: bool, plan: Plan, equipped: Array) -> void:
	search.configure(plan if enabled else null)
	# Side encounters have their own chest. Leave broken barrels, loose
	# rounds and gold exactly where the player left them on the street.
	if plan.indoors:
		if not _indoors:
			for nodes: Array in [_items, _monuments, _drops.values(), _gold.values()]:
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
	var placement := PackedVector2Array(PLACEMENT) if plan.has_portal else plan.props
	_grow(placement.size())
	for monument in _monuments:
		monument.hide()
	if enabled:
		for i in plan.monuments.size():
			if i == _monuments.size():
				var sprite := Prop.new()
				_room.add_child(sprite)
				_monuments.append(sprite)
			var monument := _monuments[i]
			monument.stone(4 + posmod(plan.room_seed + i, 4))
			monument.position = plan.monuments[i].get_center()
			monument.modulate = Color.WHITE
			monument.reset_physics_interpolation()
			monument.show()
	# Returning through the west door must not reroll or duplicate supplies.
	if enabled and plan != _plan:
		_plan = plan
		_collected_gold = 0
		_barrel_rewards.clear()
		var rng := RandomNumberGenerator.new()
		rng.seed = plan.room_seed ^ 0xA660
		for index in range(0, placement.size(), 2):
			var kind := AmmoDrop.roll(rng, AmmoDrop.BARREL_CHANCE, equipped)
			if not kind.is_empty():
				_barrel_rewards[index] = kind
	for index in _drops:
		_drops[index].hide()
	_gold_owner.clear()
	for i in _items.size():
		var item := _items[i]
		item.visible = enabled and i < placement.size()
		if item.visible:
			var art: Texture2D = CONTAINERS[i % 4]
			if art == CASK:
				# Stable on backtracking. Do not consume the loot or room RNG.
				var roll := posmod(hash(Vector3i(plan.room_seed, i, 714)), 10)
				item.container(POWDER if roll < 3 else CASK)
			elif plan.cemetery:
				item.stone(posmod(plan.room_seed + i - i / 4, 4))
			else:
				item.container(art)
			item.position = placement[i]
			item.reset_physics_interpolation()
		item.modulate = Color.WHITE
	for index in _gold:
		_gold[index].position = _items[index].position
		_gold[index].reset()


func _nearest_guest(point: Vector2, reach: Vector2, player: Vector2, can_collect: bool, guests: Dictionary) -> int:
	var winner := 0
	var best := ((player - point) / reach).length_squared() if can_collect else INF
	for slot: int in guests:
		var hero: Dictionary = guests[slot]
		if hero.health <= 0 or hero.motion.descent.active or hero.motion.visual_height() > 0.0:
			continue
		var offset: Vector2 = (hero.rig.position - point) / reach
		var distance := offset.length_squared()
		if distance <= 1.0 and distance < best:
			winner = slot
			best = distance
	return winner


# Negative slots are reserved for one shared relief pickup per ammo type.
# They use the same room lifetime and nearest-player collection as loot.
func resupply(gun: StringName, origin: Vector2, floor_area: GuardWalkableArea) -> void:
	var kind: StringName = AmmoDrop.GUNS.AMMO_TYPE[gun]
	var slot := -1 - AmmoDrop.TYPES.keys().find(kind)
	var minimum := AmmoDrop.GUNS.shot_cost(gun)
	if not _drops.has(slot):
		var drop := AmmoDrop.new()
		drop.hide()
		_room.add_child(drop)
		_drops[slot] = drop
	var supply := _drops[slot]
	if supply.visible:
		# The Railgun and Tesla share the same pickup, even if the Tesla
		# owner ran out first. Never leave less than one complete shot.
		supply.count = maxi(supply.count, minimum)
		return
	var fallback := Vector2.INF
	for offset in [Vector2(64, 0), Vector2(-64, 0), Vector2(0, 42), Vector2(0, -42), Vector2(64, 42),
			Vector2(-64, 42), Vector2(64, -42), Vector2(-64, -42), Vector2.ZERO]:
		var point: Vector2 = origin + offset
		if not floor_area.contains(point):
			continue
		if _plan.pits.any(func(pit: Rect2): return pit.grow(14).has_point(point)):
			continue
		if not fallback.is_finite():
			fallback = point
		# Keep distinct pickups legible when multiple ammo types run out.
		var open := true
		for index in _drops:
			if _drops[index].visible and point.distance_squared_to(_drops[index].position) < 38 * 38:
				open = false
				break
		if open:
			supply.drop(kind, point, minimum)
			return
	if fallback.is_finite():
		supply.drop(kind, fallback, minimum)


# Step each pickup once, even when several heroes cross it together.
func advance_loot(delta: float, player: Vector2, can_collect := true, guests := {}, pickup := Callable()) -> int:
	for index in _drops:
		var drop := _drops[index]
		if not drop.visible:
			continue
		var slot := _nearest_guest(drop.position, AmmoDrop.REACH, player, can_collect, guests)
		if drop.advance(delta, guests[slot].rig.position if slot else player, slot != 0 or can_collect):
			_barrel_rewards.erase(index)
			if slot:
				pickup.call(guests[slot], drop.kind, drop.count)
			else:
				ammo_collected.emit(drop.kind, drop.count)
	var collected := 0
	for index in _gold:
		var pile := _gold[index]
		if not pile.visible:
			continue
		# The coin flight follows the original collector even if another
		# hero steps closer during the last frames of the animation.
		var slot: int = _nearest_guest(pile.position, GoldPile.REACH, player, can_collect, guests) \
			if pile.available() else _gold_owner.get(index, 0)
		var coins := pile.advance(delta, guests[slot].rig.position if guests.has(slot) else player,
			slot != 0 or can_collect)
		if coins > 0:
			_collected_gold |= 1 << index
			_gold_owner[index] = slot
			if slot:
				pickup.call(guests[slot], &"gold", coins)
			else:
				collected += coins
	return collected


func loose_gold() -> PackedVector2Array:
	var points := PackedVector2Array()
	for index in _gold:
		if _gold[index].available():
			points.append(_gold[index].position)
	return points


func gold_piles() -> int:
	return loose_gold().size()


func update_visibility(player: Vector2) -> void:
	for item in _items:
		if item.visible:
			_fade(item, player, HEIGHT * SIZE[item.texture])
	for monument in _monuments:
		if monument.visible:
			_fade(monument, player, monument.region_rect.size.y * monument.scale.y)


func _fade(item: Prop, player: Vector2, height: float) -> void:
	var offset := item.position - player
	var overlap := (1.0 - smoothstep(18.0, 66.0, absf(offset.x))) * (1.0 - smoothstep(35.0, height, offset.y))
	item.modulate.a = 1.0 - 0.65 * overlap if offset.y > 0 else 1.0


func footprints() -> Array[Rect2]:
	var boxes: Array[Rect2] = []
	for item in _items:
		if item.visible:
			var half: Vector2 = HALF_SIZE * SIZE[item.texture]
			boxes.append(Rect2(item.position - half, half * 2.0))
	return boxes


func weapon_sweep(actor: EmberGuard, previous: PackedVector2Array, current: PackedVector2Array, shooter := 1) -> bool:
	var hit := sweep(actor.global_position, previous, current, shooter)
	if actor.titan_scale > 1.0:
		var project := Combat.titan_projection(actor)
		hit = sweep(actor.global_position, project * previous, project * current, shooter) or hit
	return hit


func sweep(origin: Vector2, previous: PackedVector2Array, current: PackedVector2Array, shooter := 1) -> bool:
	var hit := false
	for i in _items.size():
		var item := _items[i]
		var offset := item.global_position - origin
		if not item.visible or absf(offset.y) > 31:
			continue
		var factor: float = SIZE[item.texture]
		for h: float in [34.0, 66.0, 90.0]:
			if Sweep.circle_intersects(item.global_position - Vector2(0, h * factor), 34.0 * factor, previous, current):
				hit = break_object(i, offset.normalized(), shooter) or hit
				break
	return hit


# A bolt from a raised staff changes height along its path. A hovered
# container supplies a floor lane independent of the height of the pointer.
func lightning_target(cursor: Vector2) -> Dictionary:
	for index in _items.size():
		var item := _items[index]
		var origin := item.global_position
		if item.visible and HITBOX.has_point((cursor - origin) / SIZE[item.texture]):
			return {&"target": -1 - index, &"point": cursor, &"feet": origin}
	return {}


func contact(height: float, start: Vector2, end: Vector2, radius: float,
		end_height := INF, firearm := false) -> Dictionary:
	var best := INF
	var target := 0
	var lane_end := end + Vector2(0, end_height - height) if is_finite(end_height) else end
	var travel := end - start
	# Only test the detailed silhouette of props within this tick's sweep.
	var sweep_bounds := Rect2(start, travel).abs().grow(radius)
	for i in _items.size():
		var item := _items[i]
		if not item.visible:
			continue
		var origin := item.global_position
		if not sweep_bounds.intersects(Rect2(origin - Vector2(50, HEIGHT), Vector2(100, HEIGHT)), true):
			continue
		# Like shots against actors, gunfire follows the visible segment across lanes.
		var span := Vector2(0, 1) if firearm else Flight.depth_span(start, lane_end, height, origin.y, 28.0)
		if span.x > span.y:
			continue
		var zones: Array = SHOT_ZONES[CASK if item.texture == POWDER else item.texture] if firearm else SPELL_ZONES
		var factor: float = SIZE[item.texture]
		for zone: Rect2 in zones:
			var scaled := Rect2(zone.position * factor, zone.size * factor)
			var edge := Flight.ray_interval(start - origin, travel, scaled.grow(radius))
			var t := maxf(edge.x, span.x)
			if t <= minf(edge.y, span.y) and t < best:
				best = t
				# Non-negative hit indices belong to the encounter.
				target = -1 - i
	return {&"fraction": best, &"target": target}


func scorch(origin: Vector2, axis: Vector2, reach: float, shooter := 1) -> void:
	for i in _items.size():
		if not _items[i].visible:
			continue
		var factor: float = SIZE[_items[i].texture]
		for height: float in [30.0, 91.0]:
			if Flame.covers(_items[i].global_position - Vector2(0, height * factor), 33.0 * factor, origin, axis, reach):
				break_object(i, axis, shooter)
				break


func blast(origin: Vector2, radius: float, target: int, shooter := 1) -> void:
	for i in _items.size():
		var offset: Vector2 = _items[i].global_position + HITBOX.get_center() * SIZE[_items[i].texture] - origin
		if target == -1 - i or offset.length_squared() <= radius * radius:
			break_object(i, offset.normalized(), shooter)


func crash(point: Vector2, direction: Vector2) -> void:
	for i in _items.size():
		if _items[i].visible and _items[i].position.is_equal_approx(point):
			break_object(i, direction)
			return


func nearest_barrel(feet: Vector2) -> int:
	var best := 1.0
	var result := -1
	for i in _items.size():
		var item := _items[i]
		if item.visible and item.texture in [CASK, POWDER]:
			var distance := ((feet - item.position) / Vector2(94, 47)).length_squared()
			if distance <= best:
				best = distance
				result = i
	return result


func take_barrel(index: int) -> Sprite2D:
	var item := _items[index]
	item.hide()
	return item


func land_barrel(index: int, feet: Vector2, direction: Vector2, shooter: int) -> void:
	var item := _items[index]
	item.position = feet
	item.show()
	break_object(index, direction, shooter)


func break_object(index: int, direction: Vector2, shooter := 1) -> bool:
	if index < 0 or index >= _items.size() or not _items[index].visible:
		return false
	var item := _items[index]
	item.hide()
	if (_collected_gold & (1 << index)) == 0:
		_gold[index].position = item.position
		_gold[index].drop()
	if _barrel_rewards.has(index):
		_drops[index].drop(_barrel_rewards[index], item.position)
	var material := &"wood"
	if item.texture == STONE:
		material = &"stone"
	elif item.texture == URN:
		material = &"ceramic"
	broken.emit(material, item.global_position - Vector2(0, 62 * SIZE[item.texture]), direction)
	if item.texture == POWDER:
		powder_ignited.emit(item.global_position - Vector2(0, 56), shooter)
	return true
