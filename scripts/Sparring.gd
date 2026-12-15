extends "res://scripts/ContactStand.gd"

const Program = preload("res://scripts/ChipProgram.gd")
const Editor = preload("res://scripts/ChipEditor.gd")
const Brain = preload("res://scripts/BoxerAI.gd")
const Referee = preload("res://scripts/Referee.gd")
const Phase = Referee.Phase
const NAMES := ["Янтарь", "Рубин"]
var save_path := Program.FILE
var programs: Array
var editor: Editor
var editor_button: Button
var judge := Referee.new()
var bots: Array[Rig] = []
var brains: Array[Brain] = []
var builds := [false, false]
var last_hit := ""
var last_time := 0.0
var landed := [0, 0]
var panels: Array[Dictionary] = []
var scores: Array[Label] = []
var time_label: Label
var start_button: Button
var build_buttons: Array[Button] = []
var focus := Vector3.ZERO
var zoom := 1.0
var view_angle := 0.0


func _ready() -> void:
	programs = Program.load_pair(save_path)
	bots = [rig, rival]
	for bot in bots:
		bot.dueling = true
		bot.sparring = true
	super()


func select_build(index: int) -> void:
	builds[0] = index == 1
	prepare()


func prepare() -> void:
	judge = Referee.new()
	focus = Vector3.ZERO
	zoom = 1.08
	view_angle = 0.0
	last_hit = ""
	last_time = 0.0
	landed = [0, 0]
	flash = 0
	for i in 2:
		var robot := bots[i]
		robot.position = Vector3((i - 0.5) * B.OPENING_DISTANCE, 0, 0)
		robot.reset(builds[i])


func start_bout(bout_seed: int) -> void:
	prepare()
	brains = [Brain.new(bout_seed, programs[0]), Brain.new(bout_seed + 1, programs[1])]
	judge.start()


func _physics_process(dt: float) -> void:
	flash = maxf(0, flash - dt)
	last_time = maxf(0, last_time - dt)
	if judge.phase in [Phase.READY, Phase.FINISHED]:
		return
	if judge.phase == Phase.FIGHT:
		resolve_impacts()
	judge.tick(dt, [rig.upright(), rival.upright()], [has_hands(rig), has_hands(rival)])
	for i in 2:
		if judge.phase == Phase.FIGHT:
			brains[i].decide(bots[i], bots[1 - i], dt)
		elif judge.phase == Phase.COUNT:
			brains[i].step_aside(bots[i], bots[1 - i])
		else:
			brains[i].stop(bots[i])
			if judge.phase == Phase.FINISHED:
				if not bots[i].upright() and not bots[i].disabled:
					bots[i].disabled = true
					bots[i].knock_down()
				elif bots[i].attacking:
					bots[i].recoil()


func has_hands(bot: Rig) -> bool:
	return bot.hp.ArmR + bot.hp.ArmL > 0


func resolve_impacts() -> void:
	var hits: Array[Hit] = [null, null]
	for i in 2:
		if bots[i].can_hit() and bots[1 - i].upright():
			var hit := Hit.new()
			if hit.sample(bots[i], bots[1 - i]):
				hits[i] = hit
	for i in 2:
		var hit := hits[i]
		if not hit:
			continue
		var other := bots[1 - i]
		hit.resolve(bots[i], other)
		show_hit(hit)
		judge.score[i] += hit.damage
		landed[i] += 1
		last_time = 1.2
		last_hit = (
			"%s  ·  %s  −%d" % [NAMES[i], "Блок" if hit.blocked else ZONES[hit.zone], hit.damage]
		)
		if hit.zone != &"Torso" and other.hp[hit.zone] == 0:
			last_hit = "%s  ·  Отрыв  ·  %s" % [NAMES[1 - i], ZONES[hit.zone]]
		if (
			other.upright()
			and (
				(hit.zone == &"Head" and hit.impulse >= B.HEAD_SHOCK)
				or (hit.zone == &"Torso" and hit.impulse >= B.BODY_SHOCK)
			)
		):
			other.knock_down()


