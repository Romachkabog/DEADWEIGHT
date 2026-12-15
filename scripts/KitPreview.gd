extends SubViewportContainer

const B = preload("res://scripts/BalanceConfig.gd")
const Rig = preload("res://scripts/ActiveRig.gd")
const Kit = preload("res://scripts/RobotKit.gd")
var viewport := SubViewport.new()
var turntable := Node3D.new()
var model := Node3D.new()
var camera := Camera3D.new()
var overlay := StandardMaterial3D.new()
var yaw := -0.46
var zoom := 1.0
var selected := 0
var lamps := []
var dragging := false


func _ready() -> void:
	stretch = true
	mouse_default_cursor_shape = CURSOR_DRAG
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_2X
	add_child(viewport)
	viewport.add_child(turntable)
	turntable.add_child(model)
	viewport.add_child(camera)
	camera.fov = 31
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color("#101e29")
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color("#bacfe3")
	camera.environment.ambient_light_energy = 0.46
	for setup in [
		[Vector3(-47, 60, 0), Color("#ffe6c8"), 1.65],
		[Vector3(-23, -132, 0), Color("#92e7ff"), 2.2],
		[Vector3(-42, 144, 0), Color("#b0dbff"), 0.65]
	]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = setup[0]
		light.light_color = setup[1]
		light.light_energy = setup[2]
		viewport.add_child(light)
	overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	overlay.albedo_color = Color("#75f3d53c")
	for i in 3:
		var disk := CylinderMesh.new()
		disk.top_radius = 1.04 - i * .037
		disk.bottom_radius = disk.top_radius
		disk.height = 0.026
		disk.radial_segments = 48
		prop(
			disk,
			Vector3(0, -.067 + i * .026, 0),
			[Color("#0c141b"), Color("#478581"), Color("#303f4b")][i]
		)
	for i in 36:
		var tick := BoxMesh.new()
		tick.size = Vector3(.026, .013, .105 if i % 3 == 0 else .058)
		var rad := TAU * i / 36
		prop(tick, Vector3(.87 * sin(rad), 0, .87 * cos(rad)), Color("#85d9c6") if i % 3 == 0 else Color("#768896")).rotation.y = rad
	for sign_x in [-1, 1]:
		for i in 4:
			var rail := BoxMesh.new()
			rail.size = Vector3(.12, 3.8, .22)
			prop(rail, Vector3(sign_x * (.71 + i * .29), 1, -1.34), Color("#182531"))
		for i in 5:
			var strip := BoxMesh.new()
			strip.size = Vector3(.029, .36, .04)
			lamps.append(
				prop(strip, Vector3(sign_x * 1.29, .34 + i * .43, -1.21), Color("#7395a1"))
			)
	view()


func prop(mesh: Mesh, pos: Vector3, tint: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = pos
	var paint := StandardMaterial3D.new()
	paint.albedo_color = tint
	paint.metallic = 0.4
	node.material_override = paint
	viewport.add_child(node)
	return node


func build(kit: Kit, red: bool, index: int) -> void:
	for child in model.get_children():
		child.free()
	# Reuse the fight geometry, then discard the temporary physics rig.
	var rig := Rig.new()
	rig.opponent = red
	rig.dueling = true
	viewport.add_child(rig)
	rig.reset(false, {}, kit)
	# Present both arms beside the chest so that changing a core is visible.
	var pose := {}
	for side in ["L", "R"]:
		var sign_z := 1. if side == "R" else -1.
		var origin := rig.torso.position + Vector3(0, .18, sign_z * kit.shoulder_span())
		var base := Basis(Vector3.RIGHT, -.155 * sign_z)
		var upper := base * Basis(Vector3.BACK, -.08 if side == "L" else -.18)
		var lower := base * Basis(Vector3.BACK, 1.08 if side == "L" else .85)
		var elbow := origin - upper.y * B.UPPER_ARM
		pose["Arm" + side] = Transform3D(upper, (origin + elbow) * .5)
		pose["Fore" + side] = Transform3D(lower, elbow - lower.y * B.LOWER_ARM * .5)
	for body in rig.bodies:
		var link := Node3D.new()
		link.name = body.name
		link.transform = pose.get(body.name, body.transform)
		model.add_child(link)
		for child in body.get_children():
			if child is MeshInstance3D or child.get_class() == "Node3D":
				child.reparent(link, false)
	rig.free()
	for lamp in lamps:
		lamp.material_override.albedo_color = Color("#fc6957") if red else Color("#ffb650")
	highlight(index)


func highlight(index: int) -> void:
	selected = index
	for item in model.find_children("*", "MeshInstance3D", true, false):
		item.material_overlay = overlay if item.get_meta("slot", -1) == index else null
	view()


func view() -> void:
	turntable.rotation.y = yaw - PI / 2
	var focus: float = [1.86, 1.44, 1.39, 1.39, 1.04, 1.04, 0.54, 0.54, 0.16, 0.16][selected]
	var h := lerpf(1.05, focus, (zoom - 1.0) / .85)
	var target := Vector3(0, h, 0)
	var eye := Vector3(0, .47, 4.52 / zoom)
	if selected in [Kit.FIST_L, Kit.FIST_R]:
		var fist := (
			model.get_node_or_null("ForeL/Fist" if selected == Kit.FIST_L else "ForeR/Fist")
			as Node3D
		)
		if fist:
			var close := smoothstep(1.28, 1.85, zoom)
			target = target.lerp(fist.global_position, close)
			eye = eye.lerp(Vector3(0, -.08, .68), close)
	camera.position = target + eye
	camera.look_at(target)
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			dragging = event.pressed
			if event.double_click:
				yaw = -.46
				zoom = 1.0
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			zoom = clampf(
				zoom + (0.10 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -0.10), 1.0, 1.85
			)
	elif event is InputEventMouseMotion and dragging:
		yaw += event.relative.x * .012
	else:
		return
	accept_event()
	view()
