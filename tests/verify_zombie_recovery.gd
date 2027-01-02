extends SceneTree
## Death credit, five prone seconds, permanent finishers and shared party inputs.
const Main := preload("res://game/Main.tscn")
const Encounter := preload("res://game/crypt_encounter.gd")
const Plan := preload("res://game/depth_room.gd")
const Poses := preload("res://actors/ember_guard/guard_grapple.gd")
const STEP := 1.0 / 60.0
const FEET := Vector2(485, 602)
const SPELL := {&"damage": 9999, &"reaction": &"hit_reaction"}
var yard
var arena: Encounter
var foe: Encounter.Demon
var failures := 0
var fragments := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1280, 720)
	yard = Main.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_combat_effects(false)
	yard._set_room(true)
	arena = yard._encounter
	arena.shattered.connect(func(_rig, _origin): fragments += 1)
	_recovery()
	_stake_window()
	_throw()
	_permanent()
	_crossbow()
	_knights()
	_auto()
	_coop()
	yard.free()
	quit(int(failures > 0))


func _setup(pits: Array[Rect2] = []) -> void:
	yard.guard.position = FEET - Vector2(50, 0)
	yard.motion.reset(1)
	yard._inputs.clear()
	arena.set_obstacles([])
	arena.critical_chance = 0.0
	arena.start_room(yard._stage.plan.bounds, [FEET], pits, false, Plan.new(1, 1, -1, false, &"", false, 1))
	foe = arena._enemies[0]


func _step(frames: int) -> void:
	for i in frames:
		yard.tick(STEP, Vector2.ZERO, false)


func _down() -> void:
	arena.spell_hit(0, SPELL, Vector2.RIGHT)
	for i in 60:
		if foe.motion.is_prone():
			break
		_step(1)


func _recovery() -> void:
	_setup()
	_down()
	_check(foe.health == 0 and foe.motion.is_prone() and absf(foe.downed_time - 5.0) <= STEP
		and not arena.cleared() and arena.living_count() == 1 and arena._killed == 0,
		"A fallen zombie holds the door without earning a kill")
	_check(not arena.spell_hit(0, SPELL, Vector2.RIGHT) and not arena.cleared(), "Plain attacks do not finish a resting zombie")
	_step(293)
	_check(foe.motion.is_prone() and foe.health == 0 and not foe.dispersed, "Still down just before five seconds")
	_step(12)
	_check(foe.health == foe.health_max and foe.motion.combat_state() == &"get_up"
		and arena._killed == 0 and arena.living_count() == 1, "One full-health rise at five seconds")
	_step(58)
	_down()
	yard.guard.position = foe.rig.position - Vector2(45, 0)
	var standing_y: float = yard.guard.get_part(&"pelvis").position.y
	yard.set_combat_effects(true)
	yard._impact_sound.stream = null
	yard._submit(&"yard_attack")
	_step(floori(Poses.STAKE_CONTACT / STEP) - 1)
	_check(yard.motion.combat_state() == &"stake" and yard.guard.get_part(&"pelvis").position.y > standing_y + 6
		and foe.motion.is_prone() and arena._killed == 0, "LMB kneels over the zombie before the stake makes contact")
	_check(yard._impact_sound.stream != yard.STAKE_SOUND, "The stake is silent during the windup")
	_step(5)
	_check(arena.cleared() and arena.living_count() == 0 and arena._killed == 1
		and yard.motion.combat_state() == &"stake", "Contact awards one kill before the hero stands up")
	_check(yard._impact_sound.stream == yard.STAKE_SOUND, "The wooden stake impact plays on contact")
	yard.set_combat_effects(false)
	_step(64)
	_check(foe.dispersed and arena._killed == 1 and yard.motion.combat_state() != &"stake" and yard.guard.z_index == 0,
		"The corpse retires exactly once and the hero returns to normal depth")


