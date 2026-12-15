extends Node3D
const B = preload("res://scripts/BalanceConfig.gd")
const Style = preload("res://scripts/RobotRig.gd")

enum Phase { STANDING, FALLING, DOWN, RISING, RECOVERED }

var phase := Phase.STANDING
var phase_time := 0.0
var stable_time := 0.0
var recovery_time := 0.0
var center_xz := Vector2.ZERO
var speed_xz := Vector2.ZERO
var capture := Vector2.ZERO
var support := PackedVector2Array()
var balanced := false
var peak_roll := 0.0
var push := 0.0
var pushed := false
var total_mass := 0.0
var waist: Generic6DOFJoint3D
var heavy := false
var clock := -1.0
var step_clock := -1.0
var step_length := 0.0
var foot_x := 0.0
var trigger_time := -1.0
var stepped: bool:
	get:
		return trigger_time >= 0
var rear_foot: RigidBody3D
var landed := false
var lifted := false
var com_x: float:
	get:
		return center_xz.x
var peak := 0.0
var predicted: float:
	get:
		return capture.x
var velocity: float:
	get:
		return speed_xz.x
var edge := 0.0
var start_x := 0.0
var bodies: Array[RigidBody3D] = []
var motors: Array[HingeJoint3D] = []
var targets := {}
var pelvis: RigidBody3D
var torso: RigidBody3D
var forward_foot: RigidBody3D


func _ready() -> void:
	reset(false)


func box(parent: Node3D, size: Vector3, color: Color, offset := Vector3.ZERO) -> void:
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	mesh.mesh.size = size
	mesh.position = offset
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	mesh.material_override = paint
	parent.add_child(mesh)


func hub(parent: Node3D, at: Vector3, radius: float, length: float, color: Color) -> void:
	var mesh := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius
	cylinder.height = length
	cylinder.radial_segments = 12
	mesh.mesh = cylinder
	mesh.rotation.x = PI / 2
	mesh.position = at
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	mesh.material_override = paint
	parent.add_child(mesh)


func body(id: String, kg: float, pos: Vector3, size: Vector3, color: Color) -> RigidBody3D:
	var part := RigidBody3D.new()
	part.name = id
	part.mass = kg
	part.inertia = Vector3.ONE * kg * B.ROTOR_INERTIA_PER_KG
	part.position = pos
	part.rotation.z = targets[id]
	part.can_sleep = false
	part.linear_damp = B.LINEAR_DAMP
	part.angular_damp = B.ANGULAR_DAMP
	part.collision_layer = 2
	part.collision_mask = 1
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	part.add_child(shape)
	box(part, size, color)
	add_child(part)
	bodies.append(part)
	return part


func connect_parts(
	a: RigidBody3D, b: RigidBody3D, anchor: Vector3, low: float, high: float
) -> void:
	var hinge := HingeJoint3D.new()
	hinge.position = anchor
	# Jolt measures angle A minus B, with zero at the assembled pose.
	var rest := b.rotation.z - a.rotation.z
	hinge.set_param(HingeJoint3D.PARAM_LIMIT_LOWER, rest - high)
	hinge.set_param(HingeJoint3D.PARAM_LIMIT_UPPER, rest - low)
	hinge.set_flag(HingeJoint3D.FLAG_USE_LIMIT, true)
	hinge.set_flag(HingeJoint3D.FLAG_ENABLE_MOTOR, true)
	hinge.set_param(HingeJoint3D.PARAM_MOTOR_MAX_IMPULSE, B.DRIVE_LIMIT)
	hinge.node_a = a.get_path()
	hinge.node_b = b.get_path()
	add_child(hinge)
	motors.append(hinge)


func build_waist(anchor: Vector3) -> void:
	waist = Generic6DOFJoint3D.new()
	waist.position = anchor
	waist.node_a = pelvis.get_path()
	waist.node_b = torso.get_path()
	for axis in ["x", "y", "z"]:
		waist.set("angular_limit_%s/lower_angle" % axis, -0.6)
		waist.set("angular_limit_%s/upper_angle" % axis, 0.6)
		waist.set("angular_motor_%s/enabled" % axis, true)
		waist.set("angular_drive_%s/torque_limit" % axis, B.WAIST_TORQUE)
	add_child(waist)


