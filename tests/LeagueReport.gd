# Run the same 15 pairs twice, with the two corners exchanged.
# godot --headless --fixed-fps 30 --script tests/LeagueReport.gd -- 12
extends SceneTree

const Program = preload("res://scripts/ChipProgram.gd")
const ORDER := [2, 0, 1, 3, 4, 5]
var stage
var seconds := 12
var totals := []


func _initialize() -> void:
	call_deferred("run")


func bout(a: int, b: int, seed_value: int) -> void:
	stage.prepare()
	stage.loadouts[0].choice = a
	stage.loadouts[1].choice = b
	stage.start_bout(seed_value)
	var ticks := 0
	var hz := Engine.physics_ticks_per_second
	for frame in (seconds + 45) * hz:
		await physics_frame
		if stage.judge.phase == stage.Phase.FINISHED:
			break
		if stage.judge.phase != stage.Phase.FIGHT:
			continue
		ticks += 1
		if ticks >= seconds * hz:
			break
	for side in 2:
		var ai = stage.brains[side]
		var row: Dictionary = totals[a if side == 0 else b]
		row.bouts += 1
		row.attacks += ai.strikes
		row.hits += stage.landed[side]
		row.points += stage.judge.score[side]
		row.against += stage.judge.score[1 - side]
		row.second_rule += ai.activations[1]
	print(
		(
			"Pair %d / %d, seed %d, fight ticks %d, score %s"
			% [a, b, seed_value, ticks, stage.judge.score]
		)
	)


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		seconds = clampi(int(args[0]), 1, 30)
	stage = load("res://scenes/Sparring.tscn").instantiate()
	stage.save_path = "user://league_report_%d.json" % OS.get_process_id()
	root.add_child(stage)
	stage.set_process(false)
	for i in ORDER:
		totals.append(
			{"bouts": 0, "attacks": 0, "hits": 0, "points": 0, "against": 0, "second_rule": 0}
		)
	# Keep the draw order and seeds identical to the comparison with 9.4.
	for i in ORDER:
		for j in [1, 3, 0, 4, 5]:
			if j == i or (j < i and i != 2):
				continue
			var pair_seed: int = 80 + 6 * i + j
			await bout(i, j, pair_seed)
			await bout(j, i, pair_seed)
	print("Preset / mean strikes / mean clean hits / points for / against / second rule total")
	for i in totals.size():
		var row: Dictionary = totals[i]
		var n := float(row.bouts)
		print(
			(
				"%s / %.1f / %.1f / %.1f / %.1f / %d"
				% [
					Program.PRESETS[i],
					row.attacks / n,
					row.hits / n,
					row.points / n,
					row.against / n,
					row.second_rule
				]
			)
		)
	quit()
