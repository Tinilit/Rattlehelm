extends SceneTree

const GUARD := preload("res://actors/ember_guard/EmberGuard.tscn")
const ARMOR := preload("res://actors/ember_guard/guard_armor_equipment.gd")
const MOTION := preload("res://actors/ember_guard/guard_motion.gd")
const DAMAGE := preload("res://actors/ember_guard/guard_damage_profile.gd")
const KITS: Array[StringName] = [
	&"ember_guard", &"leather", &"chainmail", &"plate",
	&"forge", &"grove", &"frostfang", &"bone",
	&"hauberk", &"scale", &"blacksteel",
]
const SIDES: Array[StringName] = [&"near", &"far"]
const ATTACKS: Array[StringName] = [&"horizontal", &"reverse", &"overhead", &"thrust"]
const STEP := 1.0 / 60.0

var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var guard := GUARD.instantiate() as EmberGuard
	root.add_child(guard)
	guard.equip_hand(&"far", &"dagger")
	guard.equip_leg_set(&"chainmail")
	guard.equip_helmet(&"ember_guard_helmet")
	_expect(guard.armor_ids() == KITS, "The catalog lists all independently fitted armor sets")
	_check_registration()
	for kit in KITS:
		_check_set(guard, kit)
	_check_pairings(guard)
	_check_accessories(guard)
	guard.free()
	print("Ember Guard armor checks: %d passed, %d failed." % [_checks - _failures, _failures])
	quit(1 if _failures else 0)


func _check_registration() -> void:
	var belts := {}
	for kit in KITS:
		for profile: bool in [false, true]:
			var belt := ARMOR.WAIST.texture_for(kit, profile)
			_expect(belt.get_size() == ARMOR.WAIST.texture_for(ARMOR.DEFAULT_ID, profile).get_size()
				and not belts.has(belt), "%s has a distinct, registered belt with tassets (profile %s)" % [kit, profile])
			belts[belt] = true
	var incomplete := ARMOR.resolve(&"plate").duplicate()
	incomplete.erase(&"near_forearm")
	incomplete[&"torso"] = ARMOR.ORIGINAL[&"profile_torso"]
	var issues := ARMOR.registration_issues(incomplete)
	_expect("missing near_forearm" in issues and "wrong dimensions for torso" in issues,
		"Missing parts and textures from another projection are rejected before equipment changes")


func _check_set(guard: EmberGuard, kit: StringName) -> void:
	var scarf := guard.get_part(&"scarf_tail").texture
	var helmet := guard.get_part(&"helmet").texture
	var base := guard.diagnostics()
	var paint := ARMOR.resolve(kit)
	var outfitted := guard.equip_armor(kit)
	var info := guard.armor_info(kit)
	_expect(outfitted and guard.armor_id() == kit and info.get(&"icon") is Texture2D
		and not String(info.get(&"label", "")).is_empty(), "%s has a selectable armor card" % kit)
	var actual := guard.diagnostics()
	_expect(actual.joints == base.joints and actual.sockets == base.sockets and actual.contacts == base.contacts
		and guard.held_item(&"near") == &"falchion" and guard.held_item(&"far") == &"dagger"
		and guard.equipped_leg_set() == &"chainmail"
		and guard.get_part(&"helmet").texture == helmet and guard.get_part(&"scarf_tail").texture == scarf,
		"%s equips without refitting bones, sockets, grips or other equipment" % kit)
	_expect(_paint_matches(guard, paint), "%s equips all independent modules and optional layers together" % kit)
	guard.set_polish_variant(2)
	_expect(guard.get_part(&"torso").texture == paint.get(&"profile_torso") \
		and guard.get_part(&"belt").texture == ARMOR.WAIST.texture_for(kit, true),
		"%s registers complete profile torso and belt artwork" % kit)
	guard.set_polish_variant(1)
	_check_poses(guard, kit, paint)


func _paint_matches(guard: EmberGuard, paint: Dictionary) -> bool:
	for id in ARMOR.PARTS:
		var node := guard.get_part(id)
		var texture: Texture2D = paint.get(id)
		if node.texture != texture or node.visible != (texture != null):
			return false
	var belt := guard.get_part(&"belt")
	return belt.visible and belt.texture == ARMOR.WAIST.texture_for(guard.armor_id(), false)


