extends RefCounted

# Local +X faces the other fighter. Each panel stays on its own physical link.
const Kit = preload("res://scripts/RobotKit.gd")
var kit: Kit
var slot := 0
const BRASS := Color("#af7243")
const TITANIUM := Color("#a6bac5")
const FRAME := Color("#202834")
const STEEL := Color("#82909b")
const DARK := Color("#0c1118")
const TRIM := Color("#e5dbbf")
var enamel: Color
var accent: Color
var light: Color
var materials := {}


func _init(opponent: bool) -> void:
	enamel = Color("#be3b31") if opponent else Color("#e38524")
	accent = Color("#d5d9d4") if opponent else Color("#283c48")
	light = Color("#ffb35b") if opponent else Color("#60f6ff")


func polished() -> bool:
	return kit != null and kit.models[slot] % 2 == 1


func attach(parent: Node3D, mesh: Mesh, pos: Vector3, color: Color) -> MeshInstance3D:
	var high := polished()
	if kit and color == enamel:
		color = color.lightened(0.10) if high else color.darkened(0.23)
	var key := Vector2i(color.to_rgba32(), int(high))
	if not materials.has(key):
		var paint := StandardMaterial3D.new()
		paint.albedo_color = color
		paint.metallic = 0.62 if color in [STEEL, FRAME] else 0.23
		paint.roughness = 0.28 if high else 0.56
		if kit and color != light:
			paint.metallic = 0.65 if color in [STEEL, FRAME, TITANIUM, BRASS] else 0.37
			if high and color == accent:
				paint.albedo_color = TITANIUM
		if color == light:
			paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		materials[key] = paint
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.set_meta("slot", slot)
	node.material_override = materials[key]
	node.position = pos
	parent.add_child(node)
	return node


func bar(parent: Node3D, pos: Vector3, size: Vector3, color: Color, tilt := 0.0) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	attach(parent, mesh, pos, color).rotation.z = tilt


func drum(
	parent: Node3D, pos: Vector3, radius: float, length: float, color: Color, vertical := false
) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	mesh.radial_segments = 12
	var node := attach(parent, mesh, pos, color)
	if not vertical:
		node.rotation.x = PI / 2


# Chamfered armour with independent top and bottom widths.
func plate(
	parent: Node3D, pos: Vector3, size: Vector3, color: Color, base := 0.8, tilt := 0.0
) -> void:
	var mesh := CylinderMesh.new()
	mesh.radial_segments = 20 if polished() else 8
	mesh.top_radius = 0.54
	mesh.bottom_radius = 0.54 * base
	mesh.height = 1.0
	mesh.rings = 0
	var node := attach(parent, mesh, pos, color)
	node.transform = Transform3D(
		Basis(Vector3.BACK, tilt) * Basis.from_scale(size) * Basis(Vector3.UP, PI / 8), pos
	)


func chassis(pelvis: Node3D, torso: Node3D, head: Node3D) -> void:
	slot = Kit.CORE
	plate(pelvis, Vector3.ZERO, Vector3(.38, .20, .58), FRAME)
	plate(pelvis, Vector3(.16, .01, 0), Vector3(.12, .16, .29), accent, .66)
	drum(torso, Vector3(0, -.17, 0), .146, .3, DARK, true)
	for i in 3:
		drum(torso, Vector3(0, -.25 + i * .065, 0), .168, .038, STEEL, true)
	plate(torso, Vector3(0, .07, 0), Vector3(.445, .39, .69), FRAME, .61)
	plate(torso, Vector3(-.174, .115, 0), Vector3(.16, .35, .47), accent, .8)
	drum(torso, Vector3(0, .29, 0), .115, .17, STEEL, true)
	for side in [-1, 1]:
		plate(torso, Vector3(.136, .129, .163 * side), Vector3(.225, .247, .346), enamel, .76, -.16)
		bar(torso, Vector3(.238, .166, side * .138), Vector3(.024, .043, .19), accent, -.16)
		bar(torso, Vector3(.246, .161, side * .135), Vector3(.018, .012, .132), light, -.16)
		bar(torso, Vector3(.025, -.104, side * .177), Vector3(.086, .26, .073), FRAME)
		drum(torso, Vector3(0, .18, side * .36), .105, .18, STEEL)
		for j in 3:
			bar(torso, Vector3(-.257, .19 - j * .055, side * .105), Vector3(.02, .022, .14), DARK)
	plate(torso, Vector3(.20, -.015, 0), Vector3(.08, .174, .26), DARK, .62)
	for i in 3:
		bar(torso, Vector3(.245, .039 - .045 * i, 0), Vector3(.019, .02, .178 - .022 * i), STEEL)
	face(head)


