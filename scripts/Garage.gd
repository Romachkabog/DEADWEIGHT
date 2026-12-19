extends "res://scripts/TacticsPanel.gd"

signal applied(pair: Array, edit_chip: bool)
signal cancelled

const Kit = preload("res://scripts/RobotKit.gd")
const Preview = preload("res://scripts/KitPreview.gd")
const BASE := Color("#192e3d")
const EDGE := Color("#35505f")
const DEFAULTS := ["Янтарь", "Рубин"]
var pair: Array
var selected := 0
var part := 0
var path: String
var archive: Array = []
var confirm_action := ""
var tabs: Array[Button] = []
var slots: Array[Dictionary] = []
var options: Array[Dictionary] = []
var metrics: Array[Label] = []
var rates: Array[Label] = []
const SERIES_TINT := [Color("#f1b862"), Color("#74d0ff")]
var preview := Preview.new()
var callsign := LineEdit.new()
var library := OptionButton.new()
var part_title: Label
var status: Label
var chip: Button
var hint: Label
var load_button: Button
var remove_button: Button
var kit: Kit:
	get:
		return pair[selected].kit


func _draw() -> void:
	draw_rect(Rect2(0, 0, 1100, 680), Color("#09111b"))
	draw_style_box(box(Color("#101e29"), EDGE, 12), Rect2(18, 16, 1064, 648))
	for y in [84, 564]:
		draw_line(Vector2(38, y), Vector2(1062, y), EDGE, 1)
	for i in 3:
		draw_line(Vector2(43 + i * 10, 66), Vector2(55 + i * 10, 36), GOLD, 6)
	draw_style_box(box(INK, EDGE, 8), Rect2(306, 99, 445, 355))
	draw_style_box(box(BASE, EDGE, 8), Rect2(765, 369, 296, 178))


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label("ГАРАЖ", Rect2(89, 28, 155, 44), 25)
	label("ИМЯ", Rect2(306, 34, 58, 34), 13, MUTED)
	callsign.max_length = 16
	callsign.add_theme_stylebox_override("normal", box(INK, EDGE))
	callsign.text_changed.connect(rename_robot)
	place(callsign, Rect2(360, 30, 273, 40))
	label("УГОЛ", Rect2(701, 32, 63, 38), 13, MUTED)
	for i in 2:
		tabs.append(
			button(DEFAULTS[i].to_upper(), Rect2(765 + 152 * i, 30, 144, 40), show_profile.bind(i))
		)
	label("УЗЛЫ", Rect2(41, 95, 98, 28), 13, MUTED)
	label("МОДЕЛЬ", Rect2(170, 95, 120, 28), 13, MUTED)
	for i in Kit.LABELS.size():
		var y := 128 + i * 42
		var cell := button("", Rect2(39, y, 254, 38), pick_slot.bind(i))
		var title := label(Kit.LABELS[i], Rect2(49, y, 114, 38), 14)
		var value := label("", Rect2(170, y, 100, 38), 14, MUTED)
		var tag := label("", Rect2(268, y, 21, 38), 13)
		slots.append({"button": cell, "title": title, "value": value, "tag": tag})
	place(preview, Rect2(308, 101, 441, 351))
	for i in 3:
		var x := 306 + i * 150
		var card := Panel.new()
		card.add_theme_stylebox_override("panel", box(BASE, EDGE, 7))
		place(card, Rect2(x, 460, 145, 62))
		var caption := label(
			["НАГРЕВ ЗА НОКДАУН", "ОТКАЗ РУК  Л / П", "ОТКАЗ НОГ  Л / П"][i],
			Rect2(x + 2, 464, 141, 22),
			11,
			MUTED
		)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var number := label("", Rect2(x + 1, 486, 143, 30), 13 if i else 15, MINT)
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.tooltip_text = (
			"Нагрев ЦПУ за нокдаун при целой голове. Зависит от головы, корпуса и модулей."
			if i == 0
			else "Риск отказа за действие при полной прочности, слева и справа. С износом риск растёт."
		)
		rates.append(number)
	var help := label(
		"Вращение мышью    ·    Колесо — масштаб    ·    2× — сброс",
		Rect2(304, 525, 449, 25),
		13,
		MUTED
	)
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	part_title = label("", Rect2(768, 94, 300, 31), 19, MINT)
	for i in 2:
		var col := label(["ЦЕХ", "ЛИГА"][i], Rect2(765 + i * 151, 127, 144, 22), 13, SERIES_TINT[i])
		col.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for i in 6:
		var x := 765 + 151 * (i % 2)
		var y := 154 + 60 * floori(i / 2.0)
		var cell := button("", Rect2(x, y, 145, 54), pick_model.bind(i))
		var title := label("", Rect2(x + 10, y + 3, 130, 25), 15)
		var info := label("", Rect2(x + 10, y + 26, 134, 23), 12, MUTED)
		options.append({"button": cell, "title": title, "info": info})
	hint = label("", Rect2(767, 333, 300, 34), 13, MUTED)
	var captions := ["Масса", "Прочность", "Нагрузка ЦПУ", "Темп шага", "Удар Л / П"]
	for i in captions.size():
		label(captions[i], Rect2(780, 377 + i * 25, 130, 24), 14, MUTED)
		var stat := label("", Rect2(898, 377 + i * 25, 148, 24), 14)
		stat.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		metrics.append(stat)
	chip = button("", Rect2(777, 505, 272, 33), accept_build.bind(true))
	library.fit_to_longest_item = false
	library.item_selected.connect(select_record)
	place(library, Rect2(40, 581, 242, 39))
	button("Записать", Rect2(290, 581, 100, 39), store_record)
	load_button = button("Загрузить", Rect2(398, 581, 104, 39), load_record)
	remove_button = button("Удалить", Rect2(510, 581, 96, 39), delete_record)
	button("Отмена  [Esc]", Rect2(728, 581, 132, 39), cancelled.emit)
	paint(button("На ринг", Rect2(868, 581, 193, 39), accept_build.bind(false)), MINT, INK)
	status = label("", Rect2(40, 625, 1014, 28), 14, MUTED)
	module_button(Rect2(179, 31, 116, 38), open_modules)
	add_modules(set_modules)
	hide()


