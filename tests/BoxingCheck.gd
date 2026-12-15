extends SceneTree

const Hit = preload("res://scripts/GloveHit.gd")
const Rig = preload("res://scripts/ActiveRig.gd")
var failed := false
var ring


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)


func strike(heavy: bool, distance: float, hand: String, high: bool, cover: int = -1) -> StringName:
	ring.builds = [heavy, heavy]
	ring.prepare()
	var bot: Rig = ring.rig
	var opponent: Rig = ring.rival
	bot.position.x = -distance * .5
	opponent.position.x = distance * .5
	for tick in 65:
		await physics_frame
	var goal: RigidBody3D = opponent.get_node("Head" if high else "Torso")
	opponent.guarding = cover >= 0
	opponent.high_guard = cover == 1
	bot.begin_attack(high, false, hand, goal)
	for tick in 84:
		await physics_frame
		var hit := Hit.new()
		if bot.can_hit() and hit.sample(bot, opponent):
			return hit.zone
	return &""


func run() -> void:
	ring = load("res://scenes/Sparring.tscn").instantiate()
	ring.save_path = "user://boxing_%s.json" % Time.get_ticks_usec()
	root.add_child(ring)
	var accurate := 0
	for distance in [.94, 1.02]:
		for heavy in [false, true]:
			for hand in ["R", "L"]:
				for high in [true, false]:
					var result: StringName = await strike(heavy, distance, hand, high)
					if result == (&"Head" if high else &"Torso"):
						accurate += 1
					elif result != &"" or distance < 1.:
						check(
							false,
							(
								"Wrong contact at %.2f with %s, high=%s, zone=%s"
								% [distance, hand, high, result]
							)
						)
	check(accurate >= 14, "Both hands must be able to reach open targets")
	print("Open head and torso contacts: %d/16" % accurate)
	for cover in [0, 1]:
		for high in [false, true]:
			var result: StringName = await strike(false, 1.02, "L", high, cover)
			if high == (cover == 1):
				check(result in [&"ArmL", &"ArmR"], "Matching guard did not intercept")
			else:
				check(result == (&"Head" if high else &"Torso"), "Guard covered both levels")
	print("Checked high and low guard interception")

	# Two light chassis used to stall at an angle after crossing.
	for profile in [0, 4]:
		for i in 2:
			var kit := Rig.Kit.new()
			kit.models.fill(profile)
			ring.loadouts[i].kit = kit
		ring.prepare()
		ring.start_bout(profile + 8)
		var max_angle := 0.
		var max_gap := 0
		var gap := 0
		var landed := 0
		var side_ticks := 0
		var ticks := 0
		for i in 5400:
			await physics_frame
			if ring.judge.phase == ring.Phase.FINISHED:
				break
			if ring.judge.phase != ring.Phase.FIGHT:
				gap = 0
				continue
			var span: Vector3 = ring.rival.pelvis.global_position - ring.rig.pelvis.global_position
			max_angle = maxf(max_angle, absf(atan2(span.z, span.x)))
			if absf(ring.rig.sidestep) > .5 or absf(ring.rival.sidestep) > .5:
				side_ticks += 1
			var hits: int = ring.landed[0] + ring.landed[1]
			if hits != landed:
				landed = hits
				gap = 0
			gap += 1
			max_gap = maxi(max_gap, gap)
			ticks += 1
			if ticks >= Engine.physics_ticks_per_second * 18:
				break
		print(
			(
				"Profile %d / bearing %.1f degrees / hits %d / longest gap %.2fs"
				% [
					profile,
					rad_to_deg(max_angle),
					landed,
					max_gap / float(Engine.physics_ticks_per_second)
				]
			)
		)
		check(max_angle > .30 and side_ticks > 90, "Missing lateral footwork")
		check(
			landed >= 4 and max_gap < Engine.physics_ticks_per_second * 9,
			"Fighters failed to turn and re-engage"
		)
	quit(1 if failed else 0)
