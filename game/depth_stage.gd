extends Node2D
## One persistent stage, reused as the player travels through the citadel.
const Plan := preload("res://game/depth_room.gd")
const Backdrop := preload("res://game/depth_backdrop.gd")
const Door := preload("res://game/depth_door.gd")
const Encounter := preload("res://game/crypt_encounter.gd")
const Spike := preload("res://game/spike_trap.gd")
const SPIKE_DAMAGE := 16
const FALL_DAMAGE := 24
const FALL_TIME := 0.46

var run_seed := randi()
var plan := Plan.new(1, run_seed)
var gate := Door.new()
var traps: Array[Spike] = []
var falling := false
var safe := Plan.ENTRY

var _background := Backdrop.new()
var _entry := Door.new()
var _camera: Camera2D
var _struck: Array[Dictionary] = []
var _fall_time := 0.0
var _start := Transform2D.IDENTITY
var _sink := Vector2.ZERO


func _ready() -> void:
	_camera = get_parent().get_node(^"Camera")
	add_child(_background)
	add_child(_entry)
	add_child(gate)


func configure(enabled: bool) -> void:
	for trap in traps:
		trap.hide()
	if not enabled:
		return
	var crypt := get_parent()
	var walls := crypt.get_node(^"Walls")
	for id in [^"BackWall", ^"FrontEdge"]:
		var wall := walls.get_node(id) as CollisionShape2D
		if not wall.shape.resource_local_to_scene:
			wall.shape = wall.shape.duplicate()
			wall.shape.resource_local_to_scene = true
		wall.shape.size.x = plan.width
		wall.position.x = plan.width * 0.5
	walls.get_node(^"EastWall").position.x = plan.width - 58
	_camera.limit_right = plan.width
	_camera.position.x = 640
	_camera.reset_smoothing()
	_camera.force_update_scroll()
	_background.setup(plan)
	_entry.setup(Plan.BAY*0.5,true)
	gate.setup(plan.exit.x,false)
	safe = Plan.ENTRY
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


func next() -> void:
	plan = Plan.new(plan.number + 1,run_seed)
	configure(true)


func advance(delta: float, player: EmberGuard, height: float, encounter: Encounter, alive: bool) -> void:
	var target := clampf(player.position.x + 90.0, 640.0, plan.width - 640.0)
	_camera.position.x = lerpf(_camera.position.x, target, 1.0 - exp(-10.0*delta))
	_entry.advance(delta,true)
	gate.advance(delta,encounter.cleared())
	var victims: Dictionary[int, Vector2]
	for i in plan.spikes.size():
		var trap := traps[i]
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