func drive_waist(reach: float) -> void:
	var target := Basis.from_euler(
		Vector3(
			clampf(-pelvis.basis.y.z * 1.1, -B.COUNTER_LEAN, B.COUNTER_LEAN),
			B.TWIST * reach,
			targets["Torso"]
		)
	)
	var rotation_error := (target * torso.basis.inverse() * pelvis.basis).get_rotation_quaternion()
	var command := (
		-2.0
		* B.DRIVE_GAIN
		* Vector3(rotation_error.x, rotation_error.y, rotation_error.z)
		* signf(rotation_error.w)
	)
	waist.set("angular_motor_x/target_velocity", command.x)
	waist.set("angular_motor_y/target_velocity", command.y)
	waist.set("angular_motor_z/target_velocity", command.z)


func down(angle: float, length: float) -> Vector3:
	return Vector3(sin(angle), -cos(angle), 0) * length


func build_side(side: String, sign_z: float) -> void:
	var arm_mass := B.ARM_HEAVY if heavy else B.ARM_MEDIUM
	var leg_mass := B.LEG_LIGHT if heavy else B.LEG_MEDIUM
	var width := 0.27 if heavy else 0.2
	var depth := 0.16 if heavy else 0.22
	var shoulder := torso.position + Vector3(0, 0.18, sign_z * 0.48)
	var elbow := shoulder + down(targets["Arm" + side], 0.42)
	var arm := body(
		"Arm" + side,
		arm_mass * 0.35,
		(shoulder + elbow) / 2,
		Vector3(width, 0.42, width),
		Style.IRON
	)
	var fore := body(
		"Fore" + side,
		arm_mass * 0.65,
		elbow + down(targets["Fore" + side], 0.23),
		Vector3(width, 0.46, width),
		Style.BRASS
	)
	# Keep the calibrated drive pivot while allowing the glove to bear weight.
	fore.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	var glove := CollisionShape3D.new()
	glove.shape = BoxShape3D.new()
	glove.shape.size = Vector3.ONE * width * 1.35
	glove.position.y = -0.19
	fore.add_child(glove)
	box(fore, glove.shape.size, Style.BRASS, glove.position)
	hub(arm, Vector3.UP * 0.21, width * 0.68, width + 0.12, Style.ARMOR)
	hub(arm, Vector3.UP * 0.21, width * 0.41, width + 0.14, Style.IRON)
	hub(arm, Vector3.UP * 0.21, width * 0.18, width + 0.15, Style.BRASS)
	hub(arm, Vector3.DOWN * 0.21, width * 0.57, width + 0.06, Style.IRON)
	box(fore, Vector3(width * 1.39, 0.06, width * 1.39), Style.IRON, Vector3(0, -0.05, 0))
	for finger in range(3):
		box(
			fore,
			Vector3(width * 1.39, 0.065, width * 1.39),
			Color("#eda453"),
			Vector3(0, -0.14 - finger * 0.085, 0)
		)
	connect_parts(torso, arm, shoulder, -0.9, 2.4)
	connect_parts(arm, fore, elbow, 0, 2.85)
	var hip := pelvis.position + Vector3(0, 0, sign_z * 0.23)
	var knee := hip + down(targets["Thigh" + side], B.SEGMENT)
	var ankle := knee + down(targets["Shin" + side], B.SEGMENT)
	var thigh := body(
		"Thigh" + side,
		leg_mass * 0.44,
		(hip + knee) / 2,
		Vector3(depth, B.SEGMENT, depth),
		Style.ARMOR
	)
	var shin := body(
		"Shin" + side,
		leg_mass * 0.32,
		(knee + ankle) / 2,
		Vector3(depth * 0.8, B.SEGMENT, depth),
		Style.IRON
	)
	var foot := body(
		"Foot" + side,
		leg_mass * 0.24,
		ankle - Vector3.UP * B.ANKLE_Y / 2,
		Vector3(B.TOE * 2, B.ANKLE_Y, 2 * B.FOOT_HALF_WIDTH),
		Style.ARMOR
	)
	hub(thigh, Vector3.DOWN * B.SEGMENT / 2, depth * 0.56, depth + 0.04, Style.IRON)
	hub(thigh, Vector3.DOWN * B.SEGMENT / 2, depth * 0.29, depth + 0.06, Style.BRASS)
	box(shin, Vector3(depth * .94, .22, depth * .94), Style.ARMOR, Vector3(0, -.045, 0))
	box(foot, Vector3(B.TOE * 2, .035, .26), Style.IRON, Vector3(0, -.041, 0))
	foot.physics_material_override = PhysicsMaterial.new()
	foot.physics_material_override.friction = 1.0
	foot.contact_monitor = true
	foot.max_contacts_reported = 4
	connect_parts(pelvis, thigh, hip, -1.1, 1.45)
	connect_parts(thigh, shin, knee, -2.0, 0)
	connect_parts(shin, foot, ankle, -0.9, 1.25)
	if side == "R":
		forward_foot = foot
	else:
		rear_foot = foot


