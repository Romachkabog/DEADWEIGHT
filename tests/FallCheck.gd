extends SceneTree

const Rig = preload("res://scripts/ActiveRig.gd")
const B = preload("res://scripts/BalanceConfig.gd")
var ring
var failed := false
var internal_contacts := 0


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)


func fall(profile: int, speed: float, broken: StringName = &"") -> void:
	var kit := Rig.Kit.new()
	kit.models.fill(profile)
	ring.loadouts[0].kit = kit
	ring.prepare()
	var bot: Rig = ring.rig
	ring.rival.position.x = 2.
	for i in 65:
		await physics_frame
	var label := "%d / %.2f / %s" % [profile, speed, broken]
	var front := bot.forward_foot.position
	var back := bot.rear_foot.position
	if broken == &"":
		bot.knock_down()
	else:
		bot.apply_damage(broken, bot.hp[broken])
	bot.torso.apply_central_impulse(Vector3.RIGHT * bot.total_mass * speed)
	for part in bot.bodies:
		check(part.collision_mask & part.collision_layer != 0, "Own layer missing on fall")
	# The forearms already report contacts for glove hits, so this measurement
	# does not change the collision settings or the solver.
	var min_chest := INF
	var travel := 0.
	var rose := false
	var hz := Engine.physics_ticks_per_second
	for tick in ceili(B.COUNT_LIMIT * hz) + 1:
		await physics_frame
		if bot.upright():
			break
		for side in ["L", "R"]:
			var fore: RigidBody3D = bot.get_node("Fore" + side)
			var state := PhysicsServer3D.body_get_direct_state(fore.get_rid())
			for i in state.get_contact_count():
				var other := state.get_contact_collider_object(i)
				if other is RigidBody3D and other in bot.bodies:
					check(other.name != "Arm" + side, "Elbow collided with its own hinge")
					internal_contacts += 1
		if bot.phase == Rig.Phase.RISING:
			rose = true
			continue
		min_chest = minf(min_chest, bot.torso.position.y)
		travel = maxf(
			travel,
			maxf(
				front.distance_to(bot.forward_foot.position),
				back.distance_to(bot.rear_foot.position)
			)
		)
	print(
		(
			"%s / chest %.2fm / foot travel %.2fm / recovered %s"
			% [label, min_chest, travel, bot.upright()]
		)
	)
	check(min_chest < .55 and travel > .10, label + " stuck in a squat")
	if broken == &"":
		for part in bot.bodies:
			check(part.collision_mask & part.collision_layer == 0, "Own layer left on in stance")
		check(rose and bot.upright() and bot.balanced, label + " did not recover")
		for foot in [bot.forward_foot, bot.rear_foot]:
			check(
				is_equal_approx(foot.physics_material_override.friction, 1.),
				label + " grip not restored"
			)
	else:
		check(
			(
				not rose
				and bot.disabled
				and bot.phase == Rig.Phase.DOWN
				and bot.torso.position.y < .55
			),
			label + " did not stay down after KO"
		)


func run() -> void:
	ring = load("res://scenes/Sparring.tscn").instantiate()
	ring.save_path = "user://fall_%d.json" % Time.get_ticks_usec()
	root.add_child(ring)
	# Weak hits used to leave both feet fixed while the torso stayed upright.
	await fall(2, 0.)
	await fall(4, -.17)
	await fall(2, .28)
	await fall(0, 1.6)
	await fall(4, 0., &"Head")
	await fall(2, 0., &"Torso")
	print("Internal forearm contact points across ticks: ", internal_contacts)
	check(internal_contacts > 0, "No physical self-contacts during falls")
	quit(1 if failed else 0)