func face(head: Node3D) -> void:
	slot = Kit.HEAD
	plate(head, Vector3(-.02, .024, 0), Vector3(.35, .25, .362), FRAME, .84)
	plate(head, Vector3(-.01, .108, 0), Vector3(.32, .107, .345), enamel, 1.12, -.06)
	plate(head, Vector3(.105, -.077, 0), Vector3(.175, .145, .27), accent, .75, .13)
	bar(head, Vector3(.152, .028, 0), Vector3(.059, .076, .305), DARK)
	for side in [-1, 1]:
		bar(head, Vector3(.186, .029, .081 * side), Vector3(.014, .032, .108), light)
		drum(head, Vector3(-.038, .015, side * .17), .091, .046, FRAME)
		drum(head, Vector3(-.038, .015, side * .198), .061, .014, STEEL)
		for i in 2:
			bar(head, Vector3(.197, -.054 - i * .034, side * .047), Vector3(.02, .014, .078), DARK)
	bar(head, Vector3(.076, .124, 0), Vector3(.13, .092, .073), accent, -.06)
	bar(head, Vector3(.181, .002, 0), Vector3(.045, .089, .041), STEEL)

	if kit:
		var model: int = kit.models[Kit.HEAD]
		if model == 4:
			# Baron: cast moustache and a bolted derby hat.
			drum(head, Vector3(0, .17, 0), .26, .035, DARK, true)
			drum(head, Vector3(0, .225, 0), .177, .105, FRAME, true)
			drum(head, Vector3(0, .198, 0), .181, .026, BRASS, true)
			for side in [-1, 1]:
				var wing := BoxMesh.new()
				wing.size = Vector3(.04, .045, .16)
				attach(head, wing, Vector3(.222, -.06, side * .079), BRASS).rotation.x = side * .19
				drum(head, Vector3(.223, -.053, side * .156), .032, .04, BRASS)
		elif model == 0:
			bar(head, Vector3(.188, .03, 0), Vector3(.049, .098, .32), DARK)
			bar(head, Vector3(.217, .03, 0), Vector3(.013, .052, .082), light)
			drum(head, Vector3(-.10, .164, -.114), .014, .18, STEEL, true)
		elif model == 1:
			plate(head, Vector3(-.061, .144, 0), Vector3(.33, .077, .29), accent, .74, -.22)
			bar(head, Vector3(.19, .03, 0), Vector3(.02, .016, .308), light)
		elif model == 3:
			plate(head, Vector3(.126, -.079, 0), Vector3(.175, .151, .30), FRAME, .55, .16)
			bar(head, Vector3(.19, .03, 0), Vector3(.023, .042, .31), light)
		elif model == 5:
			plate(head, Vector3(-.032, .067, 0), Vector3(.396, .22, .435), accent, 1.08, -.14)
			bar(head, Vector3(.177, .024, 0), Vector3(.052, .073, .374), DARK)
			bar(head, Vector3(.21, .024, 0), Vector3(.015, .021, .309), light)
		else:
			for side in [-1, 1]:
				bar(head, Vector3(.18, .086, .093 * side), Vector3(.09, .041, .19), STEEL, -.09)
				drum(head, Vector3(-.038, .015, side * .216), .042, .016, BRASS)


