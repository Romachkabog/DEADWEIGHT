# godot --headless --fixed-fps 120 --script tests/ModulesCheck.gd
extends SceneTree

const Profile = preload("res://scripts/ChipLoadout.gd")
const Hit = preload("res://scripts/GloveHit.gd")
const Rig = Hit.Rig
const Rack = Profile.Rack
const Program = Profile.Program
const Sensor = Program.Sensor
const B = Rig.B
var failed := false
var stage


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)


func inputs() -> void:
	var profile := Profile.new()
	var rack := profile.modules
	check(profile.pack() == [0, 2], "Default pack")
	profile.equip(2, 3)
	check(profile.pack() == [0, 2] and profile.reserves[1] == 4, "Locked third chip")
	profile.equip(0, 2)
	check(profile.pack() == [2, 0], "Swapping a reserve")
	check(not rack.put(1, Rack.MEMORY) and not rack.put(0, Rack.PUSH), "Limb compatibility")
	check(rack.put(0, Rack.MEMORY) and profile.pack() == [2, 0, 4], "Expansion")
	check(
		rack.put(2, Rack.PATCH) and not rack.put(1, Rack.PATCH) and rack.put(3, Rack.PATCH),
		"Per-part duplicate limit"
	)
	var bad := Rack.decode([4, 2, 2, 3.5, "X", 1, 99, -1, 3])
	check(bad.slots == [4, 2, 0, 0, 0, 1, 0, 0, 0], "Malformed sockets")
	var old := Profile.decode({"choice": 6, "custom": Program.new().slots})
	check(
		old.pack() == [6, 2] and old.modules.cost() == 0 and old.designs.size() == 3,
		"Old save migration"
	)
	var counter := Program.new(2)
	var short_range: Dictionary = counter.slots[6]
	check(
		(
			short_range.action == Program.Action.RIBS
			and counter.triggered(short_range, stage.rig, stage.rival, .99)
			and not counter.triggered(short_range, stage.rig, stage.rival, 1.)
		),
		"Counter distance"
	)
	var p := Program.new()
	var first := p.cost(0)
	p.slots[1] = p.slots[0].duplicate()
	check(p.cost(1) < first, "Shared sensor")
	p.slots[0].enabled = false
	check(p.cost(1) == first, "Disabled sensor")
	var invalid := p.slots.duplicate(true)
	invalid[1].threshold2 = 101
	check(not Program.decode(invalid), "Invalid percentage")


func type_number(field: SpinBox, value: String) -> void:
	field.get_line_edit().text = value
	field.apply()


func edit_program() -> void:
	stage.open_editor()
	var e = stage.editor
	check(e.pack_picks[2].disabled, "Third chip visible without memory")
	e.show_page(true)
	e.personal_tabs[2].pressed.emit()
	e.copy_from.select(0)
	e.copy_button.pressed.emit()
	e.copy_button.pressed.emit()
	e.rows[3].sensor.item_selected.emit(Sensor.DISTANCE)
	e.logic.item_selected.emit(Program.Link.ALL)
	e.extra_sensor.item_selected.emit(Sensor.HEAT)
	e.compare[1].pressed.emit()
	type_number(e.threshold, "135")
	type_number(e.threshold2, "61")
	type_number(e.priority_input, "97")
	type_number(e.cooldown, "1.7")
	type_number(e.reserve_energy, "31")
	var row: Dictionary = e.program.slots[3]
	check(
		(
			row.threshold == 135
			and row.threshold2 == 61
			and row.above2
			and row.energy == 31
			and row.cooldown == 17
			and row.priority == 97
		),
		"Independent numeric fields"
	)
	var a: Rig = stage.rig
	var b: Rig = stage.rival
	a.cpu_heat = 61.
	a.stamina = 31.
	check(
		e.program.triggered(row, a, b, 1.34) and not e.program.triggered(row, a, b, 1.35),
		"Distance boundary"
	)
	a.cpu_heat = 60.9
	check(not e.program.triggered(row, a, b, 1.34), "Independent heat boundary")
	a.cpu_heat = 70.
	a.stamina = 30.
	check(not e.program.triggered(row, a, b, 1.34), "Stamina floor")
	e.open_modules()
	var m = e.module_panel
	check(m.chip_id == 8, "Preview cost follows the open custom chip")
	for pair in [
		[0, Rack.MEMORY],
		[1, Rack.PATCH],
		[2, Rack.FUSE],
		[3, Rack.PUSH],
		[4, Rack.DAMPER],
		[5, Rack.STANCE],
		[6, Rack.SPRING],
		[7, Rack.STANCE],
		[8, Rack.SPRING]
	]:
		m.select(pair[0])
		m.catalogue[m.choices().find(pair[1])].button.pressed.emit()
	m.confirm()
	e.show_page(false)
	check(not e.pack_picks[2].disabled, "Memory did not unlock")
	e.pack_picks[2].item_selected.emit(8)
	e.confirm()
	var saved := Profile.load_pair(stage.save_path)
	check(
		saved[0].pack() == [0, 2, 8] and saved[0].designs[2].slots[3] == row,
		"Pack and program round trip"
	)
	check(
		(
			saved[0].modules.cost() == 72
			and saved[1].modules.cost() == 0
			and saved[0].custom.slots[3].sensor == Sensor.HEAD
		),
		"Isolated modules and programs"
	)


