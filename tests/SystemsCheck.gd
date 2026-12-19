# godot --headless --fixed-fps 120 --script tests/SystemsCheck.gd
extends SceneTree

const Rig = preload("res://scripts/ActiveRig.gd")
const Program = preload("res://scripts/ChipProgram.gd")
const B = Rig.B
const DT := 1. / 120.
var failed := false
var stage


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failed = true


func setup(model: int, distance: float) -> void:
	for loadout in stage.loadouts:
		var kit = Rig.Kit.new()
		kit.models.fill(model)
		loadout.kit = kit
	stage.prepare()
	stage.rig.position.x = -distance * .5
	stage.rival.position.x = distance * .5
	for i in 65:
		await physics_frame


func kick(model: int, miss: bool) -> void:
	await setup(model, 1.9 if miss else 1.08)
	var a: Rig = stage.rig
	var b: Rig = stage.rival
	var ai = stage.Brain.new(22)
	var chip = Program.new(5)
	var slot := chip.choose(a, b, 1.08, true)
	check(slot >= 0 and chip.slots[slot].action == Program.Action.KICK, "Kick unavailable to chip")
	a.stamina = B.KICK_COST
	check(chip.choose(a, b, 1.08, true) != slot, "Kick without energy reserve")
	a.stamina = 100.
	ai.wait_time = 0.
	ai.strike(a, b, Program.Action.KICK)
	check(a.kicking and is_equal_approx(a.stamina, 100. - B.KICK_COST), "Kick cost")
	var peak := 0.
	var fallen := false
	for i in 155:
		if a.attacking:
			ai.decide(a, b, DT)
		await physics_frame
		peak = maxf(peak, a.forward_foot.global_position.y)
		stage.resolve_impacts()
		if b.phase == Rig.Phase.FALLING:
			fallen = true
	check(peak > .8 and not a.attacking and a.upright(), "Incomplete kick")
	check(
		is_equal_approx(a.leg_drives.R[0].get("angular_limit_z/upper_angle"), 1.52),
		"Hip limit not restored"
	)
	if miss:
		check(not fallen and stage.landed == [0, 0] and b.hp == b.capacity, "Kick through thin air")
	else:
		print("Model ", model, " / ", stage.zone, " / impulse ", stage.impulse, " / fell ", fallen)
		check(
			stage.landed == [1, 0] and stage.zone == &"Torso" and fallen,
			"Clean kick did not floor opponent"
		)
		check(
			a.hp.LegR < a.capacity.LegR and a.hp.ArmR == a.capacity.ArmR,
			"Recoil applied to wrong drive"
		)


# Select a reproducible first failure without overriding production probabilities.
func seed_next_fault(a: Rig, part: StringName) -> void:
	var fresh := a.failure_risk(part)
	a.hp[part] = 10
	var risk := a.failure_risk(part)
	check(risk > fresh, "Wear not reflected in risk")
	var rng := RandomNumberGenerator.new()
	for seed_value in 2000:
		rng.seed = seed_value
		if rng.randf() < risk:
			a.wear_rng.seed = seed_value
			a.live = true
			return
	check(false, "No reproducible seed")


func interruptions() -> void:
	await setup(2, 1.08)
	var a: Rig = stage.rig
	seed_next_fault(a, &"ArmR")
	a.begin_attack(true, false, "R", stage.rival.get_node("Head"))
	check(a.attacking and a.working(&"ArmR"), "Fault happened before wind-up")
	for i in 35:
		await physics_frame
		check(not a.can_hit(), "Failed arm still strikes")
	check(not a.attacking and not a.working(&"ArmR") and a.hp.ArmR == 10, "No drive outage")
	check(not a.shoulders.R.get("angular_motor_x/enabled"), "Dead shoulder still powered")
	var ai = stage.Brain.new(22)
	ai.next_hand = "R"
	ai.strike(a, stage.rival, Program.Action.BODY)
	check(a.attacking and a.hand == "L", "Did not switch arms")
	await setup(2, 1.08)
	var resistance := a.shock_resistance(&"Torso")
	seed_next_fault(a, &"LegR")
	a.begin_attack(false, false, "R", stage.rival.torso, Rig.Punch.KICK)
	check(a.kicking, "Leg failed prematurely")
	for i in 60:
		await physics_frame
		check(not a.can_hit(), "Failed boot still strikes")
	check(
		not a.kicking and not a.mobile() and not a.can_kick() and not a.can_evade(),
		"Leg fault ignored"
	)
	check(a.shock_resistance(&"Torso") < resistance, "Bad support has no effect")
	check(
		is_equal_approx(a.leg_drives.R[0].get("angular_limit_z/upper_angle"), 1.52),
		"Hip stuck after failure"
	)


