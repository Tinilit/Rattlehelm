extends SceneTree
## End-to-end handoff, shared stock, clustered blast damage and tonic lifetime.
const Main := preload("res://game/Main.tscn")
const Plan := preload("res://game/depth_room.gd")
const Props := preload("res://game/arena_props.gd")
const Pack := preload("res://game/guard_backpack.gd")
const Combat := preload("res://game/combat_contact.gd")
const Arena := preload("res://game/crypt_encounter.gd")
const STEP := 1.0 / 60.0
const GOAL := Vector2(795, 590)
var yard
var arena: Arena
var pack: Pack
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failed += 1
		push_error(message)


func _step(frames: int) -> void:
	# Keep test targets still while using real motion, input and collisions.
	for frame in frames:
		yard.motion.advance_2d(STEP, Vector2.ZERO, false, yard._floor)
		if yard.party:
			for hero in yard.party.guests.values():
				hero.motion.advance_2d(STEP, Vector2.ZERO, false, yard._floor)
		yard._throws.advance(STEP)


func _supply(item: StringName, amount := 1) -> void:
	pack.collect(item, &"consumable", amount)
	pack.select_consumable(pack.entry(item).index)
	yard.motion.aim_at(yard.to_global(GOAL))


func _room(undead := false) -> Arena.Demon:
	yard._throws.clear()
	yard.motion.reset(1)
	yard.guard.position = GOAL - Vector2(340, 0)
	for prop in yard._props._items:
		prop.hide()
	var plan := Plan.new(1, 1, -1, false, &"", false, 1) if undead else Plan.new(1, 1)
	arena.start_room(yard._stage.plan.bounds, [GOAL], [], false, plan)
	arena.critical_chance = 0.0
	var target := arena._enemies[0]
	target.health_max = 500
	target.health = 500
	return target


func _run() -> void:
	root.size = Vector2i(1280, 720)
	yard = Main.instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_combat_effects(false)
	yard._set_room(true)
	arena = yard._encounter
	pack = yard.inventory.pack
	_barrels()
	_bottles()
	_tonics()
	_shared()
	yard.free()
	print("Throwables and tonic failures: %d" % failed)
	quit(int(failed > 0))


func _barrels() -> void:
	for texture in [Props.CASK, Props.POWDER]:
		var target := _room()
		var cask: Sprite2D = yard._props._items[0]
		cask.texture = texture
		cask.position = yard.guard.position + Vector2(56, 0)
		cask.show()
		yard.motion.aim_at(yard.to_global(GOAL))
		yard._submit(&"grab")
		_step(35)
		_check(not cask.visible and yard.motion.combat_state() == &"lift" and yard._props.footprints().is_empty(),
			"E reserves barrel and clears collision")
		yard._submit(&"yard_attack" if texture == Props.CASK else &"grab")
		_step(15)
		_check(yard._throws._air.size() == 1 and target.health == 500, "Arc before impact")
		_step(54)
		_check(target.health == (462 if texture == Props.CASK else 375), "Land with correct damage %d" % target.health)
		_check(cask.position.distance_to(GOAL) < 1 and not cask.visible and yard._throws._hands.is_empty(), "Consume one barrel")
	var victim := _room()
	yard._props._grow(5)
	for index in [0, 4]:
		var barrel: Sprite2D = yard._props._items[index]
		barrel.texture = Props.POWDER
		barrel.position = GOAL - Vector2(300 if index == 0 else 110, 0)
		barrel.show()
	yard._on_spell_struck(-1, &"pistol", GOAL, Vector2.RIGHT, {})
	_check(yard._throws._effects.size() == 2 and yard._props.footprints().is_empty() and victim.health < 500,
		"One bullet starts a chain of two powder kegs")
	_check(not yard._props.break_object(0, Vector2.RIGHT), "No re-ignition")


