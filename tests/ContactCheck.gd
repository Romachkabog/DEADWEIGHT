# godot --headless --fixed-fps 120 --script tests/ContactCheck.gd
extends SceneTree

var failed := false


func _initialize() -> void:
	call_deferred("run")


func check(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failed = true


func press(key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)


func run() -> void:
	var stage = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(stage)
	current_scene = stage
	for build in [KEY_1, KEY_2]:
		for high in [false, true]:
			press(build)
			var target := &"Head" if high else &"Torso"
			var other := &"Torso" if high else &"Head"
			var other_hp: int = stage.rival.hp[other]
			var swings := 0
			while not stage.rival.disabled and swings < 10:
				var previous: int = stage.rival.hp[target]
				press(KEY_Q if high else KEY_E)
				press(KEY_E if high else KEY_Q)
				var lean := 1.0
				for tick in 300:
					await physics_frame
					lean = minf(lean, stage.rival.pelvis.basis.y.y)
				check(
					stage.zone == target and stage.impulse > 0 and stage.damage > 0,
					"Missed " + str(target)
				)
				check(
					(
						stage.rival.hp[other] == other_hp
						and stage.rival.hp[target] == previous - stage.damage
					),
					"Repeated damage or wrong zone"
				)
				check(lean < 0.9999, "Missing physical reaction")
				swings += 1
			print("Build %s / %s / %d swings" % [OS.get_keycode_string(build), target, swings])
			check(
				stage.rival.disabled and stage.rival.hp[target] == 0,
				"Failed to disable depleted rig"
			)
			press(KEY_Q)
			check(not stage.attacking, "Attacked a disabled opponent")
			check(stage.rival.pelvis.position.y < 0.8, "Depleted robot did not fall")
	press(KEY_R)
	check(
		(
			not stage.rival.disabled
			and stage.rival.hp[&"Head"] == stage.B.HEAD_HP
			and stage.rival.hp[&"Torso"] == stage.B.TORSO_HP
			and stage.zone == &""
		),
		"Reset failed"
	)
	stage.rival.position.x += 2.0
	var hp: Dictionary = stage.rival.hp.duplicate()
	press(KEY_E)
	for tick in 320:
		await physics_frame
	check(stage.rival.hp == hp and stage.zone == &"", "Damage without contact")
	press(KEY_TAB)
	await scene_changed
	check(current_scene.name == "PhysicsStand", "Balance stand inaccessible")
	press(KEY_TAB)
	await scene_changed
	check(current_scene.name == "ContactStand", "Failed to return to ring")
	quit(1 if failed else 0)
