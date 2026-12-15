extends RefCounted

const Rig = preload("res://scripts/ActiveRig.gd")
const B = preload("res://scripts/BalanceConfig.gd")

const Program = preload("res://scripts/ChipProgram.gd")
const Action = Program.Action

var program: Program
var throttle := 0.0
var active_slot := -1
var displayed_for := 0.0
var activations := [0, 0, 0, 0, 0, 0]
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


func _init(seed_value: int, configuration: Program = null, clock := B.CPU_CLOCK_MHZ) -> void:
	program = configuration.copy() if configuration else Program.new()
	throttle = program.delay(clock)
	reaction = throttle
	rng.seed = seed_value
	wait_time = rng.randf_range(0.1, 0.45)
	next_hand = "R" if rng.randf() < 0.5 else "L"


func stop(bot: Rig) -> void:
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


func decide(bot: Rig, other: Rig, dt: float) -> void:
	# Both rigs face local +X. Track the rival's pelvis on the canvas.
	var delta := (
		bot.global_basis.inverse() * (other.pelvis.global_position - bot.pelvis.global_position)
	)
	delta.y = 0
	var distance := delta.length()
	bot.heading = atan2(-delta.z, delta.x)
	if strikes > 0 or distance < 1.28:
		wait_time -= dt
	displayed_for -= dt
	if displayed_for <= 0:
		active_slot = -1
	guard_time -= dt
	reaction -= dt
	if other.airborne > 0.085:
		bot.release_guard = 0.16
	if bot.attacking or not bot.upright():
		stop(bot)
		return
	var lead := next_hand if bot.hp["Arm" + next_hand] > 0 else ("L" if next_hand == "R" else "R")
	if bot.stamina < bot.attack_cost(lead):
		resting = true
	if bot.stamina >= B.RESUME_STAMINA:
		resting = false
	# Leave a clinch before accepting another attack or lifting the guard.
	if distance < 0.98 or bot.yielding or other.airborne > 0.085:
		clear_time = 0.32
	if clear_time > 0.0:
		clear_time = maxf(0.0, clear_time - dt)
		guard_time = 0.0
		bot.guarding = false
		bot.stride = -0.88 if distance < 1.17 else 0.0
		return
	bot.guarding = guard_time > 0 and bot.can_guard()
	if bot.guarding:
		bot.stride = 0
		return
	if exit_time > 0:
		exit_time = maxf(0, exit_time - dt)
		if distance < 1.24 and not other.attacking:
			bot.stride = -0.76
			return
	if reaction > 0:
		return
	reaction = rng.randf_range(B.REACTION_MIN, B.REACTION_MAX) + throttle
	var error := absf(wrapf(bot.heading - bot.pelvis.rotation.y, -PI, PI))
	var ready := (
		not resting
		and wait_time <= 0
		and bot.stagger <= 0
		and error <= 0.27
		and bot.planted()
		and bot.pelvis.basis.y.y > 0.95
	)
	var index := program.choose(bot, other, distance, ready)
	if index >= 0:
		activations[index] += 1
		active_slot = index
		displayed_for = 0.65
		bot.stride = 0
		match program.slots[index].action:
			Action.BLOCK:
				guard_time = B.GUARD_TIME
				bot.guarding = true
				blocks += 1
			Action.BACK:
				bot.stride = -0.75
			Action.CLOSE:
				advance(bot, distance)
			Action.REST:
				resting = true
				if distance < B.CHIP_REST_RANGE:
					bot.stride = -0.75
			_:
				strike(bot, other, program.slots[index].action)
		return
	# Without a matching module the chassis only manages range and stamina.
	if distance < B.RETREAT_DISTANCE or (resting and distance < B.CHIP_REST_RANGE):
		bot.stride = -0.75
	elif resting:
		bot.stride = 0
	elif distance > B.ATTACK_DISTANCE:
		advance(bot, distance)
	elif error > 0.32:
		bot.stride = -0.55
	else:
		bot.stride = 0


func advance(bot: Rig, distance: float) -> void:
	bot.stride = clampf((distance - 1.09) * 3.25, 0.44, 1.05)


func strike(bot: Rig, other: Rig, target := Action.ADAPT) -> void:
	var side := next_hand
	if bot.hp["Arm" + side] == 0:
		side = "R" if side == "L" else "L"
	if bot.hp["Arm" + side] == 0:
		return
	# Favour a vulnerable target. A high guard leaves the legs exposed.
	var low := target == Action.LEGS
	var high := target == Action.HEAD
	if target == Action.ADAPT:
		low = other.guarding or rng.randf() < 0.12
		high = (
			not low
			and (
				other.hp.Head < other.capacity.Head * B.CHIP_WEAK_HP
				or (other.hp.Torso > other.capacity.Torso * 0.25 and rng.randf() < 0.6)
			)
		)
	bot.begin_attack(high, low, side)
	next_hand = "R" if side == "L" else "L"
	strikes += 1
	# Reset range after a two-punch exchange; pressure programs close again sooner.
	if strikes % 2 == 0:
		exit_time = 0.28
	wait_time = rng.randf_range(1.15, 1.95)