func _bottles() -> void:
	var foe := _room()
	_supply(Pack.BOMB)
	_check(yard.request_consumable(), "Prime a bomb")
	_step(4)
	pack.select_consumable(-1)
	_step(20)
	_check(pack.item_count(Pack.BOMB) == 1 and yard._throws._air.is_empty(), "Changed slot cancels throw")
	pack.select_consumable(pack.entry(Pack.BOMB).index)
	_check(yard.request_consumable(), "Toss bomb")
	_step(12)
	_check(pack.quick_count() == 0 and yard._throws._air.size() == 1, "Spend on release")
	_step(58)
	_check(foe.health == 400, "Bomb maximum damage")
	foe = _room()
	_supply(Pack.MOLOTOV)
	_check(yard.request_consumable(), "Throw Molotov")
	_step(68)
	_check(foe.health == 485, "Scorch on contact")
	_step(310)
	_check(foe.health == 350 and yard._throws._effects.is_empty(), "Ten pulses over five seconds")
	foe = _room(true)
	_supply(Pack.HOLY_WATER, 2)
	_check(yard.request_consumable(), "Throw holy water")
	_step(70)
	_check(foe.health == 380, "Holy water harms undead")
	arena.spell_hit(0, {damage = 999, reaction = &"hit_reaction"}, Vector2.RIGHT)
	_check(foe.downed_time > 0, "A conventional lethal hit leaves a zombie down")
	_check(yard.request_consumable(), "Second holy water")
	_step(70)
	_check(not foe.alive(), "Holy water banishes a downed zombie")
	foe = _room()
	arena.ground_splash(GOAL, 170, Pack.HOLY_WATER, 120)
	_check(foe.health == 500, "Holy water ignores living targets")


func _tonics() -> void:
	_room()
	_supply(Pack.HASTE_POTION, 2)
	_check(yard.request_consumable(), "Use haste at full health")
	_step(68)
	_check(yard.motion.haste_left > 29 and pack.quick_count() == 1 and not yard.request_consumable(),
		"Don't waste a duplicate haste dose")
	var normal := Combat.mitigated(yard.motion, 50, false)
	var width: float = yard.guard.transform.x.length()
	_supply(Pack.TITAN_POTION)
	_check(yard.request_consumable(), "Combine with Titan")
	_step(72)
	_check(yard.motion.titan_left > 29 and yard.motion.haste_left > 27 and yard.motion.snapshot().lightning_sprint_left > 27,
		"Two independent timers")
	for frame in 14:
		yard.motion.advance_2d(STEP, Vector2.RIGHT, false, yard._floor)
	_check(yard.motion.snapshot().sprinting, "Haste engages without a staff or run input")
	_check(is_equal_approx(yard.guard.transform.x.length(), width * 2.0) and is_equal_approx(yard.guard.critical_rate(), 0.30)
		and Combat.mitigated(yard.motion, 50, false) == ceili(normal * 0.5), "Size, crit chance and incoming damage")
	yard.guard.equip_amulet(EmberGuard.CRIT_MEDALLION)
	_check(is_equal_approx(yard.guard.critical_rate(), 0.50), "Medallion stacks with Titan")
	_step(1800)
	_check(yard.motion.haste_left == 0 and yard.motion.titan_left == 0 and not yard.guard.titan_active
		and is_equal_approx(yard.guard.transform.x.length(), width) and is_equal_approx(yard.guard.critical_rate(), 0.25),
		"Full restoration after thirty seconds")


func _shared() -> void:
	yard.start_coop()
	yard.party.join(2)
	var guest: Dictionary = yard.party.guests[2]
	yard._set_room(true)
	_room()
	guest.rig.position = yard.guard.position + Vector2(50, 0)
	guest.motion.aim_at(yard.to_global(GOAL))
	_supply(Pack.BOMB)
	guest.pack.select_consumable(guest.pack.entry(Pack.BOMB).index)
	_check(yard.party.use_potion(guest) and yard.request_consumable(), "Simultaneous attempt at shared bomb")
	_step(15)
	_check(pack.quick_count() == 0 and guest.pack.quick_count() == 0 and yard._throws._air.size() == 1
		and yard._throws._air[0].slot == 2, "Only one projectile with guest ownership")
	_step(60)
	_supply(Pack.TITAN_POTION)
	guest.pack.select_consumable(guest.pack.entry(Pack.TITAN_POTION).index)
	_check(yard.party.use_potion(guest), "Guest uses a tonic")
	_step(70)
	_check(guest.motion.titan_left > 29 and not yard.guard.titan_active and pack.quick_count() == 0,
		"One shared potion affects just the drinker")