func effects() -> void:
	var a: Rig = stage.rig
	var b: Rig = stage.rival
	var plain := a.modules
	a.modules = Rack.new()
	var price := a.burst_cost()
	var shock := a.shock_resistance(&"Head")
	var risk := a.failure_risk(&"ArmL")
	a.modules = plain
	check(
		(
			is_equal_approx(a.burst_cost(), price * .7)
			and is_equal_approx(a.shock_resistance(&"Head"), shock * 1.16)
		),
		"Leg pair"
	)
	a.faults[&"LegR"] = true
	check(is_equal_approx(a.burst_cost(), price * .85), "Failed leg still powered")
	a.faults.clear()
	check(is_equal_approx(a.failure_risk(&"ArmL"), risk * .5), "Drive fuse")
	a.hp.ArmL -= 2
	a.hp.ArmR -= 2
	a.cpu_heat = 50.
	for i in 600:
		a.passive_tick(1. / 120.)
	check(
		(
			a.hp.ArmL == a.capacity.ArmL - 1
			and a.hp.ArmR == a.capacity.ArmR - 2
			and is_equal_approx(a.cpu_heat, 49.1)
		),
		"Targeted repair and slow cooling"
	)
	a.faults[&"ArmL"] = true
	a.passive_tick(10.)
	check(a.hp.ArmL == a.capacity.ArmL - 1, "Repair bypassed fault")
	a.hp.ArmL = 0
	a.faults.clear()
	a.passive_tick(10.)
	check(a.hp.ArmL == 0, "Repair reattached a limb")
	b.modules.put(0, Rack.ECO)
	b.modules.put(1, Rack.PLATE)
	check(b.apply_damage(&"ArmL", 20.) == 17 and b.apply_damage(&"ArmR", 20.) == 20, "Local armour")
	b.register_down()
	check(
		(
			is_equal_approx(b.cpu_heat, 9.6)
			and b.modules.chip_cost(100) == 80
			and b.modules.cost() == 7
		),
		"Free eco mode"
	)
	b.cpu_heat = 99.
	b.register_down()
	b.passive_tick(90.)
	check(b.disabled and b.cpu_heat == 100., "CPU knockout must persist")


func push(block: bool) -> void:
	var a: Rig = stage.rig
	var b: Rig = stage.rival
	a.connected = false
	var hit := Hit.new()
	hit.zone = &"Torso"
	hit.striking_zone = &"ArmR"
	hit.source = a.get_node("ForeR")
	hit.receiver = b.torso
	hit.drive = Vector3(16, 0, 0)
	hit.impact = b.torso.global_position
	hit.blocked = block
	hit.impulse = 40. / (B.MATCH_DAMAGE_FACTOR if a.dueling else B.DAMAGE_FACTOR)
	var target := PhysicsServer3D.body_get_direct_state(hit.receiver.get_rid())
	var source := PhysicsServer3D.body_get_direct_state(hit.source.get_rid())
	var v1 := target.linear_velocity.x
	var v2 := source.linear_velocity.x
	hit.resolve(a, b)
	var force := 16. if block else 20.
	check(
		(
			is_equal_approx((target.linear_velocity.x - v1) * hit.receiver.mass, force)
			and is_equal_approx((v2 - source.linear_velocity.x) * hit.source.mass, force)
		),
		"Paired knockback and block"
	)
	if not block:
		check(
			hit.damage == 40 and hit.recoil_damage == 2,
			"Push must not inflate damage, damper must reduce wear"
		)


