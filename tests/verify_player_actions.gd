extends SceneTree
## Player-only combat clock and movement. No yard input or enemy AI required.

const Combat := preload("res://game/combat_contact.gd")
const GUARD := preload("res://actors/ember_guard/EmberGuard.tscn")
const MOTION := preload("res://actors/ember_guard/guard_motion.gd")
const DAMAGE := preload("res://actors/ember_guard/guard_damage_profile.gd")
const AREA := preload("res://actors/ember_guard/guard_walkable_area.gd")
const GAIT := preload("res://actors/ember_guard/guard_locomotion.gd")

var _failures := 0
var _rig: EmberGuard
var _motion: MOTION
var _strikes: Array[StringName] = []
var _releases: Array[StringName] = []
var _finishers := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_rig = GUARD.instantiate() as EmberGuard
	root.add_child(_rig)
	_motion = MOTION.new(_rig)
	_check(not _motion.request_dash(Vector2.RIGHT), "AI and previews have no player dash")
	_motion.configure_player(1.35, 0.18, 0.6, 640.0)
	_motion.strike_started.connect(func(attack, _hand, _id): _strikes.append(attack))
	_motion.spell_released.connect(func(spell, _palm, _facing, _time): _releases.append(spell))
	_motion.finisher_impact.connect(_impact)
	_check_dash()
	_check_stun_grace()
	_check_movement()
	_check_sprint()
	_check_running_strikes()
	_check_running_boots()
	_check_flow()
	_check_combo_kicks()
	_check_rates()
	_check_finishers()
	_rig.free()
	print("Player action verification: %d failures." % _failures)
	quit(int(_failures > 0))


func _setup(item: StringName, facing := 1) -> void:
	_check(_rig.equip_hand(&"near", item), "Equip %s" % item)
	_rig.position = Vector2.ZERO
	_motion.reset(facing)
	_strikes.clear()
	_releases.clear()


func _check_stun_grace() -> void:
	for kind in [&"hit_reaction", &"stagger", &"knockdown"]:
		_setup(&"falchion")
		var hit := Combat.apply_damage(_motion, 100, kind, Vector2.LEFT, 8)
		_check(hit.amount == 8 and _motion.resists_stun(), "First hit causes %s" % kind)
		_motion.advance(0.1, 0, false)
		var state := _motion.combat_state()
		var second := Combat.apply_damage(_motion, 92, &"knockdown", Vector2.RIGHT, 9)
		_check(second.amount == 9 and second.pause == 0 and state == _motion.combat_state(),
			"Further hits deal damage without replacing the original reaction")
		for i in 240:
			if _motion.snapshot().reaction.is_empty():
				break
			_motion.advance(1.0 / 60, 0, false)
		_check(_motion.request_attack(&"horizontal"), "Can strike immediately after %s" % kind)
		var third := Combat.apply_damage(_motion, 83, &"stagger", Vector2.LEFT, 7)
		_check(third.amount == 7 and _motion.attack_name() == &"horizontal", "Damage leaves counterattack intact")
		_motion.advance(0.97, 1, true)
		_check(_motion.resists_stun(), "One full second starts on return of control")
		_motion.advance(0.04, 1, true)
		_check(not _motion.resists_stun() and _motion.receive_hit(DAMAGE.new(), Vector2.LEFT),
			"A new hit can interrupt after the grace period")
		var lethal := Combat.apply_damage(_motion, 5, &"stagger", Vector2.LEFT, 8)
		_check(lethal.fatal and _motion.combat_state() == &"dying", "Grace cannot suppress a lethal hit")
	_motion.reset()
	_check(not _motion.resists_stun(), "Restart clears stun protection")


