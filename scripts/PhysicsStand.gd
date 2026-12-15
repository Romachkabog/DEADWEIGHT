extends "res://scripts/Stand.gd"


func _ready() -> void:
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(15, 0.2, 10)
	shape.position.y = -0.1
	floor_body.add_child(shape)
	add_child(floor_body)
	super()


const B = preload("res://scripts/BalanceConfig.gd")
const MINT := Color("#6de9cd")
const AMBER := Color("#ffb565")
const MUTED := Color("#a3b9c3")
var status: Label
var readouts: Array[Label] = []
var center_mark := MeshInstance3D.new()
var forecast_mark := MeshInstance3D.new()


func marker(node: MeshInstance3D, tint: Color, depth: float) -> void:
	var shape := BoxMesh.new()
	shape.size = Vector3(.018, .012, .34)
	node.mesh = shape
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = tint
	node.material_override = paint
	node.position = Vector3(0, .01, depth)
	add_child(node)


func style(color: Color, margin: int) -> StyleBoxFlat:
	var bg := StyleBoxFlat.new()
	bg.bg_color = color
	bg.set_corner_radius_all(6)
	bg.set_content_margin_all(margin)
	return bg


func caption(parent: Control, content: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = content
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func metric(parent: Control, content: String, tint: Color) -> void:
	var line := HBoxContainer.new()
	parent.add_child(line)
	caption(line, content, 15, tint).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	readouts.append(caption(line, "—", 16, tint))


func build_controls() -> void:
	var camera := get_viewport().get_camera_3d()
	camera.position = Vector3(1.55, 2.65, 6.0)
	camera.look_at(Vector3(-.70, .82, 0))
	camera.fov = 29
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color("#19262c")
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color("#b6c4d2")
	camera.environment.ambient_light_energy = 0.62
	for child in get_children():
		if child is DirectionalLight3D and child.light_energy > 1:
			child.shadow_enabled = true
			child.light_energy = 1.15
			child.directional_shadow_max_distance = 13
	marker(center_mark, MINT, .53)
	marker(forecast_mark, AMBER, .88)
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	layer.add_child(panel)
	panel.position = Vector2(32, 32)
	panel.custom_minimum_size.x = 340
	panel.add_theme_stylebox_override("panel", style(Color("#101e26f5"), 22))
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 13)
	panel.add_child(stack)
	caption(stack, "DEADWEIGHT", 31, Color.WHITE)
	caption(stack, "Стенд равновесия  ·  Jolt 3D", 17, MUTED)
	selection.add_item("1   Средняя сборка")
	selection.add_item("2   Тяжёлые руки · лёгкие ноги")
	selection.item_selected.connect(select_build)
	selection.add_theme_stylebox_override("normal", style(Color("#263942"), 11))
	stack.add_child(selection)
	var replay := Button.new()
	replay.text = "Повторить промах     [R]"
	replay.pressed.connect(rig.strike)
	replay.add_theme_stylebox_override("normal", style(MINT, 12))
	replay.add_theme_color_override("font_color", Color("#092026"))
	stack.add_child(replay)
	stack.add_child(HSeparator.new())
	status = caption(stack, "", 19, Color.WHITE)
	metric(stack, "Команда на шаг", MUTED)
	metric(stack, "Смещение стопы", Color.WHITE)
	metric(stack, "Центр масс", MINT)
	metric(stack, "Точка равновесия", AMBER)
	metric(stack, "Передний край опоры", MUTED)
	metric(stack, "Пик центра масс", MUTED)
	stack.add_child(HSeparator.new())
	caption(stack, "Положение по оси удара, см\nВремя от начала движения руки", 14, MUTED)


func _process(_dt: float) -> void:
	center_mark.position.x = rig.com_x
	forecast_mark.position.x = rig.predicted
	status.text = "Стойка"
	if rig.pelvis.position.y < 0.7:
		status.text = "Потеря равновесия"
	elif rig.stepped:
		status.text = "Шаг завершён" if rig.landed else "Спасительный шаг"
	elif rig.clock >= B.SETTLE:
		status.text = "Удар" if rig.clock < B.SETTLE + B.STRIKE_TIME / B.MOTION_RATE else "Без шага"
	readouts[0].text = "%.2f с" % rig.trigger_time if rig.stepped else "—"
	readouts[1].text = "%.1f см" % absf(rig.foot_x * 100)
	readouts[2].text = "%+.1f" % (rig.com_x * 100)
	readouts[3].text = "%+.1f" % (rig.predicted * 100)
	readouts[4].text = "%+.1f" % (rig.edge * 100)
	readouts[5].text = "%+.1f" % (rig.peak * 100)
