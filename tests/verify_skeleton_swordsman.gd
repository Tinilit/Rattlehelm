extends SceneTree

const SWORDSMAN := preload("res://game/skeleton_swordsman.gd")
const GUARD := preload("res://actors/ember_guard/EmberGuard.tscn")
const MOTION := preload("res://actors/ember_guard/guard_motion.gd")
const SWEEP := preload("res://game/blade_sweep.gd")
const DAMAGE := preload("res://actors/ember_guard/guard_damage_profile.gd")
const IDLE := {&"state": &"idle", &"facing": 1}
const SLOT := Vector2(64.0, 5.0)

var _checks := 0
var _failures := 0


func _initialize() -> void:
	_verify.call_deferred()


func _verify() -> void:
	_check_brain()
	_check_rig()
	_check_dressed_rigs()
	print("Skeleton Swordsman: %d/%d passed." % [_checks - _failures, _checks])
	quit(0 if _failures == 0 else 1)


func _check_brain() -> void:
	var first := SWORDSMAN.new(0)
	var middle := SWORDSMAN.new(1)
	var last := SWORDSMAN.new(2)
	_expect(first.intent(0.03, Vector2.INF, IDLE, 0.0, true).state == &"idle", "Enemy waits without a target")
	for enemy in [first, middle, last]:
		_expect(enemy.intent(0.13, SLOT, IDLE, 0.0, true).state == &"detect_player", "Initial detection is a separate step")
	_expect(first.intent(0.01, SLOT, IDLE, 0.0, true).attack == &"horizontal", "First enemy takes its own first opening")
	_expect(middle.intent(0.01, SLOT, IDLE, 0.0, true).attack == &"" \
		and last.intent(0.01, SLOT, IDLE, 0.0, true).attack == &"", "Other enemies retain independent reaction times")
	var approach := first.intent(0.01, Vector2(175.0, 49.0), IDLE, 0.0, true)
	_expect(approach.state == &"approach" and approach.axis.x > 0.0 and approach.axis.y > 0.0 \
		and approach.running and approach.attack.is_empty(), "Approach moves toward both ground coordinates")
	var align := first.intent(0.01, Vector2(-65.0, -24.0), IDLE, 0.0, true)
	_expect(align.state == &"align" and align.axis.y < 0.0 and align.facing == -1 \
		and align.attack.is_empty(), "Align corrects the depth lane facing the target")
	_expect(first.intent(0.01, -SLOT, IDLE, 0.0, true).facing == -1, "Attack intent follows the target's horizontal side")
	var waiting := first.intent(0.01, SLOT, IDLE, 0.0, false, Vector2.LEFT * 0.4)
	_expect(waiting.state == &"reposition" and waiting.attack.is_empty() and waiting.axis.x < 0.0,
		"An enemy without a strike slot keeps its spacing")
	_expect(first.intent(0.01, SLOT, IDLE, 41.0, true).attack.is_empty(), "Enemy waits below a high jump")
	var swing := first.intent(0.01, SLOT, {&"state": &"attack", &"attack_id": 3}, 0.0, true)
	_expect(swing.state == &"attack" and swing.axis.is_zero_approx() and swing.attack.is_empty(), "Active swing plays without extra inputs")
	_expect(first.intent(0.25, SLOT, IDLE, 0.0, true).state == &"recovery", "Native swing completion preserves recovery")
	_expect(first.intent(0.27, SLOT, IDLE, 0.0, true).attack == &"horizontal", "Recovered enemy can attack again")
	for pair in [[&"stagger", &"damage_reaction"], [&"grounded", &"knockdown"], [&"get_up", &"get_up"], [&"dead", &"death"]]:
		var decision := first.intent(0.01, SLOT, {&"state": pair[0]}, 0.0, true)
		_expect(decision.state == pair[1] and decision.attack.is_empty() and decision.axis.is_zero_approx(),
			"Shared %s suppresses the enemy's voluntary movement" % pair[0])
	first.reset()
	_expect(first.intent(0.01, SLOT, IDLE, 0.0, true).state == &"detect_player", "Encounter restart clears enemy timers")


