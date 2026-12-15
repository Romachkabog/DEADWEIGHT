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
					# The neck can absorb a blow while the hips stay level.
					lean = minf(lean, stage.rival.get_node(NodePath(target)).basis.y.y)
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
				check(lean < cos(deg_to_rad(2)), "Missing physical reaction at " + str(target))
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
	await check_guard(stage)
	await check_legs(stage)
	await check_heat(stage)
	press(KEY_TAB)
	await scene_changed
	check(current_scene.name == "PhysicsStand", "Balance stand inaccessible")
	press(KEY_TAB)
	await scene_changed
	check(current_scene.name == "ContactStand", "Failed to return to ring")
	quit(1 if failed else 0)


func check_guard(stage) -> void:
	for build in [KEY_1, KEY_2]:
		press(build)
		press(KEY_B)
		for tick in 60:
			await physics_frame
		check(stage.rival.guarding, "Guard did not engage")
		for swing in 2:
			if swing == 1:
				# Either forearm may intercept. Put both and the striking arm at 1 HP.
				for limb in [&"ArmL", &"ArmR"]:
					stage.rival.apply_damage(limb, stage.rival.hp[limb] - 1)
				stage.rig.apply_damage(&"ArmR", stage.rig.hp.ArmR - 1)
				check(stage.rig.drive_rate(&"ArmR") == stage.B.WORN_RATE, "Missing arm wear")
			var before: int = stage.rig.hp.ArmR
			var reserve: float = stage.rival.stamina
			press(KEY_E)
			for tick in 290:
				await physics_frame
			check(stage.blocked and stage.zone in [&"ArmL", &"ArmR"], "Guard missed glove")
			check(stage.rival.hp.Torso == stage.B.TORSO_HP, "Damage bypassed guard")
			check(stage.rival.stamina == reserve - stage.B.BLOCK_COST, "Guard cost")
			var raw: float = stage.impulse * stage.B.DAMAGE_FACTOR
			check(
				stage.recoil_damage == mini(before, maxi(1, roundi(raw * stage.B.BLOCK_RECOIL))),
				"Wrong recoil"
			)
			check(stage.rig.hp.ArmR == before - stage.recoil_damage, "Recoil applied twice")
			if swing == 0:
				check(stage.damage == roundi(raw * stage.B.BLOCK_DAMAGE), "Wrong chip damage")
		check(stage.rig.hp.ArmR == 0 and not stage.can_punch(), "Lost arm can still punch")
		check(stage.rig.get_node("ForeR") not in stage.rig.bodies, "Detached arm still driven")
		check(stage.rival.shoulders.size() == 1 and stage.rival.can_guard(), "One-arm guard")
		press(KEY_R)
		check(
			stage.rig.hp == stage.rig.capacity and stage.rival.hp == stage.rival.capacity,
			"Limb reset"
		)
		check(
			(
				stage.rig.bodies.size() == 13
				and stage.rival.bodies.size() == 13
				and not stage.rival.guarding
			),
			"Rig reset"
		)
		press(KEY_B)
		stage.rival.spend(90)
		check(
			not stage.rival.can_guard() and not stage.rival.guarding, "Guard held through overheat"
		)
	print("Checked block, wear, recoil and arm loss")


func check_legs(stage) -> void:
	for build in [KEY_1, KEY_2]:
		press(build)
		for tick in 60:
			await physics_frame
		for swing in 5:
			press(KEY_Z)
			for tick in 290:
				await physics_frame
			check(stage.zone in [&"LegL", &"LegR"] and stage.damage > 0, "Low strike missed")
			if stage.rival.disabled:
				break
		check(
			stage.rival.disabled and stage.rival.bodies.size() == 10, "Leg chain did not separate"
		)
		check(stage.rival.hp.Torso == stage.B.TORSO_HP, "Low strike damaged torso")
	print("Checked low strike and leg loss")


func check_heat(stage) -> void:
	press(KEY_2)
	stage.rival.position.x += 2.0
	for swing in 3:
		press(KEY_E)
		check(stage.attacking, "Follow-up strike rejected")
		if swing == 2:
			check(
				stage.rig.overheated and stage.rig.drive_rate(&"ArmR") == stage.B.HOT_RATE,
				"Overheat failed"
			)
		var elapsed := 0
		while stage.attacking and elapsed < 320:
			await physics_frame
			elapsed += 1
		check(not stage.attacking and stage.zone == &"", "Air strike failed")
		if swing == 2:
			check(elapsed > 220, "Overheated attack did not slow down")
	for tick in 520:
		await physics_frame
	check(not stage.rig.overheated and stage.rig.stamina == 100.0, "Stamina failed to recover")
	print("Checked overheat and rest")
