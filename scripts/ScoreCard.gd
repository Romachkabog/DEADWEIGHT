extends "res://scripts/TacticsPanel.gd"

var lines: Array = []
var panel := Panel.new()
var legend: Label
var teams: Array[Label] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	position = Vector2(260, 147)
	size = Vector2(580, 250)
	panel.add_theme_stylebox_override("panel", box(Color("#0c1926f5"), Color("#3a5368"), 9))
	place(panel, Rect2(0, 0, 580, 250))
	label("СУДЕЙСКАЯ КАРТОЧКА", Rect2(20, 8, 300, 30), 15, MINT)
	for i in 2:
		var team := label("", Rect2(259 + i * 152, 8, 145, 30), 14, GOLD if i == 0 else RED)
		team.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		teams.append(team)
	var columns := ["Раунд", "Попадания", "Чистый урон", "Нокдауны", "Очки"]
	for i in B.MAX_ROUNDS + 2:
		var cells := []
		for j in columns.size():
			var cell := label(columns[j], Rect2(10 + j * 112, 41 + i * 32, 111, 30), 14, MUTED)
			cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cells.append(cell)
		lines.append(cells)
	legend = label(
		"Левый / правый   ·   Нокдауны показывают, сколько раз боец сбил соперника.",
		Rect2(18, 213, 544, 25),
		12,
		MUTED
	)
	hide()


func display(records: Array, names: Array) -> void:
	for i in 2:
		teams[i].text = names[i].to_upper()
	var totals := [[0, 0], [0, 0], [0, 0], [0, 0]]
	var played := records.size()
	var height := 145 + played * 32
	position.y = minf(147., 590. - height)
	size.y = height
	panel.size = size
	legend.position.y = height - 37
	for i in lines.size():
		for cell in lines[i]:
			cell.visible = i <= played + 1
	for i in played + 1:
		var line: Array = lines[i + 1]
		var total := i == played
		var color := MINT if total else TEXT
		line[0].text = "Итого" if total else str(i + 1)
		for cell in line:
			cell.add_theme_color_override("font_color", color)
		for metric in 4:
			var cell: Label = line[metric + 1]
			if total:
				cell.text = "%d / %d" % totals[metric]
			else:
				var entry: Dictionary = records[i]
				var values: Array = [
					entry.hits, entry.damage, [entry.downs[1], entry.downs[0]], entry.points
				][metric]
				cell.text = "%d / %d" % values
				for k in 2:
					totals[metric][k] += values[k]
	show()