func _check_rig() -> void:
	var skeleton := GUARD.instantiate() as EmberGuard
	var target := GUARD.instantiate() as EmberGuard
	root.add_child(skeleton)
	root.add_child(target)
	target.position.x = 64.0
	var fitted := SWORDSMAN.skin(skeleton)
	_expect(fitted, "Skeleton fits the shared Ember Guard rig")
	if not fitted:
		skeleton.queue_free()
		target.queue_free()
		return
	_expect(SWORDSMAN.skin(skeleton), "Repeated skin application keeps the same registration")
	_expect(skeleton.held_item(&"near") == &"falchion" and skeleton.held_item(&"far").is_empty(), "Skeleton carries the current one-handed falchion")
	for id: StringName in [&"head", &"torso", &"pelvis", &"near_upper_arm", &"far_forearm", &"near_hand", &"far_hand"]:
		var part := skeleton.get_part(id)
		_expect(part.texture.resource_path.begins_with("res://actors/skeleton_swordsman/art/"),
			"%s uses its painted bone module" % id)
	for side: StringName in [&"near", &"far"]:
		var leg := skeleton.get_lower_leg(side)
		_expect(leg.texture.resource_path.begins_with("res://actors/skeleton_swordsman/art/"),
			"%s leg uses the shared deformed bone mesh" % side)
	var motion := MOTION.new(skeleton)
	motion.advance(0.075, 0.0, false)
	var impacts: Array[Vector2] = []
	motion.strike_sampled.connect(func(_side: StringName, _serial: int, previous: PackedVector2Array, current: PackedVector2Array) -> void:
		var contact := SWEEP.guard_contact(target, previous, current)
		if contact.is_finite():
			impacts.append(contact))
	_expect(motion.request_attack(&"horizontal", &"near", 1.0), "Skeleton requests the existing horizontal slash")
	motion.advance(0.42, 0.0, false)
	_expect(not impacts.is_empty(), "Skeletal grip and stock falchion sweep reach the target")
	_expect(motion.receive_hit(DAMAGE.preset(&"knockdown"), Vector2.LEFT), "Skeleton receives the shared knockdown profile")
	var reactions: Array[StringName] = []
	var skeletal_support := false
	for tick in 310:
		motion.advance(1.0 / 120.0, 0.0, false)
		var state: StringName = motion.snapshot().state
		if not reactions.has(state):
			reactions.append(state)
		var far_hand := skeleton.get_part(&"far_hand")
		if state == &"get_up" and far_hand.texture.resource_path == "res://actors/skeleton_swordsman/art/far-support.png":
			skeletal_support = true
	_expect(reactions.has(&"grounded") and reactions.has(&"get_up") and reactions.has(&"idle"), "Skeleton falls, recovers and resumes control")
	_expect(skeletal_support, "Get-up uses the registered skeletal support hand")
	_expect(motion.receive_hit(DAMAGE.preset(&"knockdown"), Vector2.LEFT, true), "Skeleton accepts a fatal reaction")
	motion.advance(2.0, 0.0, false)
	_expect(motion.snapshot().state == &"dead", "Fatal skeleton stays dead after the shared fall")
	skeleton.queue_free()
	target.queue_free()


func _check_dressed_rigs() -> void:
	var helmets := {&"leather": &"leather_cap", &"chainmail": &"chainmail_coif", &"plate": &"plate_helmet"}
	var outfits: Array[StringName] = []
	for slot in helmets.size():
		var outfit := SWORDSMAN.variant_for_slot(slot)
		outfits.append(outfit)
		var rig := GUARD.instantiate() as EmberGuard
		root.add_child(rig)
		var equipped := SWORDSMAN.skin(rig, outfit)
		_expect(equipped and rig.armor_id() == outfit and rig.equipped_leg_set() == outfit
			and rig.helmet_id() == helmets[outfit], "%s equips matching armor, trousers and helmet" % outfit)
		if equipped:
			var skull := rig.get_part(&"head")
			var helmet := rig.get_part(&"helmet")
			_expect(skull.texture.resource_path.ends_with("skeleton_swordsman/art/head.png")
				and skull.visible == (outfit != &"plate") and helmet.visible,
				"%s keeps the bone skull under the helmet's face policy" % outfit)
			_expect(rig.get_part(&"hair_rear").visible == (outfit == &"leather")
				and not rig.get_part(&"hair_front").visible
				and rig.get_part(&"beard").visible == (outfit == &"chainmail")
				and rig.get_part(&"moustache").visible == (outfit == &"chainmail"),
				"%s displays only the hair and facial hair allowed by its helmet" % outfit)
			var idle_torso := rig.get_part(&"torso").texture
			var idle_lower_leg := rig.get_lower_leg(&"near").texture
			rig.set_facing(-1)
			rig.set_polish_variant(2)
			_expect(rig.get_part(&"torso").texture != idle_torso
				and rig.get_lower_leg(&"near").texture != idle_lower_leg
				and rig.armor_id() == outfit and rig.equipped_leg_set() == outfit,
				"%s switches to its matching mirrored profile torso and lower leg" % outfit)
			var motion := MOTION.new(rig)
			var started := motion.request_attack(&"overhead", &"near", -1.0)
			motion.advance(0.28, 0.0, false)
			_expect(started and motion.snapshot().state == &"attack" and rig.get_part(&"helmet").visible
				and rig.get_part(&"near_hand").texture.resource_path.ends_with("skeleton_swordsman/art/near-grip-palm.png"),
				"%s keeps the helmet and bone hand through a mirrored overhead" % outfit)
		rig.queue_free()
	_expect(outfits == [&"leather", &"chainmail", &"plate"], "The three encounter slots receive distinct outfits")


func _expect(value: bool, label: String) -> void:
	_checks += 1
	if not value:
		_failures += 1
		push_error(label)
