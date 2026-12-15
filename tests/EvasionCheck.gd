extends SceneTree

const Hit = preload("res://scripts/GloveHit.gd")
const B = preload("res://scripts/BalanceConfig.gd")
var ring
var failed := false


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)


func switch_flank(profile: int) -> void:
	ring.prepare()
	var bot = ring.rig
	bot.position = Vector3(-.41, 0, 1.3)
	ring.rival.position.x = 5
	var peak := 0.
	var airborne := 0.
	var turns := 0
	var prev := 0
	for tick in 600:
		await physics_frame
		if tick == 90:
			bot.sidestep = 1.
		if tick == 220:
			bot.sidestep = -1.1
		if tick == 345:
			bot.sidestep = 0.
		var sign_z := int(signf(bot.feet.intent.y))
		if sign_z != 0:
			if prev != 0 and prev != sign_z:
				turns += 1
			prev = sign_z
		peak = maxf(peak, bot.pelvis.global_position.z)
		airborne = maxf(airborne, bot.airborne)
		if tick == 525:
			print(
				(
					"Profile %d / rope z %.2f / final z %.2f / airborne %.3fs"
					% [profile, peak, bot.pelvis.global_position.z, airborne]
				)
			)
			check(peak > 1.5 and peak <= B.RING_HALF_SIZE.y + .24, "Failed approach to ropes")
			check(
				peak - bot.pelvis.global_position.z > .15 and turns == 1, "No controlled reversal"
			)
			check(airborne < .09, "Lost support during direction change")
		if tick > 525 and (bot.feet.swing != 0 or bot.pelvis.linear_velocity.length() > .08):
			check(false, "Uncommanded steps or drift after settling")
			break


func avoid(hand: String, threat: bool) -> bool:
	ring.prepare()
	var bot = ring.rig
	var other = ring.rival
	bot.position.x = -.485
	other.position.x = .485 if threat else 3.
	for tick in 80:
		await physics_frame
	var head: Node3D = bot.get_node("Head")
	var start := head.position
	var side := 1. if hand == "R" else -1.
	var lateral := 0.
	var dip := 0.
	var zone := &""
	if threat:
		other.begin_attack(true, false, hand, head)
	for tick in 135:
		if tick == 3:
			bot.evade(side)
			bot.evade(-side)
			check(
				bot.evading and bot.stamina == 100. - B.DODGE_COST, "Missing dodge cost or cooldown"
			)
		await physics_frame
		lateral = maxf(lateral, side * (head.position.z - start.z))
		dip = maxf(dip, 1.03 - bot.pelvis.position.y)
		if threat and zone == &"" and other.can_hit():
			var hit := Hit.new()
			if hit.sample(other, bot):
				zone = hit.zone
	if not threat:
		check(lateral > .18 and dip > .065, "Head or knee motion missing")
		check(
			not bot.evading and head.position.distance_to(start) < .065 and bot.planted(),
			"Failed return to stance"
		)
	return zone == &""


func run() -> void:
	ring = load("res://scenes/Sparring.tscn").instantiate()
	ring.save_path = "user://evasion_%d.json" % Time.get_ticks_usec()
	root.add_child(ring)
	var misses := 0
	for profile in [0, 4, 6]:
		var kit = ring.rig.Kit.new()
		if profile == 6:
			kit.models = [1, 4, 0, 5, 4, 1, 0, 5, 5, 0]
		else:
			kit.models.fill(profile)
		ring.loadouts[0].kit = kit
		await switch_flank(profile)
		for hand in ["R", "L"]:
			await avoid(hand, false)
			if await avoid(hand, true):
				misses += 1
	print("Early slips with no glove contact: %d/6" % misses)
	check(misses >= 2, "High shots followed the head after commitment")
	quit(1 if failed else 0)