func _stake_window() -> void:
	_setup()
	foe.motion.land_throw(Vector2.RIGHT)
	yard._submit(&"yard_attack")
	_check(yard.motion.combat_state() in Poses.KICKS, "A knocked-down zombie with health still receives a normal kick")
	_setup()
	_down()
	yard.guard.position = foe.rig.position + Vector2(46, 0)
	yard._submit(&"yard_attack")
	_step(8)
	_check(yard.motion.combat_state() == &"stake", "LMB starts the stake from the other side")
	yard.motion.cancel_for_equipment()
	_step(ceili(Poses.STAKE_TIME / STEP))
	_check(foe.motion.is_prone() and arena._killed == 0 and yard.guard.z_index == 0,
		"Interrupting the windup leaves the zombie available for another attempt")
	_step(maxi(0, floori((foe.downed_time - 0.12) / STEP)))
	yard._submit(&"yard_attack")
	_step(ceili(Poses.STAKE_CONTACT / STEP) + 3)
	_check(arena.cleared() and arena._killed == 1, "A stake started just before revival keeps the zombie down until contact")


func _throw() -> void:
	_setup()
	_down()
	yard.guard.position = foe.rig.position - Vector2(46, 0)
	yard._submit(&"grab")
	_step(45)
	yard.motion.aim_at(yard.to_global(foe.rig.position + Vector2(160, 0)))
	yard._submit(&"grab")
	_step(65)
	_check(foe.health == 0 and foe.motion.is_prone() and foe.downed_time > 3.0 and not arena.cleared(),
		"Landing on solid ground preserves the longer zombie recovery")
	var pit := Rect2(692, 564, 160, 72)
	_setup([pit])
	_down()
	yard.guard.position = foe.rig.position - Vector2(46, 0)
	yard._submit(&"grab")
	_step(60)
	_check(foe.motion.combat_state() == &"carried" and foe.downed_time > 0.0
		and not arena.cleared(), "A fallen zombie can be lifted")
	yard.motion.aim_at(yard.to_global(pit.get_center()))
	yard._submit(&"grab")
	_step(82)
	_check(arena.cleared() and arena._killed == 1 and not foe.alive(), "A pit permanently takes a downed captive")


func _permanent() -> void:
	_setup()
	arena.critical_chance = 1.0
	arena.spell_hit(0, {&"damage": 1, &"reaction": &"hit_reaction"}, Vector2.RIGHT, &"pistol")
	_check(foe.execution == null and foe.health == foe.health_max - 2 and foe.downed_time == 0.0,
		"A nonlethal crit only deals double damage")
	arena.spell_hit(0, SPELL, Vector2.RIGHT, &"pistol")
	_check(foe.execution != null and not foe.alive() and arena.cleared(), "Lethal dismemberment bypasses revival")
	_setup()
	foe.health = 1
	arena.detonate(foe.rig.global_position, 0)
	_check(fragments == 1 and foe.dispersed and arena.cleared(), "A lethal explosion scatters the zombie")
	_setup()
	_down()
	arena.detonate(foe.rig.get_part(&"torso").global_position, -1)
	_check(fragments == 2 and foe.dispersed and arena.cleared(), "Splash damage can finish an already fallen zombie")
	_setup()
	_down()
	arena.start_room(yard._stage.plan.bounds, [FEET], [], false, yard._stage.plan)
	arena.spell_hit(0, SPELL, Vector2.RIGHT)
	_check(arena.cleared() and arena._enemies[0].downed_time == 0, "A pooled village demon dies normally")


