extends SceneTree

const Rig = preload("res://scripts/ActiveRig.gd")
const AI = preload("res://scripts/BoxerAI.gd")
const Program = AI.Program
const Loadout = preload("res://scripts/ChipLoadout.gd")
const Action = Program.Action
const Sensor = Program.Sensor
const Link = Program.Link
const DT := 1. / 120.

var ring
var failed := false


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)


func rules() -> void:
	var bot: Rig = ring.rig
	var foe: Rig = ring.rival
	var plan := Program.new()
	check(
		Program.SENSORS.size() == Sensor.size() and Program.SENSOR_MHZ.size() == Sensor.size(),
		"Sensor catalog"
	)
	check(
		Program.ACTIONS.size() == Action.size() and Program.ACTION_MHZ.size() == Action.size(),
		"Action catalog"
	)
	var saved := plan.slots.slice(0, 6, 1, true)
	for slot in saved:
		for key in [
			"link", "secondary", "threshold", "cooldown", "above", "above2", "threshold2", "energy"
		]:
			slot.erase(key)
	var legacy := Program.decode(JSON.parse_string(JSON.stringify(saved)))
	check(legacy and legacy.slots == plan.slots and legacy.load_mhz() == 59, "Six-rule migration")
	var row := Program.rule(Sensor.NEAR, Action.HOOK, 99, true, Link.ALL, Sensor.TIRED, 65)
	plan.slots[17] = row
	bot.stamina = 65.
	check(plan.choose(bot, foe, .98, true) == 4, "Threshold boundary")
	bot.stamina = 64.
	check(plan.choose(bot, foe, .98, true) == 17, "Last page did not outrank first")
	row.link = Link.ANY
	check(plan.triggered(row, bot, foe, 1.5), "OR did not trigger")
	row.link = Link.UNLESS
	check(not plan.triggered(row, bot, foe, .98), "Exclusion ignored")
	bot.stamina = 100.
	var initial := plan.cost(17)
	row.cooldown = 30
	check(plan.cost(17) < initial, "Pausing did not reduce CPU cost")
	var brain := AI.new(11, plan)
	brain.wait_time = 0.
	brain.reaction = 0.
	brain.decide(bot, foe, DT)
	check(bot.technique == Rig.Punch.HOOK and brain.activations[17] == 1, "Rule 18 not executed")
	check(plan.choose(bot, foe, .98, true, brain.timers) == 4, "Cooldown suppressed fallback")
	for tick in 361:
		brain.decide(bot, foe, DT)
	check(brain.timers[17] == 0., "Timer did not expire")
	var copy := Loadout.decode(JSON.parse_string(JSON.stringify(Loadout.new(6, plan).data())))
	check(copy and copy.custom.slots == plan.slots, "Extended chip save roundtrip")
	var bad := plan.slots.duplicate(true)
	bad[17].cooldown = -1
	check(Program.decode(bad) == null, "Invalid cooldown allowed")
	bad[17].cooldown = 10
	bad[17].link = 4
	check(Program.decode(bad) == null, "Invalid connective allowed")
	print("Checked 18 slots, AND/OR/NOT, priority, cooldown, CPU and legacy saves")


func commands() -> void:
	for action in [
		Action.SLIP,
		Action.LEFT,
		Action.RIGHT,
		Action.COVER_HIGH,
		Action.COVER_LOW,
		Action.JAB,
		Action.CROSS,
		Action.RIBS
	]:
		ring.prepare()
		var bot: Rig = ring.rig
		var foe: Rig = ring.rival
		bot.position.x = -.49
		foe.position.x = .49
		for i in 65:
			await physics_frame
		var plan := Program.new()
		plan.slots[17] = Program.rule(Sensor.NEAR, action, 100)
		var brain := AI.new(32, plan)
		brain.wait_time = 0.
		brain.reaction = 0.
		foe.begin_attack(true, false)
		brain.decide(bot, foe, DT)
		check(brain.active_slot == 17, "Last rule was not selected")
		match action:
			Action.SLIP:
				check(bot.evading and bot.stamina < 100., "Evasion or cost missing")
			Action.LEFT, Action.RIGHT:
				var side := 1 if action == Action.RIGHT else -1
				check(bot.sidestep * side > 0., "Wrong flank")
			Action.COVER_HIGH, Action.COVER_LOW:
				check(
					bot.guarding and bot.high_guard == (action == Action.COVER_HIGH), "Wrong guard"
				)
			Action.JAB, Action.CROSS:
				var side := "R" if action == Action.JAB else "L"
				check(bot.hand == side and bot.attacking and bot.high_target, "Wrong fixed arm")
				bot.apply_damage("Arm" + side, 999)
				check(plan.choose(bot, foe, .98, true) != 17, "Selected missing hand")
			Action.RIBS:
				check(
					(
						not bot.high_target
						and not bot.low_target
						and bot.technique == Rig.Punch.UPPERCUT
					),
					"Wrong target"
				)
	print("Checked chip-directed footwork, defence, hands and body uppercut")


