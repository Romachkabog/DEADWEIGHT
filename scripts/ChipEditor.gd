extends Control

signal applied(pair: Array)
signal cancelled

const Program = preload("res://scripts/ChipProgram.gd")
const B = preload("res://scripts/BalanceConfig.gd")
const INK := Color("#0c151f")
const TEXT := Color("#ecf1ee")
const MUTED := Color("#a2b8c6")
const MINT := Color("#6de9cd")
const GOLD := Color("#ffb541")
const RED := Color("#ff7968")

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
		return drafts[selected]


func open(pair: Array, results: Array = []) -> void:
	last_bout = results
	drafts = [pair[0].copy(), pair[1].copy()]
	selected = 0
	refresh()
	show()


func _draw() -> void:
	draw_rect(Rect2(0, 0, 1100, 680), Color("#040a12e8"))
	draw_style_box(box(Color("#101e29"), Color("#3b5866"), 12), Rect2(22, 16, 1056, 648))
	for side in [0, 1]:
		var x: int = 36 + 1028 * side
		for y in [30, 650]:
			draw_circle(Vector2(x, y), 4, Color("#4b6571"))
			draw_line(Vector2(x - 2, y + 2), Vector2(x + 2, y - 2), INK, 2)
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
	draw_line(Vector2(50, 87), Vector2(1050, 87), Color("#344955"), 1)
	draw_line(Vector2(50, 584), Vector2(1050, 584), Color("#344955"), 1)


func box(fill: Color, rim := Color.TRANSPARENT, radius := 5) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(radius)
	style.border_color = rim
	style.set_border_width_all(1)
	style.content_margin_left = 9
	style.content_margin_right = 9
	return style


func place(node: Control, rect: Rect2) -> void:
	add_child(node)
	node.position = rect.position
	node.size = rect.size


func label(title: String, rect: Rect2, font_size := 15, color := TEXT) -> Label:
	var item := Label.new()
	item.text = title
	item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item.add_theme_color_override("font_color", color)
	item.add_theme_font_size_override("font_size", font_size)
	place(item, rect)
	return item


func paint(btn: Button, fill: Color, text_color: Color) -> void:
	btn.add_theme_stylebox_override("normal", box(fill))
	btn.add_theme_stylebox_override("hover", box(fill.lightened(.1), text_color.darkened(.4)))
	btn.add_theme_stylebox_override("pressed", box(fill.lightened(.2)))
	btn.add_theme_color_override("font_color", text_color)
	btn.add_theme_color_override("font_hover_color", text_color)
	btn.add_theme_color_override("font_pressed_color", text_color)


func button(title: String, rect: Rect2, callback: Callable) -> Button:
	var btn := Button.new()
	btn.text = title
	btn.add_theme_font_size_override("font_size", 15)
	paint(btn, Color("#253b4b"), TEXT)
	if callback.is_valid():
		btn.pressed.connect(callback)
	place(btn, rect)
	return btn


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	label("ПЛАТА ТАКТИКИ", Rect2(104, 34, 295, 41), 24)
	count_label = label("", Rect2(362, 38, 245, 34), 15, MINT)
	tabs.append(button("ЯНТАРЬ", Rect2(728, 34, 155, 42), select_robot.bind(0)))
	tabs.append(button("РУБИН", Rect2(891, 34, 155, 42), select_robot.bind(1)))
	var x := 54
	for i in Program.PRESETS.size():
		var width := 148 if i == 2 else 115
		presets.append(button(Program.PRESETS[i], Rect2(x, 102, width, 39), use_preset.bind(i)))
		x += width + 6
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
	hint = label("", Rect2(56, 536, 995, 38), 15, MUTED)
	footer = label("", Rect2(56, 603, 596, 36), 15)
	button("Отмена  [Esc]", Rect2(699, 600, 147, 44), cancelled.emit)
	paint(button("Сохранить схемы", Rect2(856, 600, 188, 44), confirm), MINT, INK)
	hide()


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
	refresh()


func use_preset(index: int) -> void:
	drafts[selected] = Program.new(index)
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
	footer.text = "Выше приоритет — раньше действие. При равенстве решает порядок."
	if not last_bout.is_empty() and program.slots == last_bout[selected].program.slots:
		footer.text = "Выбор слотов за бой  "
		for i in Program.SIZE:
			footer.text += "   %02d × %d" % [i + 1, last_bout[selected].activations[i]]
	var current := program.title()
	for i in presets.size():
		var match_preset: bool = current == Program.PRESETS[i]
		paint(
			presets[i],
			Color("#254947") if match_preset else Color("#223646"),
			MINT if match_preset else TEXT
		)


func refresh() -> void:
	tint = GOLD if selected == 0 else RED
	queue_redraw()
	for i in 2:
		paint(tabs[i], tint if i == selected else Color("#233747"), INK if i == selected else MUTED)
	refresh_presets()
	count_label.text = "Модулей   %d / %d" % [program.active_count(), Program.SIZE]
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
	var extra := roundi(program.delay() * 1000)
	var color := RED if extra > 0 else MINT
	load_label.text = "ЦПУ    %d / %d МГц" % [load_value, B.CPU_CLOCK_MHZ]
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
