extends "res://scripts/TacticsPanel.gd"

signal applied(pair: Array)
signal cancelled

var gallery: Control
var builder: Control
var gallery_tab: Button
var custom_tab: Button
var install_custom: Button
var cards: Array[Dictionary] = []
var last_bout: Array
var footer: Label
var drafts: Array
var selected := 0
var rows: Array[Dictionary] = []
var tabs: Array[Button] = []
var presets: Array[Button] = []
var load_label: Label
var speed: Label
var usage: ProgressBar
var hint: Label
var count_label: Label
var focused := 0
var pages: Array[Button] = []
var logic: OptionButton
var extra_sensor: OptionButton
var threshold: HSlider
var cooldown: HSlider
var threshold_label: Label
var cooldown_label: Label
var rule_title: Label
var rule_preview: Label
var rule_stats: Label
var enabled_count: Label
var earlier: Button
var later: Button
var tint := GOLD
var program: Program:
	get:
		return drafts[selected].custom


func open(pair: Array, results: Array = []) -> void:
	last_bout = results
	drafts = [pair[0].copy(), pair[1].copy()]
	for i in 2:
		tabs[i].text = "ЯНТАРЬ" if i == 0 else "РУБИН"
		if pair[i].kit and not pair[i].kit.title.is_empty():
			tabs[i].text = pair[i].kit.title.to_upper()
		tabs[i].clip_text = true
		tabs[i].text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	select_robot(0)
	show()


func _draw() -> void:
	frame()
	for side in [0, 1]:
		var x: int = 36 + 1028 * side
		for index in Program.PAGE_SIZE:
			var y := 218 + 56 * index
			draw_line(Vector2(x, y - 11), Vector2(x, y + 11), Color("#417574"), 2)
			draw_line(Vector2(x, y), Vector2(x + 16 - 32 * side, y), Color("#417574"), 2)
			draw_circle(Vector2(x, y), 3, MINT.darkened(.4))
	# Outline and pins of the board's processor.
	draw_rect(Rect2(57, 42, 27, 27), tint, false, 2)
	draw_rect(Rect2(64, 49, 13, 13), tint)
	for i in 4:
		for edge in [0, 1]:
			draw_rect(Rect2(52 + 32 * edge, 45 + i * 6, 5, 3), tint)
			draw_rect(Rect2(60 + i * 6, 37 + 32 * edge, 3, 5), tint)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	label("ПЛАТА ТАКТИКИ", Rect2(104, 34, 295, 41), 24)
	count_label = label("", Rect2(353, 38, 361, 34), 15, MINT)
	tabs.append(button("ЯНТАРЬ", Rect2(728, 34, 155, 42), select_robot.bind(0)))
	tabs.append(button("РУБИН", Rect2(891, 34, 155, 42), select_robot.bind(1)))
	gallery_tab = button("Готовые чипы", Rect2(54, 99, 150, 40), show_page.bind(false))
	custom_tab = button("Свой чип", Rect2(211, 99, 122, 40), show_page.bind(true))
	gallery = page()
	mount = gallery
	label("Выберите один чип для робота", Rect2(372, 99, 460, 40), 16, MUTED)
	for i in Program.PRESETS.size():
		add_card(i)
	builder = page()
	mount = builder
	install_custom = button("Установить", Rect2(341, 99, 130, 40), use_preset.bind(Loadout.CUSTOM))
	load_label = label("", Rect2(493, 94, 240, 26), 16)
	speed = label("", Rect2(692, 94, 352, 26), 15, MINT)
	speed.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	usage = ProgressBar.new()
	usage.show_percentage = false
	usage.max_value = B.CPU_CLOCK_MHZ
	usage.add_theme_stylebox_override("background", box(Color("#344a58")))
	place(usage, Rect2(493, 128, 551, 9))
	for i in Program.SIZE / Program.PAGE_SIZE:
		var first := i * Program.PAGE_SIZE
		var text := "%02d – %02d" % [first + 1, first + Program.PAGE_SIZE]
		pages.append(button(text, Rect2(53 + i * 104, 151, 96, 33), focus_slot.bind(first)))
	enabled_count = label("", Rect2(377, 150, 178, 34), 14, MINT)
	label("ПРИОРИТЕТ", Rect2(560, 150, 131, 34), 12, MUTED)
	for index in Program.SIZE:
		add_slot(index)
	add_inspector()
	mount = null
	hint = label("", Rect2(56, 536, 995, 38), 15, MUTED)
	footer = label("", Rect2(56, 603, 596, 36), 15)
	button("Отмена  [Esc]", Rect2(699, 600, 147, 44), cancelled.emit)
	paint(button("Сохранить", Rect2(856, 600, 188, 44), confirm), MINT, INK)
	hide()


