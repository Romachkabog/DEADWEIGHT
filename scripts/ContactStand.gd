extends "res://scripts/PhysicsStand.gd"

const Hit = preload("res://scripts/GloveHit.gd")
const GOLD := Color("#ffb541")
const RED := Color("#ff705d")
const INK := Color("#111924")
const PANEL := Color("#121b26ec")
const WHITE := Color("#f0eee3")

const FRAME_COLOR := Color("#243445")

@onready var rival: Rig = $Opponent
var zone := &""
var impulse := 0.0
var effect_impulse := 0.0
var damage := 0
var recoil_damage := 0
var blocked := false
var impact := Vector3.ZERO
var flash := 0.0
var attacking: bool:
	get:
		return rig.attacking
var health_bars := {}
var health_labels := {}
var callout: Label
var result: Label
var loadout: Label
var guard_button: Button
var attacker_state: Label
var guard_state: Label
var arm_health: Label
var energy: ProgressBar
var guard_energy: ProgressBar
const ZONES := {
	&"Head": "Голова",
	&"Torso": "Корпус",
	&"ArmL": "Левая рука",
	&"ArmR": "Правая рука",
	&"LegL": "Левая нога",
	&"LegR": "Правая нога"
}
var actions: Array[Button] = []
var sparks: Array[MeshInstance3D] = []
var flare: OmniLight3D
const RingAudio = preload("res://scripts/RingAudio.gd")
var sounds: RingAudio


func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		sounds = RingAudio.new()
		add_child(sounds)
	rig.sparring = true
	super()
	select_build(0)


func select_build(index: int) -> void:
	loadout.text = "Тяжёлые руки  /  Лёгкие ноги" if index == 1 else "Средняя сборка"
	zone = &""
	flash = 0
	impulse = 0
	damage = 0
	recoil_damage = 0
	blocked = false
	rig.position = Vector3(-B.CONTACT_DISTANCE / 2, 0, -B.LANE_OFFSET / 2)
	rival.position = -rig.position
	rig.reset(index == 1)
	rival.reset(false)


func toggle_guard() -> void:
	if rival.can_guard():
		rival.guarding = not rival.guarding


func can_punch() -> bool:
	return (
		not attacking and rig.upright() and rival.upright() and rig.hp.ArmR > 0 and rig.stamina > 0
	)


func punch(high: bool, low := false) -> void:
	if not can_punch():
		return
	rig.begin_attack(high, low)
	zone = &""
	impulse = 0
	damage = 0
	recoil_damage = 0
	blocked = false


func _physics_process(dt: float) -> void:
	flash = maxf(0, flash - dt)
	if rig.can_hit() and zone == &"":
		read_glove()


func read_glove() -> void:
	var hit := Hit.new()
	if hit.sample(rig, rival):
		hit.resolve(rig, rival)
		show_hit(hit)


func show_hit(hit: Hit) -> void:
	play_impact(hit)
	zone = hit.zone
	impulse = hit.impulse
	damage = hit.damage
	recoil_damage = hit.recoil_damage
	blocked = hit.blocked


# Scenery can produce a new flash without changing the last strike.
func play_impact(hit: Hit) -> void:
	if sounds:
		sounds.impact(hit.impulse, hit.blocked)
	effect_impulse = hit.impulse
	impact = hit.impact
	flash = 0.45
	flare.global_position = impact + Vector3(0, 0, .24)


func build_stage() -> void:
	camera = Camera3D.new()
	add_child(camera)
	camera.position = Vector3(-0.6, 2.1, 5.07)
	camera.look_at(Vector3(0, 1.09, 0))
	camera.fov = 37.5
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#0d131c")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#bed6f9")
	env.ambient_light_energy = .41
	camera.environment = env
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-56, 24, 0)
	key.light_color = Color("#ffe4cc")
	key.light_energy = .84
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 12
	add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-27, -145, 0)
	rim.light_color = Color("#8acafa")
	rim.light_energy = 1.11
	add_child(rim)
	build_ring()
	flare = OmniLight3D.new()
	add_child(flare)
	flare.omni_range = 1.2
	flare.light_color = GOLD
	flare.light_energy = 0
	for i in 16:
		var spark := MeshInstance3D.new()
		spark.mesh = BoxMesh.new()
		spark.mesh.size = Vector3(.012, .094, .012)
		var paint := StandardMaterial3D.new()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.albedo_color = GOLD if i % 2 else WHITE
		spark.material_override = paint
		spark.visible = false
		add_child(spark)
		sparks.append(spark)


# Give the corner posts and back ropes the same physical bounds as their meshes.
func solid_block(size: Vector3, pos: Vector3, tint: Color) -> void:
	block(size, pos, tint)
	var wall := StaticBody3D.new()
	wall.position = pos
	var collider := CollisionShape3D.new()
	collider.shape = BoxShape3D.new()
	collider.shape.size = size
	wall.add_child(collider)
	add_child(wall)


func build_ring() -> void:
	build_workshop()
	build_test_backstop()


