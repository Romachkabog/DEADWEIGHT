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
var threshold: SpinBox
var threshold2: SpinBox
var cooldown: SpinBox
var reserve_energy: SpinBox
var priority_input: SpinBox
var compare: Array[Button] = []
var pack_picks: Array[OptionButton] = []
var personal_tabs: Array[Button] = []
var design := 0
var cloning := -1
var copy_from: OptionButton
var copy_button: Button
var selected_profile: Loadout:
	get:
		return drafts[selected]
var threshold_label: Label
var second_label: Label
var rule_title: Label
var rule_preview: Label
var rule_stats: Label
var enabled_count: Label
var earlier: Button
var later: Button
var tint := GOLD
var program: Program:
	get:
		return selected_profile.designs[design]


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
			var y := 258 + 50 * index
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
	gallery_tab = button("Комплект", Rect2(53, 98, 129, 40), show_page.bind(false))
	custom_tab = button("Свой чип", Rect2(190, 98, 123, 40), show_page.bind(true))
	module_button(Rect2(321, 98, 135, 40), open_modules)
	load_label = label("", Rect2(478, 91, 335, 31), 15)
	speed = label("", Rect2(809, 91, 235, 31), 14, MINT)
	speed.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	usage = ProgressBar.new()
	usage.show_percentage = false
	usage.add_theme_stylebox_override("background", box(Color("#344a58")))
	place(usage, Rect2(478, 125, 566, 9))
	gallery = page()
	mount = gallery
	for i in 3:
		var x := 53 + 335 * i
		label(["СТАРТ БОЯ", "ЗАПАС", "ПАМЯТЬ   /   ДОП. ЧИП"][i], Rect2(x, 145, 318, 24), 13, MUTED)
		var menu := OptionButton.new()
		menu.fit_to_longest_item = false
		menu.add_theme_font_size_override("font_size", 16)
		menu.item_selected.connect(equip.bind(i))
		place(menu, Rect2(x, 171, 322, 38))
		pack_picks.append(menu)
	for i in Program.PRESETS.size():
		add_card(i)
	builder = page()
	mount = builder
	for i in 3:
		personal_tabs.append(
			button("%d" % (i + 1), Rect2(53 + i * 42, 152, 38, 34), pick_design.bind(i))
		)
	install_custom = button("На старт", Rect2(185, 152, 121, 34), install)
	copy_from = OptionButton.new()
	copy_from.fit_to_longest_item = false
	copy_from.add_theme_font_size_override("font_size", 14)
	for title in Program.PRESETS:
		copy_from.add_item(title)
	copy_from.item_selected.connect(reset_copy)
	place(copy_from, Rect2(322, 152, 178, 34))
	copy_button = button("Взять за основу", Rect2(506, 152, 153, 34), clone_preset)
	for i in Program.SIZE / Program.PAGE_SIZE:
		var first := i * Program.PAGE_SIZE
		pages.append(
			button(
				"%02d – %02d" % [first + 1, first + Program.PAGE_SIZE],
				Rect2(53 + i * 89, 194, 83, 31),
				focus_slot.bind(first)
			)
		)
	enabled_count = label("", Rect2(334, 192, 189, 34), 14, MINT)
	label("ПРИОРИТЕТ", Rect2(533, 193, 120, 34), 12, MUTED)
	for index in Program.SIZE:
		add_slot(index)
	add_inspector()
	mount = null
	hint = label("", Rect2(56, 536, 995, 42), 15, MUTED)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer = label("", Rect2(56, 603, 596, 36), 15)
	button("Отмена  [Esc]", Rect2(699, 600, 147, 44), cancelled.emit)
	paint(button("Сохранить", Rect2(856, 600, 188, 44), confirm), MINT, INK)
	add_modules(apply_modules)
	hide()


func open_modules() -> void:
	var preview := Loadout.CUSTOM + design if builder.visible else selected_profile.choice
	module_panel.open(selected_profile, tabs[selected].text, null, 0, preview)


func apply_modules(rack: Loadout.Rack) -> void:
	selected_profile.modules = rack
	refresh()


func reset_copy(_id := 0) -> void:
	cloning = -1
	copy_button.text = "Взять за основу"


func clone_preset() -> void:
	if cloning != copy_from.selected:
		cloning = copy_from.selected
		copy_button.text = "Заменить?"
		hint.text = (
			"Повторное нажатие заменит правила чипа %d. Остальные схемы сохранятся." % (design + 1)
		)
		return
	selected_profile.designs[design] = Program.new(cloning)
	focus_slot(0)


func pick_design(index: int) -> void:
	design = index
	focus_slot(0)


func install() -> void:
	equip(Loadout.CUSTOM + design, 0)


func equip(index: int, slot: int) -> void:
	selected_profile.equip(slot, index)
	refresh()


