extends "res://scripts/TacticsPanel.gd"

const Rack = preload("res://scripts/ModuleRack.gd")
const Badge = preload("res://scripts/GearBadge.gd")
signal applied(rack: Rack)
var profile: Loadout
var initial: Rack
var draft: Rack
var health: Dictionary
var pick := 0
var chip_id := 0
var limited := false
var sockets: Array = []
var catalogue: Array = []
var title: Label
var selected_label: Label
var summary: Label
var tip: Label
var count: Label
var clock: Label
var locked_memory := false
var remove_module: Button


func _draw() -> void:
	draw_rect(Rect2(0, 0, 1100, 680), INK)
	frame()
	draw_line(Vector2(390, 108), Vector2(390, 561), Color("#344955"), 1)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	title = label("", Rect2(53, 31, 525, 42), 22)
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	clock = label("", Rect2(580, 31, 95, 42), 21, GOLD)
	summary = label("", Rect2(675, 31, 370, 42), 17, MINT)
	summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label("ГНЁЗДА  /  09", Rect2(54, 100, 175, 32), 14, MUTED)
	count = label("", Rect2(182, 100, 187, 32), 14, MINT)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for i in Rack.ZONES.size():
		var y := 141 + i * 85
		var base := Panel.new()
		base.add_theme_stylebox_override("panel", box(Color("#162c3b"), Color("#304a5b"), 8))
		place(base, Rect2(52, y, 319, 77))
		label(Rack.LABELS[i], Rect2(67, y + 6, 146, 34), 16)
		var stat := label("", Rect2(67, y + 38, 143, 25), 13, MUTED)
		for j in 1 if i == 0 else 2:
			var index: int = Rack.START[i] + j
			var x := 221 + j * 72
			var btn := button("", Rect2(x, y + 7, 64, 63), select.bind(index))
			var badge := Badge.new()
			place(badge, Rect2(x + 6, y + 5, 52, 52))
			var number := label("", Rect2(x, y + 49, 64, 21), 11, MUTED)
			number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			sockets.append({"button": btn, "badge": badge, "number": number, "stat": stat})
	selected_label = label("", Rect2(412, 98, 526, 36), 16, GOLD)
	remove_module = button("Снять", Rect2(948, 98, 98, 34), clear_socket)
	remove_module.add_theme_font_size_override("font_size", 14)
	for i in 6:
		var x := 412 + i % 2 * 323
		var y := 141 + i / 2 * 142
		var btn := button("", Rect2(x, y, 311, 134), choose.bind(i))
		var badge := Badge.new()
		place(badge, Rect2(x + 10, y + 12, 48, 48))
		var heading := label("", Rect2(x + 65, y + 8, 237, 29), 17)
		var cost := label("", Rect2(x + 65, y + 35, 236, 24), 13, MINT)
		var info := label("", Rect2(x + 16, y + 62, 280, 65), 14, MUTED)
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		catalogue.append(
			{"button": btn, "badge": badge, "heading": heading, "cost": cost, "info": info}
		)
	tip = label("", Rect2(54, 590, 645, 62), 14, MUTED)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button("Отмена", Rect2(715, 600, 126, 43), hide)
	paint(button("Применить", Rect2(852, 600, 192, 43), confirm), MINT, INK)
	hide()


func open(p: Loadout, robot_name: String, plan = null, socket := 0, preview := -1) -> void:
	profile = p
	limited = plan != null
	chip_id = plan.choice if limited else (preview if preview >= 0 else p.choice)
	health = plan.health if limited else {}
	initial = plan.initial_modules if limited else p.modules
	draft = (plan.modules if limited else p.modules).copy()
	locked_memory = limited and plan.packed.size() < 3
	title.text = "МОДУЛИ   /   " + robot_name.to_upper()
	clock.visible = limited
	select(socket)
	show()
	get_viewport().gui_release_focus()


func select(index: int) -> void:
	pick = index
	refresh()


func clear_socket() -> void:
	choose(choices().find(Rack.EMPTY))


func choices() -> Array:
	return draft.options(pick) + [Rack.EMPTY]


func reason(id: int) -> String:
	if id == Rack.MEMORY and locked_memory:
		return "Память требует третьего чипа в комплекте до начала матча."
	if not draft.allows(pick, id):
		return "Этот модуль уже есть на выбранной детали."
	if (
		limited
		and draft.slots[pick] == initial.slots[pick]
		and id != initial.slots[pick]
		and draft.changes(initial) >= B.MODULE_SWAPS
	):
		return "Лимит замен исчерпан. Верните исходный модуль в одно из изменённых гнёзд."
	return ""


func choose(index: int) -> void:
	var id: int = choices()[index]
	if reason(id) != "" or health.get(Rack.zone_at(pick), 1) <= 0:
		tip.text = reason(id)
		return
	draft.put(pick, id)
	refresh()


