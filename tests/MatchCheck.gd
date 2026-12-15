# godot --headless --fixed-fps 120 --script tests/MatchCheck.gd
extends SceneTree

const Ref = preload("res://scripts/Referee.gd")
const Phase = Ref.Phase
const B = preload("res://scripts/BalanceConfig.gd")
const Loadout = preload("res://scripts/ChipLoadout.gd")
const DT := 1.0 / 120.0
var failed := false


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failed = true


func press(key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)


func click(item: Control) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = item.get_global_rect().get_center()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		root.push_input(event, true)


func bell_cases() -> void:
	var judge := Ref.new()
	judge.phase = Phase.FIGHT
	judge.remaining = DT
	for tick in 60:
		judge.tick(DT, [false, true], [true, true])
	check(judge.phase == Phase.COUNT and judge.records.is_empty(), "Bell interrupted knockdown")
	judge.tick(DT, [true, true], [true, true])
	check(
		judge.phase == Phase.CORNER and judge.records[0].downs == [1, 0],
		"Missing last-tick knockdown"
	)
	judge.next_round()
	check(
		judge.knockdowns == [0, 0] and judge.score == [0, B.KNOCKDOWN_POINTS], "Wrong round reset"
	)
	judge.phase = Phase.FIGHT
	judge.remaining = DT
	for tick in 1201:
		judge.tick(DT, [true, false], [true, true])
	check(
		judge.phase == Phase.FINISHED and judge.winner == 0 and judge.records.size() == 2,
		"Early KO sent fighters to corner"
	)
	judge = Ref.new()
	for i in B.ROUNDS:
		judge.phase = Phase.FIGHT
		judge.remaining = DT
		judge.tick(DT, [true, true], [true, true])
		judge.next_round()
	check(
		judge.phase == Phase.FINISHED and judge.winner == -1 and judge.records.size() == 3,
		"Missing draw"
	)


func run() -> void:
	bell_cases()
	var stage = load("res://scenes/Sparring.tscn").instantiate()
	stage.save_path = "user://test_corner_%d.json" % OS.get_process_id()
	root.add_child(stage)
	current_scene = stage
	await process_frame
	for length in [15, 45, 10]:
		press(KEY_T)
		check(stage.judge.remaining == length, "Round duration selection")
	stage.loadouts[0].custom.slots[0].priority = 73
	stage.start_bout(17)
	var j: Ref = stage.judge
	var corner = stage.corner
	var a = stage.rig
	var b = stage.rival
	j.phase = Phase.FIGHT
	a.apply_damage(&"ArmL", 100)
	a.apply_damage(&"Torso", 30)
	a.apply_damage(&"Head", 8)
	b.apply_damage(&"Head", 3)
	j.record_hit(0, 3)
	j.record_hit(1, 38)
	j.remaining = DT
	for tick in 5:
		await physics_frame
		if j.phase == Phase.CORNER:
			break
	check(
		paused and corner.visible and not stage.keys.visible and j.corner_left == 30,
		"Corner did not pause arena"
	)
	await process_frame
	for key in [KEY_1, KEY_2, KEY_3, KEY_T, KEY_M, KEY_R, KEY_TAB, KEY_C]:
		press(key)
	var pos: Vector3 = a.pelvis.global_position
	for tick in 120:
		await physics_frame
	check(
		(
			current_scene == stage
			and not stage.editor.visible
			and stage.judge == j
			and stage.builds == [false, false]
			and j.round_seconds == 10
		),
		"Corner control leak"
	)
	check(
		pos.is_equal_approx(a.pelvis.global_position) and absf(j.corner_left - 29) < 0.05,
		"Arena or countdown not paused correctly"
	)
	var p = corner.plans[0]
	var q = corner.plans[1]
	check(corner.boards[0].rows.ArmL.plus.disabled, "Detached repair button enabled")
	corner.adjust(0, &"ArmL", 10)
	corner.adjust(0, &"Torso", -10)
	check(
		p.health.ArmL == 0 and p.health.Torso == 70 and p.remaining == 15,
		"Detached repair or extra refund"
	)
	click(corner.boards[0].rows.Torso.five)
	click(corner.boards[0].rows.Torso.minus)
	check(p.health.Torso == 74 and p.remaining == 11, "Repair buttons or refund failed")
	corner.adjust(0, &"Torso", 100)
	corner.adjust(1, &"Head", 5)
	check(
		(
			p.health.Torso == 85
			and p.remaining == 0
			and q.health.Head == q.capacity.Head
			and q.remaining == 12
		),
		"Repair limits"
	)
	corner.boards[0].chip.item_selected.emit(Loadout.CUSTOM)
	corner.boards[1].chip.item_selected.emit(4)
	check(
		stage.installed == [0, 2] and a.hp.Torso == 70 and j.score == [3, 38],
		"Unconfirmed changes leaked"
	)
	press(KEY_SPACE)
	check(
		not paused and j.round_number == 2 and j.phase == Phase.INTRO and not corner.visible,
		"Space did not end break"
	)
	check(
		(
			stage.installed == [Loadout.CUSTOM, 4]
			and stage.brains[0].program.slots[0].priority == 73
			and stage.brains[1].program.title() == "На дистанции"
		),
		"Wrong active chip"
	)
	check(
		(
			a.hp.ArmL == 0
			and not a.has_node("ArmL")
			and not a.has_node("ForeL")
			and a.bodies.size() == 11
		),
		"Lost arm respawned"
	)
	check(
		a.hp.Torso == 85 and a.hp.Head == 52 and b.hp.Head == 60 and j.score == [3, 38],
		"Damage, repair or score lost"
	)
	for tick in 60:
		await physics_frame
	j.phase = Phase.FIGHT
	j.record_hit(0, 25)
	j.remaining = DT
	for tick in 5:
		await physics_frame
		if j.phase == Phase.CORNER:
			break
	check(
		(
			corner.plans[0].remaining == 15
			and corner.plans[1].remaining == 15
			and corner.plans[0].choice == Loadout.CUSTOM
		),
		"Second break reset"
	)
	corner.adjust(0, &"Torso", -20)
	corner.adjust(0, &"Head", 4)
	corner.select_chip(5, 0)
	var popup: PopupMenu = corner.boards[0].chip.get_popup()
	popup.popup()
	for tick in 3599:
		await physics_frame
	check(paused and j.phase == Phase.CORNER and j.corner_left < 0.01, "Bad automatic timer")
	await physics_frame
	check(
		not paused and j.round_number == 3 and not popup.visible and stage.installed == [5, 4],
		"Automatic resume"
	)
	check(
		a.hp.ArmL == 0 and a.hp.Head == 56 and a.hp.Torso == 85 and stage.history.size() == 3,
		"Wrong damage or history after automatic resume"
	)
	j.phase = Phase.FIGHT
	j.record_hit(0, 14)
	j.remaining = DT
	for tick in 5:
		await physics_frame
		if j.phase == Phase.FINISHED:
			break
	check(
		(
			j.phase == Phase.FINISHED
			and j.score == [42, 38]
			and j.winner == 0
			and j.records[2].points == [14, 0]
		),
		"Final decision"
	)
	check(
		stage.scorecard.visible and stage.scorecard.lines[4][4].text == "42 / 38", "Wrong scorecard"
	)
	press(KEY_R)
	check(
		(
			stage.installed == [0, 2]
			and a.hp == a.capacity
			and a.bodies.size() == 13
			and stage.history.is_empty()
		),
		"Fresh match leaked previous data"
	)
	print(
		"Checked bell, three rounds, corner lock, repairs, chips, missing limb, automatic timeout and totals"
	)
	quit(1 if failed else 0)