func refresh_pack() -> void:
	var pack := selected_profile.pack()
	for i in pack_picks.size():
		var menu := pack_picks[i]
		menu.clear()
		menu.disabled = i >= pack.size()
		if menu.disabled:
			menu.add_item("Нужен модуль «Память»")
			menu.tooltip_text = "Откройте «Модули» и установите «Память» в голову."
			continue
		for id in Loadout.TOTAL:
			var load_value := selected_profile.make_chip(id).load_mhz(selected_profile.modules)
			menu.add_item("%s    ·    %d МГц" % [Loadout.chip_name(id), load_value])
		menu.select(pack[i])
		menu.tooltip_text = "Выбор уже взятого чипа поменяет чипы местами."
		paint(menu, Color("#243b48"), tint if i == 0 else MINT)
	for i in cards.size():
		var pos := pack.find(i)
		cards[i].status.text = ["На старте", "Запас", "Память"][pos] if pos >= 0 else "На старт  →"
		cards[i].status.add_theme_color_override(
			"font_color", (tint if pos == 0 else MINT) if pos >= 0 else MUTED
		)
		var board := Program.new(i)
		cards[i].cost.text = (
			"%d МГц   ·   %d правил"
			% [board.load_mhz(selected_profile.modules), board.active_count()]
		)


func add_card(i: int) -> void:
	var x := 53 + (i % 3) * 335
	var y := 220 + floori(i / 3.) * 161
	var card := button("", Rect2(x, y, 322, 152), use_preset.bind(i))
	presets.append(card)
	var chip := Program.new(i)
	var details := PackedStringArray()
	for slot in chip.slots:
		if slot.enabled:
			details.append(
				(
					"%d   %s → %s"
					% [slot.priority, Program.describe(slot), Program.ACTIONS[slot.action]]
				)
			)
	card.tooltip_text = "\n".join(details)
	var id_label := label("0%d" % (i + 1), Rect2(x + 16, y + 11, 36, 35), 16, MINT)
	label(Program.PRESETS[i], Rect2(x + 52, y + 10, 256, 36), 20)
	var description := label("", Rect2(x + 16, y + 46, 290, 63), 15, MUTED)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	description.text = Program.DESCRIPTIONS[i]
	var cost := label("", Rect2(x + 16, y + 115, 179, 29), 14, MUTED)
	var status := label("", Rect2(x + 185, y + 113, 121, 33), 15)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cards.append({"number": id_label, "status": status, "cost": cost})


func show_page(custom: bool) -> void:
	gallery.visible = not custom
	builder.visible = custom
	refresh()


func dropdown(values: Array, rect: Rect2, field: String, index: int) -> OptionButton:
	var option := OptionButton.new()
	option.fit_to_longest_item = false
	option.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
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
	var y := 233 + (index % Program.PAGE_SIZE) * 50
	var panel := Panel.new()
	place(panel, Rect2(50, y, 609, 46))
	var grip := button("⋮ %02d" % (index + 1), Rect2(54, y + 4, 49, 38), focus_slot.bind(index))
	grip.mouse_default_cursor_shape = Control.CURSOR_DRAG
	grip.tooltip_text = "Выбрать или перетащить правило"
	var enabled := Button.new()
	enabled.toggle_mode = true
	enabled.add_theme_font_size_override("font_size", 17)
	enabled.toggled.connect(edit.bind(index, "enabled"))
	place(enabled, Rect2(106, y + 8, 31, 30))
	var condition := dropdown(Program.SENSORS, Rect2(141, y + 4, 170, 38), "sensor", index)
	var action := dropdown(Program.ACTIONS, Rect2(316, y + 4, 175, 38), "action", index)
	var priority := slider(Rect2(499, y + 6, 62, 35), 1, 100, index, "priority")
	var value := label("", Rect2(565, y + 4, 32, 38), 14)
	var detail := button("•••", Rect2(597, y + 4, 57, 38), focus_slot.bind(index))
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


func number(rect: Rect2, maximum: float, field: String, step := 1., low := 0.) -> SpinBox:
	var n := SpinBox.new()
	n.min_value = low
	n.max_value = maximum
	n.step = step
	n.custom_arrow_step = step
	n.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var input := n.get_line_edit()
	input.add_theme_font_size_override("font_size", 16)
	input.add_theme_stylebox_override("normal", box(INK, Color("#42596b")))
	input.add_theme_stylebox_override("focus", box(INK, MINT))
	input.select_all_on_focus = true
	n.update_on_text_changed = false
	# SpinBox defers validation. Commit before a click can switch rules or
	# close the editor, even when mouse down and up arrive in one frame.
	input.focus_exited.connect(n.apply)
	n.value_changed.connect(number_changed.bind(field))
	place(n, rect)
	return n


