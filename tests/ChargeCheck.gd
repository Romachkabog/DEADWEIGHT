extends SceneTree

const Brain = preload("res://scripts/BoxerAI.gd")
const Rig = Brain.Rig
const Program = Brain.Program
const Action = Program.Action
const Sensor = Program.Sensor
const Punch = Rig.Punch
const Hit = preload("res://scripts/GloveHit.gd")
const DT := 1. / 120.

var failed := false
var ring


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)


func setup(profile: int, distance: float) -> void:
	for i in 2:
		var kit := Rig.Kit.new()
		kit.models.fill(profile)
		ring.loadouts[i].kit = kit
	ring.prepare()
	ring.rig.position.x = -distance * .5
	ring.rival.position.x = distance * .5
	for i in 65:
		await physics_frame


func exercise(profile: int, action: int, kind: int, distance: float) -> void:
	await setup(profile, distance)
	var a: Rig = ring.rig
	var b: Rig = ring.rival
	var plan := Program.new()
	plan.slots[17] = Program.rule(Sensor.ALWAYS, action, 100)
	var ai := Brain.new(22, Program.decode(plan.slots))
	ai.next_hand = "R"
	ai.wait_time = 0.
	ai.reaction = 0.
	var start := a.pelvis.global_position.x
	var hp := a.hp.duplicate()
	var hit := Hit.new()
	var reach := 0.
	var back := 0.
	var name := "%s, profile %d" % [Program.ACTIONS[action], profile]
	ai.decide(a, b, DT)
	check(ai.active_slot == 17, "Chip failed to start " + name)
	for tick in 360:
		if a.running or a.attacking:
			ai.decide(a, b, DT)
		else:
			break
		await physics_frame
		var travel := a.pelvis.global_position.x - start
		back = minf(back, travel)
		if a.running:
			check(not a.can_hit(), "Premature run contact")
		if not hit.resolved and hit.sample(a, b):
			reach = travel
			check(a.technique == kind, "Wrong motion for " + name)
			check(
				hit.contact_impulse > 0. and hit.impulse > hit.contact_impulse,
				"Missing contact or drive"
			)
			var head := Punch.uses_head(kind)
			check(
				hit.source == a.get_node("Head" if head else "ForeR"),
				"Incorrect source for " + name
			)
			hit.resolve(a, b)
			var remaining := b.hp.duplicate()
			hit.resolve(a, b)
			check(b.hp == remaining and not a.can_hit(), "Duplicate impact")
			check(hit.damage > 0 and hit.recoil_damage > 0, "No wear")
			check(a.hp.Head == hp.Head - (hit.recoil_damage if head else 0), "Helmet wear")
			check(a.hp.ArmR == hp.ArmR - (0 if head else hit.recoil_damage), "Glove wear")
	check(hit.resolved and ai.strikes == 1, "Missed open target for " + name)
	check(not a.running and not a.attacking, "Stalled motion for " + name)
	if action in Program.RUNS:
		check(reach > .36, "Missing run-up for " + name)
	if action == Action.RETREAT:
		check(back < -.055 and reach < 0., "Missing backward step for " + name)
	print(
		"%s / %.1f N s / pelvis at contact %+.2f m / back %.2f m" % [name, hit.impulse, reach, back]
	)


func restrictions() -> void:
	await setup(2, 1.55)
	var a: Rig = ring.rig
	var b: Rig = ring.rival
	var plan := Program.new()
	plan.slots[17] = Program.rule(Sensor.ALWAYS, Action.RAM, 100)
	check(
		plan.choose(a, b, 1.55, true) == 17 and plan.choose(a, b, .8, true) != 17,
		"Invalid run range"
	)
	a.stamina = 35.
	check(plan.choose(a, b, 1.55, true) != 17, "Exhausted ram")
	a.stamina = 100.
	var ai := Brain.new(33, plan)
	ai.strike(a, b, Action.RAM)
	check(plan.matches(Sensor.CHARGING, b, a, 1.55), "Opponent cannot see charge")
	var hp := b.hp.duplicate()
	b.position.z = 1.5
	ai.decide(a, b, DT)
	check(not a.running and not a.attacking and b.hp == hp, "Missed lane did not cancel ram")
	a.hp.Head = 1
	check(plan.choose(a, b, 1.55, true) != 17, "Broken helmet ram")
	plan.slots[17].action = Action.HEADBUTT
	check(plan.choose(a, b, .88, true) != 17, "Broken helmet headbutt")
	plan.slots[17].action = Action.RETREAT
	a.position.x = -2.15
	check(plan.choose(a, b, .88, true) != 17, "Retreat into ropes")
	await setup(2, .97)
	a = ring.rig
	b = ring.rival
	ai = Brain.new(33, Program.new(2))
	ai.wait_time = .6
	b.begin_attack(false, false, "L", a.torso)
	ai.decide(a, b, DT)
	check(a.guarding and not a.high_guard and ai.counters == 0, "Low cover failed")
	for i in 135:
		await physics_frame
		if b.can_hit():
			ring.resolve_impacts()
		ai.decide(a, b, DT)
		if a.attacking:
			break
	check(ai.counters == 1 and a.attacking and b.counter_window > 0., "Missed reply after cover")
	print("Checked interrupted charge, helmet and stamina limits, ropes and counter window")


func run() -> void:
	ring = load("res://scenes/Sparring.tscn").instantiate()
	ring.save_path = "user://charge_check_%d.json" % OS.get_process_id()
	root.add_child(ring)
	for profile in [0, 2, 4]:
		await exercise(profile, Action.RUSH, Punch.RUSH, 1.55)
		await exercise(profile, Action.RETREAT, Punch.RETREAT, .88)
		await exercise(profile, Action.HEADBUTT, Punch.HEADBUTT, .8)
		await exercise(profile, Action.RAM, Punch.RAM, 1.55)
	await restrictions()
	quit(1 if failed else 0)