func _check_dash() -> void:
	for facing: int in [-1, 1]:
		_setup(&"greatsword", facing)
		_motion.request_attack(&"heavy")
		_motion.advance(0.21, 0, false)
		_motion.hitstop(0.08)
		_check(_motion.request_dash(Vector2.ZERO), "Dash breaks a frozen heavy windup")
		_check(not _motion.receive_hit(DAMAGE.new(), Vector2.LEFT, true), "Invulnerable throughout dash")
		_check(not _motion.request_attack() and not _motion.request_cast(&"lightning"), "No attacks during dash")
		_motion.advance(0.18, 0, false)
		_check(not _motion.is_dashing() and absf(_rig.position.x - 115.2 * facing) < 0.01,
			"Stationary dash follows facing at the configured speed")
		_check(not _motion.request_dash(Vector2.UP) and is_equal_approx(_motion.snapshot().dash_cooldown, 0.42),
			"Dash cooldown starts at activation")
		_motion.advance(0.42, 0, false)
		_check(_motion.request_dash(Vector2.UP) and _strikes.is_empty(), "No delayed hit from a cancelled attack")
	_setup(&"pistol")
	var area := AREA.new(Rect2(-250, -250, 500, 500), [Rect2(70, -60, 3, 120)])
	_motion.request_shot()
	_motion.request_dash(Vector2.RIGHT)
	_motion.advance_2d(0.18, Vector2.ZERO, false, area)
	_check(absf(_rig.position.x - 55.0) < 0.01 and _releases.is_empty(), "Swept dash stops at narrow obstacle and cancels pending gun")
	_check(_motion.receive_hit(DAMAGE.new(), Vector2.LEFT), "Damage resumes at dash exit")
	_setup(&"rifle")
	_motion.set_trigger(&"near", true)
	_motion.request_jump(Vector2.RIGHT, true)
	_motion.advance_2d(0.2, Vector2.RIGHT, true, area)
	var height: float = _motion.snapshot().visual_height
	_check(_motion.request_dash(Vector2.UP), "Can cancel an aerial burst")
	_check(not _motion.request_jump(Vector2.DOWN), "Air dash cannot be interrupted by a second jump")
	_motion.advance_2d(0.18, Vector2.ZERO, false, area)
	_check(height > 1.0 and _motion.snapshot().visual_height > 1.0 and _rig.position.y < -65,
		"Air dash keeps the jump arc and moves in depth")
	_check(_motion.request_jump(Vector2.DOWN) and not _motion.request_jump(), "One aerial jump remains after dash")
	_motion.advance_2d(0.93, Vector2.ZERO, false, area)
	_check(not _motion.is_jumping() and not _motion.is_dashing(), "Dash does not trap landing")


func _check_movement() -> void:
	for running: bool in [true, false]:
		_setup(&"falchion")
		_motion.advance(0.07, 1, running)
		var speed := GAIT.speed(running) * 1.35
		_check(absf(_motion.snapshot().plane_velocity.x - speed) < 0.05, "Reach player speed within 70 ms")
		_motion.advance(0.02, -1, running)
		_check(absf(_motion.snapshot().plane_velocity.x + speed) < 0.05, "Reverse without gliding")
		_motion.request_attack()
		var start := _rig.position.x
		_motion.advance(0.28, 1, running)
		_check(_rig.position.x - start > speed * 0.14 and _strikes == [&"horizontal"], "Keep moving during swing")
		_motion.advance(0.05, 0, running)
		_check(_motion.request_cast(&"lightning"), "The other hand starts a spell during melee recovery")
		start = _rig.position.x
		_motion.advance(0.31, 1, running)
		_check(_rig.position.x - start > speed * 0.18 and _releases == [&"lightning"], "Cast on the move")
		_check(_motion.request_attack(&"kick"), "Kick cancels released spell")


