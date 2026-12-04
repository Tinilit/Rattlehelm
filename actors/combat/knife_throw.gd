extends Node2D

const TIMING := preload("res://actors/combat/knife_throw_timing.gd")
const FLIGHT_TICKS := 20
const PIXELS_PER_TICK := 14.0
const TIP_DISTANCE := 23.0

class Flight:
	var source: Combatant
	var floor_point: Vector2
	var height: float
	var facing: int
	var age := 0

var _flights: Array[Flight] = []


func launch(source: Combatant, grip: Vector2, space: PhysicsDirectSpaceState2D) -> void:
	var origin := source.global_position
	var floor_point := Vector2(grip.x, origin.y)
	if not ContactResolver.clear_line(space, origin, floor_point):
		return
	var flight := Flight.new()
	flight.source = source
	flight.floor_point = floor_point
	flight.height = origin.y - grip.y
	flight.facing = source.facing
	_flights.append(flight)
	queue_redraw()


func advance(actors: Array[Combatant], space: PhysicsDirectSpaceState2D) -> Array[CombatContact]:
	var contacts: Array[CombatContact] = []
	if _flights.is_empty():
		return contacts
	for index in range(_flights.size() - 1, -1, -1):
		var flight := _flights[index]
		if not is_instance_valid(flight.source):
			_flights.remove_at(index)
			continue
		var step := Vector2(float(flight.facing) * PIXELS_PER_TICK, 0.0)
		var finish := flight.floor_point + step + Vector2(float(flight.facing) * TIP_DISTANCE, 0.0)
		var query := PhysicsRayQueryParameters2D.create(flight.floor_point, finish, CombatSpace.WALL_LAYER)
		query.hit_from_inside = true
		var wall := space.intersect_ray(query)
		var distance := flight.floor_point.distance_to(finish if wall.is_empty() else wall.position)
		var contact := _first_contact(flight, actors, distance)
		if contact != null:
			contacts.append(contact)
		flight.age += 1
		if contact != null or not wall.is_empty() or flight.age >= FLIGHT_TICKS:
			_flights.remove_at(index)
		else:
			flight.floor_point += step
	queue_redraw()
	return contacts


func _first_contact(flight: Flight, actors: Array[Combatant], distance: float) -> CombatContact:
	var target: Combatant
	var nearest := distance
	for actor: Combatant in actors:
		if actor.team == flight.source.team or actor.is_dead() or actor.protected_from(TIMING.ATTACK):
			continue
		var offset := actor.global_position - flight.floor_point
		if absf(offset.y) > TIMING.ATTACK.half_depth + actor.hurt_depth:
			continue
		if flight.height < actor.height + actor.hurt_floor or flight.height > actor.height + actor.hurt_ceiling:
			continue
		var forward := offset.x * flight.facing
		var entry := maxf(0.0, forward - actor.hurt_width)
		if forward + actor.hurt_width >= 0.0 and entry < nearest:
			nearest = entry
			target = actor
	if target == null:
		return null
	var contact := CombatContact.new()
	contact.source = flight.source
	contact.target = target
	contact.attack = TIMING.ATTACK
	contact.push = Vector2(float(flight.facing) * TIMING.ATTACK.knockback, 0.0)
	contact.floor_point = target.position
	contact.point = CombatSpace.project(flight.floor_point + Vector2(nearest * flight.facing, 0.0), flight.height)
	return contact


func _draw() -> void:
	for flight: Flight in _flights:
		var grip := to_local(CombatSpace.project(flight.floor_point, flight.height))
		draw_set_transform(grip, 0.0, Vector2(float(flight.facing), 1.0))
		draw_texture(TIMING.TEXTURE, -TIMING.GRIP)
