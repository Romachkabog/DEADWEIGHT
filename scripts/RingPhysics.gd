extends Node3D

# The pin joints hold adjacent capsule ends together. Each turnbuckle
# can pay out along the line under tension, so links can sag in 3D.
const B = preload("res://scripts/BalanceConfig.gd")
const Rig = preload("res://scripts/ActiveRig.gd")
const MASK = Rig.GOLD_LAYER | Rig.RED_LAYER | Rig.DEBRIS_LAYER
const N = B.ROPE_LINKS
var lines: Array[Span] = []
var pads: Array[RigidBody3D] = []
var corners := PackedVector3Array()
var rubber := PhysicsMaterial.new()


class Span:
	var links: Array[RigidBody3D] = []
	var ends: Array[RigidBody3D] = []
	var start: Vector3
	var segment: Vector3
	var axis: Vector3
	var active := false
	var quiet := 0

	func rest(i: int) -> Vector3:
		return start + segment * (N * i)

	func reset() -> void:
		for i in 2:
			settle(ends[i], rest(i))
		for i in N:
			settle(links[i], start + segment * (i + .5))
		active = false
		quiet = 0

	static func settle(body: RigidBody3D, at: Vector3) -> void:
		body.transform = Transform3D(Basis.IDENTITY, at)
		body.linear_velocity = Vector3.ZERO
		body.angular_velocity = Vector3.ZERO
		body.sleeping = true

	func tick() -> void:
		# Applying a constant pull to an unloaded line would keep an entire
		# Jolt island awake. Wake the tensioners on first displacement.
		if not active and ends[0].sleeping and ends[1].sleeping:
			return
		var loaded := false
		for i in N:
			var body := links[i]
			if (
				body.linear_velocity.length_squared() > .0004
				or body.position.distance_squared_to(start + segment * (i + .5)) > .000004
			):
				loaded = true
				break
		if loaded:
			active = true
			quiet = 0
		elif not active:
			return
		else:
			quiet += 1
			if quiet >= 6:
				reset()
				return
		for i in 2:
			var end := ends[i]
			var pull := axis * (2 * i - 1)
			var stretch: float = (rest(i) - end.position).dot(pull)
			var load: float = (
				B.ROPE_TENSION
				+ B.ROPE_SPRING * stretch
				- B.ROPE_DAMPING * end.linear_velocity.dot(pull)
			)
			end.apply_central_force(pull * load)

	func points() -> PackedVector3Array:
		var result := PackedVector3Array()
		for body in links:
			result.append(body.transform * (-.5 * segment))
		result.append(links.back().transform * (.5 * segment))
		return result


static func corner_at(index: int) -> Vector3:
	return Vector3(
		B.POST_OFFSET.x * (-1 if index < 2 else 1),
		0,
		B.POST_OFFSET.y * (-1 if index % 2 == 0 else 1)
	)


static func normal(side: int) -> Vector3:
	return Vector3.BACK.rotated(Vector3.UP, side * PI * .5).round()


static func distance(side: int) -> float:
	return B.POST_OFFSET.y if side % 2 == 0 else B.POST_OFFSET.x


static func anchor(side: int, row: int, end: int) -> Vector3:
	var out := normal(side)
	var axis := Vector3.UP.cross(out)
	return (
		out * distance(side)
		+ Vector3.UP * B.ROPE_HEIGHTS[row]
		+ axis * (2 * end - 1) * distance(side + 1)
	)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	rubber.friction = B.ROPE_FRICTION
	for i in 4:
		var corner := corner_at(i)
		corners.append(corner)
		var post := StaticBody3D.new()
		post.position = corner + Vector3.UP * (B.POST_HEIGHT * .5)
		post.collision_layer = B.RAIL_LAYER
		post.collision_mask = MASK
		add_child(post)
		box(post, B.POST_WIDTH, B.POST_HEIGHT)
		var pad := mass_at(corner + Vector3.UP * B.PAD_Y, B.PAD_MASS)
		pad.axis_lock_linear_y = true
		pad.lock_rotation = true
		box(pad, B.PAD_WIDTH, B.PAD_HEIGHT)
		pads.append(pad)
	for side in 4:
		for row in B.ROPE_HEIGHTS.size():
			build_span(side, row)
	reset()