func open_modules() -> void:
	var socket := maxi(0, Loadout.Rack.PARTS.find(part))
	module_panel.open(pair[selected], kit.title if kit.title else DEFAULTS[selected], null, socket)


func set_modules(rack: Loadout.Rack) -> void:
	pair[selected].modules = rack
	refresh()


func open(profiles: Array, bots: Array, file: String) -> void:
	path = file + ".garage"
	pair = [profiles[0].copy(), profiles[1].copy()]
	for i in 2:
		pair[i].kit = bots[i].kit.copy()
	archive.clear()
	archive.resize(10)
	var source := path
	if file == Loadout.FILE and not FileAccess.file_exists(source):
		source = Loadout.V3 + ".garage"
		if not FileAccess.file_exists(source):
			source = Loadout.PREVIOUS + ".garage"
	if FileAccess.file_exists(source):
		var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(source))
		if raw is Array and raw.size() == 10:
			for i in 10:
				var entry := Loadout.decode(raw[i])
				if entry and entry.kit:
					archive[i] = entry
	show()
	refresh_library(0)
	show_profile(0)


func rename_robot(value: String) -> void:
	kit.title = value.strip_edges()
	cancel_confirmation()


func show_profile(index: int) -> void:
	selected = index
	for i in 2:
		var tint := GOLD if i == 0 else RED
		paint(tabs[i], tint if i == index else BASE, INK if i == index else MUTED)
	callsign.placeholder_text = DEFAULTS[selected]
	callsign.text = kit.title
	pick_model(kit.models[part])


func pick_slot(index: int) -> void:
	part = index
	refresh()
	preview.highlight(index)


func pick_model(index: int) -> void:
	kit.models[part] = index
	var removed: Array = pair[selected].modules.fit(kit)
	refresh()
	if removed:
		status.text = (
			"Модуль «%s» снят. У новой детали другой вес или серия. Откройте «Модули» для замены."
			% Loadout.Rack.NAMES[removed[0]]
		)
	preview.build(kit, selected == 1, part)


func mark(cell: Dictionary, active: bool) -> void:
	var color := GOLD if selected == 0 else RED
	paint(cell.button, BASE, TEXT)
	cell.button.add_theme_stylebox_override(
		"normal", box(Color("#273c46") if active else BASE, color if active else EDGE)
	)
	cell.title.add_theme_color_override("font_color", color if active else TEXT)


func preview_stats(index: int) -> String:
	var candidate := kit.copy()
	candidate.models[part] = index
	var rack: Loadout.Rack = pair[selected].modules.copy()
	var removed := rack.fit(candidate)
	var result := (
		"%s   /   %s"
		% [Kit.CLASSES[candidate.weight_class(part)], Kit.SERIES[candidate.series(part)]]
	)
	if part <= Kit.CORE:
		result += (
			"\n%d МГц   ·   +%.1f%% нагрева за нокдаун" % [candidate.clock(), rack.heat_gain(0.)]
		)
	else:
		var zone := Kit.zone_for(part)
		result += (
			"\nОтказ за действие   %.4f%% при 100%% HP,   %.2f%% при 50%% HP"
			% [100. * rack.failure_risk(zone, 0.), 100. * rack.failure_risk(zone, .5)]
		)
	var socket := Loadout.Rack.PARTS.find(part)
	if socket >= 0:
		var special := rack.special(socket)
		result += (
			"\n\nПо весу   ·   %s   ·   %d МГц\n%s"
			% [Loadout.Rack.NAMES[special], Loadout.Rack.MHZ[special], Loadout.Rack.INFO[special]]
		)
	if part == Kit.HEAD:
		var signature := rack.signature()
		result += (
			"\n\nПо серии   ·   %s   ·   %d МГц\n%s"
			% [
				Loadout.Rack.NAMES[signature],
				Loadout.Rack.MHZ[signature],
				Loadout.Rack.INFO[signature]
			]
		)
	if removed:
		result += "\nБудет снят модуль «%s»" % Loadout.Rack.NAMES[removed[0]]
	return result


