extends RefCounted

const Rig = preload("res://scripts/ActiveRig.gd")
const B = preload("res://scripts/BalanceConfig.gd")

const Program = preload("res://scripts/ChipProgram.gd")
const Action = Program.Action
const Punch = Rig.Punch

var program: Program
var throttle := 0.0
var active_slot := -1
var displayed_for := 0.0
var activations := []
var timers := []
var rng := RandomNumberGenerator.new()
var wait_time := 0.0
var guard_time := 0.0
var resting := false
var strikes := 0
var blocks := 0
var next_hand := "R"
var reaction := 0.0
var clear_time := 0.0
var exit_time := 0.0
var orbit_time := 0.0
var orbit_delay := 0.0
var direction := 1.0
var combinations := 0
var flanks := 0
var last_high := true
var last_aim_high := false
var previous_technique := -1
var exiting := false


func _init(seed_value: int, configuration: Program = null, clock := B.CPU_CLOCK_MHZ) -> void:
	activations.resize(Program.SIZE)
	activations.fill(0)
	timers.resize(Program.SIZE)
	timers.fill(0.)
	program = configuration.copy() if configuration else Program.new()
	throttle = program.delay(clock)
	reaction = throttle
	rng.seed = seed_value
	wait_time = rng.randf_range(0.1, 0.45)
	next_hand = "R" if rng.randf() < 0.5 else "L"
	orbit_delay = rng.randf_range(0.65, 2.0)
	direction = 1.0 if rng.randf() < 0.5 else -1.0


func stop(bot: Rig) -> void:
	bot.tracking_error = 0.
	bot.sidestep = 0.0
	bot.stride = 0.0
	bot.guarding = false
	guard_time = 0.0


func step_aside(bot: Rig, other: Rig) -> void:
	stop(bot)
	if not bot.upright():
		return
	if bot.attacking:
		bot.recoil()
	var distance := bot.pelvis.global_position.distance_to(other.pelvis.global_position)
	if distance < 2.0 and absf(bot.pelvis.global_position.x) < 2.0:
		bot.stride = -0.82


# A lateral burst is a finite sequence of actual steps. Prefer the side
# that leaves room for the next step and puts the ropes behind the rival.
func circle(bot: Rig, other: Rig, distance: float, dt: float) -> void:
	orbit_delay -= dt
	orbit_time = maxf(orbit_time - dt, 0.)
	var at := bot.pelvis.global_position
	var tangent := bot.pelvis.global_basis.z.slide(Vector3.UP).normalized()
	var border := B.RING_HALF_SIZE - Vector2(.33, .31)
	var next := at + tangent * direction * .57
	var near_edge := absf(next.x) > border.x or absf(next.z) > border.y
	if orbit_time <= 0 and orbit_delay <= 0 and distance < 1.78:
		if near_edge or at.dot(tangent) * direction > .44:
			direction *= -1
		elif rng.randf() < .4:
			direction *= -1
		orbit_time = rng.randf_range(.86, 1.45)
		orbit_delay = orbit_time + rng.randf_range(.36, 1.16)
		flanks += 1
	elif orbit_time > 0 and near_edge and at.dot(tangent) * direction > .28:
		orbit_time = 0.
		direction *= -1
	var pace := 1.34 if other.attacking or other.guarding else 1.12
	bot.sidestep = direction * pace if orbit_time > 0 else 0.
	if absf(at.x) > border.x or absf(at.z) > border.y:
		bot.sidestep = clampf(-at.dot(tangent) * 1.4, -1.2, 1.2)


func evade_high(bot: Rig, other: Rig) -> void:
	if (
		not other.attacking
		or not other.high_target
		or other.release_time >= 0
		or other.extension > .64
	):
		return
	# Move across the incoming line unless that would move into the ropes.
	var side := 1. if other.hand == "R" else -1.
	var at := bot.pelvis.global_position
	var tangent := bot.pelvis.global_basis.z.slide(Vector3.UP).normalized()
	var projected := at + tangent * side * .45
	if absf(projected.x) > B.RING_HALF_SIZE.x or absf(projected.z) > B.RING_HALF_SIZE.y:
		side = -signf(at.dot(tangent))
	bot.evade(side)