func corner() -> void:
	stage.start_bout(7)
	var c = stage.corner
	var a: Rig = stage.rig
	check(
		(
			stage.brains[0].throttle > 0
			and is_equal_approx(
				stage.brains[0].throttle, Program.new().delay(a.kit.clock(), a.modules)
			)
		),
		"AI and CPU meter"
	)
	stage.loadouts[0].designs[2].slots[3].threshold = 42
	stage.judge.phase = stage.Phase.CORNER
	stage.judge.corner_left = 30.
	stage.judge.records.append({"points": [13, 12], "hits": [3, 2]})
	a.cpu_heat = 13.
	stage.rival.hp.ArmL = 0
	c.open(stage.bots, stage.installed, stage.profiles, stage.judge)
	paused = true
	var plan = c.plans[0]
	var other = c.plans[1]
	var board = c.boards[0]
	check(board.chip.item_count == 3 and c.boards[1].chip.item_count == 2, "Per-robot packs")
	board.five_cpu.pressed.emit()
	check(plan.remaining == B.REPAIR_POINTS - 5 and plan.cpu_heat == 0., "Repair capped at zero")
	board.undo.pressed.emit()
	check(plan.remaining == B.REPAIR_POINTS - 4 and plan.cpu_heat == 1., "CPU refund")
	board.chip.item_selected.emit(2)
	plan.select_chip(5)
	check(plan.choice == 8, "Illegal chip replacement")
	var wrong := Rack.new()
	wrong.put(0, Rack.MEMORY)
	check(not other.replace_modules(wrong), "Mid-match memory")
	wrong.put(0, Rack.EMPTY)
	wrong.put(1, Rack.PATCH)
	check(not other.replace_modules(wrong), "Detached socket")
	board.modules.pressed.emit()
	var m = c.module_panel
	m.select(0)
	m.choose(m.choices().find(Rack.ECO))
	m.select(1)
	m.choose(m.choices().find(Rack.PLATE))
	m.select(3)
	m.choose(m.choices().find(Rack.EMPTY))
	check(m.draft.slots[3] == Rack.PUSH and m.draft.changes(m.initial) == 2, "Third replacement")
	m.confirm()
	check(
		plan.choice == 0 and board.chip.item_count == 2 and plan.modules.slots[0] == Rack.ECO,
		"Memory removal"
	)
	var changed: Rack = plan.modules.copy()
	changed.put(3, Rack.EMPTY)
	check(not plan.replace_modules(changed), "Backend replacement limit")
	changed.put(0, Rack.MEMORY)
	c.apply_modules(changed)
	check(
		board.chip.item_count == 3 and plan.modules.changes(plan.initial_modules) == 2,
		"Undo replacement"
	)
	board.chip.item_selected.emit(2)
	stage.advance_round()
	check(
		stage.installed[0] == 8 and stage.brains[0].program.slots[3].threshold == 135,
		"Frozen match library"
	)
	check(
		(
			a.cpu_heat == 1.
			and a.modules.slots[1] == Rack.PLATE
			and stage.loadouts[0].modules.slots[1] == Rack.PATCH
		),
		"Match changes leaked into garage"
	)
	check(
		stage.brains[0].throttle == stage.brains[0].program.delay(a.kit.clock(), a.modules),
		"New round throttle"
	)

	# Let a second corner time out while previewing a change. The preview
	# must neither leak into the match nor keep Space blocked next round.
	stage.judge.phase = stage.Phase.CORNER
	stage.judge.corner_left = .001
	c.open(stage.bots, stage.installed, stage.profiles, stage.judge)
	paused = true
	c.open_modules(0)
	m.select(1)
	m.choose(m.choices().find(Rack.EMPTY))
	check(m.draft.changes(m.initial) == 1, "Replacement quota not renewed")
	stage._physics_process(1. / 120.)
	check(
		not paused and not m.visible and a.modules.slots[1] == Rack.PLATE,
		"Timeout leaked a preview"
	)
	var temperature := a.cpu_heat
	stage._physics_process(1. / 120.)
	check(a.cpu_heat == temperature, "Cooling during intro")
	stage.judge.phase = stage.Phase.FIGHT
	stage._physics_process(1. / 120.)
	check(a.cpu_heat < temperature, "Missing live cooling")


func run() -> void:
	stage = load("res://scenes/Sparring.tscn").instantiate()
	stage.save_path = "user://modules_%d.json" % Time.get_ticks_usec()
	root.add_child(stage)
	await physics_frame
	inputs()
	edit_program()
	effects()
	stage.prepare()
	await physics_frame
	push(false)
	push(true)
	corner()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(stage.save_path))
	if not failed:
		print("Modules, numeric rules, save migration, physical transfer and corner swaps passed")
	quit(1 if failed else 0)