func board() -> void:
	ring.prepare()
	var editor = ring.editor
	editor.open(ring.loadouts)
	editor.use_preset(Loadout.CUSTOM)
	editor.show_page(true)
	editor.pages[2].pressed.emit()
	check(
		editor.focused == 12 and editor.rows[12].grip.visible and not editor.rows[0].grip.visible,
		"Page"
	)
	editor.rows[12].enabled.button_pressed = true
	editor.logic.item_selected.emit(Link.ALL)
	editor.extra_sensor.item_selected.emit(Sensor.HEAD)
	editor.threshold2.value = 52
	editor.cooldown.value = 1.9
	var slot: Dictionary = editor.program.slots[12]
	check(
		(
			slot.enabled
			and slot.link == Link.ALL
			and slot.secondary == Sensor.HEAD
			and slot.threshold2 == 52
			and slot.cooldown == 19
		),
		"Inspector"
	)
	editor.earlier.pressed.emit()
	check(editor.focused == 11 and editor.program.slots[11] == slot, "Move between pages")
	editor.cancelled.emit()
	check(not ring.loadouts[0].custom.slots[12].enabled, "Draft leaked")
	print("Checked all-page controls and crossing page boundary")


func exchange(guard: bool, high: bool) -> void:
	ring.prepare()
	var bot: Rig = ring.rig
	var foe: Rig = ring.rival
	bot.position.x = -.51
	foe.position.x = .51
	for tick in 65:
		await physics_frame
	foe.guarding = guard
	foe.high_guard = high
	ring.judge.phase = ring.Phase.FIGHT
	bot.begin_attack(high, false, "L", foe.get_node("Head" if high else "Torso"))
	for tick in 100:
		await physics_frame
		ring.resolve_impacts()
		if bot.connected:
			break
	check(bot.connected and ring.blocked == guard, "Expected physical glove contact")
	if guard:
		check(foe.hp.ArmL + foe.hp.ArmR < foe.capacity.ArmL + foe.capacity.ArmR, "Missing arm wear")
		check(
			foe.stamina < 100 and bot.outcome == Rig.Outcome.BLOCKED, "Missing block cost or memory"
		)
		check(
			(
				ring.judge.score[0] == 0
				and ring.judge.hits[0] == 0
				and ring.judge.damage[0] == 0
				and ring.landed[0] == 0
			),
			"Block counted"
		)
	else:
		check(
			(
				ring.judge.score[0] == ring.damage
				and ring.damage > 0
				and ring.landed[0] == 1
				and bot.outcome == Rig.Outcome.LANDED
			),
			"Clean hit lost"
		)
	var plan := Program.new()
	check(
		plan.matches(Sensor.BLOCKED if guard else Sensor.LANDED, bot, foe, 1.), "Incorrect memory"
	)
	print("Guard ", guard, " / wear ", ring.damage, " / points ", ring.judge.score[0])
	ring.judge.phase = ring.Phase.READY
	if guard:
		for i in 305:
			await physics_frame
		check(bot.outcome == Rig.Outcome.NONE, "Expired exchange reused")


func run() -> void:
	ring = load("res://scenes/Sparring.tscn").instantiate()
	ring.save_path = "user://tactics_%d.json" % Time.get_ticks_usec()
	root.add_child(ring)
	ring.set_physics_process(false)
	ring.set_process(false)
	ring.rig.position.x = -.49
	ring.rival.position.x = .49
	for i in 65:
		await physics_frame
	rules()
	board()
	await commands()
	for high in [true, false]:
		await exchange(true, high)
		await exchange(false, high)
	quit(1 if failed else 0)