func decide(bot: Rig, other: Rig, dt: float) -> void:
	for i in timers.size():
		if timers[i] > 0.:
			timers[i] = maxf(0., timers[i] - dt)
	# Both rigs face local +X. Track the rival's pelvis on the canvas.
	var delta := (
		bot.global_basis.inverse() * (other.pelvis.global_position - bot.pelvis.global_position)
	)
	delta.y = 0
	var distance := delta.length()
	var desired := atan2(-delta.z, delta.x)
	# Committed punches cannot track a circling opponent indefinitely.
	var error := absf(angle_difference(bot.pelvis.rotation.y, desired))
	bot.tracking_error = error
	var lean := bot.pelvis.basis.y.angle_to(Vector3.UP)
	var turn_rate := .22 if bot.attacking else (1.65 if bot.guarding else 3.4)
	turn_rate *= 1. - .66 * smoothstep(.14, .38, lean)
	bot.heading = rotate_toward(bot.heading, desired, dt * turn_rate)
	if bot.upright() and not bot.attacking:
		circle(bot, other, distance, dt)
	# Only read the level of a punch once its extension is over. A new combination
	# can exploit a repeated guard without bypassing the actual arm colliders.
	if other.attacking and other.release_time >= 0:
		last_high = other.high_target
	if strikes > 0 or distance < 1.28:
		wait_time -= dt
	displayed_for -= dt
	if displayed_for <= 0:
		active_slot = -1
	guard_time -= dt
	reaction -= dt
	if other.airborne > 0.085:
		bot.release_guard = 0.16
	if not bot.upright():
		stop(bot)
		return
	if bot.attacking:
		# Commit to the line on entry. Only step off it once the glove is returning.
		bot.stride = 0.
		bot.sidestep = 0.
		if bot.release_time < 0:
			if bot.technique == Punch.STEP_JAB and distance > .96 and error < .22:
				bot.stride = .85
		elif exiting and bot.strike_time - bot.release_time > .14 and not bot.low_target:
			circle(bot, other, distance, dt)
		return
	# Replant and face the opponent before chasing past their shoulder.
	if error > .49 and distance > .84:
		bot.stride = -.25 if distance < 1.10 else 0.
		bot.sidestep = 0.
		bot.guarding = false
		return
	var lead := next_hand if bot.hp["Arm" + next_hand] > 0 else ("L" if next_hand == "R" else "R")
	if bot.stamina < bot.attack_cost(lead):
		resting = true
	if bot.stamina >= B.RESUME_STAMINA:
		resting = false
	# Leave a clinch before accepting another attack or lifting the guard.
	if distance < 0.872 or bot.yielding or other.airborne > 0.085:
		clear_time = 0.44
	if clear_time > 0.0:
		clear_time = maxf(0.0, clear_time - dt)
		guard_time = 0.0
		bot.guarding = false
		bot.stride = -0.96 if distance < 1.08 else 0.0
		bot.sidestep = direction * .75
		return
	bot.guarding = guard_time > 0 and bot.can_guard()
	if bot.evading:
		bot.stride = 0
		bot.sidestep = 0
		return
	if bot.stagger > .12 and bot.shock > .20 and not bot.guarding:
		# Catch a heavy, clean blow on a retreating step.
		bot.stride = -.84
		bot.sidestep *= .42
		return
	if bot.guarding:
		bot.stride = 0
		bot.sidestep *= .70
		return
	if exit_time > 0:
		exit_time = maxf(0, exit_time - dt)
		if distance < 1.29 and not other.attacking:
			bot.stride = -.48 if absf(bot.sidestep) > .5 else -.80
			return
	if reaction > 0:
		return
	reaction = rng.randf_range(B.REACTION_MIN, B.REACTION_MAX) + throttle
	var ready := (
		not resting
		and wait_time <= 0
		and bot.stagger <= 0
		and error <= 0.36
		and bot.planted()
		and bot.pelvis.basis.y.y > 0.95
	)
	var index := program.choose(bot, other, distance, ready, timers)
	if index >= 0:
		activations[index] += 1
		timers[index] = program.slots[index].cooldown * .1
		active_slot = index
		displayed_for = 0.65
		bot.stride = 0
		var action: int = program.slots[index].action
		match action:
			Action.BLOCK, Action.COVER_HIGH, Action.COVER_LOW:
				bot.high_guard = action == Action.COVER_HIGH
				if action == Action.BLOCK:
					bot.high_guard = last_high or bot.hp.Head < bot.capacity.Head * B.CHIP_WEAK_HP
				guard_time = B.GUARD_TIME
				bot.guarding = true
				blocks += 1
				if action == Action.BLOCK:
					evade_high(bot, other)
			Action.SLIP:
				evade_high(bot, other)
			Action.LEFT, Action.RIGHT:
				direction = -1. if action == Action.LEFT else 1.
				orbit_time = .69
				orbit_delay = 1.12
				circle(bot, other, distance, 0.)
				flanks += 1
			Action.BACK:
				evade_high(bot, other)
				bot.stride = -0.75
			Action.CLOSE:
				advance(bot, distance)
			Action.REST:
				resting = true
				if distance < B.CHIP_REST_RANGE:
					bot.stride = -0.75
			_:
				strike(bot, other, action)
		return
	# Without a matching module the chassis only manages range and stamina.
	if distance < B.RETREAT_DISTANCE or (resting and distance < B.CHIP_REST_RANGE):
		bot.stride = -0.75
	elif resting:
		bot.stride = 0
	elif distance > 1.025:
		advance(bot, distance)
	elif error > 0.32:
		bot.stride = -0.55
	else:
		bot.stride = 0


