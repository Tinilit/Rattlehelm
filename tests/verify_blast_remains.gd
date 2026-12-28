extends SceneTree
## The same pool slot may be refitted immediately after a fatal explosion.

const GUARD := preload("res://actors/ember_guard/EmberGuard.tscn")
const SKIN := preload("res://actors/demon/demon_skin.gd")
const MOTION := preload("res://actors/ember_guard/guard_motion.gd")
const BLAST := preload("res://game/blast_remains.gd")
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
	_check(blast.get_child_count() == (8 if shield else 7), "Separate limbs, head, body and equipment for " + label)
	var aligned := true
	var layers := {}
	for piece in blast._pieces:
		for copy: Node2D in piece.paint.get_children():
			var source := rig.get_painted_part(copy.name)
			aligned = aligned and copy.texture == source.texture and copy.global_transform.is_equal_approx(source.global_transform)
			layers[copy.name] = copy
	for source: Node2D in rig.get_node(^"PaintedParts").get_children():
		if source.visible and source.texture != null:
			aligned = aligned and layers.has(source.name)
	_check(aligned, "No missing or shifted paint for " + label)
	var old_head: Texture2D = layers.head.texture
	var old_boot: Mesh = layers.near_lower_leg.mesh
	_check(old_boot != rig.get_lower_leg(&"near").mesh, "Copied leg mesh for " + label)
	SKIN.apply(rig, &"imp" if kind != &"imp" else &"boss")
	motion.reset(-facing)
	motion.advance(0.19, 1.0, true)
	_check(layers.head.texture == old_head and old_head != rig.get_part(&"head").texture
		and layers.near_lower_leg.mesh == old_boot, "Independent of recycled slot for " + label)
	var airborne := 0
	while not blast.settled and airborne < 100:
		blast.advance(STEP)
		airborne += 1
	var still := layers.head.global_transform as Transform2D
	var landed := blast.settled and airborne > 25
	for piece in blast._pieces:
		landed = landed and ROOM.has_point(blast.position + piece.position)
	_check(landed, "All pieces land inside the room for " + label)
	_check(not blast.advance(1.0) and layers.head.global_transform == still and blast.modulate.a == 1.0,
		"At rest for one second for " + label)
	_check(not blast.advance(0.45) and blast.modulate.a < 1.0 and blast.advance(0.25) and blast.modulate.a == 0.0,
		"Fade and expiry before two seconds for " + label)
	blast.free()
