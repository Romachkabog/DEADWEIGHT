# godot --headless --fixed-fps 120 --script tests/StrideCheck.gd
extends SceneTree

const Rig = preload("res://scripts/ActiveRig.gd")
const ASYMMETRIC := [1, 4, 0, 5, 4, 1, 0, 5, 5, 0]
var stage
var failed := false


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failed = true


func setup(profile: int) -> void:
	for loadout in stage.loadouts:
		var kit := Rig.Kit.new()
		if profile == 6:
			kit.models = ASYMMETRIC.duplicate()
		else:
			kit.models.fill(profile)
		loadout.kit = kit
	stage.prepare()
	stage.rig.position.x = -1.85
	stage.rival.position.x = 4.5
	for i in 65:
		await physics_frame


func exercise(profile: int, sprint: bool) -> void:
	await setup(profile)
	var a: Rig = stage.rig
	var feet := [a.forward_foot, a.rear_foot]
	var start := a.pelvis.global_position
	var off := [feet[0].global_position, feet[1].global_position]
	var grounded := [true, true]
	var longest := [0., 0.]
	var flight := 0
	var max_flight := 0
	var lift := 0.
	var gaze := 0.
	a.running = sprint
	a.stride = 1.48 if sprint else 0.
	for i in 160 if sprint else 250:
		if not sprint:
			a.heading = move_toward(a.heading, 2.4, .03)
		await physics_frame
		for j in 2:
			var foot: RigidBody3D = feet[j]
			var down := foot.get_contact_count() > 0
			if not down and grounded[j]:
				off[j] = foot.global_position
			elif down and not grounded[j]:
				var stride: Vector3 = foot.global_position - off[j]
				longest[j] = maxf(longest[j], stride.slide(Vector3.UP).length())
			grounded[j] = down
			lift = maxf(lift, foot.global_position.y - Rig.B.ANKLE_Y * .5)
		flight = flight + 1 if not grounded[0] and not grounded[1] else 0
		max_flight = maxi(max_flight, flight)
		var neck := angle_difference(a.torso.rotation.y, a.get_node("Head").rotation.y)
		gaze = maxf(gaze, absf(neck))
	var travel := a.pelvis.global_position.x - start.x
	var title := "profile %d %s" % [profile, "sprint" if sprint else "turn"]
	print(
		(
			"%s / travel %.2f / longest R %.2f L %.2f / flight %d / lift %.2f / yaw %.2f / neck %.2f"
			% [title, travel, longest[0], longest[1], max_flight, lift, a.pelvis.rotation.y, gaze]
		)
	)
	check(a.upright() and max_flight < 17, "Fell or hung in midair during " + title)
	if sprint:
		check(travel > 1.3 and longest.min() > .60, "No alternating running strides for " + title)
		check(lift > .16 and max_flight >= 2, "Missing knee drive or flight for " + title)
	else:
		check(
			longest.min() > .21 and absf(angle_difference(a.pelvis.rotation.y, 2.4)) < .22,
			"Pivot failed for " + title
		)
		check(gaze > .12, "Visor locked to the torso during " + title)
	a.running = false
	a.stride = 0.
	for j in 210:
		await physics_frame
	check(a.upright() and a.feet.swing == 0 and a.planted(), "Did not settle after " + title)


func run() -> void:
	stage = load("res://scenes/Sparring.tscn").instantiate()
	stage.save_path = "user://stride_%d.json" % OS.get_process_id()
	root.add_child(stage)
	stage.set_process(false)
	for profile in [2, 0, 4, 6]:
		await exercise(profile, true)
		await exercise(profile, false)
	quit(1 if failed else 0)
