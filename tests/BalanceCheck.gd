# godot --headless --fixed-fps 120 --script tests/BalanceCheck.gd
extends SceneTree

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
		var max_lift := 0.0
		var min_height := INF
		for tick in 600:
			await physics_frame
			max_extension = maxf(max_extension, rig.get_node("ForeR").position.x)
			max_lift = maxf(max_lift, rig.forward_foot.position.y)
			min_height = minf(min_height, rig.pelvis.position.y)
		print(
			(
				"Heavy arms %s | peak CoM %.1f cm | foot travel %.1f cm | trigger %.3f s"
				% [heavy, rig.peak * 100, rig.foot_x * 100, rig.trigger_time]
			)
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
	quit(1 if failed else 0)
