extends Node2D
## A reusable scrolling street or house with its own exits and loot.
const Plan := preload("res://game/depth_room.gd")
const Backdrop := preload("res://game/depth_backdrop.gd")
const Terrace := preload("res://game/market_terrace.gd")
const Door := preload("res://game/depth_door.gd")
const Encounter := preload("res://game/crypt_encounter.gd")
const Display := preload("res://game/house_display.gd")
const Merchant := preload("res://game/merchant.gd")
const Well := preload("res://game/mana_well.gd")
const HouseMarker := preload("res://game/house_marker.gd")
const Spike := preload("res://game/spike_trap.gd")
const LootChest := preload("res://game/loot_chest.gd")
const ROOM_CHEST := preload("res://game/LootChest.tscn")
const SPIKE_DAMAGE := 16
const FALL_DAMAGE := 24
const FALL_TIME := 0.46

var run_seed := randi()
var plan := Plan.new(1, run_seed)
var gate := Door.new()
var well := Well.new()
var display := Display.new()
var merchant := Merchant.new()
var marker := HouseMarker.new()
var traps: Array[Spike] = []
var room_chest: LootChest
var falling := false
var safe := Plan.ENTRY

var _background := Backdrop.new()
var _terraces: Array[Terrace] = []
var _upcoming: Plan
var _chest_plan: Plan
var _entry := Door.new()
var _camera: Camera2D
var _struck: Array[Dictionary] = []
var _fall_time := 0.0
var _start := Transform2D.IDENTITY
var _sink := Vector2.ZERO


func _ready() -> void:
	_camera = get_parent().get_node(^"Camera")
	add_child(_background)
	add_child(well)
	add_child(display)
	display.hide()
	add_child(merchant)
	merchant.hide()
	add_child(marker)
	well.hide()
	marker.hide()
	add_child(_entry)
	add_child(gate)


func configure(enabled: bool) -> void:
	visible = enabled
	for trap in traps:
		trap.hide()
	_configure_room_chest(enabled)
	_configure_terraces(enabled)
	if not enabled:
		return
	var crypt := get_parent()
	var walls := crypt.get_node(^"Walls")
	for id in [^"BackWall", ^"FrontEdge", ^"WestWall", ^"EastWall"]:
		var wall := walls.get_node(id) as CollisionShape2D
		if not wall.shape.resource_local_to_scene:
			wall.shape = wall.shape.duplicate()
			wall.shape.resource_local_to_scene = true
		var area := plan.bounds
		if id == ^"BackWall" or id == ^"FrontEdge":
			wall.shape.size.x = plan.width
			wall.position = Vector2(plan.width * 0.5, area.position.y - 25 if id == ^"BackWall" else area.end.y + 25)
		else:
			wall.shape.size.y = area.size.y + 50
			wall.position = Vector2(area.position.x - 36 if id == ^"WestWall" else area.end.x + 36, area.get_center().y)
	# Exactly one screen indoors. Restore the full side-scrolling range outside.
	var margin := (1280 - plan.width) / 2 if plan.indoors else 0
	_camera.limit_left = -margin
	_camera.limit_right = plan.width + margin
	_camera.limit_bottom = 940 if plan.combat_floor else 720
	_camera.position = Vector2(plan.entry.x if plan.indoors else 640, _camera_y(plan.entry.y))
	_camera.reset_smoothing()
	_camera.force_update_scroll()
	_background.setup(plan)
	well.position = plan.well
	well.visible = not plan.well.is_zero_approx()
	well.spent = plan.well_spent
	merchant.visible = plan.merchant
	display.configure(plan)
	marker.place(plan.house, plan.merchant_house, plan.watchman_house, plan.herbalist_house, plan.smithy_house)
	marker.visible = not plan.house.is_zero_approx() and (not plan.house_cleared or plan.merchant_house or plan.special_house)
	marker.unlocked = false
	if plan.indoors:
		_entry.hide()
	else:
		_entry.setup(Plan.BAY * 0.5, true)
	gate.setup(plan.exit.x, false, plan.indoors)
	if plan.merchant or display.visible:
		gate.advance(1.0, true)
	safe = plan.entry
	var rng := RandomNumberGenerator.new()
	rng.seed = plan.room_seed
	for i in plan.spikes.size():
		if i == traps.size():
			var trap := Spike.new()
			crypt.get_parent().add_child(trap)
			traps.append(trap)
			_struck.append({})
		traps[i].show()
		traps[i].configure(plan.spikes[i],rng.randf())
		_struck[i].clear()