func _check_sprint() -> void:
	var area := AREA.new(Rect2(-1200, -600, 2400, 1200), [Rect2(450, -60, 2, 120)])
	var speed := GAIT.RUN_SPEED * 1.35 * 3.0
	_setup(&"falchion")
	_rig.equip_hand(&"far", EmberGuard.CRYSTAL_STAFF)
	_motion.charge_lightning_sprint()
	_motion.advance_2d(0.25, Vector2.RIGHT, false, area)
	_check(_motion.request_attack(), "Start a slash during sprint")
	_motion.advance_2d(0.2, Vector2.RIGHT, false, area)
	_check(_motion.snapshot().sprinting and absf(_motion.snapshot().plane_velocity.x - speed) < 0.05,
		"Sprint keeps moving through a slash")
	_motion.advance_2d(0.6, Vector2.RIGHT, false, area)
	_check(absf(_rig.position.x - 435.0) < 0.01 and not _motion.snapshot().sprinting,
		"A thin obstacle stops the player and sprint trail")
	_motion.advance_2d(0.2, Vector2(-1, -1), true, area)
	var velocity: Vector2 = _motion.snapshot().plane_velocity / AREA.GROUND_PROJECTION
	_check(absf(velocity.length() - speed) < 0.05, "Diagonal sprint has the same ground speed")
	_motion.advance_2d(0.2, Vector2.LEFT, true, area)
	_check(_motion.request_jump(Vector2.LEFT, true), "Jump from sprint")
	_motion.advance_2d(0.25, Vector2.LEFT, true, area)
	_check(_motion.snapshot().visual_height > 0.0 and absf(_motion.snapshot().plane_velocity.x + speed) < 0.05,
		"Takeoff preserves sprint momentum")
	_motion.reset()
	_motion.charge_lightning_sprint()
	_motion.advance(3.55, 0, true)
	_motion.advance(0.20, 1, true)
	_motion.request_jump(Vector2.RIGHT, true)
	_motion.advance(0.29, 1, true)
	var state := _motion.snapshot()
	_check(state.visual_height > 0.0 and not state.sprinting and state.lightning_sprint_left == 0.0
		and state.air_plane_velocity.x <= GAIT.RUN_SPEED * 1.35 + 0.01,
		"An airborne sprint loses the speed bonus four seconds after impact")
	_rig.equip_hand(&"far", &"")


func _check_running_strikes() -> void:
	var speed := GAIT.speed(true) * 1.35
	for item: StringName in [&"falchion", &"dagger", &"greatsword", &"battle_axe"]:
		for direction: int in [-1, 1]:
			_setup(item, direction)
			_motion.advance(0.2, direction, true)
			var start := _rig.position.x
			_check(_motion.request_attack(), "Begin running strike with %s" % item)
			var profile: Dictionary = _motion.snapshot().profile
			var contact: float = profile.active.x + MOTION.STEP
			_motion.advance(contact, direction, true)
			_check(_motion.snapshot().active and absf((_rig.position.x - start) * direction - speed * contact) < 0.01,
				"%s keeps full run speed up to contact" % item)
			var impact := _rig.position.x
			_motion.hitstop(0.08)
			_motion.advance(0.08, direction, true)
			_check(is_equal_approx(_motion.snapshot().time, contact) and absf((_rig.position.x - impact) * direction - speed * 0.08) < 0.01,
				"%s freezes the swing while the runner advances" % item)
			_motion.advance(profile.duration - contact, direction, true)
			_check(_strikes.size() == 1 and absf((_rig.position.x - start) * direction - speed * (profile.duration + 0.08)) < 0.01,
				"%s returns to a full run after one strike" % item)
	_setup(&"greatsword")
	_motion.advance(0.2, 1, true)
	_motion.request_attack()
	_motion.advance(_motion.snapshot().profile.active.x + MOTION.STEP, 1, true)
	var wall := _rig.position.x + 20.0
	var area := AREA.new(Rect2(-500, -200, 1000, 400), [Rect2(wall, -60, 3, 120)])
	_motion.hitstop(0.08)
	_motion.advance_2d(0.08, Vector2.RIGHT, true, area)
	_check(absf(_rig.position.x - (wall - 15.0)) < 0.01, "Impact stride stops at thin obstacles")


func _check_running_boots() -> void:
	var reference: Array[Vector2] = []
	for attacking: bool in [false, true]:
		_setup(&"greatsword")
		_motion.advance(0.38, 1, true)
		if attacking:
			_motion.request_attack()
		var error := 0.0
		for frame in 70:
			_motion.advance(1.0 / 60.0, 1, true)
			for foot: Dictionary in _rig.diagnostics().contacts:
				if attacking:
					error = maxf(error, reference.pop_front().distance_to(foot.point))
				else:
					reference.append(foot.point)
		_check(error < 0.05, "Boots follow the uninterrupted run through windup and recovery (%.3f px)" % error)