func number_changed(value: float, field: String) -> void:
	if drafts.is_empty() or not visible:
		return
	edit(roundi(value * (10. if field == "cooldown" else 1.)), -1, field)


func flip(index: int) -> void:
	var key := "above" if index == 0 else "above2"
	edit(not program.slots[focused][key], focused, key)


func add_inspector() -> void:
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel", box(Color("#182d3b"), Color("#3d626d"), 9))
	place(panel, Rect2(674, 150, 373, 378))
	rule_title = label("", Rect2(689, 157, 237, 33), 16, MINT)
	earlier = button("↑", Rect2(950, 157, 37, 32), shift_rule.bind(-1))
	later = button("↓", Rect2(994, 157, 37, 32), shift_rule.bind(1))
	earlier.tooltip_text = "Переместить вверх"
	later.tooltip_text = "Переместить вниз"
	threshold_label = label("", Rect2(689, 198, 177, 34), 14)
	second_label = label("", Rect2(689, 282, 177, 34), 14)
	for i in 2:
		compare.append(button("<", Rect2(870, 198 + 84 * i, 42, 34), flip.bind(i)))
		compare[i].tooltip_text = "Меняет сравнение между «меньше» и «не меньше»"
	threshold = number(Rect2(919, 198, 112, 34), 100, "threshold", 1., 1.)
	threshold2 = number(Rect2(919, 282, 112, 34), 100, "threshold2", 1., 1.)
	logic = dropdown(["Одно", "И", "ИЛИ", "И НЕ"], Rect2(689, 240, 99, 34), "link", -1)
	extra_sensor = dropdown(Program.SENSORS, Rect2(794, 240, 237, 34), "secondary", -1)
	for i in 3:
		label(
			["Приоритет", "Пауза, с", "Стамина ≥ %"][i],
			Rect2(690 + i * 116, 324, 114, 26),
			13,
			MUTED
		)
	priority_input = number(Rect2(689, 352, 108, 36), 100, "priority", 1., 1.)
	cooldown = number(Rect2(805, 352, 108, 36), 10, "cooldown", .1)
	reserve_energy = number(Rect2(921, 352, 110, 36), 100, "energy")
	reserve_energy.tooltip_text = "Минимальная стамина для выбора этого действия. 0 снимает ограничение."
	cooldown.tooltip_text = "Через сколько секунд это правило можно выбрать снова."
	rule_preview = label("", Rect2(689, 396, 342, 84), 14)
	rule_preview.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rule_stats = label("", Rect2(689, 481, 348, 35), 14, MINT)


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
	extra_sensor.disabled = slot.link == Program.Link.SINGLE
	extra_sensor.modulate.a = .38 if extra_sensor.disabled else 1.
	for i in 2:
		var sensor: int = slot.sensor if i == 0 else slot.secondary
		var active := Program.numeric(sensor) and (i == 0 or not extra_sensor.disabled)
		var input := threshold if i == 0 else threshold2
		var caption := threshold_label if i == 0 else second_label
		input.editable = active
		input.modulate.a = 1. if active else .32
		compare[i].disabled = not active
		compare[i].text = "≥" if (slot.above if i == 0 else slot.above2) else "<"
		caption.text = (
			Program.SENSORS[sensor] + (", см" if sensor == Program.Sensor.DISTANCE else ", %")
			if active
			else ("Без порога" if i == 0 else "Второй порог")
		)
		caption.add_theme_color_override("font_color", TEXT if active else MUTED)
		input.set_block_signals(true)
		input.max_value = 500 if sensor == Program.Sensor.DISTANCE else 100
		input.value = slot.threshold if i == 0 else slot.threshold2
		input.set_block_signals(false)
	cooldown.set_value_no_signal(slot.cooldown * .1)
	priority_input.set_value_no_signal(slot.priority)
	reserve_energy.set_value_no_signal(slot.energy)
	rule_preview.text = Program.describe(slot) + "  →  " + Program.ACTIONS[slot.action]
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
	design = maxi(0, drafts[index].choice - Loadout.CUSTOM)
	show_page(drafts[index].choice >= Loadout.CUSTOM)


func use_preset(index: int) -> void:
	equip(index, 0)


func edit(value: Variant, index: int, field: String) -> void:
	if index < 0:
		index = focused
	focused = index
	if field == "enabled" and not value and program.active_count() <= Program.MIN_ACTIVE:
		rows[index].enabled.set_pressed_no_signal(true)
		refresh()
		hint.text = "Оставьте хотя бы одно активное правило."
		return
	var slot: Dictionary = program.slots[index]
	if field == "sensor" or field == "secondary":
		var key := "threshold" if field == "sensor" else "threshold2"
		if value == Program.Sensor.DISTANCE and slot[field] != value:
			slot[key] = 110
		elif slot[field] == Program.Sensor.DISTANCE and slot[field] != value:
			slot[key] = 40
	slot[field] = value if field in ["enabled", "above", "above2"] else int(value)
	refresh()


