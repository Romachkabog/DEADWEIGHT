extends Node3D
@onready var rig = $RobotRig
var info: Label
var selection: OptionButton

func block(size: Vector3, pos: Vector3, tint: Color) -> void:
	var model := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	model.mesh = box
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	model.material_override = material
	model.position = pos
	add_child(model)

func _ready() -> void:
	build_stage()
	build_controls()

func build_stage() -> void:
	block(Vector3(15,.16,10),Vector3(0,-.09,0),Color("#253236"))
	for i in range(-10,11):
		block(Vector3(.012,.006,5),Vector3(i*.4,-.005,0),Color("#526266"))
	for i in range(-6,7):
		block(Vector3(8,.006,.012),Vector3(0,-.005,i*.4),Color("#526266"))
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(3.1,2.1,5.5)
	cam.look_at(Vector3(-.25,1.0,0))
	cam.fov = 34
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-58,32,0)
	light.light_energy = 1.6
	add_child(light)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-25,-145,0)
	fill.light_color = Color("#82bbc5")
	fill.light_energy = .95
	add_child(fill)

func build_controls() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	layer.add_child(panel)
	panel.position = Vector2(18,18)
	var box := VBoxContainer.new()
	panel.add_child(box)
	var title := Label.new()
	title.text = "Taste Of Metal  /  Стенд равновесия"
	title.add_theme_font_size_override("font_size",22)
	box.add_child(title)
	selection = OptionButton.new()
	selection.add_item("1   Средняя сборка")
	selection.add_item("2   Тяжёлые руки · лёгкие ноги")
	box.add_child(selection)
	selection.item_selected.connect(select_build)
	var button := Button.new()
	button.text = "Промах / повторить   [R]"
	button.pressed.connect(rig.strike)
	box.add_child(button)
	info = Label.new()
	box.add_child(info)

func select_build(index: int) -> void:
	selection.select(index)
	rig.reset(index == 1)

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_1: select_build(0)
			KEY_2: select_build(1)
			KEY_R: rig.strike()

func _process(_dt: float) -> void:
	var status := "Опора устойчива"
	if rig.stepped:
		status = "Спасительный шаг"
	info.text = "%s\nПроекция центра масс  %+.0f см\nМаксимум вперёд  %+.0f см\nСмещение стопы  %.0f см" % [status,rig.com_x*100,rig.peak*100,rig.foot_x*100]
