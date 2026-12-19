# godot --headless --fixed-fps 120 --script tests/PowerCheck.gd
extends SceneTree

const AI = preload("res://scripts/BoxerAI.gd")
const Rig = AI.Rig
const Hit = preload("res://scripts/GloveHit.gd")
const B = Rig.B
var ring
var failed := false


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)


func setup(profile: int, distance: float) -> void:
	for loadout in ring.loadouts:
		var kit := Rig.Kit.new()
		kit.models.fill(profile)
		loadout.kit = kit
	ring.prepare()
	ring.rig.position.x = -distance * .5
	ring.rival.position.x = distance * .5
	for i in 65:
		await physics_frame


func momentum(bot: Rig) -> Vector3:
	var total := Vector3.ZERO
	for body in bot.bodies:
		var state := PhysicsServer3D.body_get_direct_state(body.get_rid())
		total += body.mass * state.linear_velocity
	return total


func charge(profile: int, distance: float, guard := false) -> void:
	await setup(profile, distance)
	var a: Rig = ring.rig
	var b: Rig = ring.rival
	b.guarding = guard
	var pad: Node3D = a.get_node("ArmR/Shoulder")
	var glove: Node3D = a.get_node("ForeR/Glove")
	var head: Node3D = a.get_node("Head")
	var brain := AI.new(22)
	brain.strike(a, b, AI.Action.RAM)
	var hit := Hit.new()
	var origin := b.torso.global_position.x
	for i in 260:
		brain.decide(a, b, 1. / 120.)
		await physics_frame
		if not hit.sample(a, b):
			continue
		var at := pad.global_position.x
		check(at > head.global_position.x + .045, "Helmet led the ram")
		check(glove.global_position.y > 1.10 and glove.global_position.x < at + .04, "Unbraced arm")
		check(hit.blocked == guard, "Incorrect guard classification")
		check(
			hit.drive.y == 0. and hit.drive.length() <= B.RAM_LIMIT + .001,
			"Vertical or excessive drive"
		)
		# Re-sample the very same contact with no approach or no relative speed.
		var speed := a.speed_xz
		var other := b.speed_xz
		a.speed_xz = Vector2.ZERO
		check(not Hit.new().sample(a, b), "Stationary shoulder scored")
		a.speed_xz = speed
		b.speed_xz = -speed
		check(not Hit.new().sample(a, b), "Co-moving contact scored")
		b.speed_xz = other
		if guard:
			ring.judge.phase = ring.Phase.FIGHT
			ring.resolve_impacts()
			ring.judge.phase = ring.Phase.READY
			check(
				a.outcome == Rig.Outcome.BLOCKED and ring.judge.score[0] == 0, "Blocked ram scored"
			)
			check(
				hit.drive.length() <= B.RAM_GUARD * B.RAM_LIMIT + .001,
				"Guard failed to absorb drive"
			)
			return
		var forward := Vector3.RIGHT
		check(
			a.torso.global_basis.z.dot(forward) > .84 and hit.zone == &"Torso",
			"Ram did not enter side-on into the chest"
		)
		var before := momentum(a)
		var target := momentum(b)
		hit.resolve(a, b)
		hit.resolve(a, b)
		check((momentum(a) - before + hit.drive).length() < .002, "Lost or duplicate recoil")
		check((momentum(b) - target - hit.drive).length() < .002, "Unpaired ram")
		var carry := 0.
		var travel := 0.
		for tick in 24:
			await physics_frame
			check(not a.can_hit(), "Ram reopened contact")
			carry = maxf(carry, pad.global_position.x - at)
			travel = maxf(travel, b.torso.global_position.x - origin)
		print(
			(
				"Ram %d / %.1f N s / pad +%.1f cm / chest +%.1f cm"
				% [profile, hit.impulse, carry * 100., travel * 100.]
			)
		)
		check(hit.impulse > 22. and carry > .07 and travel > .09, "Ram stopped at the surface")
		return
	check(false, "No shoulder contact for %d" % profile)


func punch(side: String, high: bool) -> void:
	await setup(2, .94)
	var a: Rig = ring.rig
	var b: Rig = ring.rival
	var shoulder: Node3D = a.get_node("Arm" + side + "/Shoulder")
	var back := shoulder.global_position.x
	var hip := a.pelvis.global_position.x
	var draw := 0.
	var sign_x := 1. if side == "R" else -1.
	var hit := Hit.new()
	a.begin_attack(high, false, side, b.get_node("Head") if high else b.torso)
	for i in 90:
		await physics_frame
		back = minf(back, shoulder.global_position.x)
		var yaw := rad_to_deg(a.torso.rotation.y) * sign_x
		draw = minf(draw, yaw)
		if hit.sample(a, b):
			var span := shoulder.global_position.x - back
			print(
				(
					"Straight %s high=%s / shoulder %.1f cm / turn %.1f deg"
					% [side, high, span * 100., yaw - draw]
				)
			)
			check(span > (.17 if side == "R" else .22) and yaw - draw > 20., "Elbow-only strike")
			check(a.pelvis.global_position.x >= hip - .01, "Hips retreat during drive")
			return
	check(false, "Straight missed")


func run() -> void:
	ring = load("res://scenes/Sparring.tscn").instantiate()
	ring.save_path = "user://power_%d.json" % OS.get_process_id()
	root.add_child(ring)
	ring.set_process(false)
	for profile in [0, 2, 4]:
		await charge(profile, 2.50)
	await charge(4, 1.55, true)
	for side in ["R", "L"]:
		await punch(side, true)
		await punch(side, false)
	quit(1 if failed else 0)