func build_workshop() -> void:
	block(Vector3(9, .2, 6.8), Vector3(0, -.101, 0), Color("#233144"))
	for side in [-1, 1]:
		var color := RED if side == 1 else GOLD
		block(Vector3(.04, .002, 6.6), Vector3(side * 2.35, 0, 0), color)
		block(Vector3(8, .002, .04), Vector3(0, 0, side * 1.98), Color("#879494"))
		for i in 6:
			block(
				Vector3(.047, .003, .22), Vector3(side * (1.15 + i * .13), 0, .05), Color("#677682")
			)
		for i in 4:
			block(
				Vector3(.18, 5, .24), Vector3(side * (.86 + i * 1.23), 1.2, -4.15), Color("#121a26")
			)
			block(
				Vector3(.044, 1.06, .08),
				Vector3(side * (.86 + i * 1.23), 2.05, -4),
				Color("#47718c")
			)
	for i in 10:
		block(Vector3(12, .16, .12), Vector3(0, .18 * i, -4.2), Color("#0c131d"))
	for level in [.75, 1.83, 2.52]:
		block(Vector3(12, .07, .07), Vector3(0, level, -3.91), INK)
	for i in 16:
		var x := i * .61 - 4.8
		block(Vector3(.024, .55, .03), Vector3(x, .46, -3.98), Color("#25303b"))
		block(Vector3(.34, .035, .04), Vector3(x, 1.95, -3.95), Color("#6b9eb6"))
	var ring := MeshInstance3D.new()
	var shape := TorusMesh.new()
	shape.inner_radius = 1.28
	shape.outer_radius = 1.36
	ring.mesh = shape
	ring.scale.y = .08
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color("#495566")
	ring.material_override = paint
	add_child(ring)


# Static target for the isolated debris fixture only.
func build_test_backstop() -> void:
	for side in [-1, 1]:
		var color := RED if side == 1 else GOLD
		for i in 3:
			solid_block(Vector3(.43, .025, .44), Vector3(side * 2.78, .6 + i * .39, -2.36), INK)
		solid_block(Vector3(.34, 1.9, .35), Vector3(side * 2.78, .93, -2.36), INK)
		solid_block(Vector3(.4, 1.35, .4), Vector3(side * 2.78, 1.05, -2.36), color.darkened(.42))
	for i in 4:
		solid_block(
			Vector3(5.58, .037, .04),
			Vector3(0, .37 + .39 * i, -2.36),
			Color("#36404d") if i % 2 else FRAME_COLOR
		)


func panel_at(layer: CanvasLayer, pos: Vector2, width: float) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.position = pos
	panel.custom_minimum_size.x = width
	panel.add_theme_stylebox_override("panel", style(PANEL, 14))
	layer.add_child(panel)
	var stack := VBoxContainer.new()
	panel.add_child(stack)
	return stack


func action(row: Control, title: String, callback: Callable, primary := false) -> Button:
	var button := Button.new()
	button.text = title
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size.y = 46
	button.add_theme_font_size_override("font_size", 15)
	button.add_theme_stylebox_override("normal", style(GOLD if primary else Color("#253240"), 12))
	button.add_theme_stylebox_override("hover", style(WHITE if primary else Color("#405268"), 12))
	button.add_theme_stylebox_override("disabled", style(Color("#202a36"), 12))
	button.add_theme_color_override("font_color", INK if primary else WHITE)
	button.add_theme_color_override("font_hover_color", INK if primary else WHITE)
	button.pressed.connect(callback)
	row.add_child(button)
	return button


