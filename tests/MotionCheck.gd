extends SceneTree

# Fixed observation windows for comparing changes to gait and tracking.
const PROFILES := [0, 2, 4, 6, 1, 5]
const ASYMMETRIC := [1, 4, 0, 5, 4, 1, 0, 5, 5, 0]
var ring
var failed := false
var samples := {}
var feet := {}
var hz := Engine.physics_ticks_per_second


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)


func configure(profile: int) -> void:
	for i in 2:
		var kit = ring.rig.Kit.new()
		if profile == 6:
			kit.models = ASYMMETRIC.duplicate()
		else:
			kit.models.fill(profile)
		ring.loadouts[i].kit = kit
	ring.prepare()
	feet.clear()


func note(key: String, value: float) -> void:
	if not samples.has(key):
		samples[key] = []
	samples[key].append(value)


func report(group: String) -> Dictionary:
	var means := {}
	var line := group + " (mean / p95)"
	for key in samples:
		var values: Array = samples[key]
		var total := 0.
		for value in values:
			total += value
		values.sort()
		means[key] = total / values.size()
		line += " %s %.2f/%.2f" % [key, means[key], values[int(.95 * values.size())]]
		if key == "step_cm":
			line += " (%d)" % values.size()
	print(line)
	samples.clear()
	return means


func contact(foot: RigidBody3D, measuring := true) -> void:
	track(foot, foot.global_position, foot.get_contact_count() > 0, measuring)


func track(foot: RigidBody3D, at: Vector3, touching: bool, measuring: bool) -> void:
	var point := at.slide(Vector3.UP)
	var down := at.y < .075 and touching
	if not feet.has(foot):
		if not down:
			return
		feet[foot] = {"down": false, "last": point, "off": point, "ticks": 0}
	var state: Dictionary = feet[foot]
	if not measuring:
		# Preserve the last actual support, even during an attack or a slip.
		# Resuming in mid-air must not move the start of the step to that point.
		if down:
			state.off = point
		state.down = false
		state.ticks = 0
		return
	if down:
		if state.down:
			note("slide_cm_s", point.distance_to(state.last) * hz * 100.)
		if state.ticks >= 5:
			var distance := point.distance_to(state.off)
			note("step_cm", distance * 100.)
			note("short_pct", 100. if distance < .105 else 0.)
		state.off = point
		state.ticks = 0
	elif at.y > .08:
		state.ticks += 1
	state.last = point
	state.down = down


func check_landing() -> void:
	var foot := RigidBody3D.new()
	track(foot, Vector3.ZERO, true, true)
	# A 30 cm stride interrupted by a punch, then a genuine 5 cm shuffle.
	track(foot, Vector3(.2, .14, 0), false, false)
	for x in [.30, .35]:
		for tick in 6:
			track(foot, Vector3(x - .04, .11, 0), false, true)
		track(foot, Vector3(x, 0, 0), true, true)
	check(samples.get("short_pct", []) == [0., 100.], "Incorrect stride after mid-air cut")
	samples.clear()
	feet.clear()
	foot.free()


func sample(bot, other = null) -> void:
	var chest: Basis = bot.torso.global_basis
	var hip: Basis = bot.pelvis.global_basis
	var lateral := hip.z.slide(Vector3.UP).normalized()
	var roll := absf(rad_to_deg(asin(clampf(lateral.dot(chest.y), -1., 1.))))
	note("roll", roll)
	note("tilt", rad_to_deg(chest.y.angle_to(Vector3.UP)))
	if other:
		var line: Vector3 = (other.pelvis.global_position - bot.pelvis.global_position).slide(
			Vector3.UP
		)
		var hip_error := rad_to_deg(hip.x.slide(Vector3.UP).angle_to(line))
		var yaw := rad_to_deg(chest.x.slide(Vector3.UP).angle_to(line))
		var speed: float = bot.pelvis.linear_velocity.slide(Vector3.UP).length()
		note("yaw", yaw)
		note("hip", hip_error)
		note("roll_over_20" if hip_error > 20 else "aligned_roll", roll)
		if speed > .35:
			note("moving_yaw", yaw)
		elif speed < .12:
			note("slow_yaw", yaw)
	contact(bot.forward_foot)
	contact(bot.rear_foot)


func paths() -> void:
	for profile in [0, 2, 4, 6]:
		configure(profile)
		var bot = ring.rig
		bot.position.x = 0
		ring.rival.position.x = 4
		for tick in 90:
			await physics_frame
		for direction in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
			var start: Vector3 = bot.pelvis.global_position
			bot.stride = direction.x
			bot.sidestep = direction.y
			for tick in 264:
				await physics_frame
				sample(bot)
			bot.stride = 0.
			bot.sidestep = 0.
			for tick in 96:
				await physics_frame
			var delta: Vector3 = bot.pelvis.global_position - start
			var travel := Vector2(delta.x, delta.z).dot(direction)
			note("travel_m", travel)
			note("speed_after_800ms_cm_s", bot.pelvis.linear_velocity.length() * 100.)
			check(travel > .18, "No travel for %d %s" % [profile, direction])
	var means := report("Walking")
	check(means.get("step_cm", 0.) > 22 and means.get("short_pct", 100.) < 6., "Incomplete steps")
	check(means.slide_cm_s < 13. and means.tilt < 6., "Unstable stance during walking")


func bouts() -> void:
	var dodges := 0
	for index in PROFILES.size():
		configure(PROFILES[index])
		ring.start_bout(index + 8)
		var ticks := 0
		for i in 4200:
			await physics_frame
			if ring.judge.phase == ring.Phase.FINISHED:
				break
			if ring.judge.phase != ring.Phase.FIGHT:
				feet.clear()
				continue
			for side in 2:
				var bot = ring.bots[side]
				var dodging: bool = "evading" in bot and bot.evading
				if dodging:
					dodges += 1
				if bot.attacking or bot.stagger > 0 or dodging:
					contact(bot.forward_foot, false)
					contact(bot.rear_foot, false)
					continue
				sample(bot, ring.bots[1 - side])
			ticks += 1
			if ticks >= 12 * hz:
				break
		check(ring.landed[0] + ring.landed[1] > 0, "No exchanges in profile %d" % PROFILES[index])
	var means := report("Sparring")
	check(dodges > 0, "No defensive movement in live bouts")
	check(means.yaw < 8 and means.roll < 1.1 and means.slide_cm_s < 10., "Lost tracking or support")
	check(
		means.get("step_cm", 0.) > 22 and means.get("short_pct", 100.) < 15.,
		"Shuffling in live bouts"
	)


func run() -> void:
	ring = load("res://scenes/Sparring.tscn").instantiate()
	ring.save_path = "user://motion_%d.json" % Time.get_ticks_usec()
	root.add_child(ring)
	check(hz == 120, "Motion checks require the project tick rate")
	check_landing()
	await paths()
	await bouts()
	quit(1 if failed else 0)
