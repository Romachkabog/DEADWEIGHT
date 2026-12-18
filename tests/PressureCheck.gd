# godot --headless --fixed-fps 120 --script tests/PressureCheck.gd
extends SceneTree
var failed := false
var stage


func _initialize() -> void:
	call_deferred("go")


func go() -> void:
	stage = load("res://scenes/Sparring.tscn").instantiate()
	stage.save_path = "user://pressure_%d.json" % OS.get_process_id()
	root.add_child(stage)
	stage.set_process(false)
	for style in [1, 3]:
		var strikes := 0
		var blows := 0
		var low := 0
		var frames := 0
		var scores := [0, 0]
		for foe in [0, 2, 4]:
			for side in 2:
				stage.prepare()
				stage.loadouts[side].choice = style
				stage.loadouts[1 - side].choice = foe
				stage.start_bout(317 + foe)
				var ticks := 0
				for f in 7000:
					await physics_frame
					if stage.judge.phase == stage.Phase.FINISHED:
						break
					if stage.judge.phase != stage.Phase.FIGHT:
						continue
					var a = stage.bots[side]
					if (
						a.running
						and not a.short_entry
						and a.upright()
						and not a.yielding
						and a.hp.ArmR
						and a.hp.ArmL
					):
						frames += 1
						# Six centimetres below the shoulder pivots. Count both gloves low.
						if (
							maxf(
								a.get_node("ForeL/Glove").global_position.y,
								a.get_node("ForeR/Glove").global_position.y
							)
							< a.torso.global_position.y + .12
						):
							low += 1
					ticks += 1
					if ticks >= 1800:
						break
				strikes += stage.brains[side].strikes
				blows += stage.landed[side]
				scores[0] += stage.judge.score[side]
				scores[1] += stage.judge.score[1 - side]
		print(
			"style ",
			style,
			" low ",
			low,
			" / ",
			frames,
			" strikes ",
			strikes,
			" hit ",
			blows,
			" score ",
			scores
		)
		if frames < 100 or low > frames * .15 or blows == 0:
			push_error("Missing or unguarded approach")
			failed = true
	quit(1 if failed else 0)
