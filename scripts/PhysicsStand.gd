extends "res://scripts/Stand.gd"

const B = preload("res://scripts/BalanceConfig.gd")
const MINT := Color("#6de9cd")
const AMBER := Color("#ffb565")
const MUTED := Color("#a3b9c3")
const Rig = preload("res://scripts/ActiveRig.gd")
var camera: Camera3D
var status: Label
const STRIKE_LABELS := [
	"Команда на шаг",
	"Смещение стопы",
	"Центр масс по X",
	"Точка равновесия по X",
	"Передний край опоры",
	"Пик центра масс по X"
]
const PUSH_LABELS := [
	"Импульс",
	"Пиковый крен",
	"Центр масс по Z",
	"Точка равновесия по Z",
	"Стопы на полу",
	"От падения до стойки"
]
var captions: Array[Label] = []
var outline := ImmediateMesh.new()
var side_view := false
var readouts: Array[Label] = []
var center_mark: MeshInstance3D
var forecast_mark: MeshInstance3D


func _ready() -> void:
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	# Deep slab keeps a loaded foot on the top face even during a hard fall.
	shape.shape.size = Vector3(15, 4.0, 10)
	shape.position.y = -2.0
	floor_body.add_child(shape)
	add_child(floor_body)
	super()


func marker(node: MeshInstance3D, tint: Color, radius: float) -> void:
	var shape := CylinderMesh.new()
	shape.top_radius = radius
	shape.bottom_radius = radius
	shape.height = .01
	node.mesh = shape
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = tint
	node.material_override = paint
	node.position.y = .012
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


func metric(parent: Control, tint: Color) -> void:
	var line := HBoxContainer.new()
	parent.add_child(line)
	var label := caption(line, "", 15, tint)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	captions.append(label)
	readouts.append(caption(line, "—", 16, tint))


func build_controls() -> void:
	camera = get_viewport().get_camera_3d()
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
	center_mark = MeshInstance3D.new()
	forecast_mark = MeshInstance3D.new()
	marker(center_mark, MINT, .045)
	marker(forecast_mark, AMBER, .025)
	forecast_mark.position.y += .01
	var area := MeshInstance3D.new()
	area.mesh = outline
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = MINT
	area.material_override = material
	add_child(area)
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	layer.add_child(panel)
	panel.position = Vector2(26, 22)
	panel.custom_minimum_size.x = 340
	panel.add_theme_stylebox_override("panel", style(Color("#101e26f5"), 18))
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 9)
	panel.add_child(stack)
	caption(stack, "Taste Of Metal", 31, Color.WHITE)
	caption(stack, "Стенд равновесия  ·  Jolt 3D", 17, MUTED)
	selection = OptionButton.new()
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
	push_row(stack, "Толчок", "Q", "E", false)
	push_row(stack, "Сильный", "A", "D", true)
	stack.add_child(HSeparator.new())
	status = caption(stack, "", 19, Color.WHITE)
	for tint in [MUTED, Color.WHITE, MINT, AMBER, MUTED, MUTED]:
		metric(stack, tint)
	set_view(false)
	stack.add_child(HSeparator.new())
	caption(stack, "Контур на полу — площадь опоры\n[Tab]  К проверке контакта", 14, MUTED)


func push_row(stack: Control, title: String, left: String, right: String, strong: bool) -> void:
	var row := HBoxContainer.new()
	stack.add_child(row)
	caption(row, title, 16, Color.WHITE).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for direction in [1, -1]:
		var button := Button.new()
		button.text = "←   [%s]" % left if direction == 1 else "[%s]   →" % right
		button.custom_minimum_size = Vector2(87, 36)
		button.add_theme_stylebox_override("normal", style(Color("#263942"), 6))
		button.pressed.connect(rig.push_test.bind(direction, strong))
		row.add_child(button)


func switch_stand() -> void:
	get_tree().change_scene_to_file("res://scenes/ContactStand.tscn")


func _input(event: InputEvent) -> void:
	if (
		event is InputEventKey
		and event.pressed
		and not event.echo
		and event.physical_keycode == KEY_TAB
	):
		get_viewport().set_input_as_handled()
		switch_stand()


func _unhandled_key_input(event: InputEvent) -> void:
	super(event)
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_Q:
				rig.push_test(1, false)
			KEY_E:
				rig.push_test(-1, false)
			KEY_A:
				rig.push_test(1, true)
			KEY_D:
				rig.push_test(-1, true)


func show_support() -> void:
	center_mark.position.x = rig.center_xz.x
	center_mark.position.z = rig.center_xz.y
	forecast_mark.position.x = rig.capture.x
	forecast_mark.position.z = rig.capture.y
	outline.clear_surfaces()
	if rig.support.size() < 2:
		return
	outline.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for corner in rig.support:
		outline.surface_add_vertex(Vector3(corner.x, 0.008, corner.y))
	outline.surface_end()


func set_view(side: bool) -> void:
	side_view = side
	var labels := PUSH_LABELS if side else STRIKE_LABELS
	for index in captions.size():
		captions[index].text = labels[index]
	if side:
		camera.position = Vector3(6, 2.85, 2.0)
		camera.look_at(Vector3(-.25, .84, .83))
		camera.fov = 32
	else:
		camera.position = Vector3(1.55, 2.65, 6)
		camera.look_at(Vector3(-.70, .82, 0))
		camera.fov = 29


func show_push() -> void:
	match rig.phase:
		Rig.Phase.FALLING:
			status.text = "Падение"
		Rig.Phase.DOWN:
			status.text = "Приводы отключены"
		Rig.Phase.RISING:
			status.text = "Подъём из приседа" if rig.standing_up > 0 else "Перенос веса"
		Rig.Phase.RECOVERED:
			status.text = "Снова на ногах"
		_:
			status.text = "Подготовка"
			if rig.pushed:
				status.text = "Устоял" if rig.stable_time >= B.STABLE_TIME else "Возврат в стойку"
	readouts[0].text = "%.0f Н·с" % absf(rig.push)
	readouts[1].text = "%.1f°" % rad_to_deg(rig.peak_roll)
	readouts[2].text = "%+.1f см" % (rig.center_xz.y * 100)
	readouts[3].text = "%+.1f см" % (rig.capture.y * 100)
	var contacts := (
		int(rig.forward_foot.get_contact_count() > 0) + int(rig.rear_foot.get_contact_count() > 0)
	)
	readouts[4].text = "%d / 2" % contacts
	readouts[5].text = "%.2f с" % rig.recovery_time if rig.recovery_time > 0 else "—"


func _process(_dt: float) -> void:
	if side_view != (rig.push != 0):
		set_view(rig.push != 0)
	show_support()
	if side_view:
		camera.position.z = 2.0 + rig.center_xz.y
		show_push()
		return
	status.text = "Стойка"
	if rig.stepped:
		status.text = "Шаг завершён" if rig.landed else "Спасительный шаг"
	elif rig.clock >= B.SETTLE:
		status.text = "Удар" if rig.clock < B.SETTLE + B.STRIKE_TIME / B.MOTION_RATE else "Без шага"
	readouts[0].text = "%.2f с" % rig.trigger_time if rig.stepped else "—"
	readouts[1].text = "%.1f см" % absf(rig.foot_x * 100)
	readouts[2].text = "%+.1f см" % (rig.com_x * 100)
	readouts[3].text = "%+.1f см" % (rig.predicted * 100)
	readouts[4].text = "%+.1f см" % (rig.edge * 100) if is_finite(rig.edge) else "—"
	readouts[5].text = "%+.1f см" % (rig.peak * 100)