func advance(bot: Rig, distance: float) -> void:
	# Account for the remaining travel of the current step before closing.
	var closing := bot.pelvis.linear_velocity.dot(bot.pelvis.global_basis.x)
	var gap := distance - .985 - maxf(0., closing) * .23
	bot.stride = clampf(gap * 3.4, .45, 1.14) if gap > .042 else 0.


# Choose the mechanical path independently of the chip's target. Keep a second
# shot compact at close range and use the lead foot to bridge a long entry.
func choose_technique(target: int, side: String, distance: float, high: bool, low: bool) -> int:
	match target:
		Action.JAB:
			return Punch.STEP_JAB if distance > 1.025 else Punch.STRAIGHT
		Action.CROSS:
			return Punch.STRAIGHT
		Action.RIBS:
			return Punch.UPPERCUT
		Action.HOOK:
			return Punch.HOOK
		Action.UPPERCUT:
			return Punch.UPPERCUT
		Action.OVERHAND:
			return Punch.OVERHAND
	if low:
		return Punch.STRAIGHT
	if side == "R" and distance > 1.025 and previous_technique != Punch.STEP_JAB:
		return Punch.STEP_JAB
	var roll := rng.randf()
	if distance < 1.04:
		if high and previous_technique != Punch.HOOK and roll < (.52 if combinations > 0 else .34):
			return Punch.HOOK
		if previous_technique != Punch.UPPERCUT and roll < .65:
			return Punch.UPPERCUT
	if high and previous_technique != Punch.OVERHAND and (roll > .74 or distance >= 1.04):
		return Punch.OVERHAND
	return Punch.STRAIGHT


func strike(bot: Rig, other: Rig, target := Action.ADAPT) -> void:
	var side := next_hand
	if target in [Action.JAB, Action.CROSS]:
		side = "R" if target == Action.JAB else "L"
		if bot.hp["Arm" + side] <= 0 or bot.stamina < bot.attack_cost(side):
			return
	if bot.hp["Arm" + side] == 0:
		side = "R" if side == "L" else "L"
	if bot.hp["Arm" + side] == 0:
		return
	# Favour a vulnerable target. A high guard leaves the legs exposed.
	var low := target == Action.LEGS
	var high := (
		target
		in [Action.HEAD, Action.HOOK, Action.UPPERCUT, Action.OVERHAND, Action.JAB, Action.CROSS]
	)
	if target == Action.ADAPT:
		low = other.guarding or rng.randf() < 0.12
		high = (
			not low
			and (
				other.hp.Head < other.capacity.Head * B.CHIP_WEAK_HP
				or (
					other.hp.Torso > other.capacity.Torso * 0.25
					and rng.randf() < (0.21 if last_aim_high else 0.72)
				)
			)
		)
	last_aim_high = high
	var mark: RigidBody3D = other.torso
	if high:
		mark = other.get_node("Head")
	elif low:
		mark = other.get_node("ThighR")
	var gap := other.pelvis.global_position - bot.pelvis.global_position
	var distance := gap.slide(Vector3.UP).length()
	var kind := choose_technique(target, side, distance, high, low)
	bot.sidestep = 0.
	bot.stride = .85 if kind == Punch.STEP_JAB else 0.
	bot.begin_attack(high, low, side, mark, kind)
	previous_technique = kind
	next_hand = "R" if side == "L" else "L"
	strikes += 1
	combinations += 1
	exiting = combinations >= 3 or bot.stamina < bot.attack_cost(next_hand) or low
	if not exiting:
		exiting = rng.randf() < (.14 if combinations == 1 else .66)
	if exiting:
		combinations = 0
		exit_time = rng.randf_range(.34, .62)
		wait_time = rng.randf_range(1.48, 1.92)
		orbit_time = 0.
		orbit_delay = 0.
	else:
		wait_time = rng.randf_range(.52, .72)