func _check_poses(guard: EmberGuard, kit: StringName, paint: Dictionary) -> void:
	var motion := MOTION.new(guard)
	var failures: Array[String] = []
	for facing: int in [-1, 1]:
		motion.reset(facing)
		for running: bool in [false, true]:
			for i in 48:
				motion.advance_in_place(STEP, running)
				if not _fitted(guard, paint):
					failures.append("gait fittings")
		for side in SIDES:
			for attack in ATTACKS:
				motion.reset(facing)
				if not motion.request_attack(attack, side):
					failures.append("%s %s" % [side, attack])
					continue
				for i in 45:
					motion.advance(STEP, 0.0, false)
					if not _fitted(guard, paint):
						failures.append("%s %s fittings" % [side, attack])
		motion.reset(facing)
		if not motion.request_jump(Vector2(float(facing), 0.0), true):
			failures.append("jump did not start")
		for i in 60:
			motion.advance(STEP, 0.0, false)
			if not _fitted(guard, paint):
				failures.append("jump fittings")
		motion.reset(facing)
		motion.receive_hit(DAMAGE.preset(&"knockdown"), Vector2(float(facing), 0.0))
		for i in 115:
			motion.advance(STEP, 0.0, false)
			if not _fitted(guard, paint):
				failures.append("knockdown / get-up fittings")
		motion.reset(facing)
		motion.receive_hit(DAMAGE.preset(&"knockdown"), Vector2(float(facing), 0.0), true)
		for i in 85:
			motion.advance(STEP, 0.0, false)
			if not _fitted(guard, paint):
				failures.append("fall / death fittings")
	_expect(failures.is_empty(), "%s remains fitted through gait, attacks, jump, recovery and death %s"
		% [kit, failures.slice(0, 3)])


func _fitted(guard: EmberGuard, paint: Dictionary) -> bool:
	if not _paint_matches(guard, paint):
		return false
	for side in SIDES:
		var upper := guard.get_part(StringName("%s_upper_arm" % side))
		var shoulder := guard.get_part(StringName("%s_pauldron" % side))
		var lower := guard.get_part(StringName("%s_forearm" % side))
		var cuff := guard.get_part(StringName("%s_bracer" % side))
		if not shoulder.global_transform.is_equal_approx(upper.global_transform) \
				or not cuff.global_transform.is_equal_approx(lower.global_transform):
			return false
	return true


func _check_pairings(guard: EmberGuard) -> void:
	var fitted := true
	for legs: StringName in guard.leg_set_ids():
		var fitted_panel := guard.get_part(&"belt").texture
		fitted = guard.equip_leg_set(legs) and guard.get_part(&"belt").texture == fitted_panel and fitted
		var pants := guard.get_part(&"pelvis").texture
		for armor: StringName in KITS:
			fitted = guard.equip_armor(armor) and guard.equipped_leg_set() == legs \
				and guard.get_part(&"pelvis").texture == pants and _paint_matches(guard, ARMOR.resolve(armor)) and fitted
	_expect(fitted, "All body armor and legwear combinations preserve the other equipment selection")


func _check_accessories(guard: EmberGuard) -> void:
	guard.equip_armor(&"plate")
	var torso := guard.get_part(&"torso").texture
	_expect(not guard.equip_armor(&"unknown_armor") and guard.armor_id() == &"plate"
		and guard.get_part(&"torso").texture == torso, "A rejected set leaves the complete equipped armor unchanged")
	guard.set_equipment_visible(&"far_pauldron", false)
	guard.set_polish_variant(2)
	_expect(not guard.get_part(&"far_pauldron").visible and guard.get_part(&"near_pauldron").visible,
		"A detached shoulder shell stays detached after resampling the rig")
	guard.set_equipment_visible(&"far_pauldron", true)
	_expect(guard.get_part(&"far_pauldron").visible, "A detached shoulder shell can be restored independently")
	guard.set_polish_variant(1)
	_expect(guard.equip_armor(&"") and guard.armor_id() == &"ember_guard"
		and guard.get_part(&"far_pauldron").texture == null and _paint_matches(guard, ARMOR.ORIGINAL),
		"Reset restores the original armor without installing a second stock shoulder shell")


func _expect(ok: bool, text: String) -> void:
	_checks += 1
	if ok:
		print("PASS ", text)
	else:
		_failures += 1
		push_error(text)
