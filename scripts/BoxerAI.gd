extends RefCounted

const Rig = preload("res://scripts/ActiveRig.gd")
const B = preload("res://scripts/BalanceConfig.gd")

var rng := RandomNumberGenerator.new()
var wait_time := 0.0
var guard_time := 0.0
var resting := false
var strikes := 0
var blocks := 0
var read_attack := false
var next_hand := "R"
var reaction := 0.0


func _init(seed_value: int) -> void:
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
	if not other.attacking:
		read_attack = false
	guard_time -= dt
	reaction -= dt
	if bot.attacking or not bot.upright():
		stop(bot)
		return
	if bot.stamina < (B.HEAVY_COST if bot.heavy else B.STRIKE_COST):
		resting = true
	if bot.stamina >= B.RESUME_STAMINA:
		resting = false
	bot.guarding = guard_time > 0 and bot.can_guard()
	if bot.guarding:
		bot.stride = 0
		return
	if reaction > 0:
		return
	reaction = rng.randf_range(B.REACTION_MIN, B.REACTION_MAX)
	if (
		other.attacking
		and not read_attack
		and other.release_time < 0
		and distance < 1.4
		and bot.can_guard()
		and not other.low_target
	):
		read_attack = true
		if rng.randf() < B.BLOCK_CHANCE:
			guard_time = B.GUARD_TIME
			bot.guarding = true
			bot.stride = 0
			blocks += 1
			return
		# Let the glove pass, then try to counter during the return.
		if rng.randf() < B.COUNTER_CHANCE:
			wait_time = maxf(wait_time, 0.28)
			bot.stride = -0.5
			return
	var error := absf(wrapf(bot.heading - bot.pelvis.rotation.y, -PI, PI))
	if distance < B.RETREAT_DISTANCE or (resting and distance < 1.32):
		bot.stride = -0.75
	elif resting:
		bot.stride = 0
	elif distance > B.ATTACK_DISTANCE:
		bot.stride = clampf((distance - 1.07) * 3.5, 0.54, 1.0)
	elif error > 0.32:
		bot.stride = -0.55
	else:
		bot.stride = 0
		if wait_time <= 0 and bot.stagger <= 0:
			strike(bot, other)


func strike(bot: Rig, other: Rig) -> void:
	var side := next_hand
	if bot.hp["Arm" + side] == 0:
		side = "R" if side == "L" else "L"
	if bot.hp["Arm" + side] == 0:
		return
	# Favour a vulnerable target. A high guard leaves the legs exposed.
	var low := other.guarding or rng.randf() < 0.12
	var high: bool = not low and (other.hp.Head < 25 or (other.hp.Torso > 25 and rng.randf() < 0.6))
	bot.begin_attack(high, low, side)
	next_hand = "R" if side == "L" else "L"
	strikes += 1
	wait_time = rng.randf_range(1.15, 1.95)
