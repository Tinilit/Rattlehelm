extends SceneTree
## The same pool slot may be refitted immediately after a fatal explosion.

const GUARD := preload("res://actors/ember_guard/EmberGuard.tscn")
const SKIN := preload("res://actors/demon/demon_skin.gd")
const MOTION := preload("res://actors/ember_guard/guard_motion.gd")
const BLAST := preload("res://game/blast_remains.gd")
const CUT := preload("res://game/execution_remains.gd")
const ROOM := Rect2(100, 465, 1050, 175)
const STEP := 1.0 / 60.0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failed += 1
		push_error(message)


func _run() -> void:
	var level := Node2D.new()
	level.position = Vector2(100, 55)
	root.add_child(level)
	var rig := GUARD.instantiate() as EmberGuard
	level.add_child(rig)
	for kind: StringName in SKIN.SKINS:
		for facing: int in [-1, 1]:
			_trial(level, rig, kind, facing)
	for part in [&"arm", &"head"]:
		_finisher(level, rig, part)
	level.free()
	print("Blast remains failures: %d" % _failed)
	quit(int(_failed != 0))


func _trial(level: Node2D, rig: EmberGuard, kind: StringName, facing: int) -> void:
	var label := "%s facing %d" % [kind, facing]
	var shield := kind == &"smith"
	_check(SKIN.apply(rig, kind), "Setup " + label)
	if shield:
		rig.equip_hand(&"near", &"oak_buckler")
		rig.equip_hand(&"far", &"falchion")
	var motion := MOTION.new(rig)
	motion.reset(facing)
	rig.position = Vector2(133, 625) if facing > 0 else Vector2(640, 522)
	var blast := BLAST.new()
	level.add_child(blast)
	blast.launch(rig, rig.position + Vector2(67 * facing, -80), ROOM)
	_check(blast._pieces.size() == (8 if shield else 7), "Separate limbs, head, body and equipment for " + label)
	var spill := blast._spill
	_check(not spill._jets.is_empty() and spill._pools.is_empty() and spill._ground.z_index < 0,
		"Initial spray above an unmarked floor for " + label)
	var aligned := true
	var layers := {}
	for piece in blast._pieces:
		for batch in [piece.paint] + piece.paint.get_children():
			for layer in batch.layers:
				var source := rig.get_painted_part(layer.id)
				var world: Transform2D = batch.global_transform * layer.frame
				aligned = aligned and layer.texture == source.texture and world.is_equal_approx(source.global_transform)
				layers[layer.id] = layer
	for source: Node2D in rig.get_node(^"PaintedParts").get_children():
		if source.visible and source.texture != null:
			aligned = aligned and layers.has(source.name)
	_check(aligned, "No missing or shifted paint for " + label)
	var old_head: Texture2D = layers.head.texture
	var old_boot: PackedVector2Array = layers.near_lower_leg.points.duplicate()
	_check(old_boot == rig.get_lower_leg(&"near").polygon, "Frozen boot vertices for " + label)
	SKIN.apply(rig, &"imp" if kind != &"imp" else &"boss")
	motion.reset(-facing)
	motion.advance(0.19, 1.0, true)
	_check(layers.head.texture == old_head and old_head != rig.get_part(&"head").texture
		and layers.near_lower_leg.points == old_boot, "Independent of recycled slot for " + label)
	var airborne := 0
	while not blast.settled and airborne < 100:
		blast.advance(STEP)
		airborne += 1
	var head := blast.get_node(^"head").paint as Node2D
	var still := head.global_transform
	var landed := blast.settled and airborne > 25
	for piece in blast._pieces:
		landed = landed and ROOM.has_point(blast.position + piece.position)
	_check(landed, "All pieces land inside the room for " + label)
	_check(not blast.advance(1.0) and head.global_transform == still and blast.modulate.a == 1.0,
		"At rest for one second for " + label)
	_check(spill._jets.is_empty() and spill._marks.size() == 18 and spill._pools.size() == 4,
		"Spray lands and stains form under body, head and arms for " + label)
	for stain in spill._pools:
		_check(ROOM.has_point(blast.position + Vector2(stain.x, stain.y)), "Pool in bounds " + label)
	_check(not blast.advance(0.45) and blast.modulate.a < 1.0 and blast.advance(0.25) and blast.modulate.a == 0.0,
		"Fade and expiry before two seconds for " + label)
	blast.free()
	_check(not is_instance_valid(spill), "Blast cleanup removes the ground stains " + label)


func _finisher(level: Node2D, rig: EmberGuard, part: StringName) -> void:
	var remains := CUT.new()
	level.add_child(remains)
	rig.position = Vector2(611, 532)
	var joint := rig.get_part(&"head" if part == &"head" else &"near_forearm")
	remains.launch(rig, part, Vector2.RIGHT, .10, GuardWalkableArea.new(ROOM))
	var spill := remains._spill
	_check(spill.to_global(spill._origin).is_equal_approx(joint.global_position),
		"Spray follows severed joint " + part)
	remains.advance(.09, false)
	_check(not spill._jets.is_empty() and spill._pools.is_empty(), "Flight during hitstop " + part)
	for i in 85:
		remains.advance(STEP, i > 54)
	_check(spill._jets.is_empty() and spill._marks.size() == 12 and spill._pools.size() == 2,
		"Both body and loose part make a pool, with no extra stain for the dropped weapon " + part)
	remains.retire()
	_check(not spill.is_visible_in_tree(), "Retirement hides blood " + part)
