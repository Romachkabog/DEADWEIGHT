extends "res://scripts/TacticsPanel.gd"

signal ready_for_round

const Plan = preload("res://scripts/CornerPlan.gd")
const ZONES := {
	&"Head": "Голова",
	&"Torso": "Корпус",
	&"ArmL": "Левая рука",
	&"ArmR": "Правая рука",
	&"LegL": "Левая нога",
	&"LegR": "Правая нога"
}
var plans: Array[Plan] = []
var boards: Array[Dictionary] = []
var timer: Label
var heading: Label
var next_button: Button
var profiles: Array
var editing := 0


func _draw() -> void:
	frame()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	label("УГОЛ ТРЕНЕРА", Rect2(53, 32, 280, 42), 24)
	heading = label("", Rect2(330, 33, 440, 40), 17, MUTED)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	timer = label("", Rect2(821, 29, 220, 48), 30, MINT)
	timer.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for i in 2:
		build_board(i)
	label(
		(
			"1 очко ремонта = 1 HP или −%d%% нагрева ЦПУ. Запуск привода — %d очка."
			% [int(B.CPU_REPAIR), B.RESTART_COST]
		),
		Rect2(56, 590, 650, 30),
		15
	)
	label(
		"До двух замен модулей на робота. Изменения действуют до конца матча.",
		Rect2(56, 617, 690, 28),
		14,
		MUTED
	)
	next_button = button("Дальше  [Пробел]", Rect2(805, 600, 237, 44), ready_for_round.emit)
	paint(next_button, MINT, INK)
	add_modules(apply_modules)
	hide()


func open_modules(i: int) -> void:
	editing = i
	module_panel.open(profiles[i], boards[i].title.text, plans[i])
	module_panel.clock.text = timer.text


func apply_modules(rack: Loadout.Rack) -> void:
	if plans[editing].replace_modules(rack):
		refresh_chips(editing)
		refresh(editing)


func cool(i: int, delta: int) -> void:
	plans[i].cool(delta)
	refresh(i)


func build_board(i: int) -> void:
	var x := 52 + 505 * i
	var tint := GOLD if i == 0 else RED
	var base := Panel.new()
	base.add_theme_stylebox_override("panel", box(Color("#172b38"), Color("#375363"), 9))
	place(base, Rect2(x, 102, 490, 465))
	var nameplate := label("", Rect2(x + 18, 113, 192, 34), 20, tint)
	nameplate.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var points := label("", Rect2(x + 190, 113, 280, 34), 15, TEXT)
	points.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label("ЧИП", Rect2(x + 18, 161, 65, 35), 14, MUTED)
	var chip := OptionButton.new()
	chip.focus_mode = Control.FOCUS_NONE
	chip.fit_to_longest_item = false
	chip.add_theme_font_size_override("font_size", 16)
	chip.get_popup().add_theme_constant_override("v_separation", 12)
	chip.get_popup().add_theme_stylebox_override("panel", box(INK, Color("#4e6979")))
	paint(chip, INK, tint)
	place(chip, Rect2(x + 73, 156, 252, 41))
	chip.item_selected.connect(pick_chip.bind(i))
	var modules := module_button(Rect2(x + 331, 156, 140, 41), open_modules.bind(i))
	modules.focus_mode = Control.FOCUS_NONE
	var detail := label("", Rect2(x + 18, 197, 452, 25), 14, MUTED)
	var forecast := label("", Rect2(x + 18, 220, 452, 23), 13, MUTED)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var budget := label("", Rect2(x + 18, 244, 266, 36), 15, MINT)
	var undo := button("↶", Rect2(x + 280, 246, 40, 33), cool.bind(i, -1))
	var cpu := button("ЦПУ  −3%", Rect2(x + 325, 246, 99, 33), cool.bind(i, 1))
	var five_cpu := button("×5", Rect2(x + 429, 246, 42, 33), cool.bind(i, 5))
	for btn in [cpu, undo, five_cpu]:
		btn.focus_mode = Control.FOCUS_NONE
	undo.tooltip_text = "Вернуть одно очко ремонта, потраченное на ЦПУ"
	cpu.tooltip_text = "Уменьшить нагрев на 3 процентных пункта за 1 очко ремонта"
	five_cpu.tooltip_text = "Потратить до 5 очков ремонта на ЦПУ"
	var rows := {}
	var y := 294
	for zone in ZONES:
		label(ZONES[zone], Rect2(x + 18, y, 116, 32), 15)
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.add_theme_stylebox_override("background", box(Color("#354957")))
		bar.add_theme_stylebox_override("fill", box(tint))
		place(bar, Rect2(x + 133, y + 12, 106, 9))
		var restart := button("", Rect2(x + 125, y, 116, 32), restart_drive.bind(i, zone))
		restart.focus_mode = Control.FOCUS_NONE
		restart.add_theme_font_size_override("font_size", 14)
		restart.tooltip_text = "Перезапустить привод без изменения HP. Повторное нажатие вернёт очки."
		var hp := label("", Rect2(x + 249, y, 92, 32), 14)
		var minus := button("−", Rect2(x + 342, y, 34, 32), adjust.bind(i, zone, -1))
		var plus := button("+", Rect2(x + 383, y, 35, 32), adjust.bind(i, zone, 1))
		var five := button("+5", Rect2(x + 425, y, 45, 32), adjust.bind(i, zone, 5))
		for btn in [minus, plus, five]:
			btn.focus_mode = Control.FOCUS_NONE
		rows[zone] = {
			"restart": restart, "hp": hp, "bar": bar, "minus": minus, "plus": plus, "five": five
		}
		y += 44
	boards.append(
		{
			"title": nameplate,
			"points": points,
			"chip": chip,
			"detail": detail,
			"forecast": forecast,
			"budget": budget,
			"undo": undo,
			"cpu": cpu,
			"five_cpu": five_cpu,
			"modules": modules,
			"rows": rows
		}
	)