func build_controls() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	for i in 2:
		var tint := GOLD if i == 0 else RED
		var board := panel_at(layer, Vector2(18 if i == 0 else 846, 18), 236)
		var heading := HBoxContainer.new()
		board.add_child(heading)
		var title := caption(heading, NAMES[i].to_upper(), 19, tint)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var drops := caption(heading, "", 13, WHITE)
		var setup := caption(board, "", 13, Color("#b4c5d5"))
		var chip_status := caption(board, "", 13, tint)
		var meters := {}
		var labels := {}
		for part in ZONES:
			var line := HBoxContainer.new()
			board.add_child(line)
			var label := caption(line, ZONES[part], 13, WHITE)
			label.custom_minimum_size.x = 86
			meters[part] = meter(line, 77, tint)
			var hp_label := caption(line, "", 13, WHITE)
			hp_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			labels[part] = hp_label
		var state := caption(board, "", 14, MINT)
		var bar := meter(board, 192, MINT)
		panels.append(
			{
				"drops": drops,
				"setup": setup,
				"chip": chip_status,
				"meters": meters,
				"labels": labels,
				"state": state,
				"bar": bar
			}
		)
	var center := VBoxContainer.new()
	center.position = Vector2(265, 13)
	center.custom_minimum_size.x = 570
	center.add_theme_constant_override("separation", 1)
	layer.add_child(center)
	caption(center, "DEADWEIGHT    /    СПАРРИНГ", 14, WHITE).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	center.add_child(row)
	scores.append(caption(row, "", 27, GOLD))
	time_label = caption(row, "", 29, WHITE)
	scores.append(caption(row, "", 27, RED))
	for item in scores:
		item.custom_minimum_size.x = 82
		item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	callout = caption(center, "", 19, WHITE)
	callout.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result = caption(center, "", 15, MINT)
	result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var keys := HBoxContainer.new()
	keys.position = Vector2(0, 610)
	keys.custom_minimum_size.x = 1100
	keys.alignment = BoxContainer.ALIGNMENT_CENTER
	keys.add_theme_constant_override("separation", 7)
	layer.add_child(keys)
	build_buttons.append(action(keys, "[1/2] Янтарь", toggle_build.bind(0)))
	build_buttons.append(action(keys, "[3] Рубин", toggle_build.bind(1)))
	editor_button = action(keys, "[C] Чипы", open_editor)
	start_button = action(keys, "[Пробел] Начать бой", start_pressed, true)
	action(keys, "[R] Сброс", prepare)
	action(keys, "[M] Вручную", manual)
	action(keys, "[Tab] Баланс", switch_stand)
	editor = Editor.new()
	layer.add_child(editor)
	editor.applied.connect(apply_programs)
	editor.cancelled.connect(close_editor)
	refresh_programs()


func refresh_programs() -> void:
	for i in 2:
		var chip: Program = programs[i]
		var extra := roundi(chip.delay() * 1000)
		var summary := "%s  ·  %d МГц" % [chip.title(), chip.load_mhz()]
		if extra > 0:
			summary += "  +%d мс" % extra
		panels[i].summary = summary
		panels[i].chip.tooltip_text = "Задержка ЦПУ   +%d мс" % extra


func open_editor() -> void:
	if setup_allowed():
		editor.open(programs, brains if judge.phase == Phase.FINISHED else [])


func close_editor() -> void:
	editor.hide()
	editor.drafts = []
	editor.last_bout = []


func apply_programs(pair: Array) -> void:
	var error := Program.save_pair(pair, save_path)
	if error != OK:
		editor.hint.text = "Не удалось записать схемы. " + error_string(error)
		return
	programs = pair
	refresh_programs()
	close_editor()


func _input(event: InputEvent) -> void:
	if editor and editor.visible:
		if (
			event is InputEventKey
			and event.pressed
			and not event.echo
			and event.physical_keycode == KEY_ESCAPE
		):
			close_editor()
			get_viewport().set_input_as_handled()
		return
	super(event)


func setup_allowed() -> bool:
	return not editor.visible and judge.phase in [Phase.READY, Phase.FINISHED]


func toggle_build(i: int) -> void:
	if setup_allowed():
		builds[i] = not builds[i]
		prepare()


func start_pressed() -> void:
	if setup_allowed():
		start_bout(randi())


func manual() -> void:
	get_tree().change_scene_to_file("res://scenes/ContactStand.tscn")


func _unhandled_key_input(event: InputEvent) -> void:
	if editor.visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.physical_keycode:
		KEY_1, KEY_2:
			if setup_allowed():
				select_build(int(event.physical_keycode == KEY_2))
		KEY_3:
			toggle_build(1)
		KEY_C:
			open_editor()
		KEY_SPACE:
			start_pressed()
		KEY_R:
			prepare()
		KEY_M:
			manual()