func refresh() -> void:
	var changes := draft.changes(initial)
	var active := chip_id
	if limited and profile.pack().find(active) >= draft.capacity():
		active = profile.choice
	var program := profile.make_chip(active)
	var total := program.load_mhz(draft)
	var delay := roundi(program.delay(profile.cpu(), draft) * 1000)
	summary.text = (
		"%d / %d МГц    ·    %s"
		% [total, profile.cpu(), "+%d мс" % delay if delay else "без задержки"]
	)
	summary.add_theme_color_override("font_color", RED if delay else MINT)
	count.text = (
		"Замены   %d / %d" % [changes, B.MODULE_SWAPS]
		if limited
		else "Занято   %d / 9" % (9 - draft.slots.count(0))
	)
	for i in sockets.size():
		var cell: Dictionary = sockets[i]
		var id: int = draft.slots[i]
		var lost: bool = health.get(Rack.zone_at(i), 1) <= 0
		cell.button.disabled = lost
		var mount_slot: int = Rack.PARTS[i]
		cell.button.tooltip_text = (
			Rack.Kit.LABELS[mount_slot]
			+ "   ·   "
			+ draft.parts.label(mount_slot)
			+ "\n"
			+ (Rack.NAMES[id] + "   ·   " + Rack.INFO[id] if id else "Свободное гнездо")
		)
		var edge := (
			GOLD
			if pick == i
			else (MINT if limited and initial.slots[i] != id else Color("#395567"))
		)
		cell.button.add_theme_stylebox_override(
			"normal", box(Color("#243e4e") if pick == i else INK, edge, 7)
		)
		cell.badge.display(id)
		cell.badge.modulate.a = .25 if lost else 1.
		cell.number.text = Rack.MOUNTS[i] if i else Rack.Kit.SERIES[draft.parts.series(0)]
		var first: int = Rack.START[Rack.ZONES.find(Rack.zone_at(i))]
		var cost: int = Rack.MHZ[draft.slots[first]]
		if first > 0:
			cost += Rack.MHZ[draft.slots[first + 1]]
		cell.stat.text = "Отрыв" if lost else "%d МГц" % cost
	var slot: int = Rack.PARTS[pick]
	var series: String = Rack.Kit.SERIES[draft.parts.series(slot)]
	var grade: String = Rack.Kit.CLASSES[draft.parts.weight_class(slot)]
	selected_label.text = (
		"%s   /   %s   ·   %s   ·   %s"
		% [Rack.Kit.LABELS[slot], draft.parts.label(slot), grade, series]
	)
	var allowed := draft.options(pick)
	remove_module.disabled = not draft.slots[pick] or reason(Rack.EMPTY) != ""
	remove_module.tooltip_text = (
		reason(Rack.EMPTY) if remove_module.disabled else "Освободить выбранное гнездо"
	)
	for i in catalogue.size():
		var card: Dictionary = catalogue[i]
		var id: int = allowed[i]
		var active_module: bool = draft.slots[pick] == id
		var problem := reason(id)
		var color := Color(Badge.COLORS[id])
		var kind := "Общий"
		if id == draft.special(pick):
			kind = grade + " вес"
		elif id == draft.signature():
			kind = "Серия «" + series + "»"
		elif id not in [Rack.PATCH, Rack.PLATE, Rack.FUSE]:
			kind = "Голова" if pick == 0 else ("Рука" if pick <= 4 else "Нога")
		card.badge.display(id)
		card.heading.text = Rack.NAMES[id]
		card.cost.text = (
			"%d МГц   ·   %s"
			% [Rack.MHZ[id], "Установлен" if active_module else ("Недоступно" if problem else kind)]
		)
		card.cost.add_theme_color_override("font_color", RED if problem else color)
		card.info.text = Rack.INFO[id]
		card.button.tooltip_text = problem if problem else kind + "   ·   " + Rack.INFO[id]
		card.button.add_theme_stylebox_override(
			"normal",
			box(
				Color("#1e3946") if active_module else Color("#172b38"),
				color if active_module else Color("#344e5f"),
				8
			)
		)
	tip.text = (
		"%s   %d МГц   +   модули   %d МГц\n"
		% [Loadout.chip_name(active), total - draft.cost(), draft.cost()]
	)
	if active != chip_id:
		tip.text += (
			"Без памяти третий чип отключится. Активируется " + Loadout.chip_name(active) + "."
		)
	elif limited:
		tip.text += "До двух гнёзд за перерыв. Возврат исходного модуля отменяет замену."
	else:
		tip.text += "Первый модуль подобран по весу детали. Повторы на одной конечности запрещены."


func confirm() -> void:
	applied.emit(draft.copy())
	hide()