func add_card(i: int) -> void:
	var x := 53 + (i % 3) * 335
	var y := 158 + floori(i / 3.0) * 191
	var card := button("", Rect2(x, y, 322, 178), use_preset.bind(i))
	presets.append(card)
	var chip := Program.new(i)
	var details := PackedStringArray()
	for slot in chip.slots:
		if slot.enabled:
			details.append(
				(
					"%d   %s → %s"
					% [
						slot.priority,
						Program.condition_name(slot.sensor, slot.threshold),
						Program.ACTIONS[slot.action]
					]
				)
			)
	card.tooltip_text = "\n".join(details)
	var id_label := label("0%d" % (i + 1), Rect2(x + 16, y + 11, 36, 35), 16, MINT)
	label(Program.PRESETS[i], Rect2(x + 52, y + 10, 256, 36), 20)
	var description := label("", Rect2(x + 16, y + 47, 287, 74), 15, MUTED)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	description.text = Program.DESCRIPTIONS[i]
	label(
		"%d МГц  ·  %d мод." % [chip.load_mhz(), chip.active_count()],
		Rect2(x + 16, y + 133, 160, 29),
		14,
		MUTED
	)
	var status := label("", Rect2(x + 166, y + 131, 138, 33), 15)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cards.append({"number": id_label, "status": status})


func show_page(custom: bool) -> void:
	gallery.visible = not custom
	builder.visible = custom
	refresh()


func dropdown(values: Array, rect: Rect2, field: String, index: int) -> OptionButton:
	var option := OptionButton.new()
	option.fit_to_longest_item = false
	option.add_theme_font_size_override("font_size", 14)
	option.get_popup().add_theme_font_size_override("font_size", 15)
	option.get_popup().add_theme_constant_override("v_separation", 4)
	option.get_popup().add_theme_stylebox_override("panel", box(INK, Color("#527485")))
	for title in values:
		option.add_item(title)
	option.item_selected.connect(edit.bind(index, field))
	place(option, rect)
	return option


func slider(rect: Rect2, low: int, high: int, index: int, field: String) -> HSlider:
	var control := HSlider.new()
	control.min_value = low
	control.max_value = high
	control.step = 1
	control.scrollable = false
	control.add_theme_stylebox_override("slider", box(Color("#435866"), Color.TRANSPARENT, 3))
	control.get_theme_stylebox("slider").set_content_margin_all(3)
	control.value_changed.connect(edit.bind(index, field))
	place(control, rect)
	return control


