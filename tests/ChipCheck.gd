# godot --headless --fixed-fps 120 --script tests/ChipCheck.gd
extends SceneTree
const Program = preload("res://scripts/ChipProgram.gd")
const Brain = preload("res://scripts/BoxerAI.gd")
const Sensor = Program.Sensor
const Action = Program.Action
const DT := 1.0 / 120.0

var failed := false
var path := "user://test_chips_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]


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


func mouse(point: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	root.push_input(event, true)


func drag(point: Vector2, delta: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	event.relative = delta
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(event, true)


func click(item: Control) -> void:
	var center := item.get_global_rect().get_center()
	mouse(center, true)
	mouse(center, false)


func check_logic(stage) -> void:
	var bot = stage.rig
	var foe = stage.rival
	foe.position = bot.position + Vector3(1.03, 0, 0)
	var chip := Program.new()
	chip.slots[0] = Program.rule(Sensor.ALWAYS, Action.HEAD, 40)
	chip.slots[1] = Program.rule(Sensor.NEAR, Action.BODY, 50)
	check(chip.choose(bot, foe, 1.1, true) == 1, "Priority ignored")
	chip.slots[0].priority = 50
	check(chip.choose(bot, foe, 1.1, true) == 0, "Tied priority should prefer upper slot")
	chip.slots[0].enabled = false
	check(chip.choose(bot, foe, 1.1, true) == 1, "Disabled rule executed")
	chip.slots[2] = Program.rule(Sensor.ALWAYS, Action.BLOCK, 40)
	check(chip.choose(bot, foe, 1.1, false) == 2, "Ineligible attack suppressed available guard")
	for target in [Action.HEAD, Action.BODY, Action.LEGS]:
		bot.reset(false)
		chip.slots[1].action = target
		var ai := Brain.new(11, chip)
		ai.wait_time = 0
		ai.decide(bot, foe, DT)
		check(
			(
				bot.attacking
				and bot.high_target == (target == Action.HEAD)
				and bot.low_target == (target == Action.LEGS)
			),
			"Target did not reach motors"
		)
		check(ai.active_slot == 1 and ai.activations[1] == 1, "Missing activation")
	bot.reset(false)
	foe.begin_attack(true, false)
	var defense := Brain.new(11, Program.new(2))
	defense.decide(bot, foe, DT)
	check(bot.guarding and defense.blocks == 1, "Attack did not trigger programmed block")
	bot.reset(false)
	foe.reset(false)
	bot.stamina = 35
	var balanced := Brain.new(11, Program.new())
	balanced.decide(bot, foe, DT)
	check(balanced.resting and bot.stride < 0, "Fatigue rule failed")
	bot.reset(false)
	var normal := Program.new()
	var overloaded := normal.copy()
	overloaded.slots[5].enabled = true
	check(normal.load_mhz() == 95 and is_zero_approx(normal.delay()), "Inactive module charged")
	check(
		overloaded.load_mhz() == 105 and is_equal_approx(overloaded.delay(), 0.020),
		"Wrong CPU penalty"
	)
	var fast := Brain.new(20, normal)
	var slow := Brain.new(20, overloaded)
	fast.decide(bot, foe, DT)
	for tick in 2:
		slow.decide(bot, foe, DT)
	check(
		fast.reaction > 0 and slow.reaction > 0 and slow.reaction < DT,
		"Overloaded board reacted early"
	)
	slow.decide(bot, foe, DT)
	check(
		is_equal_approx(slow.reaction - fast.reaction, overloaded.delay()),
		"Reaction interval missing throttle"
	)
	print("Checked priority, fallback, three targets, block, fatigue and CPU latency")


func load_stage():
	var stage = load("res://scenes/Sparring.tscn").instantiate()
	stage.save_path = path
	root.add_child(stage)
	current_scene = stage
	return stage


func run() -> void:
	var stage = load_stage()
	check_logic(stage)
	stage.prepare()
	await process_frame
	press(KEY_C)
	var ui = stage.editor
	await process_frame
	check(ui.visible, "C did not open chip editor")
	press(KEY_SPACE)
	press(KEY_TAB)
	check(
		current_scene == stage and stage.judge.phase == stage.Phase.READY,
		"Fight controls leaked through editor"
	)
	click(ui.presets[1])
	check(ui.program.title() == "Натиск", "Wrong preset")
	press(KEY_ESCAPE)
	check(
		(
			not ui.visible
			and stage.programs[0].title() == "Баланс"
			and not FileAccess.file_exists(path)
		),
		"Cancel changed program"
	)
	press(KEY_C)
	await process_frame
	var start: Vector2 = ui.rows[0].grip.get_global_rect().get_center()
	var end: Vector2 = ui.rows[2].sensor.get_global_rect().get_center()
	mouse(start, true)
	drag(start + Vector2(0, 22), Vector2(0, 22))
	await process_frame
	check(root.gui_is_dragging(), "Slot could not be dragged")
	drag(end, end - start - Vector2(0, 22))
	mouse(end, false)
	await process_frame
	check(ui.program.slots[2].sensor == Sensor.ATTACK, "Drop failed")
	click(ui.rows[0].enabled)
	click(ui.rows[1].enabled)
	check(
		ui.program.active_count() == 4 and ui.rows[1].enabled.button_pressed,
		"Minimum module count lost"
	)
	click(ui.rows[0].enabled)
	click(ui.rows[5].enabled)
	check(
		ui.program.active_count() == 6 and ui.speed.text.contains("+20"),
		"Editor throttle indicator"
	)
	click(ui.rows[2].priority)
	check(ui.program.slots[2].priority < 65, "Slider did not change priority")
	ui.rows[0].sensor.item_selected.emit(Sensor.NEAR)
	ui.rows[0].action.item_selected.emit(Action.HEAD)
	check(
		ui.program.slots[0].action == Action.HEAD and ui.program.slots[0].sensor == Sensor.NEAR,
		"Module options not applied"
	)
	click(ui.tabs[1])
	click(ui.presets[1])
	check(
		ui.drafts[0].title() == "Своя схема" and ui.drafts[1].title() == "Натиск",
		"Mixed fighter configurations"
	)
	ui.confirm()
	check(not ui.visible and FileAccess.file_exists(path), "Editor save failed")
	press(KEY_C)
	ui.rows[0].priority.value = 72
	ui.confirm()
	check(stage.programs[0].slots[0].priority == 72, "Could not overwrite saved board")
	var expected: Array = stage.programs[0].slots.duplicate(true)
	stage.queue_free()
	await process_frame
	stage = load_stage()
	check(
		stage.programs[0].slots == expected and stage.programs[1].title() == "Натиск",
		"Lost saved programs"
	)
	press(KEY_SPACE)
	press(KEY_C)
	check(
		not stage.editor.visible and stage.brains[0].program.slots == expected,
		"Mid-match edit or missing program"
	)
	stage.programs[0].slots[0].enabled = false
	check(stage.brains[0].program.slots[0].enabled, "Live board is not isolated")
	var corrupt := FileAccess.open(path, FileAccess.WRITE)
	corrupt.store_string(JSON.stringify([[1], stage.programs[1].slots]))
	corrupt.close()
	var repaired := Program.load_pair(path)
	check(
		repaired[0].title() == "Баланс" and repaired[1].title() == "Натиск", "Invalid save fallback"
	)
	var bad: Array = expected.duplicate(true)
	bad[1].action = 9999
	check(Program.decode(bad) == null, "Unknown action accepted")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Checked drag, toggle, slider, presets, cancellation, save, reload and fight lock")
	quit(1 if failed else 0)