func start_drag(_pos: Vector2, index: int) -> Variant:
	var slot: Dictionary = program.slots[index]
	var preview := Button.new()
	preview.text = (
		"  %02d    %s   →   %s  "
		% [index + 1, Program.describe(slot), Program.ACTIONS[slot.action]]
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
	reset_copy()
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
	var custom_id := Loadout.CUSTOM + design
	install_custom.text = "На старте" if choice == custom_id else "На старт"
	paint(
		install_custom,
		Color("#254947") if choice == custom_id else tint,
		MINT if choice == custom_id else INK
	)
	for i in personal_tabs.size():
		paint(personal_tabs[i], tint if design == i else INK, INK if design == i else TEXT)
		personal_tabs[i].tooltip_text = Loadout.chip_name(Loadout.CUSTOM + i)
	refresh_presets()
	var view := program if builder.visible else selected_profile.make_chip()
	var rack := selected_profile.modules
	var load_value := view.load_mhz(rack)
	var clock := selected_profile.cpu()
	usage.max_value = clock
	var extra := roundi(view.delay(clock, rack) * 1000)
	var color := RED if extra else MINT
	load_label.text = (
		"Чип  %d  +  модули  %d    /    %d МГц" % [load_value - rack.cost(), rack.cost(), clock]
	)
	speed.text = (
		"Задержка   +%d мс" % extra if extra else "Свободно   %d МГц" % (clock - load_value)
	)
	speed.add_theme_color_override("font_color", color)
	usage.value = load_value
	usage.add_theme_stylebox_override("fill", box(color))
	if gallery.visible:
		refresh_pack()
		hint.text = "В бою работает один чип. Между раундами можно переключаться только внутри комплекта."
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
		row.enabled.tooltip_text = "Отключить правило" if slot.enabled else "Включить правило"
		for field in ["sensor", "action"]:
			row[field].select(slot[field])
			paint(row[field], INK, TEXT if slot.enabled else MUTED)
		for sensor in Program.SENSORS.size():
			if Program.numeric(sensor):
				row.sensor.set_item_text(
					sensor,
					(
						Program.condition_name(sensor, slot.threshold, slot.above)
						if sensor == slot.sensor
						else Program.SENSORS[sensor]
					)
				)
		row.sensor.tooltip_text = Program.describe(slot)
		row.action.tooltip_text = (
			"%s   ·   правило целиком %d МГц" % [Program.ACTIONS[slot.action], program.cost(i)]
		)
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
	hint.text = "Нажмите номер правила для настройки. Числа можно вводить с клавиатуры. Перетащите номер для смены порядка."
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
			var jump_cost := B.LEAP_COST * (1. - .12 * rack.slots.count(Loadout.Rack.COIL))
			hint.text = (
				"Прыжок с %.2f–%.2f м. Расход %.1f стамины. В воздухе нельзя сменить курс."
				% [gap.x, gap.y, jump_cost]
			)
		Program.Action.LOW_KICK:
			hint.text = "Боковой удар по опоре с 0,95–1,22 м. На замахе правая нога открыта."
		Program.Action.KICK:
			var cost := B.KICK_COST * (1. - .12 * rack.slots.count(Loadout.Rack.PIVOT))
			hint.text = (
				"Нужны обе ноги и дистанция 0,94–1,16 м. Запас стамины от %.1f, расход %.1f. Сильный удар сбивает с ног."
				% [cost + B.OVERHEAT, cost]
			)
		Program.Action.RUSH, Program.Action.RAM:
			hint.text = "Для разбега нужно 1,42–2,62 м и ещё 8 стамины. Добавьте второй удар на ближней дистанции."
		Program.Action.HEADBUTT:
			hint.text = "Удар вблизи расходует 23 стамины и изнашивает шлем. При прочности головы ниже 38% он недоступен."
		Program.Action.RETREAT:
			hint.text = "Длинный прямой с шагом назад. У канатов робот выберет другое доступное действие."
		Program.Action.COUNTER:
			hint.text = "Ответ доступен при возврате соперника в стойку. Добавьте обычную атаку с меньшим приоритетом."
	if custom_id not in selected_profile.pack():
		hint.text = "Нажмите «На старт» или добавьте схему в запас на вкладке «Комплект»."
	if extra > 0:
		hint.text = "ЦПУ перегружен. Добавьте паузу после выбора или отключите менее важные правила."
	if (
		slot.enabled
		and slot.link == Program.Link.UNLESS
		and (
			slot.secondary == Program.Sensor.ALWAYS
			or (
				slot.secondary == slot.sensor
				and (
					not Program.numeric(slot.sensor)
					or (slot.threshold2 == slot.threshold and slot.above == slot.above2)
				)
			)
		)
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
