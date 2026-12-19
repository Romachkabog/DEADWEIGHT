# godot --headless --fixed-fps 120 --script tests/ImpactCheck.gd
extends SceneTree

const AI = preload("res://scripts/BoxerAI.gd")
const Rig = AI.Rig
const Action = AI.Action
const Hit = preload("res://scripts/GloveHit.gd")
const DT := 1. / 120.
var ring
var failed := false
var slide := 0.
var rotation := 0.
var impulse := 0.
var contacts := 0


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, msg: String) -> void:
	if not ok:
		failed = true
		push_error(msg)


func setup(profile: int, gap: float) -> void:
	for loadout in ring.loadouts:
		var kit := Rig.Kit.new()
		kit.models.fill(profile)
		loadout.kit = kit
	ring.prepare()
	ring.rig.position.x = -gap * .5
	ring.rival.position.x = gap * .5
	for tick in 65:
		await physics_frame


# Follow the same material point in the receiver's frame. Count motion
# along the surface only on ticks where Jolt still reports this pair.
func measure(hit: Hit, a: Rig, b: Rig) -> void:
	var part := hit.source
	var surface := part.physics_material_override
	var damping := part.angular_damp
	var local := part.to_local(hit.impact)
	var before := part.global_basis.get_rotation_quaternion()
	var last := hit.receiver.to_local(hit.impact)
	var normal := hit.receiver.global_basis.inverse() * hit.drive.normalized()
	hit.resolve(a, b)
	var path := 0.
	var turn := 0.
	for tick in 12:
		await physics_frame
		var point := hit.receiver.to_local(part.to_global(local))
		var state := PhysicsServer3D.body_get_direct_state(part.get_rid())
		for j in state.get_contact_count():
			if state.get_contact_collider_object(j) == hit.receiver:
				path += (point - last).slide(normal).length()
				break
		last = point
		turn = maxf(turn, before.angle_to(part.global_basis.get_rotation_quaternion()))
	check(
		surface == part.physics_material_override and is_equal_approx(damping, part.angular_damp),
		"Strike brake did not release"
	)
	check(not a.can_hit() and hit.contact_impulse > 0., "Invalid contact window")
	contacts += 1
	slide += path
	rotation += rad_to_deg(turn)
	impulse += hit.impulse


func punch(profile: int, action: int, side: String) -> void:
	await setup(profile, .94)
	var a: Rig = ring.rig
	var b: Rig = ring.rival
	var ai := AI.new(22)
	ai.next_hand = side
	if action == Action.BODY:
		a.begin_attack(false, false, side, b.torso, Rig.Punch.STRAIGHT)
	else:
		ai.strike(a, b, action)
	var hit := Hit.new()
	for tick in 115:
		ai.decide(a, b, DT)
		await physics_frame
		if hit.sample(a, b):
			check(hit.zone == (&"Torso" if action == Action.BODY else &"Head"), "Wrong zone")
			await measure(hit, a, b)
			return
	check(false, "Missed open target %s %d" % [AI.Program.ACTIONS[action], profile])


func entries() -> void:
	await setup(2, .90)
	var a: Rig = ring.rig
	var b: Rig = ring.rival
	var ai := AI.new(22)
	ai.strike(a, b, Action.HEADBUTT)
	for tick in 12:
		ai.decide(a, b, DT)
		await physics_frame
		check(
			a.running and not a.attacking and a.head_sweep == 0.,
			"Headbutt prepared from outside reach"
		)
	for tick in 65:
		ai.decide(a, b, DT)
		if a.attacking:
			break
		await physics_frame
	check(
		a.attacking and a.pelvis.global_position.distance_to(b.pelvis.global_position) < .85,
		"Headbutt did not close first"
	)
	for action in [Action.HEADBUTT, Action.RAM, Action.RUSH]:
		var head: bool = action == Action.HEADBUTT
		await setup(2, .65 if head else 1.55)
		a = ring.rig
		b = ring.rival
		var origin := a.position
		# Sample the decision tick with independent changes of velocity and
		# position. Local +X and +Z are reversed for the opposing corner.
		for scenario in ["sidestep", "retreat", "off_axis", "no_run"]:
			if head and scenario == "no_run":
				continue
			ai = AI.new(22)
			a.stamina = 100.
			a.position = origin
			b.position.z = 0.
			ai.strike(a, b, action)
			var energy := a.stamina
			if not head:
				if scenario == "no_run":
					b.position.x -= .69
				else:
					a.position.x += .69
			a.speed_xz = Vector2(.45 if head else 1.6, 0.)
			b.speed_xz = Vector2.ZERO
			match scenario:
				"sidestep":
					b.speed_xz.y = -3.2
				"retreat":
					b.speed_xz.x = -2.6
				"off_axis":
					b.position.z = .25 if head else .30
			ai.decide(a, b, DT)
			check(
				not a.attacking and not a.running and ai.strikes == 0 and a.stamina == energy,
				"Bad entry %s / %s" % [AI.Program.ACTIONS[action], scenario]
			)
	await setup(2, 1.08)
	a = ring.rig
	b = ring.rival
	ai = AI.new(22)
	ai.strike(a, b, Action.KICK)
	var hit := Hit.new()
	for tick in 90:
		ai.decide(a, b, DT)
		await physics_frame
		if hit.sample(a, b):
			var boot := a.forward_foot
			var surface := boot.physics_material_override
			hit.resolve(a, b)
			check(
				hit.source == boot and boot.physics_material_override != surface,
				"Boot brake absent"
			)
			a.knock_down()
			check(
				(
					boot.physics_material_override == surface
					and is_equal_approx(surface.friction, Rig.B.FALL_FRICTION)
				),
				"Grip survived knockdown"
			)
			return
	check(false, "No boot contact")


func run() -> void:
	ring = load("res://scenes/Sparring.tscn").instantiate()
	ring.save_path = "user://impact_check_%d.json" % OS.get_process_id()
	root.add_child(ring)
	for profile in [0, 2, 4]:
		for action in [
			Action.JAB, Action.CROSS, Action.BODY, Action.HOOK, Action.UPPERCUT, Action.OVERHAND
		]:
			await punch(profile, action, "L" if action in [Action.CROSS, Action.OVERHAND] else "R")
			if action == Action.BODY:
				await punch(profile, action, "L")
	if contacts > 0:
		print(
			(
				"%d contacts / mean slide %.2f cm / forearm rotation %.1f deg / impulse %.1f N s"
				% [contacts, 100. * slide / contacts, rotation / contacts, impulse / contacts]
			)
		)
	check(
		(
			contacts == 21
			and slide < .135 * contacts
			and rotation < 24. * contacts
			and impulse > 35. * contacts
		),
		"Sliding or weak hand strikes"
	)
	await entries()
	quit(1 if failed else 0)
