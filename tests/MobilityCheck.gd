# Run at 120 Hz. Check real travel and contacts with a stationary opponent.
extends SceneTree

const AI = preload("res://scripts/BoxerAI.gd")
const Program = AI.Program
const Action = AI.Action
const Rig = AI.Rig
const Hit = preload("res://scripts/GloveHit.gd")
const DT := 1. / 120.
var stage
var failed := false


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, reason: String) -> void:
	if not ok:
		failed = true
		push_error(reason)


func setup(profile: int, gap: float) -> void:
	for i in 2:
		var kit := Rig.Kit.new()
		kit.models.fill(profile)
		stage.loadouts[i].kit = kit
	stage.prepare()
	stage.rig.position.x = -gap * .5
	stage.rival.position.x = gap * .5
	for tick in 65:
		await physics_frame


func command(action: int) -> AI:
	var program := Program.new()
	program.slots[17] = Program.rule(Program.Sensor.ALWAYS, action, 100)
	var ai := AI.new(22, Program.decode(JSON.parse_string(JSON.stringify(program.slots))))
	ai.next_hand = "R"
	ai.wait_time = 0.
	ai.reaction = 0.
	ai.decide(stage.rig, stage.rival, DT)
	check(ai.active_slot == 17, "Failed to select " + Program.ACTIONS[action])
	return ai


func move(profile: int, action: int) -> float:
	await setup(profile, 1.71 if action == Action.DASH else 1.07)
	var a: Rig = stage.rig
	var start := a.pelvis.global_position
	var mask := a.pelvis.collision_mask
	var ai := command(action)
	var axis := Rig.Motion.world_axis(a, a.motion.axis)
	var cost := 100. - a.stamina
	var name: String = Program.ACTIONS[action]
	check(a.motion.active and cost > 0. and ai.bursts == 1, "Missing burst cost")
	var travel := 0.
	var flight := 0
	for frame in 106:
		await physics_frame
		travel = maxf(travel, (a.pelvis.global_position - start).dot(axis))
		if not a.planted():
			flight += 1
		check(
			a.pelvis.collision_mask == mask and not a.yielding and not a.can_hit(),
			"Invalid burst state"
		)
	print(
		(
			"%s / %d / %.2f m / %d ticks off ground / %.1f energy"
			% [name, profile, travel, flight, cost]
		)
	)
	check(travel > .20 and travel < 1., "Incorrect distance for " + name)
	check(a.planted() and a.upright() and not a.motion.active, "Missing landing")
	check(not a.motion.start(a, Rig.Motion.DASH), "Bypassed burst cooldown")
	return travel


func attack(profile: int, action: int, distance: float, source: String) -> void:
	await setup(profile, distance)
	var a: Rig = stage.rig
	var b: Rig = stage.rival
	var ai := command(action)
	var hit := Hit.new()
	var lift := 0.
	var start := a.pelvis.position
	var jump := action in Program.JUMPS
	var label: String = "%s, profile %d" % [Program.ACTIONS[action], profile]
	for frame in 192:
		if not a.attacking:
			break
		ai.decide(a, b, DT)
		await physics_frame
		lift = maxf(lift, a.pelvis.position.y - start.y)
		if jump and a.can_hit():
			check(not a.planted() and a.motion.released, "Grounded aerial attack")
		if hit.sample(a, b):
			check(
				hit.source.name == source and hit.contact_impulse >= Rig.B.MIN_HAND_CONTACT,
				"Wrong source " + label
			)
			hit.resolve(a, b)
			check(not a.can_hit(), "Hit scored twice")
	print("%s / %s / lift %.2f / impulse %.2f" % [label, hit.zone, lift, hit.impulse])
	check(hit.resolved and hit.damage > 0, "Open target missed " + label)
	check(not a.attacking and not a.motion.active and a.upright(), "No recovery " + label)
	if jump:
		check(lift > .075 and a.planted(), "Missing flight or landing " + label)


