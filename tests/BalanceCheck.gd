# godot --headless --fixed-fps 120 --script tests/BalanceCheck.gd
extends SceneTree

const Rig = preload("res://scripts/ActiveRig.gd")

var failed := false


func _initialize() -> void:
	call_deferred("run")


func check(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failed = true


func run() -> void:
	var stand = preload("res://scenes/PhysicsStand.tscn").instantiate()
	root.add_child(stand)
	var rig = stand.rig
	for heavy in [false, true, true, false]:
		stand.select_build(int(heavy))
		for tick in 120:
			await physics_frame
		check(rig.pelvis.position.y > 0.96 and not rig.stepped, "Unstable initial pose")
		rig.strike()
		var max_extension := 0.0
		var max_twist := 0.0
		var max_lift := 0.0
		var min_height := INF
		for tick in 600:
			await physics_frame
			max_extension = maxf(max_extension, rig.get_node("ForeR").position.x)
			max_twist = maxf(max_twist, absf(rig.torso.rotation.y))
			max_lift = maxf(max_lift, rig.forward_foot.position.y)
			min_height = minf(min_height, rig.pelvis.position.y)
		print(
			(
				"Heavy arms %s | peak CoM %.1f cm | foot travel %.1f cm | trigger %.3f s"
				% [heavy, rig.peak * 100, rig.foot_x * 100, rig.trigger_time]
			)
		)
		check(
			max_twist > 0.15 and absf(rig.torso.rotation.y) < 0.05, "Waist did not turn and return"
		)
		check(min_height > 0.90 and absf(rig.torso.rotation.z) < 0.05, "Lost balance")
		check(
			max_extension > 0.60 and absf(rig.get_node("ArmR").rotation.z) < 0.05,
			"Arm did not extend and return"
		)
		check(
			rig.forward_foot.get_contact_count() > 0 and rig.rear_foot.get_contact_count() > 0,
			"No ground contact"
		)
		check(absf(rig.velocity) < 0.06 and rig.predicted < rig.edge, "Unstable recovery")
		check(rig.stepped == heavy, "Unexpected step decision")
		if heavy:
			check(rig.landed and max_lift > 0.09 and rig.foot_x > 0.15, "No physical step")
		else:
			check(absf(rig.foot_x) < 0.02 and max_lift < 0.08, "Unexpected foot movement")
	for heavy in [false, true]:
		stand.select_build(int(heavy))
		for key in [KEY_Q, KEY_E, KEY_A, KEY_D]:
			await check_push(stand, key)
	quit(1 if failed else 0)


func check_push(stand, key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	stand._unhandled_key_input(event)
	var rig = stand.rig
	var strong := key in [KEY_A, KEY_D]
	var direction := 1 if key in [KEY_Q, KEY_A] else -1
	var first_pelvis = rig.pelvis
	var max_shift := 0.0
	var min_height := INF
	var went_down := false
	var rising := false
	var braced := false
	var crouched := false
	for tick in 900 if strong else 480:
		await physics_frame
		max_shift = maxf(max_shift, direction * rig.center_xz.y)
		min_height = minf(min_height, rig.pelvis.position.y)
		went_down = went_down or rig.phase == Rig.Phase.DOWN
		if rig.phase == Rig.Phase.RISING:
			rising = true
			var forearm: RigidBody3D = rig.get_node("Fore" + rig.brace_side)
			braced = braced or forearm.get_contact_count() > 0
			crouched = crouched or (rig.standing_up > 0 and rig.pelvis.position.y < 0.9)
	print(
		(
			"Heavy arms %s | push %.0f | shift %.2f m | roll %.1f deg | recovery %.2f s"
			% [rig.heavy, rig.push, max_shift, rad_to_deg(rig.peak_roll), rig.recovery_time]
		)
	)
	check(rig.pelvis == first_pelvis, "Rig replaced during recovery")
	check(max_shift > 0.05 and rig.peak_roll > 0.04, "No response in requested direction")
	check(rig.balanced, "Failed to settle on both feet")
	if strong:
		check(min_height < 0.62 and went_down and rising, "Missing physical fall or rise")
		check(braced and crouched, "Missing arm support or crouch")
		check(rig.phase == Rig.Phase.RECOVERED, "Missing recovery")
	else:
		check(rig.phase == Rig.Phase.STANDING and not went_down, "Unexpected knockdown")