func add_slot(index: int) -> void:
	var y := 192 + (index % Program.PAGE_SIZE) * 56
	var panel := Panel.new()
	place(panel, Rect2(50, y, 676, 51))
	var grip := button("⋮ %02d" % (index + 1), Rect2(56, y + 6, 53, 39), focus_slot.bind(index))
	grip.mouse_default_cursor_shape = Control.CURSOR_DRAG
	grip.tooltip_text = "Выбрать или перетащить правило"
	var enabled := Button.new()
	enabled.toggle_mode = true
	enabled.add_theme_font_size_override("font_size", 17)
	enabled.toggled.connect(edit.bind(index, "enabled"))
	place(enabled, Rect2(111, y + 11, 28, 29))
	var condition := dropdown(Program.SENSORS, Rect2(142, y + 6, 190, 39), "sensor", index)
	var action := dropdown(Program.ACTIONS, Rect2(348, y + 6, 195, 39), "action", index)
	var priority := slider(Rect2(551, y + 8, 76, 35), 1, 100, index, "priority")
	var value := label("", Rect2(632, y + 5, 33, 39), 14)
	var detail := button("•••", Rect2(664, y + 6, 56, 39), focus_slot.bind(index))
	detail.add_theme_font_size_override("font_size", 13)
	var controls := [panel, grip, enabled, condition, action, priority, detail]
	for node: Control in controls:
		var drag := start_drag.bind(index) if node == grip else Callable()
		node.set_drag_forwarding(drag, can_drop, drop.bind(index))
	controls.append(value)
	rows.append(
		{
			"panel": panel,
			"grip": grip,
			"enabled": enabled,
			"sensor": condition,
			"action": action,
			"priority": priority,
			"value": value,
			"detail": detail,
			"controls": controls
		}
	)


func add_inspector() -> void:
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel", box(Color("#182d3b"), Color("#3d626d"), 9))
	place(panel, Rect2(739, 150, 309, 373))
	rule_title = label("", Rect2(754, 158, 191, 32), 16, MINT)
	earlier = button("↑", Rect2(953, 156, 37, 34), shift_rule.bind(-1))
	later = button("↓", Rect2(996, 156, 37, 34), shift_rule.bind(1))
	earlier.tooltip_text = "Поднять правило, в том числе на предыдущую страницу"
	later.tooltip_text = "Опустить правило, в том числе на следующую страницу"
	logic = dropdown(Program.LINKS, Rect2(754, 199, 278, 34), "link", -1)
	extra_sensor = dropdown(Program.SENSORS, Rect2(754, 239, 278, 34), "secondary", -1)
	threshold_label = label("", Rect2(754, 280, 278, 23), 14)
	threshold = slider(Rect2(754, 303, 278, 23), 5, 95, -1, "threshold")
	threshold.tooltip_text = "Общий порог для стамины и прочности в этом правиле"
	cooldown_label = label("", Rect2(754, 331, 278, 23), 14)
	cooldown = slider(Rect2(754, 355, 278, 23), 0, 50, -1, "cooldown")
	cooldown.tooltip_text = "Остальные правила продолжают работать. Пауза снижает нагрузку действия на ЦПУ."
	rule_preview = label("", Rect2(754, 381, 278, 81), 15)
	rule_preview.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rule_stats = label("", Rect2(754, 470, 278, 35), 14, MINT)


func shift_rule(step: int) -> void:
	move_slot(focused, focused + step)


func focus_slot(index: int) -> void:
	focused = index
	refresh()


func refresh_inspector() -> void:
	var slot: Dictionary = program.slots[focused]
	rule_title.text = "ПРАВИЛО   %02d" % (focused + 1)
	earlier.disabled = focused == 0
	later.disabled = focused == Program.SIZE - 1
	for field in ["link", "secondary"]:
		var drop_down := logic if field == "link" else extra_sensor
		drop_down.select(slot[field])
		paint(drop_down, INK, TEXT)
	for sensor in Program.PERCENT:
		extra_sensor.set_item_text(sensor, Program.condition_name(sensor, slot.threshold))
	extra_sensor.disabled = slot.link == Program.Link.SINGLE
	extra_sensor.modulate.a = .38 if extra_sensor.disabled else 1.
	threshold.editable = (
		slot.sensor in Program.PERCENT
		or (not extra_sensor.disabled and slot.secondary in Program.PERCENT)
	)
	threshold.modulate.a = 1. if threshold.editable else .3
	threshold.set_value_no_signal(slot.threshold)
	threshold_label.text = (
		"Порог   < %d%%" % slot.threshold if threshold.editable else "Порог   ·   не применяется"
	)
	cooldown.set_value_no_signal(slot.cooldown)
	cooldown_label.text = "Пауза после выбора   %.1f с" % (slot.cooldown * .1)
	rule_preview.text = Program.describe(slot)
	rule_stats.text = (
		"%d МГц   ·   %s" % [program.cost(focused), "Включено" if slot.enabled else "Выключено"]
	)
	rule_stats.add_theme_color_override("font_color", MINT if slot.enabled else MUTED)
	enabled_count.text = "Активно   %d / %d" % [program.active_count(), Program.SIZE]
	for i in pages.size():
		var current := i == focused / Program.PAGE_SIZE
		paint(pages[i], tint if current else INK, INK if current else TEXT)