func box(body: PhysicsBody3D, width: float, height: float) -> void:
	var shape := CollisionShape3D.new()
	var block := BoxShape3D.new()
	block.size = Vector3(width, height, width)
	shape.shape = block
	body.add_child(shape)


func mass_at(at: Vector3, kg: float) -> RigidBody3D:
	var body := RigidBody3D.new()
	body.position = at
	body.mass = kg
	body.collision_layer = B.RAIL_LAYER
	body.collision_mask = MASK
	body.gravity_scale = 0.
	body.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	body.linear_damp = B.ROPE_DRAG
	body.angular_damp = 8.
	body.physics_material_override = rubber
	add_child(body)
	return body


func pin(a: RigidBody3D, b: RigidBody3D, at: Vector3) -> void:
	var joint := PinJoint3D.new()
	joint.position = at
	joint.node_a = a.get_path()
	joint.node_b = b.get_path()
	add_child(joint)


func build_span(side: int, row: int) -> void:
	var line := Span.new()
	lines.append(line)
	line.start = anchor(side, row, 0)
	line.segment = (anchor(side, row, 1) - line.start) / N
	var axis := line.segment.normalized()
	line.axis = axis
	for i in 2:
		var end := mass_at(line.rest(i), B.ROPE_SLIDER_MASS)
		end.collision_layer = 0
		end.collision_mask = 0
		end.lock_rotation = true
		end.axis_lock_linear_y = true
		end.axis_lock_linear_x = axis.x == 0.
		end.axis_lock_linear_z = axis.z == 0.
		var shape := CollisionShape3D.new()
		shape.shape = SphereShape3D.new()
		shape.shape.radius = .035
		end.add_child(shape)
		line.ends.append(end)
	var capsule := CapsuleShape3D.new()
	capsule.radius = B.ROPE_RADIUS
	capsule.height = line.segment.length() + 2. * B.ROPE_RADIUS
	var prev := line.ends[0]
	for k in N:
		var body := mass_at(
			line.start + line.segment * (k + .5), B.ROPE_MASS_PER_M * line.segment.length()
		)
		# Adjacent heights can stack under a fall. Parallel rows use
		# alternating bits; perpendicular spans never snag at their pins.
		var bit := 32 if axis.x != 0 else 128
		body.collision_layer |= bit << (row % 2)
		body.collision_mask |= bit << (1 - row % 2)
		var shape := CollisionShape3D.new()
		shape.shape = capsule
		shape.quaternion = Quaternion(Vector3.UP, axis)
		body.add_child(shape)
		line.links.append(body)
		pin(prev, body, line.start + line.segment * k)
		prev = body
	pin(prev, line.ends[1], line.rest(1))


func reset() -> void:
	for line in lines:
		line.reset()
	for i in pads.size():
		Span.settle(pads[i], corners[i] + Vector3.UP * B.PAD_Y)


func _physics_process(_dt: float) -> void:
	for line in lines:
		line.tick()
	for i in pads.size():
		var pad := pads[i]
		if pad.sleeping:
			continue
		var delta := corners[i] + Vector3.UP * B.PAD_Y - pad.position
		if delta.length_squared() < 1.e-8 and pad.linear_velocity.length_squared() < 1.e-6:
			continue
		pad.apply_central_force(B.PAD_STIFFNESS * delta - B.PAD_DAMPING * pad.linear_velocity)


# Sparse world-space shape, also used when seeking on the replay timeline.
# Capture a contact even on the first tick before the tensioner wakes.
func snapshot() -> Dictionary:
	var state := {}
	for i in lines.size():
		var line := lines[i]
		if line.active or not line.ends[0].sleeping:
			var points := line.points()
			for k in points.size():
				if points[k].distance_squared_to(line.start + line.segment * k) > .000001:
					state[i] = points
					break
	for i in pads.size():
		var shift := pads[i].position - corners[i] - Vector3.UP * B.PAD_Y
		if shift.length_squared() > .000001:
			state[lines.size() + i] = shift
	return state
