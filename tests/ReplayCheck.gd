# godot --headless --fixed-fps 120 --script tests/ReplayCheck.gd
extends SceneTree

const Tape = preload("res://scripts/MatchTape.gd")
const Phase = preload("res://scripts/Referee.gd").Phase
var failed := false


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, reason: String) -> void:
	if not ok:
		push_error(reason)
		failed = true


func key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.pressed = true
	root.push_input(ev)
	ev.pressed = false
	root.push_input(ev)


func ranking() -> void:
	var tape := Tape.new()
	tape.rounds.append(0)
	tape.recording = true
	for i in 5:
		tape.board.resize(200 * i + 12)
		tape.mark("hit", 10. + i)
		if i == 1:
			tape.mark("double", 550)
			tape.mark("single", 250)
	tape.board.resize(1000)
	tape.finish(preload("res://scripts/Referee.gd").new())
	check(tape.clips.size() == 3 and tape.clips[0].title == "double", "Double knockdown priority")
	for i in range(1, tape.clips.size()):
		check(tape.clips[i - 1].end < tape.clips[i].start, "Repeated exchange")


func run() -> void:
	ranking()
	var s = load("res://scenes/Sparring.tscn").instantiate()
	s.save_path = "user://replay%d.json" % Time.get_ticks_usec()
	root.add_child(s)
	current_scene = s
	await process_frame
	s.rounds = 2
	s.start_bout(44)
	var tape: Tape = s.tape
	var r = s.replay
	for tick in 20:
		await physics_frame
	key(KEY_P)
	var frozen := tape.board.size()
	for tick in 24:
		await physics_frame
	check(frozen == tape.board.size(), "Pause recorded")
	key(KEY_SPACE)
	s.rig.apply_damage(&"ArmL", 2000)
	for round_id in 2:
		s.judge.phase = Phase.FIGHT
		s.judge.remaining = .15
		s.judge.record_hit(0, 7)
		tape.mark("Test", 100)
		for tick in 1200:
			await physics_frame
			if s.judge.phase in [Phase.CORNER, Phase.FINISHED]:
				break
		if round_id == 0:
			check(s.judge.phase == Phase.CORNER, "Missing corner")
			frozen = tape.board.size()
			for tick in 36:
				await physics_frame
			check(tape.board.size() == frozen, "Corner recorded")
			s.advance_round()
	check(s.judge.phase == Phase.FINISHED and tape.board[-1].z == 14, "Final score not recorded")
	check(tape.positions.size() == tape.board.size() * Tape.WIDTH, "Truncated pose")
	check(tape.clips.size() == 2 and tape.clips[0].end < tape.rounds[1], "Round cut")
	for i in 330:
		await process_frame
		if r.visible:
			break
	check(r.visible and paused and r.clip == 0, "Auto highlights")
	key(KEY_ESCAPE)
	check(not paused and not r.visible and s.scorecard.visible, "Skip")
	key(KEY_L)
	check(r.visible and r.clip == 0, "Replay highlights again")
	key(KEY_ESCAPE)
	key(KEY_F)
	key(KEY_SPACE)
	check(paused and r.stopped and r.clip < 0, "Pause full replay")
	var edge := tape.rounds[1]
	# Give the last frame a known compression to check subframes and cuts.
	var pad_key: int = r.view.ring_view.rest.size()
	var pad: Node3D = r.view.ring_view.cushions[0]
	tape.ring_frames[edge - 1][pad_key] = Vector3.LEFT * .08
	r.seek(edge - 1.5)
	check(is_equal_approx(pad.position.x, -.04), "Missing pad interpolation during slow motion")
	r.seek(edge - .5)
	check(is_equal_approx(pad.position.x, -.08), "Interpolated ring across rounds")
	check(r.view.parts[3].visible, "Detached arm lost")
	check(
		r.view.parts[0].position == tape.positions[(edge - 1) * Tape.WIDTH],
		"Interpolated across rounds"
	)
	r.seek(edge)
	check(is_zero_approx(pad.position.x), "Corner pad did not reset after cut")
	check(not r.view.parts[3].visible, "Missing arm returned")
	var pose: Transform3D = s.rig.pelvis.global_transform
	key(KEY_TAB)
	key(KEY_RIGHT)
	for tick in 8:
		await physics_frame
	check(
		(
			r.view.lens.mode == 1
			and s.rig.pelvis.global_transform == pose
			and s.judge.score == [14, 0]
		),
		"Changed match"
	)
	key(KEY_ESCAPE)
	key(KEY_F)
	check(r.view.lens.mode == 1, "Lost angle selected for export")
	key(KEY_ESCAPE)
	key(KEY_R)
	check(not paused and not r.tape and s.tape.board.is_empty(), "Rematch retained replay")
	s.change_venue()
	s.start_bout(33)
	for tick in 12:
		await physics_frame
	s.judge.finish(-1, "Test")
	s.show_decision()
	key(KEY_F)
	check(not r.view.dock and not r.view.rear.is_empty(), "Venue lost")
	key(KEY_ESCAPE)
	print("Replay, cuts, priority, pause, controls, limb loss and both arenas checked")
	quit(1 if failed else 0)