func arm(upper: Node3D, fore: Node3D, side: float, width: float) -> void:
	slot = Kit.ARM_L + int(side > 0)
	var scale_factor := width / .2
	drum(upper, Vector3.ZERO, .073 * scale_factor, .41, FRAME, true)
	drum(upper, Vector3(0, .20, 0), .142 * scale_factor, width + .048, DARK)
	plate(upper, Vector3(0, .206, 0), Vector3(.358, .249, .287) * scale_factor, enamel, 1.12, .24)
	drum(upper, Vector3(0, .175, side * width * .77), width * .485, .038, accent)
	drum(upper, Vector3(0, .175, side * width * .88), width * .265, .017, DARK)
	drum(upper, Vector3(0, .175, side * width * .93), width * .125, .018, STEEL)
	for i in 0 if polished() else 6:
		var angle := TAU * i / 6.0
		drum(
			upper,
			Vector3(
				cos(angle) * width * .36,
				.175 + sin(angle) * width * .36,
				side * (width * .77 + .02)
			),
			.009,
			.012,
			STEEL
		)
	bar(upper, Vector3(0, .31, side * width * .69), Vector3(.14, .02, .027), TRIM, .24)
	for sign_x in [-1, 1]:
		drum(upper, Vector3(.073 * sign_x, -.046, side * .044), .024, .213, STEEL, true)
	drum(upper, Vector3(0, -.21, 0), .104, width + .037, FRAME)
	drum(upper, Vector3(0, -.21, 0), .059, width + .05, STEEL)
	plate(fore, Vector3(0, .096, 0), Vector3(width, .237, width), accent, 1.12)
	drum(fore, Vector3(0, .012, 0), width * .587, .052, STEEL, true)
	drum(fore, Vector3(0, -.045, 0), width * .51, .091, DARK, true)
	slot = Kit.FIST_L + int(side > 0)
	plate(
		fore, Vector3(0, -.177, 0), Vector3(width * 1.35, width * 1.22, width * 1.32), enamel, .94
	)
	for i in 1 if polished() else 3:
		bar(fore, Vector3(0, -.14 - i * .038, side * width * .68), Vector3(.114, .018, .02), FRAME)
	for i in 4:
		var z := (i - 1.5) * width * .299
		bar(
			fore,
			Vector3(width * .117, -.183 - width * .54, z),
			Vector3(width * .78, width * .34, width * .263),
			FRAME
		)
		bar(
			fore,
			Vector3(-width * .33, -.18 - width * .462, z),
			Vector3(width * .32, width * .455, width * .259),
			STEEL
		)
	plate(
		fore,
		Vector3(width * .52, -.168, -side * width * .38),
		Vector3(.106, .152, .108),
		accent,
		.81,
		-.32
	)


func leg(thigh: Node3D, shin: Node3D, foot: Node3D, side: float, width: float) -> void:
	slot = Kit.LEG_L + int(side > 0)
	plate(thigh, Vector3(0, .05, 0), Vector3(width * 1.25, .354, width * 1.18), FRAME, .68)
	plate(
		thigh, Vector3(.07, .025, side * width * .235), Vector3(.14, .241, width * .88), accent, .68
	)
	drum(thigh, Vector3(0, -.245, 0), .108, width + .06, DARK)
	drum(thigh, Vector3(0, -.245, 0), .059, width + .076, STEEL)
	plate(shin, Vector3(.078, .209, 0), Vector3(.13, .163, width * 1.08), enamel, .83, .09)
	for sign_z in [-1, 1]:
		drum(shin, Vector3(-.032, 0, sign_z * width * .327), .031, .453, STEEL, true)
		drum(shin, Vector3(-.032, -.089, sign_z * width * .327), .044, .219, FRAME, true)
	plate(shin, Vector3(.044, -.026, 0), Vector3(.133, .318, width), accent, .74)
	for i in 3:
		bar(
			shin,
			Vector3(.043, .047 - i * .042, side * width * .49),
			Vector3(.093, .016, .02),
			STEEL,
			-.16
		)
	drum(shin, Vector3(0, -.232, 0), .072, width + .01, FRAME)
	slot = Kit.FOOT_L + int(side > 0)
	bar(foot, Vector3(0, -.039, 0), Vector3(.38, .042, .25), DARK)
	plate(foot, Vector3(0, .01, 0), Vector3(.324, .11, .211), FRAME, 1.16)
	plate(foot, Vector3(.114, .022, 0), Vector3(.143, .088, .25), enamel, 1.04, -.15)