func _crossbow() -> void:
	const BOW := Encounter.Guns.CROSSBOW
	var bolt := Encounter.Book.projectile(BOW)
	# The village backdrop has random breakables. Keep the shot lane clear.
	yard._props.reset(false, yard._stage.plan, [])
	for scenario in ["standing", "fallen", "point blank"]:
		_setup()
		yard.guard.position = FEET - Vector2(320, 0)
		yard.set_loadout(BOW)
		if scenario != "standing":
			_down()
		if scenario == "point blank":
			yard.guard.position = foe.rig.position - Vector2(65, 0)
		var body := foe.rig.get_part(&"torso")
		var aim := body.to_global(body.get_rect().get_center())
		yard.motion.aim_at(aim)
		yard._submit(&"yard_attack")
		_step(45)
		_check(arena.cleared() and arena._killed == 1 and yard.motion.ammo(&"near").loaded == 0,
			"A single crossbow shot kills the zombie (%s)" % scenario)
		yard.set_loadout(&"dagger")
		yard.motion.ammunition().reset()
	_setup()
	var posts := PackedVector2Array()
	for i in 5:
		posts.append(FEET + Vector2(i * 150, 0))
	var multiplier := arena.health_multiplier
	arena.health_multiplier = 2.0
	arena.start_room(yard._stage.plan.bounds, posts, [], false, Plan.new(1, 1, -1, false, &"", false, 1))
	arena.health_multiplier = multiplier
	var killed := {}
	for i in posts.size():
		var shambler := arena._enemies[i]
		if arena.spell_hit(i, bolt, Vector2.RIGHT, BOW) and not shambler.alive() and shambler.execution == null:
			killed[shambler.skin] = true
	_check(killed.size() == 5 and arena.cleared() and arena._killed == 5,
		"One bolt stakes each shambler regardless of remaining HP, without a critical dismemberment")
	_setup()
	_down()
	var chest := foe.rig.get_part(&"torso")
	var center := chest.to_global(chest.get_rect().get_center())
	var span := Vector2(160, 0)
	var direct := arena.spell_contact(0.0, center - span, center + span, bolt.radius, true, 1, -1, BOW)
	var ordinary := arena.spell_contact(0.0, center - span, center + span, bolt.radius, true)
	_check(direct.target == 0 and ordinary.target < 0 and arena.spell_hit(0, bolt, Vector2.RIGHT, BOW)
		and not arena.spell_hit(0, bolt, Vector2.RIGHT, BOW) and arena._killed == 1 and arena.cleared(),
		"A bolt hits the painted prone body, ignores a retired corpse and never awards a second kill")
	var vault := Plan.new(3, 3, -1, false, &"", false, 3)
	arena.start_room(yard._stage.plan.bounds, posts.slice(0, 3), [], false, vault)
	arena.critical_chance = 1.0
	for i in [0, 2]:
		var guard := arena._enemies[i]
		guard.health = 1
		_check(arena.spell_hit(i, bolt, Vector2.RIGHT, BOW) and guard.downed_time == Encounter.UNDEAD_RECOVERY
			and guard.execution == null and not arena.spell_hit(i, bolt, Vector2.RIGHT, BOW) and arena._killed == 0,
			"A critical bolt fells %s without bypassing the stake requirement" % guard.skin)

	foe = arena._enemies[2]
	_step(45)
	yard.guard.position = foe.rig.position - Vector2(45, 0)
	yard._submit(&"yard_attack")
	_step(ceili(Poses.STAKE_CONTACT / STEP) + 3)
	_check(not foe.alive() and arena._killed == 1 and yard.motion.combat_state() == &"stake",
		"A fallen lich can be finished with one wooden stake like a zombie")


func _down_knight(depth: int) -> void:
	yard.guard.position = FEET - Vector2(58, 0)
	yard.motion.reset(1)
	yard._inputs.clear()
	arena.set_obstacles([])
	var vault := Plan.new(depth, 1, -1, false, &"", false, depth)
	arena.start_room(yard._stage.plan.bounds, [FEET + Vector2(280, 0), FEET], [], false, vault)
	arena._finishing_hit(0, &"hit_reaction", Vector2.DOWN, 9999, 0.0, FEET)
	foe = arena._enemies[1]
	arena.critical_chance = 1.0
	if depth == 3:
		arena.spell_hit(1, SPELL, Vector2.RIGHT, &"pistol")
	else:
		foe.health = 1
		arena.detonate(foe.rig.global_position, 1)
	for i in 75:
		if foe.motion.is_prone():
			break
		_step(1)
	_check(foe.kind == Encounter.KNIGHT and foe.health == 0 and foe.motion.is_prone()
		and absf(foe.downed_time - 5.0) <= STEP and foe.execution == null and arena._killed == 1,
		"Knight %d keeps its armour intact after a lethal critical or explosion" % depth)
	yard.guard.position = foe.rig.position - Vector2(50, 0)