func refresh() -> void:
	cancel_confirmation()
	for i in slots.size():
		mark(slots[i], part == i)
		slots[i].value.text = kit.label(i)
		slots[i].tag.text = "Л" if kit.series(i) else "Ц"
		slots[i].tag.add_theme_color_override("font_color", SERIES_TINT[kit.series(i)])
		slots[i].button.tooltip_text = (
			"%s   /   %s" % [Kit.CLASSES[kit.weight_class(i)], Kit.SERIES[kit.series(i)]]
		)
	part_title.text = Kit.LABELS[part].to_upper()
	for i in options.size():
		var cell := options[i]
		var type: int = Kit.TYPE[part]
		cell.title.text = Kit.MODELS[type][i]
		cell.info.text = "%s кг   ·   %d HP" % [str(Kit.KG[type][i]), Kit.HP[type][i]]
		if part == Kit.HEAD:
			cell.info.text = "%d МГц  ·  %d HP" % [Kit.CLOCK[i], Kit.HP[type][i]]
		cell.button.tooltip_text = preview_stats(i)
		mark(cell, kit.models[part] == i)
	var right := part % 2
	var detail: String = [
		"%s кг" % str(kit.kg(Kit.HEAD)),
		"Рама и таз",
		"Привод %d%%" % roundi(100 * kit.speed(part)),
		"Разгон %.2f с" % kit.duration(right),
		"Привод %d%%" % roundi(100 * kit.speed(part)),
		"Опора %d%%" % roundi(100 * pow(kit.boot(right), 2))
	][Kit.TYPE[part]]
	hint.text = (
		"%s  ·  %s  ·  %s"
		% [Kit.SERIES[kit.series(part)], Kit.CLASSES[kit.weight_class(part)], detail]
	)
	var rack: Loadout.Rack = pair[selected].modules
	rates[0].text = "+%.1f%%" % rack.heat_gain(0.)
	for n in 2:
		rates[n + 1].text = (
			"%.4f / %.4f%%"
			% [
				100. * rack.failure_risk(Kit.DRIVES[n * 2], 0.),
				100. * rack.failure_risk(Kit.DRIVES[n * 2 + 1], 0.)
			]
		)
	metrics[0].text = "%.1f кг" % kit.total()
	metrics[1].text = "%d HP" % int(kit.total(true))
	var cost: int = pair[selected].make_chip().load_mhz(pair[selected].modules)
	metrics[2].text = "%d / %d МГц" % [cost, kit.clock()]
	metrics[2].add_theme_color_override("font_color", RED if cost > kit.clock() else MINT)
	metrics[3].text = "%d%%" % roundi(kit.pace() * 100)
	metrics[4].text = "%.1f / %.1f%%" % [rack.hand_cost(0), rack.hand_cost(1)]
	chip.text = "Чип    ·    %s    →" % Loadout.chip_name(pair[selected].choice)
	chip.tooltip_text = "Применить обе сборки и открыть плату тактики"


func accept_build(open_chip: bool) -> void:
	applied.emit(pair, open_chip)


func cancel_confirmation() -> void:
	confirm_action = ""
	status.text = "«На ринг» применит обе сборки. Запись в библиотеку сохраняется отдельно."


func refresh_library(index: int) -> void:
	library.clear()
	for i in archive.size():
		var title := "Свободно"
		if archive[i]:
			title = archive[i].kit.title
			if title.is_empty():
				title = "Без имени"
		library.add_item("%02d   /   %s" % [i + 1, title])
	library.select(index)
	select_record(index)


func select_record(index: int) -> void:
	cancel_confirmation()
	load_button.disabled = archive[index] == null
	remove_button.disabled = load_button.disabled


func store_record() -> void:
	if archive[library.selected] and confirm_action != "save":
		confirm_action = "save"
		status.text = "Нажми «Записать» ещё раз, чтобы заменить сборку в выбранном слоте."
		return
	update_record(pair[selected].copy(), "Сборка и чип записаны в библиотеку.")


func delete_record() -> void:
	if confirm_action != "delete":
		confirm_action = "delete"
		status.text = "Нажми «Удалить» ещё раз, чтобы освободить выбранный слот."
		return
	update_record(null, "Слот освобождён.")


func update_record(entry: Loadout, message: String) -> void:
	var index := library.selected
	var next := archive.duplicate()
	next[index] = entry
	var payload := []
	for profile in next:
		payload.append(profile.data() if profile else null)
	var error := Loadout.write_data(payload, path)
	if error != OK:
		status.text = "Ошибка записи. " + error_string(error)
		return
	archive = next
	refresh_library(index)
	status.text = message


func load_record() -> void:
	if not archive[library.selected]:
		return
	pair[selected] = archive[library.selected].copy()
	show_profile(selected)
	status.text = "Сборка загружена в выбранный угол. Нажми «На ринг», чтобы применить."
