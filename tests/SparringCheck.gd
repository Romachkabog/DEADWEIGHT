# godot --headless --fixed-fps 120 --script tests/SparringCheck.gd
extends SceneTree

const Ref = preload("res://scripts/Referee.gd")
const B = preload("res://scripts/BalanceConfig.gd")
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


func count(judge: Ref, upright: Array, ticks: int) -> void:
	for tick in ticks:
		judge.tick(DT, upright, [true, true], [not upright[0], not upright[1]])


func referee_cases() -> void:
	var judge := Ref.new()
	judge.phase = Ref.Phase.FIGHT
	count(judge, [false, true], 400)
	var stopped := judge.remaining
	count(judge, [false, true], 500)
	check(
		(
			is_equal_approx(judge.remaining, stopped - 500 * DT)
			and judge.score == [0, B.KNOCKDOWN_POINTS]
		),
		"Round clock drift or duplicate knockdown credit"
	)
	count(judge, [true, true], 1)
	check(judge.phase == Ref.Phase.FIGHT, "No restart after recovery")
	for n in range(2, 5):
		count(judge, [false, true], 40)
		check(judge.phase == Ref.Phase.COUNT, "Premature stoppage after a knockdown")
		count(judge, [true, true], 1)
		check(
			(
				judge.phase == Ref.Phase.FIGHT
				and judge.knockdowns[0] == n
				and judge.score[1] == B.KNOCKDOWN_POINTS * n
			),
			"No restart after knockdown %d" % n
		)
	count(judge, [false, true], 1200)
	check(
		judge.phase == Ref.Phase.FINISHED and judge.winner == 1 and judge.verdict == "Нокаут",
		"Ten count after the fourth recovery"
	)
	judge = Ref.new()
	judge.phase = Ref.Phase.FIGHT
	count(judge, [true, false], 1199)
	check(judge.phase == Ref.Phase.COUNT, "Early knockout")
	count(judge, [true, false], 1)
	check(judge.phase == Ref.Phase.FINISHED and judge.winner == 0, "Ten count")
	for first in [-1, 0, 1]:
		judge = Ref.new()
		judge.phase = Ref.Phase.FIGHT
		count(judge, [true, false], 18)
		count(judge, [false, false], 120)
		check(judge.double_down and judge.knockdowns == [1, 1], "Missed double knockdown")
		count(judge, [first == 0, first == 1], 1200)
		check(judge.phase == Ref.Phase.FINISHED and judge.winner == first, "Wrong double result")
	judge = Ref.new()
	judge.phase = Ref.Phase.FIGHT
	count(judge, [true, false], 19)
	count(judge, [false, false], 240)
	count(judge, [true, false], 20)
	check(
		not judge.double_down and judge.phase == Ref.Phase.COUNT and judge.counted == [false, true],
		"Late fall counted as double"
	)
	judge = Ref.new()
	judge.phase = Ref.Phase.FIGHT
	judge.round_number = B.ROUNDS
	judge.remaining = DT
	judge.score = [30, 25]
	count(judge, [true, true], 1)
	check(judge.phase == Ref.Phase.RETURNING, "Missing final walk")
	judge.after_walk()
	check(judge.winner == 0 and judge.phase == Ref.Phase.FINISHED, "Points decision")
	judge = Ref.new()
	judge.phase = Ref.Phase.FIGHT
	judge.tick(DT, [true, true], [false, true])
	check(judge.winner == 1 and judge.phase == Ref.Phase.FINISHED, "Lost both arms")


