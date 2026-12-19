extends Node3D

# Both venues and the replay draw exactly the same links. Hiding a foreground
# rail only affects this node, never the collision bodies or recorded geometry.
const Layout = preload("res://scripts/RingPhysics.gd")
const B = Layout.B
const ROWS := 4
const N := B.ROPE_LINKS
const STEEL := Color("#263449")
const INK := Color("#101b2c")
const LIGHT := Color("#ccdde3")
const GOLD := Color("#ffa832")
const RED := Color("#f45753")
var rails: Array[MultiMeshInstance3D] = []
var posts: Array[Node3D] = []
var cushions: Array[Node3D] = []
var rest: Array[PackedVector3Array] = []
var moved := [false, false, false, false]


func _ready() -> void:
	var cord := CylinderMesh.new()
	cord.height = 1.
	cord.top_radius = .5
	cord.bottom_radius = .5
	cord.radial_segments = 10
	cord.rings = 0
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = .68
	cord.material = mat
	for side in 4:
		var rail := MultiMeshInstance3D.new()
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_colors = true
		batch.mesh = cord
		# Each row has an end sleeve on either side. Two vertical ties.
		batch.instance_count = ROWS * (N + 2) + 2 * (ROWS - 1)
		rail.multimesh = batch
		rail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(rail)
		rails.append(rail)
		for row in ROWS:
			var points := PackedVector3Array()
			for k in N + 1:
				points.append(
					Layout.anchor(side, row, 0).lerp(Layout.anchor(side, row, 1), float(k) / N)
				)
			rest.append(points)
		build_post(side)
		draw_side(side, {}, {}, 0.)


func block(parent: Node3D, y: float, width: float, height: float, tint: Color) -> void:
	var piece := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = Vector3(width, height, width)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = tint
	shape.material = paint
	piece.mesh = shape
	piece.position.y = y
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(piece)


func build_post(index: int) -> void:
	var team := GOLD if index < 2 else RED
	var post := Node3D.new()
	post.position = Layout.corner_at(index)
	add_child(post)
	posts.append(post)
	block(post, B.POST_HEIGHT / 2, B.POST_WIDTH, B.POST_HEIGHT, STEEL)
	block(post, .055, .38, .11, INK)
	block(post, B.POST_HEIGHT - .045, .27, .09, team)
	var pad := Node3D.new()
	pad.position.y = B.PAD_Y
	post.add_child(pad)
	cushions.append(pad)
	var h := B.PAD_HEIGHT / 3
	var w := B.PAD_WIDTH
	block(pad, 0., w - .012, B.PAD_HEIGHT, INK)
	for i in [-1, 0, 1]:
		block(pad, i * h, w, h - .017, team.darkened(.24 if i == 0 else .19))
	for sign_y in [-1, 1]:
		block(pad, sign_y * (B.PAD_HEIGHT / 2 - .078), w + .004, .081, INK)
		block(pad, sign_y * (B.PAD_HEIGHT / 2 - .08), w + .006, .021, team)


func strand(multi: MultiMesh, id: int, a: Vector3, b: Vector3, width: float, color: Color) -> void:
	var delta := b - a
	var basis := Basis(Quaternion(Vector3.UP, delta.normalized()))
	basis = basis.scaled_local(Vector3(width, delta.length() + .018, width))
	multi.set_instance_transform(id, Transform3D(basis, (a + b) * .5))
	multi.set_instance_color(id, color)


func draw_side(side: int, state: Dictionary, next: Dictionary, t: float) -> void:
	var batch := rails[side].multimesh
	var id := 0
	var previous := PackedVector3Array()
	for row in ROWS:
		var key := side * ROWS + row
		var points: PackedVector3Array = state.get(key, rest[key])
		if t > 0 and (state.has(key) or next.has(key)):
			# Seeking must never modify the tape or the unloaded geometry.
			points = points.duplicate()
			var end: PackedVector3Array = next.get(key, rest[key])
			for i in N + 1:
				points[i] = points[i].lerp(end[i], t)
		for i in N:
			strand(
				batch, id, points[i], points[i + 1], 2 * B.ROPE_RADIUS, LIGHT if row % 2 else INK
			)
			id += 1
		for i in [0, N]:
			var p := points[i]
			var dir: Vector3 = (points[1 if i == 0 else N - 1] - p).normalized()
			strand(batch, id, p + dir * .19, p + dir * .46, .094, GOLD if p.x < 0 else RED)
			id += 1
		if row > 0:
			for i in [N / 4, 3 * N / 4]:
				strand(batch, id, previous[i], points[i], .047, STEEL)
				id += 1
		previous = points


func display(state: Dictionary, next: Dictionary = {}, t := 0.) -> void:
	for side in 4:
		var active := false
		for row in ROWS:
			var key := side * ROWS + row
			if state.has(key) or next.has(key):
				active = true
				break
		if active or moved[side]:
			draw_side(side, state, next, t)
		moved[side] = active
		var pad_key := rest.size() + side
		var offset: Vector3 = state.get(pad_key, Vector3.ZERO)
		cushions[side].position = (
			Vector3.UP * B.PAD_Y + offset.lerp(next.get(pad_key, Vector3.ZERO), t)
		)


func sightline(eye: Vector3) -> void:
	for i in 4:
		rails[i].visible = eye.dot(Layout.normal(i)) < Layout.distance(i) - .20
		var corner := posts[i].position
		posts[i].visible = (
			eye.x * signf(corner.x) < B.POST_OFFSET.x - .32
			and eye.z * signf(corner.z) < B.POST_OFFSET.y - .32
		)