func meter(parent: Control, width: int, tint: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(width, 7)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_theme_stylebox_override("fill", style(tint, 0))
	bar.add_theme_stylebox_override("background", style(Color("#364350"), 0))
	parent.add_child(bar)
	return bar


func build_controls() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var left := panel_at(layer, Vector2(18, 18), 261)
	caption(left, "АТАКА", 14, GOLD)
	loadout = caption(left, "", 15, WHITE)
	arm_health = caption(left, "", 14, WHITE)
	attacker_state = caption(left, "", 14, MINT)
	energy = meter(left, 214, MINT)
	var right := panel_at(layer, Vector2(821, 18), 261)
	caption(right, "ЗАЩИТА", 14, RED)
	for part in ZONES:
		var line := HBoxContainer.new()
		right.add_child(line)
		var label := caption(line, ZONES[part], 14, WHITE)
		label.custom_minimum_size.x = 93
		var bar := meter(line, 69, RED)
		bar.max_value = rival.capacity[part]
		health_bars[part] = bar
		health_labels[part] = caption(line, "", 13, WHITE)
	guard_state = caption(right, "", 14, MINT)
	guard_energy = meter(right, 214, MINT)
	var center := VBoxContainer.new()
	center.position = Vector2(318, 12)
	center.custom_minimum_size.x = 464
	center.add_theme_constant_override("separation", 1)
	layer.add_child(center)
	caption(center, "Taste Of Metal", 21, WHITE).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	callout = caption(center, "", 18, GOLD)
	callout.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result = caption(center, "", 15, WHITE)
	result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var row := HBoxContainer.new()
	row.position = Vector2(0, 606)
	row.custom_minimum_size.x = 1100
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	layer.add_child(row)
	action(row, "[1/2] Сборка", func(): select_build(0 if rig.heavy else 1))
	actions.append(action(row, "[Q]  В голову", punch.bind(true), true))
	actions.append(action(row, "[E]  В корпус", punch.bind(false), true))
	actions.append(action(row, "[Z]  По ногам", punch.bind(false, true), true))
	guard_button = action(row, "[B]  Блок", toggle_guard)
	action(row, "[F] Стойки", realign)
	action(row, "[R]  Сброс", reset_pair)
	action(row, "[M] Спарринг", open_sparring)
	action(row, "[Tab] Стенд", switch_stand)


func open_sparring() -> void:
	get_tree().change_scene_to_file("res://scenes/Sparring.tscn")


func switch_stand() -> void:
	get_tree().change_scene_to_file("res://scenes/PhysicsStand.tscn")


# Repeated impacts can push the stationary test dummy out of reach.
func realign() -> void:
	if attacking or rig.disabled or rival.disabled:
		return
	for bot in [rig, rival]:
		var energy_left: float = bot.stamina
		var delay: float = bot.regen_delay
		var guard: bool = bot.guarding
		bot.reset(bot.heavy, bot.hp)
		bot.stamina = energy_left
		bot.regen_delay = delay
		bot.guarding = guard and bot.can_guard()
	zone = &""
	flash = 0


func reset_pair() -> void:
	select_build(int(rig.heavy))


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_1:
				select_build(0)
			KEY_2:
				select_build(1)
			KEY_Q:
				punch(true)
			KEY_E:
				punch(false)
			KEY_Z:
				punch(false, true)
			KEY_B:
				toggle_guard()
			KEY_F:
				realign()
			KEY_R:
				reset_pair()
			KEY_M:
				open_sparring()


func report_energy(robot: Rig, label: Label, bar: ProgressBar) -> void:
	bar.value = robot.stamina
	var mode := "Стамина"
	if robot.overheated:
		mode = "ПЕРЕГРЕВ"
	elif robot.guarding:
		mode = "Блок"
	label.text = "%s   %d%%" % [mode, robot.stamina]
	label.add_theme_color_override("font_color", RED if robot.overheated else MINT)


func _process(_dt: float) -> void:
	for part in health_bars:
		var bar: ProgressBar = health_bars[part]
		bar.value = rival.hp[part]
		health_labels[part].text = "%d / %d" % [bar.value, bar.max_value]
	arm_health.text = "Правая рука   %d / %d" % [rig.hp.ArmR, rig.capacity.ArmR]
	if rig.hp.ArmR > 0 and rig.hp.ArmR * 2 < rig.capacity.ArmR:
		arm_health.text += "  ·  Износ"
	report_energy(rig, attacker_state, energy)
	report_energy(rival, guard_state, guard_energy)
	guard_button.disabled = not rival.can_guard()
	guard_button.text = "[B]  Снять блок" if rival.guarding else "[B]  Блок"
	for button in actions:
		button.disabled = not can_punch()
	if rival.disabled:
		callout.text = "Соперник упал  ·  [R] Сброс"
		if zone != &"" and zone != &"Torso" and rival.hp[zone] == 0:
			callout.text = ZONES[zone] + "  ·  Отрыв  ·  [R] Сброс"
	elif rig.hp.ArmR == 0:
		callout.text = "Потеря руки  ·  [R] Сброс"
	elif zone != &"":
		callout.text = ("Блок  ·  " if blocked else "") + ZONES[zone]
		if rival.hp[zone] == 0:
			callout.text += "  ·  Отрыв"
	elif attacking:
		callout.text = "Удар в голову" if rig.high_target else "Удар в корпус"
		if rig.low_target:
			callout.text = "Удар по ногам"
	else:
		callout.text = "Промах" if rig.clock >= 0 else "Проверка контакта"
	result.text = (
		"%.1f Н·с    /    −%d HP    /    Отдача −%d HP" % [impulse, damage, recoil_damage]
		if zone != &""
		else ""
	)
	update_sparks()


func update_sparks() -> void:
	render_sparks(sparks, flare, impact, effect_impulse, flash)


static func render_sparks(
	sparks: Array[MeshInstance3D], flare: OmniLight3D, impact: Vector3, impulse: float, flash: float
) -> void:
	var power := smoothstep(8., 50., impulse)
	flare.light_energy = (2.5 + 3. * power) * smoothstep(.32, .45, flash)
	for i in sparks.size():
		var spark := sparks[i]
		spark.visible = flash > 0
		if spark.visible:
			var t := .45 - flash
			var angle := i * 2.4
			var speed := (.66 + (i % 5) * .37) * (.8 + .6 * power)
			spark.rotation.z = angle
			spark.global_position = (
				impact
				+ Vector3(-sin(angle), cos(angle), 0.45) * t * speed
				- Vector3.UP * t * t * 2.2
			)
			spark.scale = Vector3.ONE * flash / .45 * (.8 + .55 * power)