func reset(use_heavy: bool) -> void:
	for part in get_children():
		part.free()
	motors.clear()
	bodies.clear()
	phase = Phase.STANDING
	phase_time = 0.0
	push = 0.0
	pushed = false
	heavy = use_heavy
	clock = -1
	step_clock = -1
	trigger_time = -1
	landed = false
	lifted = false
	step_length = 0
	speed_xz = Vector2.ZERO
	stable_time = 0
	recovery_time = 0
	peak_roll = 0
	foot_x = 0
	aim(0)
	var hip := Vector3(B.HIP_X, B.HIP_HEIGHT + B.ANKLE_Y, 0)
	pelvis = body("Pelvis", B.PELVIS_MASS, hip, Vector3(.38, .2, .62), Style.IRON)
	torso = body("Torso", B.TORSO_MASS, hip + Vector3.UP * .39, Vector3(.46, .57, .69), Style.ARMOR)
	var head := body("Head", B.HEAD_MASS, hip + Vector3.UP * .86, Vector3(.4, .32, .44), Style.IRON)
	box(head, Vector3(.04, .09, .38), Style.SIGNAL, Vector3(.21, 0, 0))
	box(torso, Vector3(.06, .3, .56), Style.IRON, Vector3(.22, .06, 0))
	for vent in range(3):
		box(torso, Vector3(.02, .026, .39), Style.BRASS, Vector3(.25, vent * .068, 0))
	box(head, Vector3(.38, .05, .46), Style.ARMOR, Vector3(0, .15, 0))
	hub(head, Vector3.ZERO, 0.1, 0.48, Style.ARMOR)
	build_waist(hip + Vector3.UP * .1)
	connect_parts(torso, head, hip + Vector3.UP * .68, -0.6, 0.6)
	build_side("L", -1)
	build_side("R", 1)
	start_x = forward_foot.position.x
	measure()
	peak = com_x


func strike() -> void:
	reset(heavy)
	clock = 0


func push_test(direction: int, strong: bool) -> void:
	reset(heavy)
	push = direction * (B.HARD_PUSH if strong else B.SIDE_PUSH)
	clock = 0


func set_drives(enabled: bool) -> void:
	for motor in motors:
		motor.set_flag(HingeJoint3D.FLAG_ENABLE_MOTOR, enabled)
	for axis in ["x", "y", "z"]:
		waist.set("angular_motor_%s/enabled" % axis, enabled)


func change_phase(next: Phase) -> void:
	phase = next
	phase_time = 0.0


func update_balance(dt: float) -> void:
	phase_time += dt
	if phase in [Phase.FALLING, Phase.DOWN, Phase.RISING]:
		recovery_time += dt
	stable_time = stable_time + dt if balanced else 0.0
	match phase:
		Phase.STANDING, Phase.RECOVERED:
			if pelvis.basis.y.y < B.FALL_COS:
				recovery_time = 0
				change_phase(Phase.FALLING)
				set_drives(false)
		Phase.FALLING:
			if (
				pelvis.position.y < 0.7
				or (phase_time > 1.0 and pelvis.linear_velocity.length() < 0.1)
			):
				change_phase(Phase.DOWN)
		Phase.DOWN:
			if phase_time >= B.REST_TIME:
				change_phase(Phase.RISING)
				set_drives(true)
		Phase.RISING:
			if stable_time >= B.STABLE_TIME:
				change_phase(Phase.RECOVERED)


func stabilize() -> void:
	var tilt := pelvis.basis.y.cross(Vector3.UP)
	var spin := pelvis.angular_velocity.slide(Vector3.UP)
	# The simulated reaction wheel supplies bounded torque, including during righting.
	var torque := (tilt * B.GYRO_GAIN - spin * B.GYRO_DAMP).limit_length(B.GYRO_LIMIT)
	if phase == Phase.RISING:
		var drive := (tilt * B.RIGHTING_GAIN - spin * B.RIGHTING_DAMP).limit_length(
			B.RIGHTING_LIMIT
		)
		torque = drive * total_mass
	pelvis.apply_torque(torque)