func _knights() -> void:
	_down_knight(3)
	arena.detonate(foe.rig.global_position, 1)
	_step(294)
	_check(foe.health == 0 and foe.motion.is_prone() and not arena.cleared(), "A blast cannot finish a fallen knight")
	_step(12)
	_check(foe.health == foe.health_max and foe.motion.combat_state() == &"get_up"
		and arena._killed == 1, "An unstaked knight rises at five seconds with all its health")
	_down_knight(4)
	var blows: Array[float] = []
	var exhalations: Array[Vector2] = []
	var listen_breath := func(_voice: AudioStreamPlayer2D, at: Vector2) -> void: exhalations.append(at)
	arena.knight_exhale.connect(listen_breath)
	var listen := func(_at: Vector2, kind: StringName) -> void:
		if kind in Poses.Stake.CONTACTS:
			_check(Poses.Stake.CONTACTS.find(kind) == blows.size() and yard.HAMMER_SOUNDS.has(kind),
				"Each hammer strike plays its own impact in order")
			blows.append(yard.motion.brawl_time())
	arena.impact.connect(listen)
	yard._submit(&"yard_attack")
	_step(ceili(Poses.Stake.BLOWS[2] / STEP) + 2)
	_check(blows.size() == 3 and not arena.cleared() and foe.motion.is_prone() and yard.guard._stake._hammer.visible,
		"Three hammer blows do not break through the armour")
	yard.motion.cancel_for_equipment()
	_step(25)
	_check(blows.size() == 3 and exhalations.is_empty() and foe.motion.is_prone() and not yard.guard._stake.visible
		and not yard.guard._stake._hammer.visible, "An interrupted hammer sequence releases both props without kill credit")
	blows.clear()
	_step(maxi(0, floori((foe.downed_time - 0.18) / STEP)))
	yard._submit(&"yard_attack")
	var kneeling := true
	var aligned := true
	var contacts := 0
	var arch := 0.0
	var touchdown: Vector2 = foe.rig.get_part(&"head").global_position
	for i in ceili((Poses.Stake.HAMMER_TIME + 0.20) / STEP):
		_step(1)
		if yard.motion.combat_state() == &"stake":
			aligned = aligned and _grip_aligned(yard.guard)
		if blows.size() > contacts:
			contacts += 1
			kneeling = kneeling and yard.motion.combat_state() == &"stake" \
				and foe.rig.get_part(&"head").global_position.distance_to(touchdown) < 9.0 \
				and yard.guard.get_part(&"pelvis").position.y > -48.0
			_check(_face_on_cap(yard.guard), "The striking face lands on the stake, blow %d" % contacts)
		if foe.last_breath != null:
			arch = maxf(arch, foe.rig.get_part(&"head").global_position.distance_to(touchdown))
			aligned = aligned and foe.last_breath.global_position.distance_to(arena.grapple.heart_point(foe)) < 0.1
	_check(aligned and contacts == 4, "The hammer stays in the fist and the stake follows the cuirass")
	var synchronized := blows.size() == 4
	for i in blows.size():
		synchronized = synchronized and absf(blows[i] - Poses.Stake.BLOWS[i]) < STEP * 1.5
	_check(synchronized and arena._killed == 2 and not foe.alive() and arena.cleared(),
		"A new attempt begun just before revival earns one kill on its fourth hammer blow")
	_check(not foe.dispersed and foe.rig.visible and exhalations.size() == 1 and arch > 9.0
		and yard.motion.combat_state() != &"stake", "The knight exhales and convulses after the hero releases the stake")
	_step(90)
	_check(foe.dispersed and not foe.rig.visible and foe.last_breath == null and exhalations.size() == 1
		and arena._killed == 2, "The embedded stake disappears with the knight without a second kill or breath")
	_check(kneeling and yard.guard.get_part(&"far_hand").z_index == 0 and yard.guard.get_part(&"near_hand").z_index == 0,
		"The knight stays flat and the hero kneels through impact, then both hands restore their depth")
	arena.impact.disconnect(listen)
	arena.knight_exhale.disconnect(listen_breath)


func _grip_aligned(rig: EmberGuard) -> bool:
	var hammer := rig._stake._hammer
	if hammer == null or not hammer.visible or hammer.modulate.a < 0.1:
		return true
	var grip := rig.get_grip_point(&"near").global_transform
	var shaft := -hammer.global_transform.y.normalized()
	var wrist: Vector2 = rig._bones[&"near_hand"].global_transform.x
	var forearm: Vector2 = rig._bones[&"near_forearm"].global_transform.x
	return grip.origin.distance_to(hammer.global_position) < 0.1 and grip.x.normalized().dot(shaft) > 0.999 \
		and absf(wrist.angle_to(forearm)) < deg_to_rad(45)


