extends SceneTree

const Ref = preload("res://scripts/Referee.gd")
const Phase = Ref.Phase
const DT := 1. / 120.
var failed := false


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)


func press(key: Key, reverse := false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.shift_pressed = reverse
	for down in [true, false]:
		event.pressed = down
		root.push_input(event)


func run() -> void:
	var ring = load("res://scenes/Sparring.tscn").instantiate()
	ring.save_path = "user://format_%d.json" % OS.get_process_id()
	root.add_child(ring)
	current_scene = ring
	await process_frame
	check(ring.rounds == 3 and ring.judge.remaining == 30., "Default format changed")
	for i in 8:
		press(KEY_N)
	check(ring.rounds == 1, "Round count wrap")
	press(KEY_N, true)
	press(KEY_T)
	press(KEY_T)
	ring.update_board()
	check(ring.rounds == 10 and ring.time_label.text == "01:00", "10 × 60 selection")
	ring.start_bout(172)
	var j: Ref = ring.judge
	press(KEY_N)
	press(KEY_T)
	check(
		j == ring.judge and j.round_limit == 10 and j.round_seconds == 60.,
		"Format changed during bout"
	)
	# Drive the actual round clock and transitions without simulating ten minutes of motion.
	var ok := [true, true]
	for i in 10:
		check(
			j.phase == Phase.INTRO and j.round_number == i + 1 and j.remaining == 60., "Round setup"
		)
		j.tick(2., ok, ok)
		j.record_hit(0, i + 1)
		j.record_hit(1, 3)
		for t in 7199:
			j.tick(DT, ok, ok)
		check(j.phase == Phase.FIGHT, "Premature gong")
		j.tick(DT, ok, ok)
		check(
			j.phase == Phase.RETURNING and j.records.size() == i + 1, "Late gong or missing round"
		)
		j.after_walk()
		if i < 9:
			check(j.phase == Phase.CORNER and j.corner_left == 30., "Missing break")
			j.next_round()
	check(j.phase == Phase.FINISHED and j.score == [55, 30] and j.winner == 0, "Ten-round decision")
	ring.scorecard.display(j.records, ring.names)
	var lines: Array = ring.scorecard.lines
	check(lines[10][4].text == "10 / 3" and lines[11][4].text == "55 / 30", "Round ten and total")
	check(ring.scorecard.get_global_rect().end.y < ring.keys.position.y, "Card overlaps controls")
	ring.change_rounds(1)
	ring.start_bout(172)
	j = ring.judge
	j.tick(2., ok, ok)
	j.tick(60., ok, ok)
	j.after_walk()
	check(j.phase == Phase.FINISHED and j.winner == -1, "One-round bout had extra break")
	ring.scorecard.display(j.records, ring.names)
	check(lines[2][0].text == "Итого" and not lines[3][0].visible, "Stale rows after a short bout")
	print("Checked 1 and 10 rounds, 72,000 clock ticks, nine breaks, totals and format lock")
	quit(1 if failed else 0)
