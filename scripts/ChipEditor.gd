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
		for index in Program.SIZE:
			var y := 210 + 59 * index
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
	for column in [
		["СЛОТ", 61], ["ЕСЛИ", 153], ["ТО", 433], ["ПРИОРИТЕТ", 678], ["МГц", 900], ["ПОРЯДОК", 960]
	]:
		label(column[0], Rect2(column[1], 150, 100, 26), 13, MUTED)
	for index in Program.SIZE:
		add_slot(index)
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
					% [slot.priority, Program.SENSORS[slot.sensor], Program.ACTIONS[slot.action]]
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
	option.add_theme_font_size_override("font_size", 15)
	option.get_popup().add_theme_font_size_override("font_size", 15)
	option.get_popup().add_theme_constant_override("v_separation", 10)
	option.get_popup().add_theme_stylebox_override("panel", box(INK, Color("#527485")))
	for title in values:
		option.add_item(title)
	option.item_selected.connect(edit.bind(index, field))
	place(option, rect)
	return option


func add_slot(index: int) -> void:
	var y := 183 + index * 59
	var panel := Panel.new()
	place(panel, Rect2(49, y, 1002, 53))
	var grip := button("⋮ %02d" % (index + 1), Rect2(54, y + 7, 53, 39), Callable())
	grip.mouse_default_cursor_shape = Control.CURSOR_DRAG
	grip.tooltip_text = "Перетащите модуль на другую строку"
	var enabled := CheckBox.new()
	enabled.toggled.connect(edit.bind(index, "enabled"))
	var switch_bg := box(Color("#354e5c"), Color("#638090"), 4)
	switch_bg.set_content_margin_all(4)
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		enabled.add_theme_stylebox_override(state, switch_bg)
	place(enabled, Rect2(110, y + 11, 31, 31))
	var condition := dropdown(Program.SENSORS, Rect2(152, y + 7, 239, 39), "sensor", index)
	label("→", Rect2(399, y + 7, 26, 39), 20, MINT)
	var action := dropdown(Program.ACTIONS, Rect2(431, y + 7, 215, 39), "action", index)
	var priority := HSlider.new()
	priority.min_value = 1
	priority.max_value = 100
	priority.step = 1
	priority.scrollable = false
	priority.add_theme_stylebox_override("slider", box(Color("#435866"), Color.TRANSPARENT, 3))
	priority.get_theme_stylebox("slider").set_content_margin_all(3)
	priority.value_changed.connect(edit.bind(index, "priority"))
	place(priority, Rect2(676, y + 9, 144, 36))
	var value := label("", Rect2(833, y + 7, 40, 39), 16)
	var cost := label("", Rect2(899, y + 7, 49, 39), 15, MINT)
	var up := button("↑", Rect2(956, y + 7, 40, 39), move_slot.bind(index, index - 1))
	var down := button("↓", Rect2(1002, y + 7, 40, 39), move_slot.bind(index, index + 1))
	up.disabled = index == 0
	down.disabled = index == Program.SIZE - 1
	for node: Control in [panel, grip, enabled, condition, action, priority, up, down]:
		var drag := start_drag.bind(index) if node == grip else Callable()
		node.set_drag_forwarding(drag, can_drop, drop.bind(index))
	rows.append(
		{
			"panel": panel,
			"grip": grip,
			"enabled": enabled,
			"sensor": condition,
			"action": action,
			"priority": priority,
			"value": value,
			"cost": cost
		}
	)


func select_robot(index: int) -> void:
	selected = index
	show_page(drafts[index].choice == Loadout.CUSTOM)


func use_preset(index: int) -> void:
	drafts[selected].choice = index
	refresh()


func edit(value: Variant, index: int, field: String) -> void:
	if field == "enabled" and not value and program.active_count() <= Program.MIN_ACTIVE:
		rows[index].enabled.set_pressed_no_signal(true)
		hint.text = "Оставьте хотя бы четыре модуля. Сначала включите другой слот."
		return
	program.slots[index][field] = value if field == "enabled" else int(value)
	if field == "priority":
		rows[index].value.text = str(int(value))
		refresh_presets()
	else:
		refresh()


func start_drag(_pos: Vector2, index: int) -> Variant:
	var slot: Dictionary = program.slots[index]
	var preview := Button.new()
	preview.text = (
		"  %02d    %s   →   %s  "
		% [index + 1, Program.SENSORS[slot.sensor], Program.ACTIONS[slot.action]]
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
	refresh()


func refresh_presets() -> void:
	footer.text = (
		"Выше приоритет — раньше действие. При равенстве решает порядок."
		if builder.visible
		else "Наведите курсор на карточку, чтобы увидеть правила чипа."
	)
	var viewed: Program = program if builder.visible else drafts[selected].make_chip()
	var totals := [0, 0, 0, 0, 0, 0]
	var used := false
	for pair in last_bout:
		var ai = pair[selected]
		if ai.program.slots == viewed.slots:
			used = true
			for i in Program.SIZE:
				totals[i] += ai.activations[i]
	if used:
		footer.text = "Выбор слотов за бой  "
		for i in Program.SIZE:
			footer.text += "   %02d × %d" % [i + 1, totals[i]]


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
	for i in rows.size():
		var slot: Dictionary = program.slots[i]
		var row := rows[i]
		row.panel.add_theme_stylebox_override(
			"panel", box(Color("#1a303e") if slot.enabled else Color("#15232d"), Color("#2a4552"))
		)
		paint(row.grip, INK, tint if slot.enabled else MUTED)
		row.enabled.set_pressed_no_signal(slot.enabled)
		row.enabled.tooltip_text = "Отключить модуль" if slot.enabled else "Включить модуль"
		for field in ["sensor", "action"]:
			row[field].select(slot[field])
			paint(row[field], INK, TEXT if slot.enabled else MUTED)
		row.sensor.tooltip_text = "Условие   ·   %d МГц" % Program.SENSOR_MHZ[slot.sensor]
		row.action.tooltip_text = "Действие   ·   %d МГц" % Program.ACTION_MHZ[slot.action]
		row.priority.set_value_no_signal(slot.priority)
		var track := box(tint if slot.enabled else MUTED)
		track.set_content_margin_all(3)
		row.priority.add_theme_stylebox_override("grabber_area", track)
		row.priority.add_theme_stylebox_override("grabber_area_highlight", track)
		row.value.text = str(slot.priority)
		row.cost.text = str(program.cost(i)) if slot.enabled else "—"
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
	hint.text = "Включите 4–6 модулей. Для перестановки тяните за номер слота или используйте стрелки."
	if choice != Loadout.CUSTOM:
		hint.text = "Чтобы робот использовал эту схему, нажмите «Установить», затем «Сохранить»."
	if extra > 0:
		hint.text = "ЦПУ перегружен. Упростите модуль или оставьте схему с задержкой реакции."
	if not has_strike():
		hint.text = "Нет активных ударов. Робот сможет двигаться и защищаться, но сам не атакует."


func has_strike() -> bool:
	for slot in program.slots:
		if (
			slot.enabled
			and slot.sensor != Program.Sensor.FAR
			and (
				slot.action
				in [
					Program.Action.ADAPT,
					Program.Action.HEAD,
					Program.Action.BODY,
					Program.Action.LEGS
				]
			)
		):
			return true
	return false


func confirm() -> void:
	applied.emit(drafts)