func update_panel(i: int) -> void:
	var bot := bots[i]
	var board := panels[i]
	board.setup.text = "Тяжёлые руки · Лёгкие ноги" if bot.heavy else "Средняя сборка"
	board.chip.text = board.summary
	if judge.phase == Phase.FIGHT:
		var ai := brains[i]
		if ai.active_slot >= 0:
			var slot: Dictionary = ai.program.slots[ai.active_slot]
			board.chip.text = "%02d  ·  %s" % [ai.active_slot + 1, Program.ACTIONS[slot.action]]
			if ai.throttle > 0:
				board.chip.text += "  +%d мс" % roundi(ai.throttle * 1000)
	board.drops.text = "Нокдауны   %d" % judge.knockdowns[i]
	for part in ZONES:
		board.meters[part].max_value = bot.capacity[part]
		board.meters[part].value = bot.hp[part]
		board.labels[part].text = str(bot.hp[part]) if bot.hp[part] else "×"
	report_energy(bot, board.state, board.bar)
	if not bot.upright():
		board.state.text = "Подъём" if bot.phase == Rig.Phase.RISING else "На настиле"
	elif bot.attacking and not bot.overheated:
		board.state.text = (
			("Удар левой" if bot.hand == "L" else "Удар правой") + "   %d%%" % bot.stamina
		)
	scores[i].text = str(judge.score[i])
	build_buttons[i].disabled = not setup_allowed()


func update_board() -> void:
	var clock_seconds := ceili(judge.remaining)
	time_label.text = "%02d:%02d" % [floori(clock_seconds / 60.0), clock_seconds % 60]
	editor_button.disabled = not setup_allowed()
	start_button.disabled = not setup_allowed()
	start_button.text = (
		"[Пробел] Реванш" if judge.phase == Phase.FINISHED else "[Пробел] Начать бой"
	)
	callout.add_theme_color_override("font_color", WHITE)
	result.text = ""
	match judge.phase:
		Phase.READY:
			callout.text = "Настройте чипы [C] или нажмите пробел"
			result.text = "Один раунд  ·  %d секунд" % B.ROUND_SECONDS
		Phase.INTRO:
			callout.text = "До гонга   %d" % ceili(judge.intro)
		Phase.FIGHT:
			callout.text = last_hit if last_time > 0 else "Бой"
			if last_time <= 0 and landed[0] + landed[1] > 0:
				result.text = "Попадания   %d  /  %d" % landed
		Phase.COUNT:
			var index := 0 if judge.clocks[0] >= judge.clocks[1] else 1
			var down_name: String = "Оба бойца" if judge.double_down else NAMES[index]
			callout.text = (
				"Нокдаун  ·  %s  ·  %d / 10" % [down_name, mini(10, floori(judge.elapsed))]
			)
			result.text = last_hit if last_time > 0 else "Время раунда остановлено"
			if judge.counted[0] and judge.counted[1] and not judge.double_down:
				callout.text = (
					"Янтарь   %d / 10      Рубин   %d / 10"
					% [floori(judge.clocks[0]), floori(judge.clocks[1])]
				)
		Phase.FINISHED:
			callout.text = "Ничья" if judge.winner == -1 else "Победитель — " + NAMES[judge.winner]
			if judge.winner >= 0:
				callout.add_theme_color_override("font_color", GOLD if judge.winner == 0 else RED)
			result.text = judge.verdict + ("  ·  10 / 10" if judge.elapsed >= B.COUNT_LIMIT else "")
			result.text += "    /    Попадания   %d  /  %d" % landed


func _process(dt: float) -> void:
	update_sparks()
	update_panel(0)
	update_panel(1)
	update_board()
	var a: Vector3 = rig.pelvis.global_position
	var b := rival.pelvis.global_position
	var follow := 1.0 - exp(-4.0 * dt)
	focus = focus.lerp((a + b) * Vector3(0.5, 0, 0.5), follow)
	zoom = lerpf(zoom, clampf(0.86 + a.distance_to(b) * 0.1, 1.0, 1.55), follow)
	var target := focus + Vector3.UP * 1.09
	# Keep both silhouettes visible as the fighters circle each other.
	var span := b - a
	if absf(span.z) > absf(span.x) * 0.45 and judge.phase == Phase.FIGHT:
		var side := signf(span.x) if absf(span.x) > 0.1 else 1.0
		var goal := clampf(atan2(-span.z * side, absf(span.x)), -0.85, 0.85)
		view_angle = move_toward(view_angle, goal, dt * 0.7)
	else:
		view_angle = move_toward(view_angle, 0, dt * 0.35)
	camera.position = target + Vector3(-0.74, 1.16, 5.07).rotated(Vector3.UP, view_angle) * zoom
	camera.look_at(target)
