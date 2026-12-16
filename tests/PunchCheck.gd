extends SceneTree

const Rig = preload("res://scripts/ActiveRig.gd")
const Punch = Rig.Punch
const Hit = preload("res://scripts/GloveHit.gd")
const Brain = preload("res://scripts/BoxerAI.gd")
const Program = Brain.Program
const B = Rig.B
const DT := 1. / 120.

var ring
var failed := false
var total := 0.
var direct := 0.
var landed := 0
var damage := 0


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
	for tick in 65:
		await physics_frame


# Read the actual Jolt state. RigidBody3D's cached velocity updates on the next tick.
func momentum(body: RigidBody3D) -> Vector3:
	return body.mass * PhysicsServer3D.body_get_direct_state(body.get_rid()).linear_velocity


func verify_drive(hit: Hit, bot: Rig, foe: Rig) -> void:
	var arm := momentum(hit.source)
	var target := momentum(hit.receiver)
	var other_hp := foe.hp.duplicate()
	hit.resolve(bot, foe)
	var boost := momentum(hit.receiver) - target
	var recoil := momentum(hit.source) - arm
	check(
		boost.distance_to(hit.drive) < .001 and (boost + recoil).length() < .001, "Unequal recoil"
	)
	check(boost.length() <= B.MAX_DRIVE_IMPULSE + .001, "Drive exceeded limit")
	check(
		absf(hit.impulse - hit.contact_impulse - boost.length()) < .001,
		"Incorrect delivered impulse"
	)
	check(foe.hp[hit.zone] == other_hp[hit.zone] - hit.damage, "Damage mismatch")
	hit.resolve(bot, foe)
	check(momentum(hit.receiver).distance_to(target + boost) < .001, "Second drive")
	check(
		foe.hp[hit.zone] == other_hp[hit.zone] - hit.damage and not bot.can_hit(), "Duplicate hit"
	)
	total += hit.impulse
	direct += hit.contact_impulse
	damage += hit.damage


func strike(profile: int, distance: float, hand: String, kind: int, high := true) -> void:
	await setup(profile, distance)
	var bot: Rig = ring.rig
	var foe: Rig = ring.rival
	var aim := &"Head" if high else &"Torso"
	var arm: RigidBody3D = bot.get_node("Arm" + hand)
	var fore: RigidBody3D = bot.get_node("Fore" + hand)
	var fist: Node3D = fore.get_node("Glove")
	var start := fist.global_position
	var hip := bot.pelvis.position.y
	var out := 0.
	var dip := 0.
	var low := start.y
	var peak := start.y
	var hit := Hit.new()
	bot.begin_attack(high, false, hand, foe.get_node(NodePath(aim)), kind)
	for tick in 110:
		await physics_frame
		var point := fist.global_position
		out = maxf(out, absf(point.z) - absf(start.z))
		low = minf(low, point.y)
		peak = maxf(peak, point.y)
		dip = maxf(dip, hip - bot.pelvis.position.y)
		if bot.can_hit() and hit.sample(bot, foe):
			if hit.zone == aim:
				landed += 1
			var bend := arm.basis.y.angle_to(fore.basis.y)
			match kind:
				Punch.HOOK:
					check(out > .075 and bend > .75, "Missing outside arc or bent elbow")
				Punch.UPPERCUT:
					check(dip > .04 and point.y - low > .40, "Missing knee load or rising fist")
				Punch.OVERHAND:
					check(
						(
							peak > foe.get_node("Head").global_position.y + .08
							and peak > point.y + .008
						),
						"Overhand did not descend"
					)
			verify_drive(hit, bot, foe)
			return
	check(not bot.connected, "Connection without contact")


func check_commands() -> void:
	var actions := [Program.Action.HOOK, Program.Action.UPPERCUT, Program.Action.OVERHAND]
	for i in actions.size():
		await setup(2, .95)
		var chip := Program.new()
		chip.slots[0] = Program.rule(Program.Sensor.NEAR, actions[i], 100)
		var ai := Brain.new(11, Program.decode(chip.slots))
		ai.wait_time = 0.
		ai.decide(ring.rig, ring.rival, DT)
		var kind: int = [Punch.HOOK, Punch.UPPERCUT, Punch.OVERHAND][i]
		check(ring.rig.attacking and ring.rig.technique == kind, "Chip technique not executed")
	await setup(2, 1.09)
	var bot: Rig = ring.rig
	var foe: Rig = ring.rival
	var brain := Brain.new(18)
	brain.next_hand = "R"
	brain.strike(bot, foe, Program.Action.HEAD)
	check(bot.technique == Punch.STEP_JAB, "No long entry")
	var foot := bot.forward_foot.global_position
	var lift := 0.
	var advance := 0.
	for tick in 80:
		brain.decide(bot, foe, DT)
		await physics_frame
		var offset := bot.forward_foot.global_position - foot
		lift = maxf(lift, offset.y)
		advance = maxf(advance, offset.x)
	check(lift > .04 and advance > .10, "Jab has no lead step")
	await setup(2, 1.8)
	bot.begin_attack(true, false, "R", foe.get_node("Head"), Punch.HOOK)
	var hp := foe.hp.duplicate()
	for tick in 120:
		await physics_frame
		if bot.can_hit():
			ring.resolve_impacts()
	check(foe.hp == hp and not bot.connected and not bot.attacking, "Miss caused damage or stalled")


func run() -> void:
	ring = load("res://scenes/Sparring.tscn").instantiate()
	ring.save_path = "user://punch_%d.json" % Time.get_ticks_usec()
	root.add_child(ring)
	for kind in [Punch.STRAIGHT, Punch.HOOK, Punch.UPPERCUT, Punch.OVERHAND]:
		total = 0.
		direct = 0.
		landed = 0
		damage = 0
		var shots := 24 if kind == Punch.STRAIGHT else 12
		for profile in [0, 2, 4]:
			for distance in [.94, 1.02]:
				for hand in ["R", "L"]:
					await strike(profile, distance, hand, kind)
					if kind == Punch.STRAIGHT:
						await strike(profile, distance, hand, kind, false)
		print(
			(
				"Kind %d on target %d/%d, mean contact %.2f, delivered %.2f N s, HP %.2f"
				% [kind, landed, shots, direct / shots, total / shots, float(damage) / shots]
			)
		)
		check(landed >= shots - 2, "Unreliable open targets for %d" % kind)
		check(total > direct * 2., "Missing follow-through")
		if kind == Punch.STRAIGHT:
			check(total / shots > 29.4 and damage < 175, "Impact or damage regression")
	await check_commands()
	quit(1 if failed else 0)
