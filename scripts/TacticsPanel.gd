extends Control

const Program = preload("res://scripts/ChipProgram.gd")
const B = preload("res://scripts/BalanceConfig.gd")
const INK := Color("#0c151f")
const TEXT := Color("#ecf1ee")
const MUTED := Color("#a2b8c6")
const MINT := Color("#6de9cd")
const GOLD := Color("#ffb541")
const RED := Color("#ff7968")

const Loadout = preload("res://scripts/ChipLoadout.gd")
var mount: Control
var module_panel


func add_modules(callback: Callable) -> void:
	module_panel = load("res://scripts/ModulePanel.gd").new()
	add_child(module_panel)
	module_panel.applied.connect(callback)


func module_button(rect: Rect2, callback: Callable) -> Button:
	var btn := button("Модули", rect, callback)
	var gear := preload("res://scripts/GearBadge.gd").new()
	gear.display(Loadout.Rack.SPRING)
	place(gear, Rect2(rect.position.x + 9, rect.position.y + (rect.size.y - 26) * .5, 26, 26))
	btn.text = "     Модули"
	return btn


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
	if mount:
		mount.add_child(node)
	else:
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


func page() -> Control:
	var root := Control.new()
	root.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return root


func frame() -> void:
	draw_rect(Rect2(0, 0, 1100, 680), Color("#040a12ed"))
	draw_style_box(box(Color("#101e29"), Color("#3b5866"), 12), Rect2(22, 16, 1056, 648))
	for x in [36, 1064]:
		for y in [30, 650]:
			draw_circle(Vector2(x, y), 4, Color("#4b6571"))
			draw_line(Vector2(x - 2, y + 2), Vector2(x + 2, y - 2), INK, 2)
	draw_line(Vector2(50, 87), Vector2(1050, 87), Color("#344955"), 1)
	draw_line(Vector2(50, 584), Vector2(1050, 584), Color("#344955"), 1)
