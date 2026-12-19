# Control pairs, not a win-rate estimate. One 30 s round per corner and class.
extends SceneTree
const Rack = preload("res://scripts/ModuleRack.gd")
const Kit = Rack.Kit


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var ring = load("res://scenes/Sparring.tscn").instantiate()
	ring.save_path = "user://series_report_%d.json" % OS.get_process_id()
	root.add_child(ring)
	ring.set_process(false)
	ring.rounds = 1
	ring.length_index = 0
	var wins := [0, 0, 0]
	for grade in 3:
		for workshop in 2:
			for i in 2:
				var profile = ring.loadouts[i]
				var kit := Kit.new()
				kit.models.fill(2 * grade + int(i != workshop))
				profile.kit = kit
				profile.choice = [4, 2, 3][grade]
				var rack := Rack.new(kit)
				rack.put(0, rack.signature())
				for socket in [1, 4, 5, 8]:
					rack.put(socket, rack.special(socket))
				profile.modules = rack
			ring.prepare()
			ring.start_bout(9140 + grade)
			var heat := [0., 0.]
			for tick in 16000:
				await physics_frame
				for i in 2:
					heat[i] = maxf(heat[i], ring.bots[i].cpu_heat)
				if ring.judge.phase == ring.Phase.FINISHED:
					break
			if ring.judge.phase != ring.Phase.FINISHED:
				push_error("Bout timed out")
				quit(1)
				return
			var winner: int = ring.judge.winner
			wins[2 if winner < 0 else int(winner != workshop)] += 1
			print(
				"Class ",
				grade,
				" workshop corner ",
				workshop,
				" points ",
				ring.judge.score,
				" hits ",
				ring.landed,
				" peak heat ",
				heat,
				" reserve used ",
				ring.bots[workshop].reserve_used,
				" winner ",
				winner
			)
	print("Workshop, league, draw  ", wins)
	quit()