func step_and_guard() -> void:
	await setup(2, 1.8)
	var a: Rig = stage.rig
	seed_next_fault(a, &"LegR")
	a.stride = 1.
	for tick in 35:
		await physics_frame
		if a.faults.has(&"LegR"):
			break
	check(a.faults.has(&"LegR") and a.working(&"LegL"), "Step did not test the moving leg")
	await setup(2, 1.8)
	seed_next_fault(a, &"ArmL")
	a.live = false
	a.guarding = true
	var before := a.wear_rng.state
	for tick in 20:
		await physics_frame
	check(a.faults.is_empty() and before == a.wear_rng.state, "Fault outside the fight")
	a.guarding = false
	await physics_frame
	a.live = true
	a.guarding = true
	await physics_frame
	check(a.faults.has(&"ArmL") and a.can_guard(), "Guard did not adapt to a single fault")
	var after := a.wear_rng.state
	for tick in 35:
		await physics_frame
	check(after == a.wear_rng.state, "Repeated risk while holding the same guard")
	a.apply_damage(&"ArmL", a.hp.ArmL)
	check(not a.faults.has(&"ArmL") and not a.working(&"ArmL"), "Restart offered on torn arm")


func corner_and_ko() -> void:
	stage.start_bout(334)
	var a: Rig = stage.rig
	var j = stage.judge
	j.phase = stage.Phase.FIGHT
	a.faults = {&"LegL": true, &"ArmR": true}
	a.cpu_heat = 72.
	a.hp.ArmR = 21
	j.bell()
	stage.finish_walk()
	var plan = stage.corner.plans[0]
	var row = stage.corner.boards[0].rows.ArmR
	check(row.restart.visible and not row.bar.visible, "Missing corner restart")
	row.restart.pressed.emit()
	check(
		plan.remaining == B.REPAIR_POINTS - B.RESTART_COST and a.faults.has(&"ArmR"),
		"Restart price or early commit"
	)
	row.restart.pressed.emit()
	check(plan.remaining == B.REPAIR_POINTS and plan.faults.has(&"ArmR"), "Restart undo")
	plan.repair(&"ArmR", B.REPAIR_POINTS)
	plan.toggle_restart(&"ArmR")
	check(
		plan.faults.has(&"ArmR") and plan.remaining == 0,
		"Restart over budget or implicit activation"
	)
	plan.repair(&"ArmR", -B.RESTART_COST)
	plan.toggle_restart(&"ArmR")
	stage.advance_round()
	check(a.working(&"ArmR") and not a.working(&"LegL") and a.cpu_heat == 72., "Corner carryover")
	check(a.hp.ArmR == 21 + B.REPAIR_POINTS - B.RESTART_COST, "Restart changed HP")
	a.cpu_heat = 100. - a.kit.heat_gain(0.)
	j.phase = stage.Phase.FIGHT
	a.head_impact()
	for i in 1250:
		await physics_frame
		if j.phase == stage.Phase.FINISHED:
			break
	check(a.overloaded and a.disabled and j.knockdowns[0] == 1, "Overload not registered once")
	check(
		j.winner == 1 and j.verdict.contains("ЦПУ") and j.elapsed >= B.COUNT_LIMIT,
		"CPU KO verdict or count"
	)
	stage.prepare()
	check(
		a.faults.is_empty() and not a.disabled and a.cpu_heat == 0., "Failure leaked into rematch"
	)
	for i in 7:
		a.register_down()
	check(not a.disabled, "Early TKO for intact CPU")
	a.register_down()
	check(a.disabled and a.overloaded, "No cumulative overload")
	var b: Rig = stage.rival
	b.hp.Head = 1
	for i in 4:
		b.register_down()
	check(not b.overloaded, "Worn workshop CPU overheated too early")
	b.register_down()
	check(b.overloaded, "Head damage did not accelerate overload")


func run() -> void:
	stage = load("res://scenes/Sparring.tscn").instantiate()
	stage.save_path = "user://systems_%d.json" % OS.get_process_id()
	root.add_child(stage)
	stage.set_process(false)
	for model in [2, 0, 4]:
		await kick(model, false)
	await kick(2, true)
	await interruptions()
	await step_and_guard()
	await corner_and_ko()
	print("Kick, drive fault, restart, CPU KO checks complete")
	quit(1 if failed else 0)