func _configure_terraces(enabled: bool) -> void:
	# The yard sorts actors and scenery by their feet. Keep the two
	# parked stages' furniture separate, just like their treasure chests.
	for terrace in _terraces:
		terrace.hide()
	if not enabled:
		return
	for i in plan.barriers.size():
		if i == _terraces.size():
			var terrace := Terrace.new()
			get_parent().get_parent().add_child(terrace)
			_terraces.append(terrace)
		_terraces[i].place(plan.barriers[i], plan.indoors, plan.room_seed + i)


func _configure_room_chest(enabled: bool) -> void:
	if not enabled or plan.chest_reward.is_empty():
		if room_chest != null:
			room_chest.hide()
		return
	if room_chest == null:
		room_chest = ROOM_CHEST.instantiate() as LootChest
		room_chest.name = &"DepthChest"
		room_chest.hide()
		get_parent().get_parent().add_child(room_chest)
	if _chest_plan != plan:
		room_chest.place_room_chest(plan.chest_position, plan.chest_reward)
		_chest_plan = plan
	else:
		room_chest.show()


func start_run() -> void:
	_upcoming = null
	_chest_plan = null
	run_seed = randi()
	plan = Plan.new(1, run_seed)


func next() -> void:
	plan = _upcoming if _upcoming != null else Plan.new(plan.number + 1, run_seed)
	_upcoming = null
	configure(true)


func _camera_y(feet: float) -> float:
	if plan.indoors:
		return 510.0 if plan.combat_floor else 360.0
	return clampf(476.0 + (feet - Plan.ENTRY.y) * 0.34, 476.0, 578.0)


func advance(delta: float, player: EmberGuard, height: float, encounter: Encounter, alive: bool,
		focus_x := INF, focus_y := INF) -> void:
	var target := plan.exit.x if plan.indoors else clampf(focus_x if is_finite(focus_x) else player.position.x + 90.0, 640.0, plan.width - 640.0)
	var center_y := _camera_y(focus_y if is_finite(focus_y) else player.position.y)
	var goal := Vector2(target, center_y)
	if _camera.position != goal:
		var step := _camera.position.lerp(goal, 1.0 - exp(-10.0 * delta))
		_camera.position = goal if step.distance_squared_to(goal) < 0.0001 else step
	# Allow for camera shake and interpolation. Simulation and damage
	# clocks keep advancing even for scenery outside this view.
	var center := _camera.position.x
	_entry.visible = not plan.indoors and absf(_entry.position.x - center) < 840
	gate.visible = absf(gate.position.x - center) < 840
	if not plan.indoors:
		_entry.advance(delta, true)
	gate.advance(delta, encounter.cleared())
	marker.unlocked = encounter.cleared()
	display.advance(delta)
	if encounter.cleared() and not plan.indoors:
		if _upcoming == null:
			_upcoming = Plan.new(plan.number + 1, run_seed)
		encounter.prepare_slots(Encounter.BURST_SIZE if _upcoming.number == Plan.SECOND_PORTAL else _upcoming.enemies.size())
	var victims: Dictionary[int, Vector2]
	for i in plan.spikes.size():
		var trap := traps[i]
		trap.visible = absf(trap.position.x - center) < 780
		trap.advance(delta)
		if not trap.active():
			continue
		if victims.is_empty():
			victims = encounter.live_positions()
			if alive:
				victims[-1] = player.position
		for id in victims:
			if _struck[i].get(id,-1) == trap.cycle or not plan.spikes[i].has_point(victims[id]):
				continue
			var sign_x := signf(victims[id].x - plan.spikes[i].get_center().x)
			if encounter.trap_hit(id,SPIKE_DAMAGE,Vector2(sign_x,-0.3).normalized()):
				_struck[i][id] = trap.cycle
	if not alive or height > 0.0:
		return
	# Only record stable ground. A jump across a pit never changes the
	# rescue point until both boots are safely beyond its broken lip.
	for pit in plan.pits:
		if pit.has_point(player.position) and encounter.trap_hit(-1,FALL_DAMAGE):
			falling = true
			_fall_time = 0.0
			_start = player.transform
			_sink = pit.get_center() + Vector2(0,14)
			return
		if pit.grow(22).has_point(player.position):
			return
	for trap in plan.spikes:
		if trap.grow(12).has_point(player.position):
			return
	safe = player.position


func sink(delta: float, player: EmberGuard) -> void:
	_fall_time += delta
	var t := smoothstep(0.0,FALL_TIME,_fall_time)
	# The actor faces left by reflecting its local X basis. Replacing
	# scale alone would lose that reflection and turn the rig upside down.
	player.transform = _start.scaled_local(Vector2.ONE * (1.0 - 0.87*t))
	player.position = _start.origin.lerp(_sink, t)
	player.modulate.a = 1.0 - t*t
	if _fall_time >= FALL_TIME:
		end_fall(player)


func end_fall(player: EmberGuard) -> void:
	if falling:
		falling = false
		player.transform = _start
