# godot --headless --fixed-fps 120 --script tests/GarageCheck.gd
extends SceneTree

const Kit = preload("res://scripts/RobotKit.gd")
const Profile = preload("res://scripts/ChipLoadout.gd")
var path := "user://garage_test_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
var failed := false


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)


func stage():
	var ring = load("res://scenes/Sparring.tscn").instantiate()
	ring.save_path = path
	root.add_child(ring)
	current_scene = ring
	return ring


func press(key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)


func click(target: Control) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = target.get_global_rect().get_center()
		event.pressed = down
		event.button_index = MOUSE_BUTTON_LEFT
		root.push_input(event, true)


func run() -> void:
	var ring = stage()
	await process_frame
	press(KEY_G)
	await process_frame
	var g = ring.garage
	check(g.visible and g.options.size() == 6 and g.slots.size() == 10, "Garage menu")
	press(KEY_SPACE)
	press(KEY_TAB)
	check(
		current_scene == ring and ring.judge.phase == ring.Phase.READY,
		"Fight controls leaked into garage"
	)
	click(g.options[4].button)
	press(KEY_ESCAPE)
	check(
		not g.visible and ring.rig.kit.models[0] == 2 and not FileAccess.file_exists(path),
		"Cancel changed fighter"
	)
	press(KEY_G)
	await process_frame
	var desired := [4, 5, 0, 4, 5, 1, 1, 4, 5, 0]
	for i in 10:
		click(g.slots[i].button)
		click(g.options[desired[i]].button)
	check(g.kit.models == desired, "Slot edits were not independent")
	g.callsign.text = "Барон"
	g.callsign.text_changed.emit(g.callsign.text)
	g.store_record()
	check(g.archive[0].kit.title == "Барон", "Archive name")
	click(g.tabs[1])
	g.load_record()
	click(g.options[2].button)
	g.rename_robot("Вектор")
	check(
		(
			g.archive[0].kit.models[9] == 0
			and g.pair[0].kit.models == desired
			and g.kit.models[9] == 2
		),
		"Loaded kit not isolated"
	)
	click(g.tabs[0])
	click(g.chip)
	check(
		ring.editor.visible and not g.visible and ring.editor.drafts[0].cpu() == 88,
		"Chip shortcut or head clock"
	)
	press(KEY_ESCAPE)
	check(ring.names == ["Барон", "Вектор"], "Names not applied")
	ring.queue_free()
	await process_frame
	ring = stage()
	await process_frame
	var a = ring.rig
	check(
		a.kit.models == desired and is_equal_approx(a.total_mass, a.kit.total()),
		"Mass or loadout after reload"
	)
	check(
		a.hp == a.kit.capacity() and a.hp.ArmL != a.hp.ArmR and a.hp.LegL != a.hp.LegR,
		"Part integrity"
	)
	check(
		a.get_node("ForeL/Glove").shape.size.x > a.get_node("ForeR/Glove").shape.size.x,
		"Glove geometry"
	)
	check(
		a.rear_foot.mass > a.forward_foot.mass and a.attack_cost("L") != a.attack_cost("R"),
		"Foot or fist stats"
	)
	press(KEY_G)
	g = ring.garage
	check(g.archive[0].kit.models == desired, "Archive persistence")
	g.delete_record()
	check(g.archive[0] != null, "Missing delete confirmation")
	g.delete_record()
	check(g.archive[0] == null, "Delete slot")
	press(KEY_ESCAPE)
	ring.start_bout(491)
	check(
		ring.brains[0].program.load_mhz() == 59 and is_zero_approx(ring.brains[0].throttle),
		"Wrong CPU budget in fight"
	)
	press(KEY_G)
	check(not g.visible, "Mid-fight garage access")
	ring.judge.remaining = 0.1
	for tick in 1600:
		await physics_frame
		if ring.judge.phase == ring.Phase.CORNER:
			break
	check(
		ring.corner.visible and ring.corner.boards[0].title.text == "БАРОН", "Missing corner name"
	)
	press(KEY_G)
	check(not g.visible, "Corner allowed rebuilding")
	press(KEY_SPACE)
	check(
		a.kit.models == desired and is_equal_approx(a.kit.total(), a.total_mass),
		"Lost build at round change"
	)
	var bad: Dictionary = a.kit.data()
	bad.models[3] = 9
	check(Kit.decode(bad) == null, "Accepted unknown part")
	for file in [path, path + ".garage"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("Checked independent parts, names, chip budget, preview, library and round locks")
	quit(1 if failed else 0)