func run() -> void:
	referee_cases()
	var stage = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	# Use stock programs even on machines with custom or passive saved tactics.
	stage.save_path = "user://sparring_default_%d.json" % OS.get_process_id()
	root.add_child(stage)
	current_scene = stage
	check(stage.name == "Sparring" and stage.judge.phase == Ref.Phase.READY, "Missing match setup")
	for key in [KEY_1, KEY_2, KEY_3, KEY_TAB, KEY_M]:
		press(key)
		await process_frame
		check(
			current_scene == stage and not stage.rig.heavy and not stage.rival.heavy,
			"Legacy shortcuts still active"
		)
	stage.builds = [true, true]
	stage.prepare()
	press(KEY_SPACE)
	press(KEY_1)
	check(stage.judge.phase == Ref.Phase.INTRO and stage.rig.heavy, "Intro or loadout lock failed")
	press(KEY_R)
	check(stage.judge.phase == Ref.Phase.READY, "Reset did not cancel fight")
	# Verify tactical choices independently of which robot wins a full physics bout.
	var bot = stage.rig
	var ai = stage.Brain.new(42)
	bot.stamina = 10
	ai.decide(bot, stage.rival, DT)
	check(ai.resting and not bot.attacking, "Exhausted robot tried to fight")
	bot.stamina = 100
	ai.decide(bot, stage.rival, DT)
	check(not ai.resting, "Avoided fighting at full stamina")
	bot.apply_damage(&"ArmR", bot.hp.ArmR)
	ai.next_hand = "R"
	stage.rival.guarding = true
	ai.strike(bot, stage.rival)
	check(bot.hand == "L" and bot.low_target, "Failed to adapt to arm loss and high guard")
	var attacks := [0, 0]
	var blocks := [0, 0]
	for setup in [0, 1, 2, 3]:
		stage.builds = [setup % 2 == 1, setup >= 2]
		stage.start_bout(setup + 4)
		var start: float = stage.rig.pelvis.global_position.distance_to(
			stage.rival.pelvis.global_position
		)
		var closest := start
		var previous := Ref.Phase.INTRO
		var last_time := 0.0
		var hits := 0
		for tick in 31000:
			await physics_frame
			var judge: Ref = stage.judge
			closest = minf(
				closest,
				stage.rig.pelvis.global_position.distance_to(stage.rival.pelvis.global_position)
			)
			if judge.phase == Ref.Phase.CORNER:
				press(KEY_SPACE)
			if judge.phase == Ref.Phase.COUNT:
				if previous == Ref.Phase.COUNT:
					check(
						(
							is_equal_approx(last_time - DT, judge.remaining)
							and hits == stage.landed[0] + stage.landed[1]
						),
						"Hit or frozen clock during count"
					)
				last_time = judge.remaining
				hits = stage.landed[0] + stage.landed[1]
			previous = judge.phase
			if judge.phase == Ref.Phase.FINISHED:
				break
		check(closest < start - 0.8, "Fighters did not close distance")
		check(stage.landed[0] + stage.landed[1] > 0, "No physical hits")
		check(
			stage.judge.phase == Ref.Phase.FINISHED and not stage.judge.verdict.is_empty(),
			"Unresolved fight"
		)
		print(
			"Builds ",
			stage.builds,
			" / hits ",
			stage.landed,
			" / score ",
			stage.judge.score,
			" / ",
			stage.judge.verdict
		)
		var totals := [0, 0]
		var total_hits := [0, 0]
		for index in stage.judge.records.size():
			var round_data: Dictionary = stage.judge.records[index]
			for i in 2:
				attacks[i] += stage.history[index][i].strikes
				blocks[i] += stage.history[index][i].blocks
				totals[i] += round_data.points[i]
				total_hits[i] += round_data.hits[i]
		check(
			stage.scorecard.visible and stage.judge.score == totals and total_hits == stage.landed,
			"Round totals do not match"
		)
		press(KEY_I)
		check(not stage.scorecard.visible, "Scorecard toggle")
		press(KEY_C)
		check(stage.editor.footer.text.contains("Выбор слотов"), "Missing post-match usage")
		press(KEY_ESCAPE)
		var final_score: Array = stage.judge.score.duplicate()
		for tick in 30:
			await physics_frame
		check(final_score == stage.judge.score, "Damage after verdict")
		press(KEY_R)
		check(
			(
				stage.judge.score == [0, 0]
				and stage.rig.bodies.size() == 13
				and stage.rival.bodies.size() == 13
			),
			"Rematch did not reset"
		)
	check(attacks.min() > 0 and blocks.min() > 0, "Both sides must attack and defend")
	for item in stage.keys.get_children():
		if item == stage.camera_button:
			check(item.text.contains("[Tab]"), "Camera hotkey")
			continue
		check(
			not item.text.contains("[Tab]") and not item.text.contains("[M]"),
			"Found a test stand button"
		)
	quit(1 if failed else 0)
