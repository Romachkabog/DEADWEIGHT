extends SceneTree

const Damage = preload("res://scripts/CollisionDamage.gd")
const S = Damage.Surface
const DT := 1. / 120.
var stage
var failed := false


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, reason: String) -> void:
	if not ok:
		failed = true
		push_error(reason)


func scenario(kind: int, exchange := false) -> void:
	stage.prepare()
	var bot = stage.rig
	stage.rival.position.x = 1.55
	var launch := Vector3.ZERO
	match kind:
		S.ROPE:
			bot.position = Vector3(0, 0, -1.88)
			launch = Vector3.FORWARD * 8.
		S.POST:
			bot.position = Vector3(-2.01, 0, -1.61)
			launch = Vector3(-1, 0, -1).normalized() * 8.
		S.ROBOT:
			bot.position.x = -.64
			stage.rival.position.x = .64
			launch = Vector3.RIGHT * 7.
		_:
			bot.position.x = -1.3
	for i in 95:
		await physics_frame
	if kind == S.MAT:
		bot.stride = 1.
	elif kind == S.ROBOT:
		for part in stage.rival.bodies:
			part.linear_velocity = -launch
	else:
		bot.knock_down()
	for part in bot.bodies:
		part.linear_velocity = launch
	var contacts := {}
	var last := [{}, {}]
	for tick in 15 if kind == S.ROBOT else 170:
		var result = stage.collisions.sample(
			stage.bots, stage.ring_physics, DT, exchange and tick == 0
		)
		for index in 2:
			for hit in result[index].values():
				check(
					tick - last[index].get(hit.zone, -100) >= 23, "Repeated wear on a loaded part"
				)
				last[index][hit.zone] = tick
				contacts[hit.surface] = true
		stage.resolve_crashes(result)
		await physics_frame
	check(stage.judge.score == [0, 0] and stage.landed == [0, 0], "Collision credited as punch")
	print("Fixture ", Damage.LABEL[kind], " exchange ", exchange, " contacts ", contacts.keys())
	if exchange or kind == S.MAT:
		check(contacts.is_empty() and bot.hp == bot.capacity, "Wear on a step or a counted blow")
	else:
		check(
			contacts.has(kind) and bot.hp != bot.capacity,
			"Missing damage from " + Damage.LABEL[kind]
		)
		if kind == S.ROPE:
			check(contacts.has(S.MAT), "Landing after rope impact lost")
		if kind == S.POST:
			check(contacts.has(S.PAD), "Cushion contact lost")
		if kind == S.ROBOT:
			check(stage.rival.hp != stage.rival.capacity, "One-sided collision")


func head_test() -> void:
	stage.start_bout(33)
	for i in 95:
		await physics_frame
	var bot = stage.rig
	var loose := RigidBody3D.new()
	loose.mass = 24
	loose.collision_mask = bot.GOLD_LAYER
	loose.collision_layer = bot.DEBRIS_LAYER
	loose.linear_velocity = Vector3.DOWN * 8.
	var shape := CollisionShape3D.new()
	shape.shape = SphereShape3D.new()
	shape.shape.radius = .11
	loose.add_child(shape)
	stage.rival.add_child(loose)
	loose.global_position = bot.get_node("Head").global_position + Vector3.UP * .65
	stage.judge.phase = stage.Phase.FIGHT
	for i in 40:
		await physics_frame
		if not stage.tape.hits.is_empty():
			break
	loose.queue_free()
	check(
		stage.last_hit.contains("Обломок") and bot.hp.Head < bot.capacity.Head,
		"No head damage from debris"
	)
	check(
		stage.tape.hits.size() == 1 and stage.judge.phase == stage.Phase.COUNT,
		"No recorded head shock"
	)
	print(stage.last_hit)
	for i in 90:
		await physics_frame
	check(
		stage.judge.knockdowns == [1, 0] and stage.judge.hits == [0, 0],
		"Double count or false punch"
	)
	check(stage.judge.score == [0, Damage.B.KNOCKDOWN_POINTS], "Unexpected debris points")


func run() -> void:
	stage = load("res://scenes/Sparring.tscn").instantiate()
	stage.save_path = "user://collision_%d.json" % OS.get_process_id()
	root.add_child(stage)
	current_scene = stage
	var hard := Damage.loss(S.POST, 5., 40., false)
	var soft := Damage.loss(S.PAD, 5., 40., false)
	check(hard > soft and soft > Damage.loss(S.ROPE, 5., 40., false), "Missing cushioning")
	check(
		Damage.loss(S.POST, .1, 300., false) == 0. and Damage.loss(S.ROBOT, 7., 1., false) == 0.,
		"Static pressure or graze"
	)
	await scenario(S.MAT)
	await scenario(S.ROPE)
	await scenario(S.POST)
	await scenario(S.ROBOT)
	await scenario(S.ROBOT, true)
	await head_test()
	quit(1 if failed else 0)
