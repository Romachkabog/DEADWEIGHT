extends SceneTree

const Hardware = preload("res://scripts/RingPhysics.gd")
const View = preload("res://scripts/RingView.gd")
const Rig = Hardware.Rig
const B = Hardware.B
const MID = B.ROPE_LINKS / 2
var arena := Hardware.new()
var view := View.new()
var failed := false


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)


func load_at(at: Vector3, velocity: Vector3, kg: float, shape: Shape3D, layer: int) -> RigidBody3D:
	var body := RigidBody3D.new()
	body.collision_layer = layer
	body.collision_mask = B.RAIL_LAYER
	body.mass = kg
	body.gravity_scale = 0
	body.continuous_cd = true
	body.position = at
	body.linear_velocity = velocity
	body.max_contacts_reported = 8
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	root.add_child(body)
	return body


func rope(side: int, row: int, kg: float, layer: int) -> float:
	arena.reset()
	var key := side * View.ROWS + row
	var line := arena.lines[key]
	var out := Hardware.normal(side)
	var plane := Hardware.distance(side)
	var shape := BoxShape3D.new()
	shape.size = Vector3(.34, .32, .28)
	var origin: Vector3 = out * (plane - .46) + Vector3.UP * B.ROPE_HEIGHTS[row]
	var obj := load_at(origin, out * 3., kg, shape, layer)
	var peak := 0.
	var final := 0.
	var recorded := {}
	for tick in 240:
		await physics_frame
		final = line.points()[MID].dot(out) - plane
		if final > peak:
			peak = final
			recorded = arena.snapshot()
		if tick == 20 and side == 0 and kg == 25:
			paused = true
			var knot := line.points()[MID]
			for i in 12:
				await physics_frame
			check(knot.is_equal_approx(line.points()[MID]), "Rope moves on pause")
			paused = false
	check(
		peak > .08 and peak < .70 and obj.linear_velocity.dot(out) < -.2,
		"No restoring impulse on side %d" % side
	)
	check(absf(final) < .01, "Undamped rope on side %d" % side)
	check(recorded.has(key), "Missing contact in ring snapshot")
	if recorded.has(key):
		var knot: Vector3 = recorded[key][MID]
		var rest: Vector3 = view.rest[key][MID]
		view.display({}, recorded, .5)
		view.display(recorded, {}, .5)
		check(
			view.moved[side] and recorded[key][MID] == knot and view.rest[key][MID] == rest,
			"Seeking mutated rope geometry"
		)
		view.display({})
		check(not view.moved[side], "Rope stayed bent after seek")
	print(
		(
			"Side %d row %d, %.0f kg at 3 m/s, peak %.3f m, residual %.4f m"
			% [side, row, kg, peak, final]
		)
	)
	obj.free()
	return peak


func pad(speed: float) -> float:
	arena.reset()
	var corner := arena.corners[3]
	var cushion := arena.pads[3]
	var dir := Vector3(1, 0, 1).normalized()
	var sphere := SphereShape3D.new()
	sphere.radius = .14
	var obj := load_at(
		corner + Vector3.UP * .94 - dir * .74, dir * speed, 65., sphere, Rig.RED_LAYER
	)
	var peak := 0.
	var touched := false
	var rigid := false
	for tick in 170:
		await physics_frame
		var state := PhysicsServer3D.body_get_direct_state(obj.get_rid())
		for j in state.get_contact_count():
			var other := state.get_contact_collider_object(j)
			touched = touched or other == cushion
			rigid = rigid or other is StaticBody3D
		var shift := (cushion.position - corner).dot(dir)
		if shift > peak:
			peak = shift
			view.display(arena.snapshot())
	check(touched and rigid == (speed > 10.), "Wrong post contact at %.1f m/s" % speed)
	check(
		peak > .04 and absf((cushion.position - corner).dot(dir)) < .005,
		"Corner pad did not compress and recover"
	)
	check(absf(view.cushions[3].position.dot(dir) - peak) < .001, "Pad pose missing in recording")
	print("Pad, 65 kg at %.0f m/s, peak %.3f m, post contact %s" % [speed, peak, rigid])
	obj.free()
	return peak


func recovery(stage, profile: int) -> void:
	var spec := Rig.Kit.new()
	if profile == 6:
		spec.models = [1, 4, 0, 5, 4, 1, 0, 5, 5, 0]
	else:
		spec.models.fill(profile)
	stage.loadouts[0].kit = spec
	stage.prepare()
	var bot: Rig = stage.rig
	var ring: Hardware = stage.ring_physics
	check(ring.snapshot().is_empty(), "Reset did not clear rope motion")
	stage.rival.position.x = 1.55
	bot.position = Vector3.FORWARD * (Hardware.distance(2) - .48)
	for i in 95:
		await physics_frame
	stage.tape.begin(stage)
	bot.knock_down()
	bot.torso.apply_central_impulse(Vector3.FORWARD * bot.total_mass * 1.05)
	var ticks := 0
	while ticks < 1199:
		await physics_frame
		ticks += 1
		if bot.upright():
			break
	stage.tape.finish(stage.judge)
	check(stage.tape.ring_frames.size() == stage.tape.board.size(), "Ring out of sync with replay")
	var sag := 0.
	var peak := 0.
	for frame in stage.tape.ring_frames:
		for row in View.ROWS:
			for p: Vector3 in frame.get(2 * View.ROWS + row, []):
				peak = maxf(peak, -p.z - Hardware.distance(2))
				sag = maxf(sag, B.ROPE_HEIGHTS[row] - p.y)
	check(peak > .06 and sag > .06, "No lateral or vertical load recorded on the ropes")
	check(bot.upright(), "Trapped at the ropes, profile %d" % profile)
	print(
		(
			"Robot %.0f kg, pull %.3f m, sag %.3f m, up %s, %.2f s"
			% [bot.total_mass, peak, sag, bot.upright(), ticks / 120.]
		)
	)


func run() -> void:
	root.add_child(arena)
	root.add_child(view)
	view.sightline(Vector3(0, 2, 6))
	check(not view.rails[0].visible and view.rails[2].visible, "Camera cutaway is reversed")
	for i in 100:
		await physics_frame
	check(arena.snapshot().is_empty(), "Spontaneous rope movement")
	var light := await rope(0, 3, 25., Rig.GOLD_LAYER)
	var heavy := await rope(0, 3, 125., Rig.RED_LAYER)
	check(heavy > light * 1.6, "Identical response to light and heavy loads")
	for side in [1, 2, 3]:
		await rope(side, side - 1, 65., Rig.DEBRIS_LAYER)
	var soft := await pad(4.)
	var hard := await pad(12.)
	check(hard > soft * 1.5, "Pad response does not depend on impulse")
	view.free()
	arena.free()
	var stage = load("res://scenes/Sparring.tscn").instantiate()
	stage.save_path = "user://ring_check_%d.json" % OS.get_process_id()
	root.add_child(stage)
	current_scene = stage
	for profile in [0, 4, 6]:
		if profile == 4:
			stage.change_venue()
		await recovery(stage, profile)
	quit(1 if failed else 0)
