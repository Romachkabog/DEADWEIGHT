extends Node3D

# All geometry is visual. The original ring keeps its colliders and referee bounds.
const STEEL := Color("#283649")
const DARK := Color("#101925")
const INK := Color("#111e2b")
const TEAL := Color("#55d7df")
const AMBER := Color("#ffa332")
const CORAL := Color("#fb5352")
const PAPER := Color("#9cb8c4")
const HALF := Vector2(2.78, 2.36)
var batches := {}
var rails: Array[Node3D] = []
var posts: Array[Node3D] = []


func part(
	parent: Node3D, size: Vector3, at: Vector3, tint: Color, turn := 0., lit := false
) -> void:
	if not batches.has(parent):
		batches[parent] = [[], []]
	batches[parent][int(lit)].append(
		[Transform3D(Basis(Vector3.UP, turn).scaled_local(size), at), tint]
	)


func group() -> Node3D:
	var n := Node3D.new()
	add_child(n)
	return n


func assemble() -> void:
	# Batch the beams, illuminated strips and floor markings by visibility group.
	for parent in batches:
		for channel in 2:
			var pieces: Array = batches[parent][channel]
			if pieces.is_empty():
				continue
			var surface := StandardMaterial3D.new()
			surface.vertex_color_use_as_albedo = true
			if channel:
				surface.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			var mesh := BoxMesh.new()
			mesh.material = surface
			var multi := MultiMesh.new()
			multi.transform_format = MultiMesh.TRANSFORM_3D
			multi.use_colors = true
			multi.mesh = mesh
			multi.instance_count = pieces.size()
			for i in pieces.size():
				multi.set_instance_transform(i, pieces[i][0])
				multi.set_instance_color(i, pieces[i][1])
			var node := MultiMeshInstance3D.new()
			node.multimesh = multi
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(node)
	batches.clear()


func lettering(title: String, at: Vector3, turn: float, pixels: float, color: Color) -> void:
	var label := Label3D.new()
	label.text = title
	label.font_size = 80
	label.pixel_size = pixels
	label.modulate = color
	label.outline_size = 0
	label.position = at
	label.rotation.y = turn
	add_child(label)


func _ready() -> void:
	part(self, Vector3(30, .1, 30), Vector3(0, -1.02, 0), DARK)
	part(self, Vector3(6.45, .45, 5.55), Vector3(0, -.226, 0), Color("#31465a"))
	for i in 32:
		var t := i * TAU / 32.
		var v := Vector3.BACK.rotated(Vector3.UP, t)
		part(self, Vector3(.25, .003, .046), v * 1.24, Color("#576b7b"), t)
		if i % 2 == 0:
			part(self, Vector3(.034, .004, .12), v * 1.09, Color("#77919b"), t)
	for side in [-1, 1]:
		var team := AMBER if side < 0 else CORAL
		part(self, Vector3(.44, .003, 4.66), Vector3(side * 2.54, 0, 0), team.darkened(.36))
		part(self, Vector3(.032, .004, 4.66), Vector3(side * 2.24, 0, 0), team)
		part(self, Vector3(5.58, .004, .036), Vector3(0, 0, side * 2.31), PAPER)
		part(self, Vector3(6.42, .052, .018), Vector3(0, -.1, side * 2.78), TEAL, 0, true)
		for i in 12:
			part(self, Vector3(.10, .004, .29), Vector3(side * 3., 0, (i - 5.5) * .38), AMBER, .5)
		for z in [-1, 1]:
			var post := group()
			posts.append(post)
			post.position = Vector3(side * HALF.x, 0, z * HALF.y)
			part(post, Vector3(.32, 1.9, .32), Vector3.UP * .94, INK)
			part(post, Vector3(.39, 1.32, .39), Vector3.UP * 1.04, team.darkened(.27))
			for height in [.42, 1.64, 1.85]:
				part(post, Vector3(.4, .048, .4), Vector3.UP * height, team, 0, true)
	for i in 4:
		var angle := i * PI * .5
		var rim := group()
		rails.append(rim)
		rim.rotation.y = angle
		rim.position = Vector3.BACK.rotated(Vector3.UP, angle) * (HALF.y if i % 2 == 0 else HALF.x)
		var width := 2. * (HALF.x if i % 2 == 0 else HALF.y)
		for j in 4:
			part(
				rim,
				Vector3(width, .037, .04),
				Vector3.UP * (.37 + .39 * j),
				PAPER if j % 2 else INK
			)
		for x in [-1, 1]:
			part(rim, Vector3(.065, 1.27, .06), Vector3(x * width * .29, .95, 0), STEEL)
		var wall := group()
		wall.rotation.y = angle
		var accent := AMBER if i % 2 else TEAL
		part(wall, Vector3(24, 9, .3), Vector3(0, 3, -11.), INK)
		for j in range(-6, 7):
			var x := 1.8 * j
			part(wall, Vector3(.32, 7, .6), Vector3(x, 2.45, -10.4), STEEL)
			part(
				wall, Vector3(.10, 2.65, .06), Vector3(x, 1.42, -10.), accent.darkened(.38), 0, true
			)
			for h in 5:
				part(wall, Vector3(1.48, .09, .12), Vector3(x + .9, .5 + h * .4, -10.56), STEEL)
		for h in [0., 2.86, 4.32]:
			part(wall, Vector3(22, .16, .24), Vector3(0, h, -9.8), DARK)
			part(wall, Vector3(22, .025, .08), Vector3(0, h + .07, -9.6), accent, 0, true)
		for s in [-1, 1]:
			part(wall, Vector3(3.35, .83, .18), Vector3(s * 4.5, 1.8, -9.5), DARK)
			lettering(
				"D O C K    /    0 7",
				Vector3(s * 4.5, 1.8, -9.39).rotated(Vector3.UP, angle),
				angle,
				.0042,
				accent
			)
			for k in 5:
				part(
					wall,
					Vector3(.49, .20, .1),
					Vector3(s * (3.25 + .62 * k), 3.28, -9.6),
					PAPER,
					0,
					true
				)
	assemble()


func sightline(eye: Vector3) -> void:
	for rail in rails:
		rail.visible = eye.dot(rail.position.normalized()) < rail.position.length() - .19
	for post in posts:
		post.visible = (
			eye.x * signf(post.position.x) < HALF.x - .30
			and eye.z * signf(post.position.z) < HALF.y - .30
		)
