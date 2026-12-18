# Full 30-second rounds. Swap corners while holding both programs and the seed fixed.
extends SceneTree


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var stage = load("res://scenes/Sparring.tscn").instantiate()
	stage.save_path = "user://weights_%d.json" % OS.get_process_id()
	root.add_child(stage)
	stage.set_process(false)
	stage.rounds = 1
	stage.length_index = 0
	var wins := [0, 0, 0]
	var points := [0, 0]
	var hits := [0, 0]
	var drops := [0, 0]
	var seen := {}
	var bursts := [0, 0]
	for program in 6:
		for light in 2:
			for i in 2:
				var kit = stage.Rig.Kit.new()
				kit.models.fill(0 if i == light else 4)
				stage.loadouts[i].kit = kit
				stage.loadouts[i].choice = program
			stage.prepare()
			stage.start_bout(991 + program)
			var active := [-1, -1]
			for tick in 15000:
				await physics_frame
				if stage.judge.phase == stage.Phase.FINISHED:
					break
				for i in 2:
					var a = stage.bots[i]
					var kind: int = a.technique if a.attacking else -1
					if kind != active[i] and kind >= 0:
						seen[kind] = seen.get(kind, 0) + 1
					active[i] = kind
			if stage.judge.phase != stage.Phase.FINISHED:
				push_error("Unfinished weight bout")
				quit(1)
				return
			var winner: int = stage.judge.winner
			wins[2 if winner < 0 else int(winner != light)] += 1
			for i in 2:
				var side := int(i != light)
				points[side] += stage.judge.score[i]
				hits[side] += stage.landed[i]
				bursts[side] += stage.brains[i].bursts
				drops[side] += stage.judge.knockdowns[i]
			print(
				(
					"preset %d light %d score %s hits %s downs %s winner %d %s"
					% [
						program,
						light,
						stage.judge.score,
						stage.landed,
						stage.judge.knockdowns,
						winner,
						stage.judge.verdict
					]
				)
			)
	print(
		"Light / heavy, draws last. Wins ",
		wins,
		" points ",
		points,
		" hits ",
		hits,
		" knockdowns suffered ",
		drops,
		" bursts ",
		bursts,
		" attacks ",
		seen
	)
	quit()