func select_robot(index: int) -> void:
	selected = index
	focused = 0
	show_page(drafts[index].choice == Loadout.CUSTOM)


func use_preset(index: int) -> void:
	drafts[selected].choice = index
	refresh()


func edit(value: Variant, index: int, field: String) -> void:
	if index < 0:
		index = focused
	focused = index
	if field == "enabled" and not value and program.active_count() <= Program.MIN_ACTIVE:
		rows[index].enabled.set_pressed_no_signal(true)
		refresh()
		hint.text = "Оставьте хотя бы четыре модуля. Сначала включите другой слот."
		return
	program.slots[index][field] = value if field == "enabled" else int(value)
	refresh()


func start_drag(_pos: Vector2, index: int) -> Variant:
	var slot: Dictionary = program.slots[index]
	var preview := Button.new()
	preview.text = (
		"  %02d    %s   →   %s  "
		% [
			index + 1,
			Program.condition_name(slot.sensor, slot.threshold),
			Program.ACTIONS[slot.action]
		]
	)
	paint(preview, tint, INK)
	preview.custom_minimum_size.y = 42
	set_drag_preview(preview)
	return {"chip": index}


func can_drop(_pos: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.get("chip") is int and data.chip in range(Program.SIZE)


func drop(_pos: Vector2, data: Variant, index: int) -> void:
	move_slot(data.chip, index)


func move_slot(from: int, to: int) -> void:
	if from == to or to < 0 or to >= Program.SIZE:
		return
	var moving: Dictionary = program.slots.pop_at(from)
	program.slots.insert(to, moving)
	focus_slot(to)


func refresh_presets() -> void:
	footer.text = (
		"Выше приоритет — раньше действие. При равенстве решает порядок."
		if builder.visible
		else "Наведите курсор на карточку, чтобы увидеть правила чипа."
	)
	var viewed: Program = program if builder.visible else drafts[selected].make_chip()
	var totals := []
	totals.resize(Program.SIZE)
	totals.fill(0)
	var used := false
	for pair in last_bout:
		var ai = pair[selected]
		if ai.program.slots == viewed.slots:
			used = true
			for i in Program.SIZE:
				totals[i] += ai.activations[i]
	if used:
		footer.text = "Выбор слотов за бой  "
		var start := (focused / Program.PAGE_SIZE) * Program.PAGE_SIZE if builder.visible else 0
		for i in range(start, start + Program.PAGE_SIZE):
			footer.text += "  %02d×%d" % [i + 1, totals[i]]


func refresh() -> void:
	tint = GOLD if selected == 0 else RED
	queue_redraw()
	for i in 2:
		paint(tabs[i], tint if i == selected else Color("#233747"), INK if i == selected else MUTED)
	var choice: int = drafts[selected].choice
	count_label.text = "Установлен  ·  " + Loadout.chip_name(choice)
	count_label.add_theme_color_override("font_color", tint)
	for tab in [gallery_tab, custom_tab]:
		var current: bool = (tab == gallery_tab) == gallery.visible
		paint(tab, Color("#254947") if current else Color("#223646"), MINT if current else TEXT)
	for i in presets.size():
		var active := i == choice
		paint(presets[i], Color("#25404a") if active else Color("#1b303e"), tint)
		var border := tint if active else Color("#395361")
		presets[i].add_theme_stylebox_override(
			"normal", box(Color("#233b46") if active else Color("#1b303e"), border, 9)
		)
		cards[i].number.add_theme_color_override("font_color", tint)
		cards[i].status.text = "Установлен" if active else "Выбрать  →"
		cards[i].status.add_theme_color_override("font_color", tint if active else TEXT)
	install_custom.text = "Установлен" if choice == Loadout.CUSTOM else "Установить"
	paint(
		install_custom,
		Color("#254947") if choice == Loadout.CUSTOM else tint,
		MINT if choice == Loadout.CUSTOM else INK
	)
	refresh_presets()
	if gallery.visible:
		hint.text = "Выбор готового чипа сохранит вашу схему во вкладке «Свой чип»."
		return
	refresh_inspector()
	for i in rows.size():
		var slot: Dictionary = program.slots[i]
		var row := rows[i]
		var active: bool = i / Program.PAGE_SIZE == focused / Program.PAGE_SIZE
		for control in row.controls:
			control.visible = active
		if not active:
			continue
		row.panel.add_theme_stylebox_override(
			"panel",
			box(
				Color("#1a303e") if slot.enabled else Color("#15232d"),
				tint if focused == i else Color("#2a4552")
			)
		)
		paint(row.grip, INK, tint if slot.enabled else MUTED)
		row.enabled.set_pressed_no_signal(slot.enabled)
		row.enabled.text = "✓" if slot.enabled else "+"
		paint(
			row.enabled,
			Color("#244844") if slot.enabled else Color("#2a4050"),
			MINT if slot.enabled else MUTED
		)
		row.enabled.tooltip_text = "Отключить модуль" if slot.enabled else "Включить модуль"
		for field in ["sensor", "action"]:
			row[field].select(slot[field])
			paint(row[field], INK, TEXT if slot.enabled else MUTED)
		for sensor in Program.PERCENT:
			row.sensor.set_item_text(sensor, Program.condition_name(sensor, slot.threshold))
		row.sensor.tooltip_text = Program.describe(slot)
		row.action.tooltip_text = "Действие   ·   %d МГц" % Program.ACTION_MHZ[slot.action]
		row.priority.set_value_no_signal(slot.priority)
		var track := box(tint if slot.enabled else MUTED)
		track.set_content_margin_all(3)
		row.priority.add_theme_stylebox_override("grabber_area", track)
		row.priority.add_theme_stylebox_override("grabber_area_highlight", track)
		row.value.text = str(slot.priority)
		row.detail.text = "•••" if slot.link == Program.Link.SINGLE else Program.LINKS[slot.link]
		row.detail.tooltip_text = Program.describe(slot) + "   ·   %d МГц" % program.cost(i)
		paint(row.detail, tint if focused == i else INK, INK if focused == i else MINT)
		row.priority.modulate.a = 1.0 if slot.enabled else 0.4
	var load_value := program.load_mhz()
	var clock: int = drafts[selected].cpu()
	usage.max_value = clock
	var extra := roundi(program.delay(clock) * 1000)
	var color := RED if extra > 0 else MINT
	load_label.text = "ЦПУ    %d / %d МГц" % [load_value, clock]
	speed.text = (
		"Реакция   %d–%d мс"
		% [roundi(1000 * B.REACTION_MIN) + extra, roundi(1000 * B.REACTION_MAX) + extra]
	)
	if extra > 0:
		speed.text = "Троттлинг   +%d мс     /     " % extra + speed.text
	speed.add_theme_color_override("font_color", color)
	usage.value = load_value
	usage.add_theme_stylebox_override("fill", box(color))
	hint.text = "Выберите номер для настройки. Все три страницы действуют вместе. Потяните за номер, чтобы изменить порядок."
	var slot: Dictionary = program.slots[focused]
	if slot.sensor in [Program.Sensor.LANDED, Program.Sensor.MISSED, Program.Sensor.BLOCKED]:
		hint.text = "Робот помнит результат последнего удара 2,5 с или до начала следующей атаки."
	match slot.action:
		Program.Action.DASH:
			hint.text = "Рывок с 1,38–2,08 м. Скорость, расход и пауза зависят от ног и массы сборки."
		Program.Action.BOUNCE, Program.Action.CUT:
			hint.text = "Нужны опора, свободное место и обе ноги. Все три рывка и прыжки используют общую паузу."
		Program.Action.CHECK_HOOK:
			hint.text = "Короткий боковой с 0,80–1,02 м. После удара робот смещается вбок, если есть место. Нужны обе ноги."
		Program.Action.LARIAT:
			hint.text = "Размашистый удар предплечьем на высоте шеи с 0,82–1,09 м. Противник может уйти под руку."
		Program.Action.SUPERMAN, Program.Action.KNEE, Program.Action.FLYING_KICK:
			var gap: Vector2 = Program.REACH[slot.action]
			hint.text = (
				"Прыжок с %.2f–%.2f м. Отталкивание от настила, расход 36 стамины. В воздухе нельзя сменить курс."
				% [gap.x, gap.y]
			)
		Program.Action.LOW_KICK:
			hint.text = "Боковой удар по опоре с 0,95–1,22 м. На замахе правая нога открыта."
		Program.Action.KICK:
			hint.text = "Нужны обе ноги и дистанция 0,94–1,16 м. Запас стамины от 47, расход 32. Сильный удар в корпус сбивает с ног."
		Program.Action.RUSH, Program.Action.RAM:
			hint.text = "Для разбега нужно 1,42–2,62 м и ещё 8 стамины. Добавьте второй удар на ближней дистанции."
		Program.Action.HEADBUTT:
			hint.text = "Удар вблизи расходует 23 стамины и изнашивает шлем. При прочности головы ниже 38% он недоступен."
		Program.Action.RETREAT:
			hint.text = "Длинный прямой с шагом назад. У канатов робот выберет другое доступное действие."
		Program.Action.COUNTER:
			hint.text = "Ответ доступен при возврате соперника в стойку. Добавьте обычную атаку с меньшим приоритетом."
	if choice != Loadout.CUSTOM:
		hint.text = "Чтобы робот использовал эту схему, нажмите «Установить», затем «Сохранить»."
	if extra > 0:
		hint.text = "ЦПУ перегружен. Добавьте паузу после выбора или отключите менее важные правила."
	if (
		slot.enabled
		and slot.link == Program.Link.UNLESS
		and slot.secondary in [Program.Sensor.ALWAYS, slot.sensor]
	):
		hint.text = "Это правило не сработает. Второе условие исключает первое."
	elif (
		slot.enabled
		and slot.action == Program.Action.KICK
		and slot.sensor == Program.Sensor.INSIDE
		and slot.link != Program.Link.ANY
	):
		hint.text = "Вплотную нет места для удара ногой. Выберите условие «В зоне удара»."
	elif (
		slot.enabled
		and slot.action in Program.RUNS
		and slot.sensor in [Program.Sensor.NEAR, Program.Sensor.INSIDE]
		and slot.link != Program.Link.ANY
	):
		hint.text = "Слишком близко для разбега. Выберите условие «Враг далеко»."
	elif (
		slot.enabled
		and slot.action in Program.ATTACKS
		and slot.action not in Program.RUNS
		and slot.action not in Program.LEGS
		and slot.action not in Program.JUMPS
		and slot.sensor == Program.Sensor.FAR
		and slot.link != Program.Link.ANY
	):
		hint.text = "Слишком далеко для этого удара. Выберите разбег или условие «В зоне удара»."
	if not has_strike():
		hint.text = "Нет активных ударов. Робот сможет двигаться и защищаться, но сам не атакует."


func has_strike() -> bool:
	for slot in program.slots:
		if (
			slot.enabled
			and (
				slot.sensor != Program.Sensor.FAR
				or slot.link == Program.Link.ANY
				or slot.action in Program.RUNS
				or slot.action == Program.Action.KICK
			)
			and slot.action in Program.ATTACKS
		):
			return true
	return false


func confirm() -> void:
	applied.emit(drafts)