func open(bots: Array, choices: Array, loadouts: Array, judge) -> void:
	profiles = loadouts
	plans.clear()
	heading.text = (
		"После раунда %d    /    Счёт матча  %d — %d"
		% [judge.round_number, judge.score[0], judge.score[1]]
	)
	var last: Dictionary = judge.records.back()
	for i in 2:
		plans.append(Plan.new(bots[i], choices[i], profiles[i]))
		var board := boards[i]
		board.title.text = "ЯНТАРЬ" if i == 0 else "РУБИН"
		if not bots[i].kit.title.is_empty():
			board.title.text = bots[i].kit.title.to_upper()
		board.points.text = "За раунд   +%d   ·   Попадания   %d" % [last.points[i], last.hits[i]]
		refresh_chips(i)
		refresh(i)
	update_clock(judge.corner_left)
	show()


func update_clock(seconds: float) -> void:
	timer.text = "00:%02d" % ceili(seconds)
	module_panel.clock.text = timer.text
	timer.add_theme_color_override("font_color", RED if seconds <= 5.0 else MINT)


func pick_chip(item: int, i: int) -> void:
	var chip: OptionButton = boards[i].chip
	if item >= 0 and item < chip.item_count:
		select_chip(chip.get_item_id(item), i)


func select_chip(index: int, i: int) -> void:
	plans[i].select_chip(index)
	refresh_chips(i)


func refresh_chips(i: int) -> void:
	var board := boards[i]
	var plan := plans[i]
	var pack := plan.choices()
	var chip: OptionButton = board.chip
	chip.clear()
	for id in pack:
		var option: Program = profiles[i].make_chip(id)
		chip.add_item(
			"%s   ·   %d МГц" % [Loadout.chip_name(id), option.load_mhz(plan.modules)], id
		)
		chip.set_item_tooltip(
			chip.item_count - 1,
			Program.DESCRIPTIONS[id] if id < Loadout.CUSTOM else "%d правил" % option.active_count()
		)
	chip.select(pack.find(plan.choice))
	var program: Program = profiles[i].make_chip(plan.choice)
	var total := program.load_mhz(plan.modules)
	var mhz: int = profiles[i].cpu()
	var lag := roundi(program.delay(mhz, plan.modules) * 1000)
	board.detail.text = (
		"Чип %d  +  модули %d   /   %d МГц    ·    %s"
		% [
			total - plan.modules.cost(),
			plan.modules.cost(),
			mhz,
			"+%d мс" % lag if lag else "без задержки"
		]
	)
	board.detail.add_theme_color_override("font_color", RED if lag else MUTED)


func restart_drive(i: int, zone: StringName) -> void:
	plans[i].toggle_restart(zone)
	refresh(i)


func adjust(i: int, zone: StringName, delta: int) -> void:
	plans[i].repair(zone, delta)
	refresh(i)


func refresh(i: int) -> void:
	var board := boards[i]
	var plan := plans[i]
	board.budget.text = (
		"Ремонт  %d/%d     Нагрев  %d%%" % [plan.remaining, B.REPAIR_POINTS, ceili(plan.cpu_heat)]
	)
	var wear: float = 1. - float(plan.health.Head) / plan.capacity.Head
	var next_heat := plan.modules.heat_gain(wear)
	var danger := plan.cpu_heat + next_heat >= 100.
	board.forecast.text = (
		"При нокдауне   +%.1f%%   ·   %s"
		% [
			next_heat,
			"риск нокаута ЦПУ" if danger else "нагрев до %.1f%%" % (plan.cpu_heat + next_heat)
		]
	)
	board.forecast.add_theme_color_override("font_color", RED if danger else MUTED)
	board.budget.add_theme_color_override("font_color", RED if danger else MINT)
	board.undo.disabled = plan.cooling <= 0
	board.cpu.disabled = plan.cpu_heat <= 0. or plan.remaining <= 0
	board.five_cpu.disabled = board.cpu.disabled
	board.modules.text = (
		"      Замены %d/%d" % [plan.modules.changes(plan.initial_modules), B.MODULE_SWAPS]
	)
	board.modules.tooltip_text = "Сменить модули на деталях робота"
	for zone in ZONES:
		var row: Dictionary = board.rows[zone]
		var hp: int = plan.health[zone]
		var limit: int = plan.capacity[zone]
		row.restart.visible = plan.initial_faults.has(zone)
		row.bar.visible = not row.restart.visible
		if row.restart.visible:
			var broken := plan.faults.has(zone)
			row.restart.text = "Запуск  −%d" % B.RESTART_COST if broken else "✓ Отменить"
			row.restart.disabled = broken and plan.remaining < B.RESTART_COST
			paint(
				row.restart,
				Color("#4c2532") if broken else Color("#16443d"),
				RED if broken else MINT
			)
		row.bar.max_value = limit
		row.bar.value = hp
		row.hp.text = "%d / %d" % [hp, limit] if hp > 0 else "Отрыв"
		row.hp.add_theme_color_override("font_color", MINT if hp > plan.initial[zone] else TEXT)
		row.minus.disabled = hp <= plan.initial[zone]
		row.plus.disabled = hp == 0 or hp == limit or plan.remaining == 0
		row.five.disabled = row.plus.disabled


func close() -> void:
	module_panel.hide()
	for board in boards:
		board.chip.get_popup().hide()
	hide()