func aim(reach: float) -> void:
	targets["Pelvis"] = 0.0
	targets["Torso"] = -B.LEAN * reach
	targets["Head"] = 0.0
	var progress := clampf(step_clock / B.STEP_TIME, 0, 1)
	var advance := smoothstep(0, 1, progress) * step_length
	for side in ["L", "R"]:
		var front: bool = side == "R"
		var stretch := reach if front else 0.0
		targets["Arm" + side] = lerpf(0.0, 1.46, stretch)
		targets["Fore" + side] = lerpf(2.42, 1.68, stretch)
		var x := B.STANCE + advance if front else -B.STANCE
		var height := B.HIP_HEIGHT - (B.LIFT * sin(PI * progress) if front else 0.0)
		var dx := x - (B.HIP_X + B.SHIFT * reach + advance * B.HIP_FOLLOW)
		# Solve the two equal-length leg links for the desired ankle.
		var bend := acos(clampf(Vector2(dx, height).length() / (2 * B.SEGMENT), 0, 1))
		targets["Thigh" + side] = atan2(dx, height) + bend
		targets["Shin" + side] = atan2(dx, height) - bend
		targets["Foot" + side] = 0.0


# Project only sole corners close to the floor, excluding the moving foot.
func support_polygon() -> PackedVector2Array:
	var points := PackedVector2Array()
	for foot: RigidBody3D in [forward_foot, rear_foot]:
		if foot.get_contact_count() == 0:
			continue
		for x in [-B.TOE, B.TOE]:
			for z in [-B.FOOT_HALF_WIDTH, B.FOOT_HALF_WIDTH]:
				var corner := foot.transform * Vector3(x, -B.ANKLE_Y / 2, z)
				if corner.y <= B.SOLE_TOLERANCE:
					points.append(Vector2(corner.x, corner.z))
	return Geometry2D.convex_hull(points) if points.size() >= 3 else points


func measure() -> void:
	var mass := 0.0
	var center := Vector3.ZERO
	var momentum := Vector2.ZERO
	for part in bodies:
		mass += part.mass
		center += part.mass * part.position
		momentum += part.mass * Vector2(part.linear_velocity.x, part.linear_velocity.z)
	total_mass = mass
	center /= mass
	center_xz = Vector2(center.x, center.z)
	peak = maxf(peak, com_x)
	peak_roll = maxf(peak_roll, absf(asin(clampf(pelvis.basis.y.z, -1, 1))))
	speed_xz = speed_xz.lerp(momentum / mass, B.SPEED_FILTER)
	capture = center_xz + speed_xz * sqrt(maxf(center.y, 0) / B.GRAVITY)
	support = support_polygon()
	edge = -INF
	for corner in support:
		edge = maxf(edge, corner.x)
	balanced = (
		support.size() >= 3
		and Geometry2D.is_point_in_polygon(capture, support)
		and forward_foot.get_contact_count() > 0
		and rear_foot.get_contact_count() > 0
		and pelvis.basis.y.y > 0.995
		and pelvis.position.y > 0.98
		and torso.basis.y.y > 0.99
		and pelvis.linear_velocity.length() < 0.12
	)
	foot_x = forward_foot.position.x - start_x


func _physics_process(dt: float) -> void:
	measure()
	update_balance(dt)
	if phase == Phase.DOWN or phase == Phase.FALLING:
		return
	var reach := 0.0
	if push != 0 and not pushed:
		clock += dt
		if clock >= B.SETTLE:
			torso.apply_central_impulse(Vector3.BACK * push)
			pushed = true
			stable_time = 0
	elif push == 0 and clock >= 0 and phase == Phase.STANDING:
		clock += dt
		var t := (clock - B.SETTLE) * B.MOTION_RATE
		reach = (
			smoothstep(0, B.STRIKE_TIME, t)
			* (1 - smoothstep(B.STRIKE_TIME, B.STRIKE_TIME + B.RETURN_TIME, t))
		)
		if step_clock >= 0:
			step_clock = minf(step_clock + dt, B.STEP_TIME)
			if forward_foot.get_contact_count() == 0:
				lifted = true
			elif lifted and step_clock > B.STEP_TIME * 0.5:
				landed = true
		elif (
			t > 0
			and t < B.STRIKE_TIME + B.RETURN_TIME
			and not support.is_empty()
			and predicted > edge
			and forward_foot.get_contact_count() > 0
		):
			trigger_time = clock - B.SETTLE
			step_clock = 0
			step_length = clampf(
				predicted - start_x + velocity * B.STEP_TIME * B.STEP_LEAD, B.STEP_MIN, B.STEP_MAX
			)
	aim(reach)
	drive_waist(reach)
	stabilize()
	for motor in motors:
		var a: RigidBody3D = motor.get_node(motor.node_a)
		var b: RigidBody3D = motor.get_node(motor.node_b)
		var error: float = (
			targets[String(b.name)]
			- targets[String(a.name)]
			- (a.basis.inverse() * b.basis).get_euler().z
		)
		motor.set_param(
			HingeJoint3D.PARAM_MOTOR_TARGET_VELOCITY, -B.DRIVE_GAIN * wrapf(error, -PI, PI)
		)
