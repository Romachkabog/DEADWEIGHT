extends "res://scripts/BoxerShell.gd"

const B = preload("res://scripts/BalanceConfig.gd")
const COPPER := Color("#b6653d")
const INOX := Color("#cbd5da")
const RUBBER := Color("#13181d")


func _init(red: bool) -> void:
	super(red)


func mount(parent: Node3D, at := Vector3.ZERO, stretch := Vector3.ONE) -> Node3D:
	var frame := Node3D.new()
	parent.add_child(frame)
	frame.position = at
	frame.scale = stretch
	return frame


func dome(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> void:
	var mesh := SphereMesh.new()
	mesh.radial_segments = 16 if polished() else 10
	mesh.rings = 7 if polished() else 4
	attach(parent, mesh, at, color).scale = size


func spar(parent: Node3D, a: Vector3, b: Vector3, w: float, d: float, color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(d, a.distance_to(b), w)
	attach(parent, mesh, (a + b) * .5, color).quaternion = Quaternion(
		Vector3.UP, (b - a).normalized()
	)


func dial(parent: Node3D, at: Vector3, radius: float, color: Color) -> void:
	var pivot := mount(parent, at)
	pivot.rotation.y = PI / 2
	drum(pivot, Vector3.ZERO, radius, .038, FRAME)
	drum(pivot, Vector3(0, 0, .022), radius * .83, .021, color)
	drum(pivot, Vector3(0, 0, .035), radius * .65, .014, DARK)
	drum(pivot, Vector3(0, 0, .043), radius * .36, .012, light)


func chassis(pelvis: Node3D, torso: Node3D, head: Node3D) -> void:
	slot = Kit.CORE
	plate(pelvis, Vector3.ZERO, Vector3(.279, .188, .397), FRAME, .74)
	plate(pelvis, Vector3(.108, .025, 0), Vector3(.108, .146, .204), accent, .54, -.15)
	drum(torso, Vector3(0, -.17, 0), .108, .298, RUBBER, true)
	for j in 3:
		drum(torso, Vector3(0, -.254 + j * .051, 0), .125, .025, STEEL, true)
	drum(torso, Vector3(0, .294, 0), .083, .165, STEEL, true)
	drum(torso, Vector3(0, .325, 0), .093, .027, FRAME, true)
	plate(torso, Vector3(-.011, .254, 0), Vector3(.228, .091, .272), FRAME, 1.22)
	for side in [-1., 1.]:
		spar(
			torso,
			Vector3(-.026, .298, side * .084),
			Vector3(-.04, .179, side * .251),
			.059,
			.117,
			STEEL
		)
	var trunk := mount(torso, Vector3.ZERO, kit.chest() / Vector3(.38, .54, .50))
	drum(trunk, Vector3(0, .174, 0), .086, .623, STEEL)
	plate(trunk, Vector3(-.052, .041, 0), Vector3(.234, .401, .312), FRAME, .71)
	for side in [-1., 1.]:
		spar(
			trunk,
			Vector3(-.04, -.218, .078 * side),
			Vector3(-.084, .119, .201 * side),
			.038,
			.052,
			STEEL
		)
		drum(trunk, Vector3(-.133, .075, .117 * side), .043, .283, DARK, true)
	match kit.models[slot]:
		0:  # Exposed load-bearing truss and a suspended instrument pod.
			for side in [-1., 1.]:
				spar(
					trunk,
					Vector3(.05, -.161, side * .082),
					Vector3(.053, .21, side * .219),
					.056,
					.094,
					enamel
				)
				spar(
					trunk,
					Vector3(.13, -.054, side * .052),
					Vector3(.13, .206, side * .173),
					.022,
					.032,
					BRASS
				)
				bar(
					trunk, Vector3(.013, .199, side * .163), Vector3(.256, .077, .175), enamel, -.14
				)
				for j in 3:
					bar(
						trunk,
						Vector3(.052, .126 - j * .072, side * (.161 - .025 * j)),
						Vector3(.134, .024, .094),
						STEEL
					)
			dial(trunk, Vector3(.136, .072, 0), .103, BRASS)
		1:  # Delta fairing, folded clavicles and illuminated V.
			plate(trunk, Vector3(0, .054, 0), Vector3(.364, .424, .524), enamel, .37, -.08)
			for side in [-1., 1.]:
				spar(
					trunk,
					Vector3(.15, .168, side * .213),
					Vector3(.144, -.055, 0),
					.066,
					.062,
					accent
				)
				spar(
					trunk,
					Vector3(.183, .168, side * .178),
					Vector3(.182, .005, 0),
					.018,
					.013,
					light
				)
				plate(
					trunk,
					Vector3(-.043, .235, .14 * side),
					Vector3(.28, .071, .202),
					INOX,
					.77,
					-.18
				)
		2:  # Boiler, copper bands, gauges and rear exhausts.
			drum(trunk, Vector3(0, .048, 0), .187, .335, enamel, true)
			for j in [-.092, .182]:
				drum(trunk, Vector3(0, j, 0), .196, .03, BRASS, true)
			for side in [-1., 1.]:
				drum(trunk, Vector3(-.114, .094, side * .194), .049, .372, FRAME, true)
				drum(trunk, Vector3(-.114, .277, side * .194), .055, .035, COPPER, true)
				drum(trunk, Vector3(-.114, .292, side * .194), .036, .016, DARK, true)
				drum(trunk, Vector3(.045, .133, side * .185), .063, .206, STEEL, true)
			dial(trunk, Vector3(.178, .069, 0), .115, BRASS)
		3:  # Two separate breastplates with three floating abdominal ribs.
			for side in [-1., 1.]:
				plate(
					trunk,
					Vector3(.018, .135, side * .123),
					Vector3(.37, .215, .257),
					enamel,
					.64,
					-.25
				)
				plate(
					trunk,
					Vector3(-.018, .216, side * .125),
					Vector3(.281, .077, .264),
					FRAME,
					.85,
					-.16
				)
				spar(
					trunk,
					Vector3(.157, .173, .169 * side),
					Vector3(.167, .087, .013 * side),
					.026,
					.041,
					INOX
				)
				bar(trunk, Vector3(.191, .111, side * .1), Vector3(.017, .015, .11), light)
			for j in 3:
				plate(
					trunk,
					Vector3(.064, -.012 - j * .062, 0),
					Vector3(.242, .056, .335 - j * .051),
					accent,
					.75,
					-.24
				)
		4:  # Twin cast housings, louvred radiator and bolted top frame.
			for side in [-1., 1.]:
				bar(trunk, Vector3(.012, .087, side * .162), Vector3(.308, .32, .153), enamel, -.12)
				bar(
					trunk, Vector3(-.019, .246, side * .142), Vector3(.334, .044, .185), FRAME, -.12
				)
				for j in 4:
					drum(trunk, Vector3(.041, .20 - j * .074, .247 * side), .023, .022, BRASS)
					bar(
						trunk,
						Vector3(.171, .195 - j * .053, side * .16),
						Vector3(.029, .02, .095),
						STEEL
					)
			bar(trunk, Vector3(.112, .034, 0), Vector3(.16, .373, .226), DARK)
			for j in 6:
				bar(
					trunk,
					Vector3(.194, .163 - j * .053, 0),
					Vector3(.024, .024, .185),
					COPPER if j % 2 == 0 else STEEL,
					-.3
				)
		5:  # High collar and shield over a vertical light well.
			plate(trunk, Vector3(-.044, .076, 0), Vector3(.316, .423, .509), INOX, .76)
			plate(trunk, Vector3(.072, .058, 0), Vector3(.262, .419, .492), enamel, .47, -.09)
			drum(trunk, Vector3(-.026, .266, 0), .146, .045, accent, true)
			for side in [-1., 1.]:
				spar(
					trunk, Vector3(.177, .19, .143 * side), Vector3(.185, .126, 0), .04, .04, accent
				)
			plate(trunk, Vector3(.189, .066, 0), Vector3(.051, .278, .102), FRAME, .3)
			bar(trunk, Vector3(.213, .087, 0), Vector3(.02, .165, .029), light)
	face(mount(head, Vector3.ZERO, Vector3(.765, .844, .75)))


func arm(upper: Node3D, fore: Node3D, side: float, width: float) -> void:
	var right := int(side > 0)
	slot = Kit.ARM_L + right
	var ratio := width / .137
	var armature := mount(upper, Vector3.ZERO, Vector3(ratio, 1., ratio))
	var gauntlet := mount(fore, Vector3.ZERO, Vector3(ratio, 1., ratio))
	drum(armature, Vector3(0, .172, 0), .089, .16, FRAME)
	drum(armature, Vector3(0, -.175, 0), .074, .136, FRAME)
	drum(armature, Vector3(0, -.175, side * .074), .041, .019, STEEL)
	drum(armature, Vector3.ZERO, .041, .32, RUBBER, true)
	drum(gauntlet, Vector3(0, .041, 0), .046, .29, STEEL, true)
	drum(fore, Vector3(0, -.094, 0), .056, .058, FRAME, true)
	match kit.models[slot]:
		0:  # Tension cables looped over an exposed pulley.
			drum(armature, Vector3(0, .168, side * .086), .078, .035, BRASS)
			drum(armature, Vector3(0, .168, side * .107), .031, .02, FRAME)
			for i in [-1., 1.]:
				spar(
					armature,
					Vector3(.062 * i, .17, .054 * side),
					Vector3(.044 * i, -.126, .04 * side),
					.027,
					.023,
					enamel
				)
				drum(gauntlet, Vector3(.051 * i, .044, 0), .017, .214, COPPER, true)
			drum(gauntlet, Vector3(0, -.026, 0), .076, .046, enamel, true)
		1:  # Swept shoulder and slim splints.
			plate(armature, Vector3(-.018, .183, 0), Vector3(.239, .134, .193), enamel, .52, .33)
			spar(
				armature,
				Vector3(-.056, .205, side * .067),
				Vector3(.024, -.079, side * .052),
				.041,
				.055,
				INOX
			)
			plate(gauntlet, Vector3(0, .058, 0), Vector3(.174, .236, .135), accent, .5, -.13)
			bar(gauntlet, Vector3(.004, .06, .065 * side), Vector3(.024, .158, .014), light, -.14)
		2:  # Hinged actuator shroud and exposed piston.
			bar(armature, Vector3(0, .167, 0), Vector3(.208, .177, .185), enamel, .12)
			drum(armature, Vector3(0, .17, .09 * side), .058, .039, STEEL)
			drum(armature, Vector3(0, .17, .113 * side), .029, .015, DARK)
			drum(armature, Vector3(.017, .004, 0), .067, .157, FRAME, true)
			drum(armature, Vector3(-.047, .015, .034 * side), .023, .21, BRASS, true)
			plate(gauntlet, Vector3(0, .049, 0), Vector3(.143, .19, .139), enamel, .77)
			for j in 3:
				bar(
					gauntlet,
					Vector3(0, .106 - .042 * j, .068 * side),
					Vector3(.074, .015, .02),
					FRAME,
					-.12
				)
		3:  # Recessed rotor with luminous spacing rings.
			dome(armature, Vector3(0, .147, 0), Vector3(.209, .24, .18), accent)
			for i in 3:
				drum(
					armature,
					Vector3(0, .147, side * (.064 + .019 * i)),
					.097 - .024 * i,
					.022,
					[FRAME, light, DARK][i]
				)
			for i in 4:
				drum(armature, Vector3(0, .022 - i * .034, 0), .058, .017, STEEL, true)
			dome(gauntlet, Vector3(0, .05, 0), Vector3(.155, .247, .155), enamel)
			drum(gauntlet, Vector3(0, .011, 0), .077, .018, light, true)
		4:  # Double hydraulic ram, square end caps and safety ribs.
			bar(armature, Vector3(0, .175, 0), Vector3(.203, .159, .16), FRAME)
			for j in 2:
				bar(
					armature,
					Vector3(0, .222 - j * .095, side * .03),
					Vector3(.209, .058, .168),
					enamel
				)
				for k in [-1., 1.]:
					drum(
						armature, Vector3(.066 * k, .222 - j * .095, .119 * side), .016, .016, INOX
					)
			for i in [-1., 1.]:
				drum(armature, Vector3(.046 * i, -.015, 0), .032, .201, STEEL, true)
				drum(gauntlet, Vector3(.044 * i, .045, 0), .032, .18, COPPER, true)
			for i in 3:
				bar(gauntlet, Vector3(0, .132 - .079 * i, 0), Vector3(.148, .033, .142), FRAME)
		5:  # Rounded shell, articulated biceps and porcelain vambrace.
			dome(armature, Vector3(-.014, .166, 0), Vector3(.226, .246, .197), enamel)
			plate(armature, Vector3(0, .092, 0), Vector3(.218, .091, .207), accent, .87)
			dome(armature, Vector3(.027, -.03, 0), Vector3(.134, .202, .139), INOX)
			plate(gauntlet, Vector3(0, .059, 0), Vector3(.16, .233, .158), enamel, .69)
			plate(
				gauntlet,
				Vector3(.027, .051, side * .043),
				Vector3(.111, .207, .089),
				INOX,
				.31,
				.095
			)
			drum(gauntlet, Vector3(0, -.047, 0), .064, .023, accent, true)
	build_fist(fore, side, right)


func build_fist(fore: Node3D, side: float, right: int) -> void:
	slot = Kit.FIST_L + right
	var size := kit.fist_width(right)
	# Wrist and knuckle surfaces share the collider's centre and full width.
	var palm := mount(fore, Vector3(0, -B.LOWER_ARM * .5, 0), Vector3.ONE * size)
	drum(palm, Vector3(0, .46, 0), .33, .27, STEEL, true)
	# Inner curled fingers, thumb and the flexible wrist seal stay visible from the side.
	plate(palm, Vector3(.322, .064, -side * .265), Vector3(.347, .551, .419), accent, .83, -.32)
	for k in 3:
		bar(palm, Vector3(.389, -.171, (k - 1) * .243), Vector3(.157, .261, .216), RUBBER, -.10)
	drum(palm, Vector3(0, .456, 0), .401, .092, FRAME, true)
	match kit.models[slot]:
		0:
			drum(palm, Vector3(0, .199, 0), .346, .445, FRAME, true)
			drum(palm, Vector3(0, -.177, 0), .513, .486, enamel, true)
			drum(palm, Vector3(0, -.437, 0), .475, .122, STEEL, true)
			drum(palm, Vector3(0, -.492, 0), .325, .03, FRAME, true)
		1:
			plate(palm, Vector3(0, .047, 0), Vector3(.956, .87, .945), accent, .60, -.1)
			plate(palm, Vector3(0, -.239, 0), Vector3(.733, .505, .921), enamel, .61)
			drum(palm, Vector3(0, .288, 0), .472, .092, light, true)
		2:
			bar(palm, Vector3(0, .075, 0), Vector3(.756, .684, .898), enamel)
			for j in 4:
				bar(
					palm,
					Vector3(.099, -.323, -.35 + j * .234),
					Vector3(.621, .354, .20),
					BRASS,
					.035
				)
				bar(palm, Vector3(-.24, -.26, -.35 + j * .234), Vector3(.389, .385, .205), FRAME)
		3:
			dome(palm, Vector3(0, -.006, 0), Vector3(.957, .985, 1.02), enamel)
			for j in 2:
				bar(
					palm,
					Vector3(-.068 + j * .19, .007, side * .462),
					Vector3(.087, .534, .043),
					light,
					.3
				)
		4:
			bar(palm, Vector3(0, .19, 0), Vector3(.82, .48, .814), FRAME)
			for j in 2:
				bar(
					palm,
					Vector3(0, -.063 - j * .274, 0),
					Vector3(.928, .23, 1.),
					enamel if j == 0 else STEEL
				)
			for i in [-1., 1.]:
				drum(palm, Vector3(.281 * i, -.07, side * .498), .069, .043, FRAME)
				bar(palm, Vector3(.37 * i, .072, 0), Vector3(.082, .492, .893), BRASS)
		5:
			plate(palm, Vector3.ZERO, Vector3(.82, .953, .92), INOX, 1.09)
			dome(palm, Vector3(0, -.085, .211 * side), Vector3(.975, .78, .62), enamel)
			drum(palm, Vector3(0, -.078, .521 * side), .222, .036, FRAME)
			drum(palm, Vector3(0, -.078, .541 * side), .116, .038, light)
			for k in 3:
				bar(palm, Vector3(.024, -.449, (k - 1) * .23), Vector3(.61, .118, .205), STEEL)


func leg(thigh: Node3D, shin: Node3D, foot: Node3D, side: float, width: float) -> void:
	var right := int(side > 0)
	slot = Kit.LEG_L + right
	var scale_xz := Vector3(width / .158, 1., width / .158)
	var upper := mount(thigh, Vector3.ZERO, scale_xz)
	var lower := mount(shin, Vector3.ZERO, scale_xz)
	drum(upper, Vector3(0, .229, 0), .085, .156, FRAME)
	drum(upper, Vector3(0, .229, side * .08), .049, .016, STEEL)
	drum(upper, Vector3(0, -.243, 0), .085, .186, FRAME)
	drum(upper, Vector3(0, -.243, .094 * side), .053, .019, STEEL)
	drum(upper, Vector3.ZERO, .05, .444, RUBBER, true)
	drum(lower, Vector3(0, -.238, 0), .061, .152, FRAME)
	drum(lower, Vector3.ZERO, .045, .434, STEEL, true)
	drum(lower, Vector3(0, -.176, 0), .061, .042, FRAME, true)
	match kit.models[slot]:
		0:  # Parallel leaf springs.
			for x in [-1., 1.]:
				spar(
					upper,
					Vector3(.069 * x, .196, 0),
					Vector3(.037 * x, -.198, 0),
					.107,
					.026,
					enamel
				)
				for k in 2:
					spar(
						lower,
						Vector3(.074 * x, .158, side * (.04 - .08 * k)),
						Vector3(.024 * x, -.194, side * (.04 - .08 * k)),
						.022,
						.028,
						BRASS
					)
			for j in 3:
				drum(upper, Vector3(0, .072 - j * .052, 0), .074, .023, STEEL, true)
			bar(lower, Vector3(.059, .182, 0), Vector3(.071, .077, .148), enamel, -.18)
		1:  # Swept shank and a narrow, tapered thigh.
			plate(upper, Vector3(.02, .022, 0), Vector3(.159, .345, .174), enamel, .507, -.061)
			plate(lower, Vector3(-.031, .057, 0), Vector3(.171, .28, .134), accent, .44, .142)
			spar(lower, Vector3(.095, .228, 0), Vector3(.033, -.156, 0), .072, .048, enamel)
			spar(
				lower,
				Vector3(.093, .191, .039 * side),
				Vector3(.054, -.039, .039 * side),
				.01,
				.018,
				light
			)
		2:
			plate(upper, Vector3(.003, .051, 0), Vector3(.204, .289, .182), FRAME, .78)
			plate(
				upper, Vector3(.063, .045, .028 * side), Vector3(.117, .246, .14), enamel, .68, -.08
			)
			for i in [-1., 1.]:
				drum(lower, Vector3(-.035, .007, .048 * i), .024, .411, STEEL, true)
				drum(lower, Vector3(-.035, -.086, .048 * i), .034, .201, FRAME, true)
			plate(lower, Vector3(.058, .034, 0), Vector3(.127, .278, .154), enamel, .63)
			drum(lower, Vector3(.049, .193, 0), .065, .169, BRASS)
		3:
			dome(upper, Vector3(.011, .026, 0), Vector3(.205, .401, .186), accent)
			spar(
				upper,
				Vector3(.036, .16, side * .081),
				Vector3(-.012, -.103, side * .078),
				.034,
				.061,
				enamel
			)
			dome(lower, Vector3(-.031, .069, 0), Vector3(.15, .303, .161), FRAME)
			for j in 3:
				plate(
					lower,
					Vector3(.041, .159 - .089 * j, 0),
					Vector3(.172, .127, .198 - .023 * j),
					enamel,
					.66,
					-.16
				)
			drum(lower, Vector3(0, -.162, 0), .069, .029, light, true)
		4:  # Box girder and industrial telescopic strut.
			bar(upper, Vector3(.012, .036, 0), Vector3(.164, .278, .167), enamel)
			bar(upper, Vector3(.018, .029, side * .082), Vector3(.112, .209, .017), FRAME)
			for j in 3:
				bar(
					upper,
					Vector3(.022, .103 - .063 * j, side * .095),
					Vector3(.098, .021, .015),
					BRASS,
					-.23
				)
			drum(lower, Vector3(0, .049, 0), .087, .251, FRAME, true)
			bar(lower, Vector3(.036, .151, 0), Vector3(.187, .143, .184), enamel)
			for j in 3:
				drum(lower, Vector3(0, .024 - j * .061, 0), .093, .031, STEEL, true)
		5:
			plate(upper, Vector3(.015, .021, 0), Vector3(.214, .334, .189), INOX, .77)
			dome(upper, Vector3(.033, .06, side * .053), Vector3(.182, .282, .122), enamel)
			plate(lower, Vector3(.009, .001, 0), Vector3(.214, .367, .186), enamel, .52, -.082)
			dome(lower, Vector3(.063, .185, 0), Vector3(.135, .192, .189), accent)
			spar(lower, Vector3(.115, .131, 0), Vector3(.061, -.113, 0), .037, .028, INOX)
	build_boot(foot, side, right)


func build_boot(foot: Node3D, side: float, right: int) -> void:
	slot = Kit.FOOT_L + right
	var factor := kit.boot(right)
	var shoe := mount(foot, Vector3.ZERO, Vector3(factor, 1., factor))
	bar(shoe, Vector3(-.05, -.012, 0), Vector3(.213, .065, .141), RUBBER)
	match kit.models[slot]:
		0:
			for z in [-1., 1.]:
				bar(shoe, Vector3(0, -.041, .083 * z), Vector3(.373, .038, .058), FRAME)
				bar(shoe, Vector3(.106, -.004, .081 * z), Vector3(.157, .071, .07), enamel, -.26)
			bar(shoe, Vector3(-.144, .008, 0), Vector3(.064, .074, .174), STEEL)
		1:
			plate(shoe, Vector3(0, -.04, 0), Vector3(.368, .039, .239), FRAME, 1.05)
			dome(shoe, Vector3(.04, .003, 0), Vector3(.291, .102, .204), accent)
			bar(shoe, Vector3(.089, .035, 0), Vector3(.172, .036, .088), enamel, -.27)
		2:
			for j in 5:
				bar(shoe, Vector3(-.15 + j * .075, -.039, 0), Vector3(.064, .043, .228), FRAME)
			bar(shoe, Vector3(.098, .014, 0), Vector3(.154, .071, .218), enamel, -.11)
			bar(shoe, Vector3(-.128, .01, 0), Vector3(.095, .064, .194), STEEL)
		3:
			plate(shoe, Vector3(0, -.04, 0), Vector3(.367, .039, .239), FRAME, 1.05)
			plate(shoe, Vector3(.032, .009, 0), Vector3(.267, .092, .192), enamel, 1.12, -.17)
			bar(shoe, Vector3(.028, -.005, side * .106), Vector3(.192, .018, .02), light, -.05)
			drum(shoe, Vector3(-.123, .01, 0), .05, .17, accent)
		4:
			for x in [-1., 1.]:
				bar(shoe, Vector3(.124 * x, -.029, 0), Vector3(.131, .061, .247), FRAME)
				bar(shoe, Vector3(.117 * x, .022, 0), Vector3(.118, .058, .24), enamel)
				drum(shoe, Vector3(.117 * x, .019, .119 * side), .024, .02, BRASS)
			bar(shoe, Vector3(.179, -.003, 0), Vector3(.022, .068, .236), STEEL)
		5:
			bar(shoe, Vector3(0, -.038, 0), Vector3(.368, .044, .229), FRAME)
			plate(shoe, Vector3(.023, .011, 0), Vector3(.297, .104, .198), accent, 1.12)
			for j in 3:
				plate(
					shoe,
					Vector3(.139 - .055 * j, .004 + .025 * j, 0),
					Vector3(.074, .073, .224 - .012 * j),
					enamel,
					1.01,
					-.16
				)
