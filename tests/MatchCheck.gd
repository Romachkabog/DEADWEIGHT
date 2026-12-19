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
		judge.phase == Phase.RETURNING and judge.records[0].downs == [1, 0],
		"Missing last-tick knockdown"
	)
	judge.after_walk()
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
		judge.after_walk()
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
	for length in [45, 60, 10, 15, 30]:
		press(KEY_T)
		check(stage.judge.remaining == length, "Round duration selection")
	stage.loadouts[0].custom.slots[0].priority = 73
	stage.loadouts[0].equip(1, Loadout.CUSTOM)
	stage.loadouts[1].equip(1, 4)
	stage.start_bout(17)
	var j: Ref = stage.judge
	var corner = stage.corner
	var a = stage.rig
	var b = stage.rival
	j.phase = Phase.FIGHT
	a.apply_damage(&"ArmL", a.capacity.ArmL)
	a.apply_damage(&"Torso", 30)
	a.apply_damage(&"Head", 8)
	b.apply_damage(&"Head", 3)
	j.record_hit(0, 3)
	j.record_hit(1, 38)
	a.begin_attack(true, false, "R")
	j.remaining = DT
	for tick in 3:
		await physics_frame
		if j.phase == Phase.RETURNING:
			break
	check(
		j.phase == Phase.RETURNING and a.attacking and not paused and not corner.visible,
		"Bell interrupted punch"
	)
	var before: Dictionary = a.hp.duplicate()
	var strikes: int = stage.brains[0].strikes
	var pelvis = a.pelvis
	var last: Vector3 = pelvis.global_position
	for key in [KEY_SPACE, KEY_TAB, KEY_M, KEY_C, KEY_R]:
		press(key)
	j.record_hit(1, 100)
	check(
		j.score == [3, 38] and stage.judge == j and current_scene == stage and j.corner_left == 0,
		"Late score, setup or early break"
	)
	var max_step := 0.0
	for tick in ceili((B.RETURN_LIMIT + 0.1) / DT):
		await physics_frame
		max_step = maxf(max_step, last.distance_to(a.pelvis.global_position))
		last = a.pelvis.global_position
		if j.phase == Phase.CORNER:
			break
	check(
		(
			not a.attacking
			and stage.brains[0].strikes == strikes
			and before == a.hp
			and j.records.size() == 1
		),
		"Late attack/damage or duplicate result"
	)
	check(
		a.pelvis == pelvis and max_step < 0.08 and stage.walk.parked == [true, true],
		"Fighter teleported or did not arrive"
	)
	for i in 2:
		var end: Vector3 = stage.bots[i].pelvis.global_position.slide(Vector3.UP)
		check(end.distance_to(stage.Walk.destination(i)) < 0.50, "Wrong corner")
	check(
		paused and corner.visible and not stage.keys.visible and j.corner_left == 30,
		"Corner did not pause arena"
	)
	await process_frame
	for key in [KEY_1, KEY_2, KEY_3, KEY_N, KEY_T, KEY_M, KEY_R, KEY_TAB, KEY_C]:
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
			and j.round_seconds == B.ROUND_SECONDS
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
		p.health.ArmL == 0 and p.health.Torso == B.TORSO_HP - 30 and p.remaining == 15,
		"Detached repair or extra refund"
	)
	click(corner.boards[0].rows.Torso.five)
	click(corner.boards[0].rows.Torso.minus)
	check(
		p.health.Torso == B.TORSO_HP - 26 and p.remaining == 11, "Repair buttons or refund failed"
	)
	corner.adjust(0, &"Torso", 100)
	corner.adjust(1, &"Head", 5)
	check(
		(
			p.health.Torso == B.TORSO_HP - 15
			and p.remaining == 0
			and q.health.Head == q.capacity.Head
			and q.remaining == 12
		),
		"Repair limits"
	)
	check(
		corner.boards[0].chip.item_count == 2 and corner.boards[1].chip.item_count == 2,
		"Unpacked chips shown"
	)
	corner.boards[0].chip.item_selected.emit(1)
	corner.boards[1].chip.item_selected.emit(1)
	check(
		stage.installed == [0, 2] and a.hp.Torso == B.TORSO_HP - 30 and j.score == [3, 38],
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
		(
			a.hp.Torso == B.TORSO_HP - 15
			and a.hp.Head == B.HEAD_HP - 8
			and b.hp.Head == B.HEAD_HP
			and j.score == [3, 38]
		),
		"Damage, repair or score lost"
	)
	for tick in 60:
		await physics_frame
	j.phase = Phase.FIGHT
	j.record_hit(0, 25)
	j.remaining = DT
	for tick in ceili((B.RETURN_LIMIT + 0.1) / DT):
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
	check(corner.plans[0].choice == Loadout.CUSTOM, "Unpacked chip accepted in second corner")
	corner.select_chip(0, 0)
	var popup: PopupMenu = corner.boards[0].chip.get_popup()
	popup.popup()
	for tick in 3599:
		await physics_frame
	check(paused and j.phase == Phase.CORNER and j.corner_left < 0.01, "Bad automatic timer")
	await physics_frame
	check(
		not paused and j.round_number == 3 and not popup.visible and stage.installed == [0, 4],
		"Automatic resume"
	)
	check(
		(
			a.hp.ArmL == 0
			and a.hp.Head == B.HEAD_HP - 4
			and a.hp.Torso == B.TORSO_HP - 15
			and stage.history.size() == 3
		),
		"Wrong damage or history after automatic resume"
	)
	j.phase = Phase.FIGHT
	j.record_hit(0, 14)
	j.remaining = DT
	for tick in ceili((B.RETURN_LIMIT + 0.1) / DT):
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
