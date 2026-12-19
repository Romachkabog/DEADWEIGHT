extends SceneTree

const Ref = preload("res://scripts/Referee.gd")
const Collision = preload("res://scripts/CollisionDamage.gd")
const Tape = preload("res://scripts/MatchTape.gd")
const Phase = Ref.Phase
const DT := 1. / 120.
var failed := false


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, reason: String) -> void:
	if not ok:
		failed = true
		push_error(reason)


func run() -> void:
	var ref := Ref.new()
	ref.phase = Phase.FIGHT
	for i in 1300:
		ref.tick(DT, [false, false], [true, true])
	check(
		ref.phase == Phase.RECOVERY and ref.elapsed == 0 and ref.score == [0, 0],
		"Slip triggered KO"
	)
	ref.tick(DT, [true, true], [true, true])
	check(ref.phase == Phase.FIGHT, "No restart after ordinary falls")
	ref.remaining = 10.
	for i in 1200:
		ref.tick(DT, [false, false], [true, true], [true, false])
	check(
		ref.phase == Phase.RETURNING and ref.saved_by_bell and ref.knockdowns == [1, 0],
		"Bell lost tie or slip caused double KO"
	)
	var stage = load("res://scenes/Sparring.tscn").instantiate()
	stage.save_path = "user://bell_%d.json" % OS.get_process_id()
	root.add_child(stage)
	current_scene = stage
	stage.start_bout(33)
	for i in 90:
		await physics_frame
	var bot = stage.rig
	ref = stage.judge
	ref.phase = Phase.FIGHT
	ref.remaining = .75
	bot.knock_down()
	for i in 12:
		await physics_frame
	check(
		ref.phase == Phase.RECOVERY and ref.knockdowns == [0, 0] and bot.cpu_heat == 0.,
		"Body fall heated CPU"
	)
	check(
		ref.remaining < .70 and stage.tape.counts[-1] == Tape.FALL_STATUS,
		"Missing fall on timeline"
	)
	var hit := Collision.Crash.new()
	hit.zone = &"Head"
	hit.surface = Collision.Surface.MAT
	hit.impulse = 55.
	hit.amount = 6.
	Collision.apply(bot, hit)
	for i in 8:
		await physics_frame
	var heat: float = bot.cpu_heat
	check(
		ref.phase == Phase.COUNT and heat > 0 and ref.knockdowns == [1, 0],
		"Head landing did not start count"
	)
	Collision.apply(bot, hit)
	for i in 80:
		await physics_frame
	check(ref.phase == Phase.RETURNING and ref.saved_by_bell and ref.remaining == 0., "Missed gong")
	check(
		ref.knockdowns == [1, 0] and bot.cpu_heat == heat and ref.score == [0, 10], "Repeated shock"
	)
	check(stage.tape.counts[-1] == Tape.SAVE_STATUS and ref.records.size() == 1, "Bad round cut")
	for i in 1250:
		await physics_frame
		if ref.phase == Phase.CORNER:
			break
	check(ref.phase == Phase.CORNER, "Walk to corner stalled")
	if ref.phase == Phase.CORNER:
		stage.advance_round()
		check(
			(
				bot.cpu_heat == heat
				and not bot.head_shock
				and not ref.saved_by_bell
				and ref.elapsed == 0
			),
			"Reset failed"
		)
		ref.phase = Phase.FIGHT
		ref.remaining = DT
		bot.cpu_heat = 99.
		bot.head_impact()
		await physics_frame
		check(
			(
				ref.phase == Phase.FINISHED
				and ref.winner == 1
				and ref.records.size() == 2
				and not ref.saved_by_bell
			),
			"Gong restored failed CPU"
		)
	print("Fall, delayed head impact, single heat, gong, rematch clock and CPU shutdown checked")
	quit(1 if failed else 0)