func _check_flow() -> void:
	_setup(&"battle_axe")
	_check(_motion.request_attack(), "Begin axe attack")
	_motion.advance(0.62, 0, false)
	_check(not _motion.request_attack(&"kick") and not _motion.cancel_recovery(), "Active hit cannot be cut short by a regular action")
	_motion.advance(0.12, 0, false)
	_check(_motion.request_attack(&"kick"), "Kick during axe recovery")
	_motion.advance(0.48, 0, false)
	_check(_motion.cancel_recovery() and _rig.equip_hand(&"near", &"pistol"), "Switch during kick recovery")
	_motion.request_shot()
	_motion.advance(0.14, 0, false)
	_check(_motion.request_dash(Vector2.LEFT), "Dash out of recoil")
	_motion.advance(0.18, 0, false)
	_check(_motion.request_cast(&"lightning"), "Cast immediately at dash exit")
	_motion.advance(0.31, 0, false)
	_check(_motion.cancel_recovery() and _rig.equip_hand(&"near", &"greatsword") and _motion.request_attack(), "Switch to greatsword after spell")
	_motion.advance(0.75, 0, false)
	_check(_strikes == [&"heavy", &"kick", &"heavy"] and _releases == [&"pistol", &"lightning"],
		"Mixed chain releases exactly once per action")
	_setup(&"falchion")
	_motion.request_attack()
	_motion.request_attack()
	_motion.advance(0.47, 0, false)
	_check(_motion.snapshot().attack == &"reverse", "Buffered follow-up keeps authored cadence")
	_motion.advance(0.7, 0, false)
	_check(_strikes == [&"horizontal", &"reverse"], "Each chained strike has a single contact window")


func _check_combo_kicks() -> void:
	_check(is_equal_approx(_motion.combo_kick_chance, 0.05), "Default kick substitution chance")
	for item: StringName in [&"falchion", &"dagger"]:
		for chance: float in [0.0, 1.0]:
			_setup(item)
			_motion.combo_kick_chance = chance
			_motion.request_attack()
			_motion.request_attack()
			_motion.advance(_motion.snapshot().profile.chain_at, 0, false)
			_motion.request_attack()
			_check(_motion.snapshot().queued_attack == &"overhead" and not _motion.request_attack(),
				"Queue preserves the intended third cut without rerolling")
			_motion.advance(1.4, 0, false)
			var expected := &"kick" if chance == 1.0 else &"overhead"
			_check(_strikes == [&"horizontal", &"reverse", expected], "%s combo ends in exactly one %s" % [item, expected])
	for item: StringName in [&"greatsword", &"battle_axe"]:
		_setup(item)
		_motion.combo_kick_chance = 1.0
		_check(_motion.request_attack(&"", &"far"), "%s secondary input starts the heavy strike" % item)
		_motion.advance(.76, 0.0, false)
		var unqueued := not _motion.request_attack(&"", &"near")
		_motion.advance(.40, 0.0, false)
		_check(unqueued and _strikes == [&"heavy"] and not _motion.snapshot().attacking,
			"%s completes one heavy strike without a chained strike or combo kick" % item)
	for explicit in 3:
		_setup(&"falchion")
		for link in 3:
			if link == 2:
				_motion.advance(_motion.snapshot().profile.chain_at, 0, false)
			_motion.request_attack(MOTION.COMBO[link] if explicit == link else &"")
		_motion.advance(1.4, 0, false)
		_check(_strikes == MOTION.COMBO, "Explicit link %d does not yield a random finisher" % (explicit + 1))
	_setup(&"falchion")
	_motion.request_attack()
	_rig.equip_hand(&"far", &"dagger")
	_motion.request_attack()
	_motion.advance(_motion.snapshot().profile.chain_at, 0, false)
	_motion.request_attack()
	_motion.advance(1.4, 0, false)
	_check(_strikes == MOTION.COMBO, "A changed hand breaks eligibility even if the active blade remained equipped")
	_rig.equip_hand(&"far", &"")
	_setup(&"falchion")
	_motion.request_jump()
	_motion.advance(0.18, 0, false)
	_motion.request_attack()
	_motion.request_attack()
	_motion.advance(_motion.snapshot().profile.chain_at, 0, false)
	_motion.request_attack()
	_motion.advance(1.4, 0, false)
	_check(_strikes == MOTION.COMBO, "An airborne combo crossing touchdown never turns into a grounded kick")
	_motion.combo_kick_chance = 0.05