func restrictions() -> void:
	await setup(0, 1.8)
	var a: Rig = stage.rig
	var b: Rig = stage.rival
	a.stamina = 5.
	check(not a.motion.start(a, Rig.Motion.BACK), "Exhausted retreat")
	a.stamina = 100.
	a.faults[&"LegL"] = true
	check(not a.motion.start(a, Rig.Motion.DASH), "Failed leg dashed")
	a.faults.clear()
	a.position.x = -2.
	check(not a.motion.start(a, Rig.Motion.BACK), "Retreat into ropes")
	a.position.x = -.9
	check(a.motion.start(a, Rig.Motion.DASH), "Dash denied")
	a.knock_down()
	check(not a.motion.active, "Knockdown did not cancel burst")
	await setup(0, 1.41)
	a = stage.rig
	b = stage.rival
	command(Action.SUPERMAN)
	b.position.z += 1.52
	var hit := Hit.new()
	for tick in 145:
		await physics_frame
		check(not hit.sample(a, b), "Phantom hit in a missed lane")
	check(a.planted() and not a.attacking, "No landing after miss")
	await setup(0, 1.02)
	a = stage.rig
	b = stage.rival
	var ai := AI.new(32, Program.new())
	b.begin_attack(true, false, "L", a.get_node("Head"))
	ai.decide(a, b, DT)
	check(a.motion.kind == Rig.Motion.BACK, "Light frame did not evade")
	for tick in 105:
		await physics_frame
		check(not hit.sample(b, a), "Cross caught the retreating light frame")


func tactics() -> void:
	# The same approach offers a sidestep at long range and a knee inside.
	await setup(2, 1.10)
	var a: Rig = stage.rig
	var b: Rig = stage.rival
	var counter := AI.new(44, Program.new(2))
	counter.wait_time = 0.
	AI.new(88).strike(b, a, Action.RUSH)
	var outer := counter.program.choose(a, b, 1.50, true)
	check(
		outer >= 0 and counter.program.slots[outer].action == Action.CUT,
		"Counter failed to leave charge lane"
	)
	var hinge: HingeJoint3D = a.knees.R.joint
	var rest := hinge.get_param(HingeJoint3D.PARAM_LIMIT_UPPER)
	counter.decide(a, b, DT)
	check(a.kicking and a.technique == Rig.Punch.KNEE, "Missing close knee counter")
	check(hinge.get_param(HingeJoint3D.PARAM_LIMIT_UPPER) > rest, "Knee could not fold")
	a.knock_down()
	check(
		is_equal_approx(hinge.get_param(HingeJoint3D.PARAM_LIMIT_UPPER), rest),
		"Knee stayed unlocked during fall"
	)
	check(not a.motion.active and not a.can_hit(), "Falling knee still attacking")
	# In a corner the preferred lateral route may be blocked by a rope.
	await setup(0, 1.21)
	a = stage.rig
	a.position.z = Rig.B.RING_HALF_SIZE.y - .25
	check(a.motion.start(a, Rig.Motion.CUT, 1.) and a.motion.axis.y < 0., "Cut chose the ropes")
	for i in 90:
		await physics_frame
	check(
		a.pelvis.global_position.z < Rig.B.RING_HALF_SIZE.y - .55 and a.planted(),
		"Failed to escape rope"
	)


func run() -> void:
	stage = load("res://scenes/Sparring.tscn").instantiate()
	stage.save_path = "user://mobility_%d.json" % OS.get_process_id()
	root.add_child(stage)
	stage.set_process(false)
	for action in Program.BURSTS:
		var light := await move(0, action)
		var heavy := await move(4, action)
		check(light > heavy + .075, "Light frame lost mobility advantage")
	for profile in [0, 2, 4]:
		await attack(profile, Action.LARIAT, .96, "ForeR")
		await attack(profile, Action.SUPERMAN, 1.41, "ForeR")
		await attack(profile, Action.KNEE, 1.10, "ThighR")
		await attack(profile, Action.LOW_KICK, 1.08, "FootR")
		await attack(profile, Action.FLYING_KICK, 1.50, "FootR")
	await restrictions()
	await tactics()
	quit(1 if failed else 0)
