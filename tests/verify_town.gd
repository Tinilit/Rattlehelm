extends SceneTree
## Play the same side encounter from both the training square and a generated street.
const MAIN := preload("res://game/Main.tscn")
const Plan := preload("res://game/depth_room.gd")
const Backdrop := preload("res://game/depth_backdrop.gd")
const FINISH := {&"damage": 1000, &"reaction": &"hit_reaction"}
var yard
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _step(frames: int) -> void:
	for i in frames:
		yard.tick(1.0 / 60.0, Vector2.ZERO, false)


func _clear() -> void:
	for id in yard._encounter.live_positions():
		yard._encounter.spell_hit(id, FINISH, Vector2.RIGHT)
	_step(90)


func _house() -> void:
	var street = yard._stage
	var encounter = yard._encounter
	var remaining: int = yard.mana
	_check(yard.request_passage(), "Enter the marked house")
	_step(15)
	_check(yard._stage.plan.indoors and yard._encounter.living_count() == 4
		and not yard._encounter._portal.visible and not street.visible, "A fresh indoor patrol replaces the street")
	_check(yard._encounter.snapshot()[1].outfit == &"summoner", "A summoner guards the house")
	_check(yard._props.footprints().is_empty(), "No street props block the house")
	_check(not yard.request_passage(), "No shortcut through the indoor spawn")
	var box = yard._active_chest()
	yard.guard.position = box.position + Vector2(-65, 0)
	_check(not yard.request_chest(), "The patrol guards the house reward")
	yard.guard.position = yard._stage.plan.exit
	_check(not yard.request_passage(), "No leaving through the locked gate")
	_clear()
	yard.guard.position = box.position + Vector2(-65, 0)
	_check(yard.request_chest(), "Clearing the house unlocks the reward")
	_step(120)
	_check(not box.has_loot(), "The reward is collected")
	yard.guard.position = yard._stage.plan.exit
	_check(yard.request_passage(), "Return through the open gate")
	_step(2)
	_check(yard._stage == street and yard._encounter == encounter and not box.visible,
		"Return to the same street with the interior and its chest retired")
	_check(not yard._near_house() and yard.mana == remaining, "No repeated house or mana refill on return")


func _run() -> void:
	seed(29)
	yard = MAIN.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_combat_effects(false)
	yard._stage.run_seed = 29
	yard.mana = 17
	yard.guard.position = Plan.YARD_HOUSE
	_house()
	_check(not yard._in_crypt and not yard._yard_marker.visible, "Outside the workshop again")
	yard.guard.position = yard.YARD_DOOR
	_check(yard.request_passage() and yard._encounter.progress().portal_room, "First street still has its portal")
	var well = yard._stage.well
	_check(not yard._near_well(), "Well out of reach from the entrance")
	yard.guard.position = well.position + Vector2(0, 60)
	yard.refill_mana()
	_check(yard.request_passage() and not well.spent, "A full pool keeps the well available")
	yard.mana = 3
	_step(2)
	_check(yard.mana == 3 and yard._passage.visible, "Walking by the well does not consume it")
	yard._passage.pressed.emit()
	_check(yard.mana == 90 and well.spent and not yard._near_well(), "A drink fills all three segments")
	yard.mana = 5
	yard.guard.position = Plan.ENTRY
	_check(yard.request_passage() and yard.request_passage(), "Revisit the first street")
	yard.guard.position = well.position + Vector2(0, 60)
	_check(not yard.request_passage() and well.spent and yard.mana == 5, "No duplicate drinks by re-entry")
	yard._next_room()
	_check(yard._encounter.snapshot()[1].outfit == &"summoner", "Street patrols include a summoner")
	yard.guard.position = yard._stage.plan.house
	_check(yard._stage.marker.position == Vector2(yard.guard.position.x, Backdrop.DOOR_CROWN),
		"Street marker sits above the actual entrance")
	_check(not yard.request_passage(), "House locked while the patrol lives")
	_clear()
	var outside = yard._active_chest()
	var props = yard._props.footprints()
	_check(outside.has_loot() and not props.is_empty() and yard._stage.marker.unlocked, "Outside loot and house available")
	_house()
	_check(yard._encounter.cleared() and yard._stage.plan.number == 2 and yard._stage.gate.lift == 1.0
		and yard._props.footprints() == props and outside.has_loot(), "Street props, unclaimed loot and open exit preserved")
	yard.guard.position = yard._stage.plan.exit
	_check(yard.request_passage() and yard._stage.plan.number == 3, "Continue to the next street")
	yard.free()
	_touch_route()
	print("Town failures: %d" % failures)
	quit(int(failures != 0))


func _touch_route() -> void:
	yard = MAIN.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_combat_effects(false)
	yard._enable_touch()
	var marker = yard._yard_marker
	var sill := Vector2(Plan.YARD_HOUSE.x, Backdrop.CURB)
	_check(marker.position.x == sill.x and marker.hit_test(Vector2.ZERO)
		and marker.hit_test(sill - marker.position) and not marker.hit_test(sill - marker.position + Vector2(0, 30)),
		"The house tap area covers the medallion through the doorstep and stops before the lane")
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	tap.pressed = true
	tap.position = yard._yard_marker.get_global_transform_with_canvas().origin
	yard._unhandled_input(tap)
	_check(yard._autoplay != null and not yard._in_crypt, "Tapping the house starts a walk from the square")
	for frame in 240:
		_step(1)
		if yard._in_crypt:
			break
	_check(yard._stage.plan.indoors and yard._autoplay._arena == yard._encounter, "Touch route targets the indoor patrol")
	yard.free()