func _check_rates() -> void:
	_setup(&"greatsword")
	_motion.request_attack(&"heavy")
	_motion.request_dash(Vector2.RIGHT)
	_motion.advance(0.2, 0, false)
	_check(not _motion.request_attack(), "Dash cannot bypass the heavy weapon rate")
	_motion.hitstop(0.1)
	_motion.advance(0.4, 0, false)
	_check(is_zero_approx(_motion.snapshot().dash_cooldown), "Dash recharges during hitstop")
	_motion.advance(0.2, 0, false)
	_check(not _motion.request_attack(), "Melee recovery clock remains frozen by hitstop")
	_setup(&"pistol")
	_motion.request_shot()
	_motion.advance(0.16, 0, false)
	_check(_motion.cancel_recovery(), "Cancel pistol recovery")
	_rig.equip_hand(&"near", &"falchion")
	_rig.equip_hand(&"far", &"pistol")
	_check(not _motion.request_shot(&"far"), "Changing hands does not reset a pistol")
	_rig.equip_hand(&"far", &"")
	_motion.request_cast(&"lightning")
	_motion.advance(0.13, 0, false)
	_motion.request_dash(Vector2.RIGHT)
	_motion.advance(0.22, 0, false)
	_check(_releases == [&"pistol"] and not _motion.request_cast(&"lightning"), "Interrupted spell has no ghost release or free recast")
	for weapon: StringName in [&"smg", &"rifle"]:
		for kick: bool in [true, false]:
			_setup(weapon)
			_motion.set_trigger(&"near", true)
			_motion.advance(0.165, 0, false)
			var started := _motion.request_attack(&"kick") if kick else _motion.request_cast(&"lightning")
			_motion.advance(0.5, 0, false)
			if weapon == &"smg" and not kick:
				_check(started and _releases.count(weapon) >= 5 and _releases.count(&"lightning") == 1,
					"Held SMG fire continues while the other hand casts")
			else:
				_check(started and _releases.count(weapon) == 1, "Kick or two-hand cast stops held %s fire" % weapon)


func _impact() -> void:
	_finishers += 1
	_check(is_equal_approx(_motion.snapshot().finisher_progress, 0.52), "Impact is aligned with finisher pose")
	_motion.hitstop(0.1)


func _check_finishers() -> void:
	for item: StringName in [&"falchion", &"dagger", &"battle_axe", &"greatsword", &"shotgun", &"rifle", &"pistol", &"smg", &"tesla", &""]:
		_setup(item)
		_finishers = 0
		_check(_motion.request_finisher(-1, 0.45) and _motion.facing() == -1, "Start %s finisher" % item)
		_motion.advance(0.25, 1, true)
		_check(_finishers == 1 and _motion.execution_invulnerable and not _motion.receive_hit(DAMAGE.new(), Vector2.LEFT)
			and not _motion.request_dash(Vector2.RIGHT) and not _motion.request_attack(), "Uninterruptible %s execution" % item)
		_motion.advance(0.3, 1, true)
		_check(_finishers == 1 and not _motion.execution_invulnerable and _strikes.is_empty() and _releases.is_empty(),
			"Execution produces exactly one contextual hit and respects hitstop")
	_motion.request_finisher(1, 0.45)
	_motion.reset()
	_check(not _motion.execution_invulnerable, "Reset clears finisher protection")


func _check(value: bool, label: String) -> void:
	if not value:
		_failures += 1
		push_error(label)
