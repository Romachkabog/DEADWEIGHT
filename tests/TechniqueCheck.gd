# All distances use the actual rigid bodies, never the target pose.
extends SceneTree

const Brain = preload("res://scripts/BoxerAI.gd")
const Rig = Brain.Rig
const Program = Brain.Program
const Action = Program.Action
const Hit = preload("res://scripts/GloveHit.gd")
const DT := 1. / 120.
var stage
var failed := false


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)


func setup(profile: int, gap: float) -> void:
	for loadout in stage.loadouts:
		var kit := Rig.Kit.new()
		kit.models.fill(profile if profile != 6 else 2)
		if profile == 6:
			kit.models = [2, 2, 0, 4, 0, 4, 2, 2, 2, 2]
		loadout.kit = kit
	stage.prepare()
	stage.rig.position.x = -gap * .5
	stage.rival.position.x = gap * .5
	for i in 65:
		await physics_frame


func sprint(profile: int) -> void:
	await setup(profile, 2.59)
	var a: Rig = stage.rig
	var b: Rig = stage.rival
	var ai := Brain.new(22)
	ai.next_hand = "R"
	ai.strike(a, b, Action.RUSH)
	var width := 0.
	var narrowest := INF
	var clearance := INF
	var lo := Vector2(INF, INF)
	var hi := -lo
	var samples := 0
	var opposite := 0
	var previous := {}
	var turn := 0.
	var jump := 0.
	var last := {}
	for tick in 310:
		if not a.running and not a.attacking:
			break
		ai.decide(a, b, DT)
		await physics_frame
		if a.can_hit():
			stage.resolve_impacts()
		if not a.running:
			if a.strike_time < .08:
				for side in last:
					jump = maxf(jump, absf(a.targets["Arm" + side] - last[side]))
					last[side] = a.targets["Arm" + side]
			continue
		if tick < 25:
			continue
		var r := a.pelvis.to_local(a.get_node("ForeR/Glove").global_position)
		var l := a.pelvis.to_local(a.get_node("ForeL/Glove").global_position)
		var x := Vector2(r.x, l.x)
		lo = lo.min(x)
		hi = hi.max(x)
		width += r.z - l.z
		narrowest = minf(narrowest, r.z - l.z)
		clearance = minf(clearance, minf(r.z, -l.z))
		var elbows := 0.
		var knees := 0.
		for side in ["L", "R"]:
			var sign_z := 1. if side == "R" else -1.
			var arm: RigidBody3D = a.get_node("Arm" + side)
			elbows += (
				sign_z * a.torso.to_local(arm.to_global(Vector3.DOWN * Rig.B.UPPER_ARM * .5)).x
			)
			knees += sign_z * a.pelvis.to_local(a.get_node("Thigh" + side).global_position).x
			var rotation := (a.torso.basis.inverse() * arm.basis).get_rotation_quaternion()
			if previous.has(side):
				turn = maxf(turn, rotation.angle_to(previous[side]))
			previous[side] = rotation
			last[side] = a.targets["Arm" + side]
		if elbows * knees < 0.:
			opposite += 1
		samples += 1
	var title := "Run %d" % profile
	print(
		(
			"%s / n %d / width mean %.3f min %.3f / midline %.3f / swing R %.3f L %.3f / opposite %d / turn %.2f / entry %.2f"
			% [
				title,
				samples,
				width / maxi(samples, 1),
				narrowest,
				clearance,
				hi.x - lo.x,
				hi.y - lo.y,
				opposite,
				rad_to_deg(turn),
				rad_to_deg(jump)
			]
		)
	)
	check(
		samples > 60 and ai.strikes == 1 and a.upright() and not a.attacking and not a.running,
		title + " did not finish"
	)
	check(narrowest > .59 and clearance > .27, title + " hands crossed inward")
	check(
		hi.x - lo.x > .33 and hi.y - lo.y > .33 and opposite > samples * .60,
		title + " missing opposite swing"
	)
	check(turn < deg_to_rad(8.) and jump < deg_to_rad(15.), title + " abrupt arm reversal")


func sweep(profile: int, side: String, action: int, gap: float, cover := false) -> void:
	await setup(profile, gap)
	var a: Rig = stage.rig
	var b: Rig = stage.rival
	var hp := b.hp.duplicate()
	var start := a.pelvis.global_position
	var ai := Brain.new(22)
	ai.next_hand = side
	b.guarding = cover
	if action == Action.CHECK_HOOK:
		var plan := Program.new()
		plan.slots[13].enabled = true
		var restored := Program.decode(JSON.parse_string(JSON.stringify(plan.slots)))
		a.remember(Rig.Outcome.BLOCKED)
		ai = Brain.new(22, restored)
		ai.next_hand = side
		ai.wait_time = 0.
		ai.reaction = 0.
		ai.decide(a, b, DT)
		check(
			ai.active_slot == 13 and a.technique == Rig.Punch.CHECK_HOOK,
			"Chip lost blocked-to-hook rule"
		)
	else:
		ai.strike(a, b, action)
	var hit := Hit.new()
	var wide := 0.
	var cross := 0.
	var lift := 0.
	var sign_z := 1. if side == "R" else -1.
	var glove: Node3D = a.get_node("Fore" + side + "/Glove")
	var miss := gap > 1.2
	for i in 190:
		if not a.attacking:
			break
		ai.decide(a, b, DT)
		await physics_frame
		var z := a.pelvis.to_local(glove.global_position).z * sign_z
		wide = maxf(wide, z)
		cross = minf(cross, z)
		lift = maxf(lift, a.forward_foot.global_position.y - Rig.B.ANKLE_Y)
		if hit.sample(a, b):
			check(
				hit.source.name == "Fore" + side and hit.contact_impulse >= Rig.B.MIN_HAND_CONTACT,
				"Wrong contact"
			)
			hit.resolve(a, b)
			check(not a.can_hit() and hit.blocked == cover, "Reopened hit or lost block")
	var label := "%s %d %s %.2f" % [Program.ACTIONS[action], profile, side, gap]
	var travel := a.pelvis.global_position - start
	print(
		(
			"%s / %s / blocked %s / wide %.2f across %.2f / lift %.2f / travel %.2f %.2f"
			% [label, hit.zone, hit.blocked, wide, cross, lift, travel.x, travel.z]
		)
	)
	check(a.upright() and not a.attacking, label + " recovery failed")
	if miss:
		check(
			not hit.resolved and b.hp == hp and cross < -.12 and a.outcome == Rig.Outcome.MISSED,
			label + " invalid miss"
		)
	else:
		check(hit.resolved and hit.damage > 0, label + " no impact")
	if action == Action.LARIAT:
		check(wide > .58 and lift > .04, label + " no step or sweep")
		if not miss and not cover:
			check(hit.zone == &"Head", label + " missed open collar")
	else:
		check(travel.z * sign_z > .07, label + " no exit")


func run() -> void:
	stage = load("res://scenes/Sparring.tscn").instantiate()
	stage.save_path = "user://technique_%d.json" % OS.get_process_id()
	root.add_child(stage)
	stage.set_process(false)
	for profile in [0, 2, 4, 6]:
		await sprint(profile)
	for profile in [0, 2, 4]:
		for side in ["R", "L"]:
			await sweep(profile, side, Action.LARIAT, .96)
			await sweep(profile, side, Action.CHECK_HOOK, .94)
	await sweep(2, "R", Action.LARIAT, .96, true)
	await sweep(4, "R", Action.LARIAT, 1.68)
	quit(1 if failed else 0)
