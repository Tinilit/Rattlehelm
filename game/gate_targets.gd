extends RefCounted
## Destructible spell anchors share weapon traces without occupying a demon
## slot, incrementing the portal counter or granting execution rewards.
const Sweep := preload("res://game/blade_sweep.gd")
const Grenade := preload("res://game/grenade.gd")
const Flame := preload("res://game/flame_stream.gd")
const FIRST := 10000

var nodes := {}
var _next := FIRST
var _arena


func _init(arena) -> void:
	_arena = arena


func add(kind: StringName, point: Vector2, health: int, owner = null) -> void:
	var ring := kind == &"ring"
	var slot: int = owner.stats.get(&"slot", 1) if ring else 0
	nodes[_next] = {kind = kind, pos = point, hp = 1.0, health = health, max_hp = health,
		center = point - Vector2(0, 22 if ring else 48), radius = 33.0 if ring else 40.0,
		slot = slot, owner = owner, target = point, age = 0.0, last = {}}
	_next += 1
	if ring:
		owner.motion.break_dash()
		owner.motion.rooted = true


func remove(id: int) -> void:
	var node: Dictionary = nodes[id]
	if node.owner != null:
		node.owner.motion.rooted = false
	nodes.erase(id)


func clear() -> void:
	for id in nodes.keys():
		remove(id)


func advance(delta: float) -> void:
	for id in nodes.keys():
		var node: Dictionary = nodes[id]
		var victim = node.owner
		if victim == null:
			continue
		if not victim in _arena._party or victim.health <= 0:
			remove(id)
			continue
		node.age += delta
		node.target = victim.rig.get_part(&"pelvis").global_position
		var rescuer := false
		for member in _arena._party:
			if member != victim and member.health > 0:
				rescuer = true
				break
		# A fallen or disconnected partner must not leave a permanent root.
		if not rescuer and node.age >= 5.0 - 0.000001:
			remove(id)


func available(id: int, slot: int) -> bool:
	return nodes.has(id) and nodes[id].slot != slot


func hit(id: int, hero, amount: int) -> bool:
	if amount <= 0 or not available(id, hero.stats.get(&"slot", 1)):
		return false
	var node: Dictionary = nodes[id]
	node.health -= amount
	node.hp = maxf(0.0, float(node.health) / node.max_hp)
	_arena.feedback.emit(&"heavy" if node.health <= 0 else &"armour", node.center, Vector2.UP)
	if node.health <= 0:
		remove(id)
	return true


func sweep(hero, serial: int, a: PackedVector2Array, b: PackedVector2Array, damage: int) -> Vector2:
	var first := Vector2.INF
	for id in nodes.keys():
		var node: Dictionary = nodes[id]
		if node.last.get(hero.id, -1) == serial or absf(hero.rig.position.y - node.pos.y) > 48:
			continue
		# A chest-high horizontal cut also severs the upright length of chain.
		var contact: Vector2 = node.center
		var span := 68.0 if node.kind == &"ring" else 34.0
		contact.y = clampf(b[1].y, node.center.y - span, node.center.y)
		if Sweep.circle_intersects(contact, node.radius, a, b) and hit(id, hero, damage):
			node.last[hero.id] = serial
			first = contact
	return first


func trace(a: Vector2, b: Vector2, radius: float, slot: int, stop: float, hits := {}) -> Dictionary:
	var first := INF
	var target := -1
	for id in nodes:
		var node: Dictionary = nodes[id]
		if slot == node.slot:
			continue
		var t := Sweep.circle_fraction(node.center, node.radius + radius, a, b)
		if node.kind == &"ring":
			t = minf(t, Sweep.circle_fraction(node.center + Vector2.UP * 46, 25 + radius, a, b))
		if t < stop:
			hits[id] = a.lerp(b, t)
			if t < first:
				first = t
				target = id
	return {fraction = first, target = target}


func scorch(contacts: PackedInt32Array, source: Vector2, axis: Vector2, reach: float) -> void:
	for id in nodes:
		var node: Dictionary = nodes[id]
		if Flame.covers(node.center, node.radius, source, axis, reach):
			contacts.append(id)


func detonate(hero, point: Vector2, direct: int, radius := Grenade.Book.BLAST_RADIUS, power: int = Grenade.Book.GRENADE.damage) -> void:
	for id in nodes.keys():
		hit(id, hero, Grenade.damage(point.distance_to(nodes[id].center), direct == id, radius, power))
