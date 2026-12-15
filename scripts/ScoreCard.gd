extends "res://scripts/TacticsPanel.gd"

var lines: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	position = Vector2(260, 147)
	size = Vector2(580, 250)
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel", box(Color("#0c1926f5"), Color("#3a5368"), 9))
	place(panel, Rect2(0, 0, 580, 250))
	label("СУДЕЙСКАЯ КАРТОЧКА", Rect2(20, 8, 300, 30), 15, MINT)
	label("ЯНТАРЬ", Rect2(362, 8, 95, 30), 14, GOLD)
	label("РУБИН", Rect2(470, 8, 95, 30), 14, RED)
	var columns := ["Раунд", "Попадания", "Урон", "Нокдауны", "Очки"]
	for i in B.ROUNDS + 2:
		var cells := []
		for j in columns.size():
			var cell := label(columns[j], Rect2(10 + j * 112, 41 + i * 35, 111, 30), 14, MUTED)
			cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cells.append(cell)
		lines.append(cells)
	label(
		"Янтарь / Рубин   ·   Нокдауны показывают, сколько раз боец сбил соперника.",
		Rect2(18, 213, 544, 25),
		12,
		MUTED
	)
	hide()


func display(records: Array) -> void:
	var totals := [[0, 0], [0, 0], [0, 0], [0, 0]]
	for i in B.ROUNDS + 1:
		var line: Array = lines[i + 1]
		var total := i == B.ROUNDS
		var color := MINT if total else TEXT
		line[0].text = "Итого" if total else str(i + 1)
		for cell in line:
			cell.add_theme_color_override("font_color", color)
		for metric in 4:
			var cell: Label = line[metric + 1]
			if total:
				cell.text = "%d / %d" % totals[metric]
			elif i >= records.size():
				cell.text = "—"
			else:
				var entry: Dictionary = records[i]
				var values: Array = [
					entry.hits, entry.damage, [entry.downs[1], entry.downs[0]], entry.points
				][metric]
				cell.text = "%d / %d" % values
				for k in 2:
					totals[metric][k] += values[k]
	show()