func _face_on_cap(rig: EmberGuard) -> bool:
	var hammer := rig._stake._hammer
	var face := hammer.to_global(Poses.Stake.HAMMER_FACE * hammer.texture.get_height() / Poses.Stake.HAMMER_SIZE)
	var cap := rig._stake.to_global(Vector2(0.0, -Poses.Stake.CAP_HEIGHT))
	return face.distance_to(cap) < 1.0


func _auto() -> void:
	_setup()
	_down()
	yard.guard.position = foe.rig.position - Vector2(174, 6)
	yard.set_autoplay(true)
	_check_auto(yard.motion, "Host")
	yard.set_autoplay(false)


func _check_auto(motion, player: String) -> void:
	var staked := false
	for i in 110:
		_step(1)
		staked = staked or motion.combat_state() == &"stake"
	_check(staked and arena.cleared() and arena._killed == 1, player + " Auto approaches and stakes a fallen zombie")


func _coop() -> void:
	yard.start_coop()
	yard.party.join(2)
	var guest = yard.party.guests[2]
	_setup()
	_down()
	var bolt := Encounter.Book.projectile(Encounter.Guns.CROSSBOW)
	_check(arena.ally_spell_hit(guest, 0, bolt.damage, Vector2.LEFT, Encounter.Guns.CROSSBOW)
		and not foe.alive() and arena.cleared() and arena._killed == 1, "P2's bolt finishes a zombie felled by P1")
	_setup()
	_down()
	guest.rig.position = foe.rig.position + Vector2(40, 0)
	yard.party.command([2, "input", 0, 0, 0.35, 0.75, 1])
	yard.party.command([2, "input", 0, 0, 0.35, 0.75, 0])
	_step(ceili(Poses.STAKE_CONTACT / STEP) + 3)
	_check(guest.motion.combat_state() == &"stake" and arena.cleared() and arena._killed == 1,
		"A guest's quick attack tap stakes a zombie felled by P1")
	_step(ceili((Poses.STAKE_TIME - Poses.STAKE_CONTACT) / STEP) + 4)
	_setup()
	_down()
	guest.rig.position = foe.rig.position + Vector2(40, 0)
	yard.guard.position = foe.rig.position - Vector2(44, 0)
	yard._submit(&"yard_attack")
	yard.party.command([2, "input", 0, 0, 0.35, 0.75, 1])
	_step(8)
	_check(yard.motion.combat_state() == &"stake" and guest.motion.combat_state() != &"stake",
		"Only one hero claims the same zombie during the windup")
	_step(ceili(Poses.STAKE_TIME / STEP))
	_check(arena.cleared() and arena._killed == 1, "Simultaneous attacks award one kill")
	yard.party.command([2, "input", 0, 0, 0.35, 0.75, 0])
	_down_knight(3)
	# Test simultaneous claims without the host's fallback swing
	# interrupting the guest via deliberate friendly fire.
	yard.party.command([1, "friendly_fire", false])
	guest.rig.position = foe.rig.position + Vector2(42, 0)
	yard.party.command([2, "input", 0, 0, 0.35, 0.75, 1])
	yard.party.command([2, "input", 0, 0, 0.35, 0.75, 0])
	_step(3)
	yard._submit(&"yard_attack")
	_step(ceili(Poses.Stake.BLOWS[2] / STEP))
	_check(guest.motion.combat_state() == &"stake" and yard.motion.combat_state() != &"stake"
		and foe.motion.is_prone() and _grip_aligned(guest.rig) and _face_on_cap(guest.rig),
		"The guest alone holds the knight through the third blow with a mirrored grip")
	_step(ceili((Poses.Stake.HAMMER_TIME - Poses.Stake.BLOWS[2]) / STEP) + 2)
	_check(arena.cleared() and arena._killed == 2 and guest.motion.combat_state() != &"stake",
		"A guest's single tap drives all four blows and releases the knight")
	yard.party.command([1, "friendly_fire", true])
	_setup()
	_check(foe.last_breath == null and foe.motion.execution_cut.is_empty(), "Reusing a knight clears the death animation")
	_down()
	guest.rig.position = foe.rig.position + Vector2(164, 0)
	yard.party.command([2, "action", "auto"])
	_check_auto(guest.motion, "Guest")


func _check(ok: bool, label: String) -> void:
	if ok:
		print("PASS ", label)
	else:
		failures += 1
		push_error(label)
