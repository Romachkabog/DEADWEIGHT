extends SceneTree

var failed := false


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var ring = load("res://scenes/Sparring.tscn").instantiate()
	ring.save_path = "user://footwork_%s.json" % Time.get_ticks_usec()
	root.add_child(ring)
	ring.builds = [true, false]
	var hz := Engine.physics_ticks_per_second
	var recovered := 0
	for direction in 8:
		ring.prepare()
		ring.rival.position.x = 4
		var robot = ring.rig
		for i in 80:
			await physics_frame
		robot.knock_down()
		var angle := TAU * direction / 8.0
		robot.torso.apply_central_impulse(
			Vector3(cos(angle), 0, sin(angle)) * robot.total_mass * 1.6
		)
		for tick in 10 * hz:
			await physics_frame
			if robot.upright():
				break
		if (
			not robot.upright()
			or minf(robot.forward_foot.global_position.y, robot.rear_foot.global_position.y) < 0
		):
			push_error("Failed heavy recovery in direction %d" % direction)
			failed = true
		else:
			recovered += 1
	print("Heavy arms and light legs recovered in %d/8 directions" % recovered)

	# Check for prolonged suspension on the opponent's guard during live exchanges.
	var longest := 0
	for seed_id in [5, 6]:
		ring.builds = [seed_id == 5, seed_id == 6]
		ring.prepare()
		ring.start_bout(seed_id)
		var raised := [0, 0]
		var ticks := 0
		for i in 25 * hz:
			await physics_frame
			if ring.judge.phase != ring.Phase.FIGHT:
				raised = [0, 0]
				continue
			for side in 2:
				var bot = ring.bots[side]
				var height := minf(
					bot.forward_foot.global_position.y, bot.rear_foot.global_position.y
				)
				raised[side] = raised[side] + 1 if height > 0.10 else 0
				longest = maxi(longest, raised[side])
			ticks += 1
			if ticks == 15 * hz:
				break
		if ticks < hz or ring.landed[0] + ring.landed[1] == 0:
			push_error("No exchange in footwork test")
			failed = true
	print("Longest interval with both foot centres above 10 cm: %d ticks" % longest)
	if longest > hz / 2.0:
		push_error("Fighter suspended for over half a second")
		failed = true
	quit(1 if failed else 0)
