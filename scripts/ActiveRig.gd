extends Node3D
const B = preload("res://scripts/BalanceConfig.gd")
const Shell = preload("res://scripts/BoxerShell.gd")
const FighterShell = preload("res://scripts/FighterShell.gd")
const Punch = preload("res://scripts/PunchMotion.gd")
const Motion = preload("res://scripts/RingMovement.gd")
var motion := Motion.new()
var committed := false
var unbalanced_air: bool:
	get:
		return (
			airborne > (.13 if feet.sprint_step and feet.swing != 0 else .085) and not motion.active
		)
const Footwork = preload("res://scripts/Footwork.gd")
var shell: Shell

const FLOOR_LAYER := 1
const GOLD_LAYER := 2
const RED_LAYER := 4
const DEBRIS_LAYER := 8

enum Outcome { NONE, LANDED, BLOCKED, MISSED }
var outcome := Outcome.NONE
var memory_time := 0.
var counter_window := 0.

enum Phase { STANDING, FALLING, DOWN, RISING, RECOVERED }

@export var opponent := false
var high_target := false
var low_target := false
var guarding := false
var high_guard := true
var shoulders := {}
var windup := 0.0
var strike_time := 0.0
var release_time := -1.0
var release_reach := 0.0
var shoulder_drive := 0.
var hip_drive := 0.
var knee_load := 0.
var braced_part: RigidBody3D
var original_surface: PhysicsMaterial
var original_damping := 0.
var grip_left := 0.
var brace_upper := Basis.IDENTITY
var brace_bend := 0.
var brace_time_left := 0.
var follow_time := -1.
var extension := 0.0
var attacking := false
var sparring := false
var dueling := false
var hand := "R"
var connected := false
var stride := 0.0
var running := false
var bracing_entry := false
var short_entry := false
# Upper arm pitch, forearm pitch and inward bearing in the pelvis frame.
var run_exit := {}
var shoulder_entry := 0.
var head_sweep := 0.
var entry_guard := 0.
var walk_load := 0.
var feet := Footwork.new()
var tracking_error := 0.0
var evading: bool:
	get:
		return feet.dodge_time > 0.
var heading := 0.0
var recovery_delay := B.REST_TIME
var on_back := false
var stagger := 0.0
var shock := 0.0
var recoil_side := 0.
var relaxed := 0.0
var hp := {}
var capacity := {}
var stamina := 100.0
var regen_delay := 0.0
var overheated: bool:
	get:
		return stamina < B.OVERHEAT

const LINKS := {
	&"ArmR": [&"ArmR", &"ForeR"],
	&"ArmL": [&"ArmL", &"ForeL"],
	&"LegR": [&"ThighR", &"ShinR", &"FootR"],
	&"LegL": [&"ThighL", &"ShinL", &"FootL"],
	&"Head": [&"Head"]
}
var zones := {}
var disabled := false
var faults := {}
const Rack = preload("res://scripts/ModuleRack.gd")
var modules := Rack.new()
var repair_time := {}
var reserve_used := false
var head_shock := false
var cpu_heat := 0.
var overloaded: bool:
	get:
		return cpu_heat >= 100.
var live := false
var wear_rng := RandomNumberGenerator.new()
var held_guard := false
var failure_time := -1.
var phase := Phase.STANDING
var phase_time := 0.0
var stable_time := 0.0
var recovery_time := 0.0
var standing_up := 0.0
var brace_side := "R"
var rebrace := Vector3.ZERO
# Time after the roll, measured independently from the referee's count.
var brace_time := 0.
var rolling := false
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
var neck: Generic6DOFJoint3D
const Kit = preload("res://scripts/RobotKit.gd")
var kit: Kit
var step_rate := 1.0
var sidestep := 0.0
var leg_drives := {}
var knees := {}
var sway := {}
var line := {}
var punch_point := Vector3.ZERO
var punch_node: RigidBody3D
var technique := Punch.STRAIGHT
var kicking: bool:
	get:
		return attacking and Punch.uses_leg(technique)
var arm_roll := 0.
var release_pose := Vector4.ZERO
var airborne := 0.0
var yielding := false
var release_guard := 0.0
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


func body(id: String, kg: float, pos: Vector3, size: Vector3) -> RigidBody3D:
	var part := RigidBody3D.new()
	part.name = id
	part.mass = kg
	part.inertia = Vector3.ONE * kg * B.ROTOR_INERTIA_PER_KG
	part.position = pos
	part.rotation.z = targets[id]
	part.can_sleep = false
	part.linear_damp = B.LINEAR_DAMP
	part.angular_damp = B.ANGULAR_DAMP
	if kit:
		part.max_contacts_reported = 16
		part.angular_damp = B.FIGHT_ANGULAR_DAMP
		part.inertia *= 0.76 if id.begins_with("Arm") or id.begins_with("Fore") else 1.15
	part.collision_layer = RED_LAYER if opponent else GOLD_LAYER
	part.collision_mask = (
		FLOOR_LAYER | B.RAIL_LAYER | DEBRIS_LAYER | (GOLD_LAYER if opponent else RED_LAYER)
	)
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	part.add_child(shape)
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


func ball_drive(
	a: RigidBody3D, b: RigidBody3D, anchor: Vector3, limits: Vector3
) -> Generic6DOFJoint3D:
	var joint := Generic6DOFJoint3D.new()
	joint.position = anchor
	joint.node_a = a.get_path()
	joint.node_b = b.get_path()
	for axis in ["x", "y", "z"]:
		joint.set("angular_limit_%s/lower_angle" % axis, -limits[axis])
		joint.set("angular_limit_%s/upper_angle" % axis, limits[axis])
		joint.set("angular_motor_%s/enabled" % axis, true)
		joint.set("angular_drive_%s/torque_limit" % axis, B.WAIST_TORQUE)
	add_child(joint)
	return joint


func servo(joint: Generic6DOFJoint3D, relative: Basis, target: Basis, gain: float) -> void:
	var error := (target * relative.inverse()).get_rotation_quaternion()
	var command := -2.0 * gain * Vector3(error.x, error.y, error.z) * signf(error.w)
	if (
		attacking
		and technique == Punch.LARIAT
		and release_time >= 0.
		and joint == shoulders.get(hand)
	):
		# Brake a long lever gradually after a glancing blow or a miss.
		command = command.limit_length(10.)
	if running and joint != waist and joint != neck:
		# Limit arm and leg reversals at heel strike, leaving gaze and waist free.
		command = command.limit_length(14.)
	if kit and phase == Phase.RISING:
		# Take up slack from the actual landing pose before loading the joints.
		command = command.limit_length(4.6) * smoothstep(0., .34, phase_time)
	joint.set("angular_motor_x/target_velocity", command.x)
	joint.set("angular_motor_y/target_velocity", command.y)
	joint.set("angular_motor_z/target_velocity", command.z)


# Once the soles are taking the load, fold a shoulder near the ropes
# across the chest so the elbow won't hook between two rows on the way up.
func rope_tuck(side: String) -> float:
	if not kit or phase != Phase.RISING or standing_up <= .12:
		return 0.
	var at := (
		torso.global_position
		+ torso.global_basis.z * kit.shoulder_span() * (1 if side == "R" else -1)
	)
	var room := minf(B.POST_OFFSET.x - absf(at.x), B.POST_OFFSET.y - absf(at.z))
	return (1. - smoothstep(.18, .48, room)) * smoothstep(.12, .75, standing_up)


func drive_waist(reach: float) -> void:
	var twist := B.TWIST * reach - 0.105 * windup
	if kit:
		twist = Punch.twist(technique, hand == "R", reach, windup)
		if power_stroke():
			# The shoulder winds back during the draw, then comes through
			# with the hip. Keep the short lead distinct from the rear cross.
			twist += Punch.transfer(technique, hand == "R", reach, windup, hip_drive)
		if attacking and technique == Punch.LARIAT:
			twist += .36 * hip_drive + .12 * lariat_carry(reach)
	elif low_target:
		twist = -0.19 * reach - 0.105 * windup
	twist += shoulder_drive * .105
	if attacking and not low_target and technique in [Punch.STRAIGHT, Punch.RUSH, Punch.STEP_JAB]:
		twist += .16 * hip_drive
	var roll := clampf(-pelvis.basis.y.z * 1.1, -B.COUNTER_LEAN, B.COUNTER_LEAN)
	if power_stroke():
		# The hip and chest overlap through impact, but the waist itself has
		# a finite range. Keep the chin behind the striking shoulder.
		twist = clampf(twist, -.48, .72)
	var correction := Basis.IDENTITY
	if kit and upright():
		# Counter-roll in the moving hip frame, even when facing the ropes.
		var up := pelvis.basis.inverse() * Vector3.UP
		var level := Quaternion(Vector3.UP, up)
		correction = Basis(
			Quaternion.IDENTITY.slerp(
				level, minf(1., B.COUNTER_LEAN / maxf(.001, level.get_angle()))
			)
		)
		roll = feet.slip * B.DODGE_ROLL
		if power_stroke() and high_target and technique in [Punch.STRAIGHT, Punch.STEP_JAB]:
			roll += (.13 * reach + .16 * shoulder_drive) * (1 if hand == "R" else -1)
		if stagger > 0.:
			roll += recoil_side * recoil_angle()
	if kit and upright() and not attacking:
		twist = (feet.twist + .33 * feet.slip) * (1 if hand == "R" else -1)
	if upright() and shoulder_entry > 0.:
		# Bring the right shoulder across the centre and keep the visor to its left.
		twist = lerpf(twist, 1.12 * (1 if hand == "R" else -1), shoulder_entry)
		roll += shoulder_entry * .23
	var target := (
		correction
		* Basis.from_euler(Vector3(roll, twist * (1 if hand == "R" else -1), targets["Torso"]))
	)
	servo(
		waist,
		pelvis.basis.inverse() * torso.basis,
		target,
		(B.CHEST_GAIN if kit else B.DRIVE_GAIN) * (B.HOT_RATE if overheated else 1.0)
	)
	if is_instance_valid(neck):
		# The visor can lead a turn and counter-rotate the moving shoulder girdle.
		var head: RigidBody3D = get_node("Head")
		var gaze := 0.
		var bank := 0.
		if upright() and not (attacking and Punch.uses_head(technique)):
			gaze = clampf(angle_difference(torso.rotation.y, heading), -.48, .48)
			bank = -roll * .15
		bank += shoulder_entry * .09
		var goal := Basis.from_euler(Vector3(bank, gaze, targets.Head - targets.Torso))
		servo(neck, torso.basis.inverse() * head.basis, goal, B.GUARD_GAIN * drive_rate(&"Head"))
	for side in shoulders:
		var arm: RigidBody3D = get_node("Arm" + side)
		if faults.has(arm.name):
			for axis in ["x", "y", "z"]:
				shoulders[side].set("angular_motor_%s/enabled" % axis, false)
			continue
		var across := (1 if side == "R" else -1) * (.59 if guarding else 1.1 * rope_tuck(side))
		var goal := Basis.from_euler(Vector3(0, across, targets["Arm" + side] - targets["Torso"]))
		if phase == Phase.RISING and rebrace.x > 0.:
			goal *= Basis(Vector3.RIGHT, rebrace.x * (-1 if side == "R" else 1))
		if kit and upright():
			# Express the desired shoulder plane in the turning pelvis frame.
			var swing := Basis(Vector3.UP, line[side]) * Basis(Vector3.BACK, targets["Arm" + side])
			if (
				attacking
				and side == hand
				and not yielding
				and not kicking
				and not Punch.charge(technique)
			):
				swing *= Basis(Vector3.UP, arm_roll)
			if side == "R" and shoulder_entry > 0. and not yielding:
				# Fold the forearm across the lower ribs and lead with
				# the shoulder. Keep the elbow behind the pad.
				swing *= Basis(Vector3.UP, 1.14 * shoulder_entry)
			if side == hand and not kicking and brace_time_left > 0.:
				var held := pelvis.basis.inverse() * brace_upper
				swing = swing.slerp(held, brace_weight())
			goal = torso.basis.inverse() * pelvis.basis * swing
		servo(
			shoulders[side],
			torso.basis.inverse() * arm.basis,
			goal,
			(
				(
					(B.STRIKE_GAIN if side == hand and attacking else B.GUARD_GAIN)
					if kit
					else B.DRIVE_GAIN
				)
				* drive_rate(arm.name)
			)
		)


func drive_legs() -> void:
	for side in leg_drives:
		var thigh: RigidBody3D = get_node("Thigh" + side)
		var shin: RigidBody3D = get_node("Shin" + side)
		var foot: RigidBody3D = get_node("Foot" + side)
		# Large boots need more torque to transfer weight off the planted leg.
		if relaxed > 0.:
			for axis in ["x", "z"]:
				leg_drives[side][0].set(
					"angular_drive_%s/torque_limit" % axis,
					lerpf(B.WAIST_TORQUE, total_mass * B.RETURN_HIP_TORQUE_PER_KG, relaxed)
				)
		var moving := upright() and feet.swing == (1 if side == "R" else -1) and not kicking
		var hip_roll := Basis(Vector3.RIGHT, sway[side])
		if moving:
			hip_roll = Basis(Vector3.UP, feet.yaw) * hip_roll
		if kicking and side == hand:
			var delta := pelvis.basis.inverse() * (punch_point - pelvis.position)
			var bearing := atan2(B.HIP_SPAN - delta.z, maxf(.4, delta.x))
			if technique == Punch.LOW_KICK:
				bearing = .40
			hip_roll = (
				Basis(
					Vector3.UP,
					(
						lerpf(
							-.37 if technique == Punch.LOW_KICK else -.08,
							clampf(bearing, .06, .40 if technique == Punch.LOW_KICK else .26),
							extension
						)
						* kick_lift()
					)
				)
				* hip_roll
			)
		var target := hip_roll * Basis(Vector3.BACK, targets["Thigh" + side])
		var speed := drive_rate(StringName("Leg" + side))
		var gain := (B.RISE_GAIN if phase == Phase.RISING else B.LEG_GAIN) * speed
		if kicking and side == hand:
			gain *= 1.36
			if brace_time_left > 0.:
				target = target.slerp(pelvis.basis.inverse() * brace_upper, brace_weight())
		if upright() and relaxed <= 0. and feet.swing != 0:
			gain *= 1.08 + .31 * feet.sprint
		servo(leg_drives[side][0], pelvis.basis.inverse() * thigh.basis, target, gain)
		var ankle := (hip_roll * Basis(Vector3.BACK, targets["Shin" + side])).inverse()
		if upright() or (phase == Phase.RISING and standing_up > 1.65):
			# Keep the sole parallel to the canvas through a hip roll or push at the ropes.
			ankle = shin.basis.inverse() * Basis(Vector3.UP, shin.rotation.y)
			if moving:
				ankle = (
					shin.basis.inverse()
					* Basis(Vector3.UP, pelvis.rotation.y + feet.yaw * 1.35)
					* Basis(Vector3.BACK, feet.heel)
				)
			if kicking and side == hand and technique != Punch.KNEE:
				ankle *= Basis(
					Vector3.BACK,
					(
						smoothstep(.1, .32, strike_time)
						* (1. - smoothstep(.48, .77, strike_time))
						* (.31 if technique == Punch.LOW_KICK else .96)
					)
				)
		servo(leg_drives[side][1], shin.basis.inverse() * foot.basis, ankle, gain)


func down(angle: float, length: float) -> Vector3:
	return Vector3(sin(angle), -cos(angle), 0) * length


func build_arm(side: String, sign_z: float) -> void:
	var arm_mass := B.ARM_HEAVY if heavy else B.ARM_MEDIUM
	var width := 0.25 if heavy else 0.2
	var r := int(side == "R")
	var upper_mass := arm_mass * 0.35
	var lower_mass := arm_mass * 0.65
	var fist := width
	if kit:
		upper_mass = kit.kg(Kit.ARM_L + r) * 0.56
		lower_mass = kit.kg(Kit.ARM_L + r) * 0.44 + kit.kg(Kit.FIST_L + r)
		width = kit.arm_width(r)
		fist = kit.fist_width(r)
	var span := kit.shoulder_span() if kit else 0.48
	var length := B.UPPER_ARM if kit else 0.42
	var pivot := B.LOWER_ARM * 0.5 if kit else 0.23
	var shoulder := torso.position + Vector3(0, 0.18, sign_z * span)
	var elbow := shoulder + down(targets["Arm" + side], length)
	var arm := body("Arm" + side, upper_mass, (shoulder + elbow) / 2, Vector3(width, length, width))
	if kit:
		var pad := CollisionShape3D.new()
		pad.name = "Shoulder"
		pad.shape = SphereShape3D.new()
		pad.shape.radius = maxf(.096, width * .71)
		pad.position.y = length * .47
		arm.add_child(pad)
	var fore := body(
		"Fore" + side,
		lower_mass,
		elbow + down(targets["Fore" + side], pivot),
		Vector3(width, pivot * 2, width)
	)
	if kit:
		# End the forearm collider at the wrist. The palm has its own contact surface.
		var shaft: CollisionShape3D = fore.get_child(0)
		shaft.shape.size = Vector3(width * .88, B.LOWER_ARM - fist * .42, width * .88)
		shaft.position.y = fist * .21
	# Keep the calibrated drive pivot while allowing the glove to bear weight.
	fore.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	var glove := CollisionShape3D.new()
	glove.shape = BoxShape3D.new()
	glove.shape.size = Vector3.ONE * (fist if kit else fist * 1.41 + 0.006)
	glove.position.y = -pivot if kit else -0.19
	glove.name = "Glove"
	fore.add_child(glove)
	fore.max_contacts_reported = 16
	if kit:
		# Rounded, low-friction edges slide off the other guard instead of forming a shelf.
		var steel := PhysicsMaterial.new()
		steel.friction = 0.09
		fore.physics_material_override = steel
		arm.physics_material_override = steel
		glove.shape.margin = 0.037
		fore.continuous_cd = true
	shell.arm(arm, fore, sign_z, width)
	if opponent or dueling:
		var joint := ball_drive(
			torso,
			arm,
			shoulder,
			Vector3(.94 if kit else .35, 1.48 if kit else 1.3, 2.56 if dueling else 1.45)
		)
		shoulders[side] = joint
	else:
		connect_parts(torso, arm, shoulder, -0.9, 2.4)
	connect_parts(
		arm, fore, elbow, 0.025 if kit else 0.0, 2.52 if kit else (1.94 if width > 0.23 else 2.15)
	)


func build_side(side: String, sign_z: float) -> void:
	if hp["Arm" + side] > 0:
		build_arm(side, sign_z)
	var leg_mass := B.LEG_LIGHT if heavy else B.LEG_MEDIUM
	var depth := 0.16 if heavy else 0.22
	var r := int(side == "R")
	var sole := kit.boot(r) if kit else 1.0
	var foot_mass := leg_mass * 0.24
	if kit:
		leg_mass = kit.kg(Kit.LEG_L + r) / 0.76
		foot_mass = kit.kg(Kit.FOOT_L + r)
		depth = 0.107 + kit.kg(Kit.LEG_L + r) * 0.0045
	var hip := pelvis.position + Vector3(0, 0, sign_z * (B.HIP_SPAN if kit else 0.23))
	var knee := hip + down(targets["Thigh" + side], B.SEGMENT)
	var ankle := knee + down(targets["Shin" + side], B.SEGMENT)
	var thigh := body(
		"Thigh" + side, leg_mass * 0.44, (hip + knee) / 2, Vector3(depth, B.SEGMENT, depth)
	)
	var shin := body(
		"Shin" + side, leg_mass * 0.32, (knee + ankle) / 2, Vector3(depth * 0.8, B.SEGMENT, depth)
	)
	if kit:
		var knee_guard := CollisionShape3D.new()
		knee_guard.name = "Knee"
		knee_guard.shape = SphereShape3D.new()
		knee_guard.shape.radius = depth * .54
		knee_guard.position.y = -B.SEGMENT * .49
		thigh.add_child(knee_guard)
	var foot := body(
		"Foot" + side,
		foot_mass,
		ankle - Vector3.UP * B.ANKLE_Y / 2,
		Vector3(B.TOE * 2 * sole, B.ANKLE_Y, 2 * B.FOOT_HALF_WIDTH * sole)
	)
	shell.leg(thigh, shin, foot, sign_z, depth)
	foot.physics_material_override = PhysicsMaterial.new()
	foot.physics_material_override.friction = 1.0
	foot.continuous_cd = dueling
	foot.contact_monitor = true
	foot.max_contacts_reported = 16 if kit else 4
	if kit:
		leg_drives[side] = [
			ball_drive(pelvis, thigh, hip, Vector3(.48, B.HIP_YAW, 1.52)),
			ball_drive(shin, foot, ankle, Vector3(.42, .34, 1.26))
		]
	else:
		connect_parts(pelvis, thigh, hip, -1.1, 1.45)
		connect_parts(shin, foot, ankle, -0.9, 1.25)
	connect_parts(thigh, shin, knee, -2.0, 0)
	if kit:
		var hinge: HingeJoint3D = motors.back()
		knees[side] = {"joint": hinge, "stop": hinge.get_param(HingeJoint3D.PARAM_LIMIT_UPPER)}
	if side == "R":
		forward_foot = foot
	else:
		rear_foot = foot


func reset(use_heavy: bool, carried_hp: Dictionary = {}, design: Kit = null) -> void:
	kit = (design.copy() if design else Kit.new(use_heavy)) if dueling else null
	if not shell or dueling != (shell is FighterShell):
		shell = FighterShell.new(opponent) if dueling else Shell.new(opponent)
	shell.kit = kit
	step_rate = kit.pace() if kit else 1.0
	airborne = 0.0
	yielding = false
	release_guard = 0.0
	for part in get_children():
		part.free()
	motors.clear()
	relaxed = 0.0
	shoulders.clear()
	leg_drives.clear()
	knees.clear()
	sidestep = 0
	punch_node = null
	technique = Punch.STRAIGHT
	arm_roll = 0.
	guarding = false
	high_guard = true
	bodies.clear()
	phase = Phase.STANDING
	on_back = false
	rolling = false
	brace_time = 0.
	hand = "R"
	connected = false
	outcome = Outcome.NONE
	memory_time = 0.
	counter_window = 0.
	stride = 0
	running = false
	motion = Motion.new()
	bracing_entry = false
	short_entry = false
	head_sweep = 0.
	shoulder_entry = 0.
	entry_guard = 0.
	walk_load = 0.
	feet = Footwork.new()
	tracking_error = 0.0
	heading = 0
	recovery_delay = B.REST_TIME
	stamina = 100.0
	regen_delay = 0.0
	capacity = {&"Head": B.HEAD_HP, &"Torso": B.TORSO_HP}
	zones = {&"Torso": &"Torso", &"Pelvis": &"Torso"}
	for limb in LINKS:
		for link in LINKS[limb]:
			zones[link] = limb
	for side in ["L", "R"]:
		capacity[StringName("Arm" + side)] = B.HEAVY_ARM_HP if use_heavy else B.ARM_HP
		capacity[StringName("Leg" + side)] = B.LIGHT_LEG_HP if use_heavy else B.LEG_HP
	if kit:
		capacity = kit.capacity()
	hp = capacity.duplicate()
	for zone in capacity:
		if carried_hp.has(zone):
			hp[zone] = clampi(carried_hp[zone], 0, capacity[zone])
	disabled = false
	faults = {}
	modules = Rack.new(kit)
	reserve_used = false
	repair_time.clear()
	cpu_heat = 0.
	head_shock = false
	live = false
	held_guard = false
	failure_time = -1.
	stagger = 0.0
	recoil_side = 0.
	shock = 0.0
	high_target = false
	low_target = false
	attacking = false
	windup = 0.0
	reset_drive()
	strike_time = 0.0
	release_time = -1.0
	extension = 0.0
	phase_time = 0.0
	push = 0.0
	pushed = false
	heavy = (kit.models[Kit.ARM_L] >= 4 and kit.models[Kit.ARM_R] >= 4) if kit else use_heavy
	clock = -1
	step_clock = -1
	trigger_time = -1
	landed = false
	lifted = false
	step_length = 0
	speed_xz = Vector2.ZERO
	stable_time = 0
	recovery_time = 0
	standing_up = 0
	peak_roll = 0
	foot_x = 0
	aim(0)
	var hip := Vector3(B.HIP_X, B.HIP_HEIGHT + B.ANKLE_Y, 0)
	var lower := kit.kg(Kit.CORE) * 0.40 if kit else B.PELVIS_MASS
	var upper := kit.kg(Kit.CORE) - lower if kit else B.TORSO_MASS
	pelvis = body("Pelvis", lower, hip, Vector3(.289, .2, .409) if kit else Vector3(.38, .2, .62))
	torso = body(
		"Torso", upper, hip + Vector3.UP * .39, kit.chest() if kit else Vector3(.46, .57, .69)
	)
	var head := body(
		"Head",
		kit.kg(Kit.HEAD) if kit else B.HEAD_MASS,
		hip + Vector3(.034, .838, 0) if kit else hip + Vector3.UP * .86,
		Vector3(.291, .28, .296) if kit else Vector3(.4, .32, .44)
	)
	if kit:
		head.continuous_cd = true
	shell.chassis(pelvis, torso, head)
	waist = ball_drive(
		pelvis,
		torso,
		hip + Vector3.UP * .1,
		Vector3(.66, B.BOX_TWIST, .68) if kit else Vector3.ONE * .6
	)
	if kit:
		neck = ball_drive(torso, head, hip + Vector3.UP * .68, Vector3(.34, .61, .64))
	else:
		connect_parts(torso, head, hip + Vector3.UP * .68, -0.6, 0.6)
	build_side("L", -1)
	build_side("R", 1)
	start_x = forward_foot.position.x
	measure()
	peak = com_x


func strike() -> void:
	reset(heavy)
	clock = 0


func spend(cost: float) -> void:
	stamina = maxf(0, stamina - cost)
	regen_delay = B.MATCH_REGEN_DELAY if dueling else B.REGEN_DELAY
	if overheated:
		guarding = false


func drive_rate(limb: StringName) -> float:
	var speed := B.HOT_RATE if overheated else 1.0
	if hp.has(limb) and hp[limb] * 2 < capacity[limb]:
		speed *= B.WORN_RATE
	# Both legs must follow the same walking cadence after the bell.
	if relaxed > 0. and limb in [&"LegL", &"LegR"]:
		return lerpf(speed, 1., relaxed)
	return speed


func upright() -> bool:
	return not disabled and phase in [Phase.STANDING, Phase.RECOVERED]


func planted() -> bool:
	for foot in [forward_foot, rear_foot]:
		if foot.global_position.y <= B.ANKLE_Y * 0.5 + 0.014:
			return true
		if foot.global_position.y < 0.105 and foot.get_contact_count() > 0:
			return true
	return false


# A glove trapped over the opponent's arm must yield rather than prop up the whole rig.
func yield_arms(value: bool) -> void:
	if value == yielding:
		return
	yielding = value
	for joint in shoulders.values():
		for axis in ["x", "y", "z"]:
			joint.set("angular_drive_%s/torque_limit" % axis, 54.0 if value else B.WAIST_TORQUE)


func working(zone: StringName) -> bool:
	return hp.get(zone, 0) > 0 and not faults.has(zone)


func mobile() -> bool:
	return working(&"LegR") and working(&"LegL")


func wear(zone: StringName) -> float:
	return 1. - float(hp[zone]) / capacity[zone]


func passive_tick(dt: float) -> void:
	if disabled or overloaded or not upright():
		return
	var cooling := B.CPU_COOL_RATE
	if modules.slots[0] == Rack.COOLER and stamina >= 70.:
		cooling += .3
	cpu_heat = maxf(0., cpu_heat - cooling * dt)
	if Rack.PATCH not in modules.slots:
		return
	for zone in Rack.ZONES:
		if not modules.has(zone, Rack.PATCH) or not working(zone) or hp[zone] >= capacity[zone]:
			repair_time.erase(zone)
			continue
		var elapsed: float = repair_time.get(zone, 0.) + dt
		var healed := floori((elapsed + .000001) / Rack.REPAIR_SECONDS)
		if healed > 0:
			hp[zone] = mini(capacity[zone], hp[zone] + healed)
		repair_time[zone] = maxf(0., elapsed - healed * Rack.REPAIR_SECONDS)


func powered_legs(id: int) -> int:
	var count := 0
	for zone in [&"LegL", &"LegR"]:
		if modules.has(zone, id) and working(zone):
			count += 1
	return count


func burst_cost() -> float:
	return B.PUSH_COST / step_rate * (1. - .15 * powered_legs(Rack.SPRING))


func burst_recovery() -> float:
	return B.PUSH_RECOVERY / step_rate * (1. - .15 * powered_legs(Rack.QUICK))


func leap_cost() -> float:
	return B.LEAP_COST * (1. - .12 * powered_legs(Rack.COIL))


func kick_cost() -> float:
	return B.KICK_COST * (1. - .12 * powered_legs(Rack.PIVOT))


func dodge_cost() -> float:
	return B.DODGE_COST * (1. - .20 * powered_legs(Rack.GLIDE))


func turbo_active() -> bool:
	return modules.slots[0] == Rack.TURBO and cpu_heat < Rack.TURBO_LIMIT


func reserve_ready() -> bool:
	return modules.slots[0] == Rack.RESERVE and not reserve_used and cpu_heat < 90.


func failure_risk(zone: StringName) -> float:
	var worn := wear(zone)
	if kit:
		return modules.failure_risk(zone, worn)
	var factor := .5 if modules.has(zone, Rack.FUSE) else 1.
	if zone in [&"ArmL", &"ArmR"]:
		return (B.ARM_FAILURE + B.ARM_WEAR_RISK * worn * worn) * factor
	return (B.LEG_FAILURE + B.LEG_WEAR_RISK * worn * worn) * factor


func shock_resistance(zone: StringName) -> float:
	var legs := maxf(wear(&"LegL"), wear(&"LegR"))
	if not mobile():
		legs = 1.
	var support := 1. + .08 * powered_legs(Rack.STANCE)
	if zone == &"Head" and modules.slots[0] == Rack.LINER:
		support += .18
	elif zone == &"Torso":
		support += .10 * powered_legs(Rack.ANCHOR)
	return (
		support
		* sqrt(total_mass / 114.)
		* (1. - B.WORN_SHOCK * wear(zone) - B.SUPPORT_SHOCK * legs)
	)


func use_drive(zone: StringName, windup_time := 0.) -> bool:
	if not working(zone):
		return false
	if not live or not upright():
		return true
	# One independent roll per action. Conditional on failure, the same
	# sample also distributes the interruption over the wind-up.
	var sample := wear_rng.randf()
	var risk := failure_risk(zone)
	if sample >= risk:
		return true
	if reserve_ready():
		reserve_used = true
		cpu_heat += Rack.RESERVE_HEAT
		return true
	if windup_time > 0.:
		failure_time = windup_time * lerpf(.18, .94, sample / risk)
		return true
	faults[zone] = true
	if not can_guard():
		guarding = false
	return false


# The hips move over a planted foot. No collision mask or hit rules change.
func can_evade() -> bool:
	return (
		mobile()
		and feet.cooldown <= 0
		and stamina >= dodge_cost()
		and upright()
		and not attacking
		and stagger <= 0
		and not yielding
		and planted()
		and pelvis.basis.y.y >= .98
		and relaxed <= 0.
	)


func evade(side: float) -> void:
	if is_zero_approx(side) or not can_evade():
		return
	feet.evade(side)
	spend(dodge_cost())
	regen_delay = B.DEFENSE_REGEN_DELAY


func can_kick() -> bool:
	return (
		mobile()
		and upright()
		and not yielding
		and not evading
		and not motion.active
		and rear_foot.get_contact_count() > 0
		and rear_foot.global_position.y < .10
		and (feet.swing != -1 or feet.phase >= .85)
	)


func can_guard() -> bool:
	return upright() and not yielding and not overheated and (working(&"ArmL") or working(&"ArmR"))


func hit_zone(part: RigidBody3D) -> StringName:
	if part not in bodies:
		return &""
	return zones.get(part.name, &"")


func apply_damage(zone: StringName, amount: float) -> int:
	if disabled or hp.get(zone, 0) <= 0 or amount <= 0:
		return 0
	if modules.has(zone, Rack.PLATE) and working(zone):
		amount *= .85
	var damage := mini(hp[zone], maxi(1, roundi(amount)))
	hp[zone] -= damage
	if hp[zone] == 0:
		faults.erase(zone)
		if LINKS.has(zone):
			detach(zone)
		if (
			zone == StringName("Arm" + hand)
			and attacking
			and not kicking
			and not Punch.uses_head(technique)
		):
			attacking = false
			reset_drive()
			windup = 0.0
			low_target = false
		if zone in [&"Head", &"Torso", &"LegL", &"LegR"]:
			disabled = true
			knock_down()
		if not can_guard():
			guarding = false
	return damage


func detach(zone: StringName) -> void:
	# Leave each chain on its current trajectory. Only sever its root joint.
	var chain: Array = LINKS[zone]
	if is_instance_valid(braced_part) and braced_part.name in chain:
		reset_drive()
	if zone == &"Head" and is_instance_valid(neck):
		neck.free()
		neck = null
	for motor in motors.duplicate():
		var child: Node = motor.get_node(motor.node_b)
		if child.name not in chain:
			continue
		motors.erase(motor)
		if child.name == chain.front():
			motor.free()
		else:
			motor.set_flag(HingeJoint3D.FLAG_ENABLE_MOTOR, false)
	var side := String(zone).right(1)
	if zone in [&"LegL", &"LegR"] and leg_drives.has(side):
		leg_drives[side][0].free()
		for axis in ["x", "y", "z"]:
			leg_drives[side][1].set("angular_motor_%s/enabled" % axis, false)
		leg_drives.erase(side)
		knees.erase(side)
	if zone in [&"ArmL", &"ArmR"] and shoulders.has(side):
		shoulders[side].free()
		shoulders.erase(side)
	for link in chain:
		var part: RigidBody3D = get_node(NodePath(link))
		bodies.erase(part)
		part.collision_layer = DEBRIS_LAYER
		part.collision_mask = FLOOR_LAYER | B.RAIL_LAYER | GOLD_LAYER | RED_LAYER | DEBRIS_LAYER
		part.continuous_cd = true
		part.can_sleep = true


func push_test(direction: int, strong: bool) -> void:
	reset(heavy)
	push = direction * (B.HARD_PUSH if strong else B.SIDE_PUSH)
	clock = 0


func set_drives(enabled: bool) -> void:
	# A motor targeting zero velocity still brakes the joint in Jolt.
	# Let gravity and existing contact impulses move the linked bodies.
	for motor in motors:
		motor.set_flag(HingeJoint3D.FLAG_ENABLE_MOTOR, enabled)
	var joints := [waist] + shoulders.values()
	if is_instance_valid(neck):
		joints.append(neck)
	for pair in leg_drives.values():
		joints.append_array(pair)
	for joint in joints:
		for axis in ["x", "y", "z"]:
			joint.set("angular_motor_%s/enabled" % axis, enabled)
	if kit:
		for part in bodies:
			part.linear_damp = B.LINEAR_DAMP if enabled else B.FALL_LINEAR_DAMP
			part.angular_damp = B.FIGHT_ANGULAR_DAMP if enabled else B.FALL_ANGULAR_DAMP


func end_kick() -> void:
	if leg_drives.has(hand):
		if technique == Punch.KNEE:
			knees[hand].joint.set_param(HingeJoint3D.PARAM_LIMIT_UPPER, knees[hand].stop)
		leg_drives[hand][0].set("angular_limit_y/upper_angle", B.HIP_YAW)
		leg_drives[hand][0].set("angular_limit_y/lower_angle", -B.HIP_YAW)
		leg_drives[hand][0].set("angular_limit_z/upper_angle", 1.52)
		leg_drives[hand][0].set("angular_limit_z/lower_angle", -1.52)


func register_down() -> void:
	# The referee records each confirmed head shock once.
	var worn := wear(&"Head")
	var heat := modules.heat_gain(worn) if kit else B.CPU_PER_DOWN + worn * B.CPU_HEAD_WEAR
	cpu_heat = minf(100., cpu_heat + heat)
	if overloaded:
		disabled = true


func head_impact() -> void:
	if disabled or head_shock:
		return
	head_shock = true
	# A hard landing can turn a slip into a knockdown without replaying the fall.
	if upright():
		knock_down()


func knock_down() -> void:
	if kicking:
		end_kick()
	recovery_time = 0
	stable_time = 0
	stride = 0
	sidestep = 0
	stagger = 0
	# Worn legs, head damage and low reserves delay the first attempt.
	recovery_delay = B.REST_TIME
	if dueling:
		recovery_delay += (1.0 - stamina / 100.0) * 1.5 + (1.0 - float(hp.Head) / capacity.Head)
		recovery_delay += 1.0 - float(hp.LegL + hp.LegR) / (capacity.LegL + capacity.LegR)
	change_phase(Phase.FALLING)
	set_drives(false)


func ram_twist(enabled: bool) -> void:
	# Only the ram needs the extra travel. Restore the boxing limit on exit.
	var limit := B.RAM_TWIST if enabled else B.BOX_TWIST
	waist.set("angular_limit_y/upper_angle", limit)
	waist.set("angular_limit_y/lower_angle", -limit)


func change_phase(next: Phase) -> void:
	if next == Phase.RECOVERED:
		head_shock = false
	if next == Phase.FALLING:
		reset_drive()
	if kit:
		# The joints exclude directly linked neighbours. All other links collide
		# with the chassis until the recovery controller returns to stance.
		for part in bodies:
			if next in [Phase.FALLING, Phase.DOWN, Phase.RISING]:
				part.collision_mask |= part.collision_layer
			else:
				part.collision_mask &= ~part.collision_layer
		var grip := 1.
		if next in [Phase.FALLING, Phase.DOWN]:
			grip = B.FALL_FRICTION
		elif next == Phase.RISING:
			if waist.get("angular_limit_y/upper_angle") > B.BOX_TWIST + .01:
				ram_twist(false)
			grip = .32
		for foot in [forward_foot, rear_foot]:
			if foot in bodies:
				foot.physics_material_override.friction = grip
	phase = next
	if next == Phase.FALLING:
		motion = Motion.new()
		running = false
		head_sweep = 0.
		shoulder_entry = 0.
		entry_guard = 0.
		walk_load = 0.
		feet = Footwork.new()
		airborne = 0.0
		release_guard = 0.0
		yield_arms(false)
		attacking = false
		guarding = false
		windup = 0.0
		low_target = false
	phase_time = 0.0


func update_balance(dt: float) -> void:
	phase_time += dt
	if phase in [Phase.FALLING, Phase.DOWN, Phase.RISING]:
		recovery_time += dt
	stable_time = stable_time + dt if balanced else 0.0
	match phase:
		Phase.STANDING, Phase.RECOVERED:
			if pelvis.basis.y.y < B.FALL_COS:
				knock_down()
		Phase.FALLING:
			if kit:
				# A buckled knee is not a landing. Let the torso fall before
				# starting the rest interval, including on an opponent or a rope.
				if torso.position.y <= B.DOWN_CHEST_HEIGHT or phase_time >= B.FALL_TIMEOUT:
					change_phase(Phase.DOWN)
			elif (
				pelvis.position.y < .7 or (phase_time > 1. and pelvis.linear_velocity.length() < .1)
			):
				change_phase(Phase.DOWN)
		Phase.DOWN:
			if not disabled and phase_time >= recovery_delay:
				var face := pelvis.basis.x.y + torso.basis.x.y
				on_back = dueling and face > .0
				rolling = kit != null and absf(face) < 1.42 and torso.position.y < .60
				brace_time = 0.
				brace_side = "R" if pelvis.basis.y.z > 0 else "L"
				if not working("Arm" + brace_side):
					brace_side = "L" if brace_side == "R" else "R"
				standing_up = 0
				change_phase(Phase.RISING)
				set_drives(true)
		Phase.RISING:
			if rolling:
				if absf(pelvis.basis.x.y) < .76 and phase_time < 1.06:
					return
				on_back = pelvis.basis.x.y > 0.
				rolling = false
			brace_time += dt
			if dueling and pelvis.basis.x.y > 0.75:
				on_back = true
			if kit and brace_time < .42:
				stable_time = 0.
				return
			if (
				standing_up > 0
				or (
					dueling
					and pelvis.basis.y.y > 0.88
					and brace_time > 1.0
					and (forward_foot.get_contact_count() or rear_foot.get_contact_count())
				)
				or (
					pelvis.basis.y.y > 0.98
					and forward_foot.get_contact_count()
					and rear_foot.get_contact_count()
				)
			):
				standing_up += dt
			if stable_time >= B.STABLE_TIME:
				change_phase(Phase.RECOVERED)


func hand_planted(side: String) -> bool:
	if not working("Arm" + side):
		return false
	var fore: RigidBody3D = get_node("Fore" + side)
	var state := PhysicsServer3D.body_get_direct_state(fore.get_rid())
	for i in state.get_contact_count():
		if (
			state.get_contact_local_position(i).y < .055
			and state.get_contact_local_normal(i).y > .55
		):
			return true
	return false


func power_stroke() -> bool:
	return (
		kit != null
		and attacking
		and not low_target
		and (
			technique
			in [Punch.STRAIGHT, Punch.STEP_JAB, Punch.HOOK, Punch.UPPERCUT, Punch.OVERHAND]
		)
	)


func stabilize() -> void:
	var tilt := pelvis.global_basis.y.cross(Vector3.UP)
	var spin := pelvis.angular_velocity.slide(Vector3.UP)
	# The simulated reaction wheel supplies bounded torque, including during righting.
	var torque := (tilt * B.GYRO_GAIN - spin * B.GYRO_DAMP).limit_length(B.GYRO_LIMIT)
	if dueling and upright():
		# Keep the hips over the stance instead of trailing both boots.
		tilt -= pelvis.global_basis.z * .081 * walk_load
		torque = (
			(tilt * B.FIGHT_GAIN - spin * B.FIGHT_DAMP).limit_length(B.FIGHT_LIMIT) * total_mass
		)
	if phase == Phase.RISING:
		if rolling:
			# Roll along the spine towards the nearer face. Keep the pelvis low.
			if torso.position.y < .53 or pelvis.position.y < .36:
				var axis := pelvis.global_basis.y
				var error := (
					pelvis.global_basis.x.cross(Vector3.UP if on_back else Vector3.DOWN).dot(axis)
				)
				var moment := clampf(
					6. * error - 1.65 * pelvis.angular_velocity.dot(axis), -3.8, 3.8
				)
				pelvis.apply_torque(axis * moment * total_mass * smoothstep(.02, .34, phase_time))
			return
		var drive := (
			(tilt * (22.0 if kit else B.RIGHTING_GAIN) - spin * B.RIGHTING_DAMP)
			. limit_length(16.0 if kit else B.RIGHTING_LIMIT)
		)
		torque = (
			drive * total_mass * smoothstep(.24 if kit else .14, .99 if kit else .55, brace_time)
		)
		if (
			not forward_foot.get_contact_count()
			and not rear_foot.get_contact_count()
			and not hand_planted(brace_side)
			and not (kit and hand_planted("L" if brace_side == "R" else "R"))
		):
			return
	if (
		dueling
		and upright()
		and (forward_foot.get_contact_count() or rear_foot.get_contact_count())
	):
		if (
			(running or (attacking and Punch.charge(technique) and release_time < 0.))
			and planted()
			and not yielding
		):
			# Limit boot thrust to the planned running speed and supported stance.
			var forward := pelvis.global_basis.x.slide(Vector3.UP).normalized()
			var speed := pelvis.linear_velocity.dot(forward)
			var pace := 1.12 if short_entry else B.RUN_PACE
			var traction := clampf((pace * step_rate - speed) * 7., 0., B.RUN_ACCEL)
			var support_factor := 1. - smoothstep(.16, .33, tilt.length())
			pelvis.apply_central_force(forward * total_mass * traction * support_factor)
		var turn := wrapf(heading - pelvis.rotation.y, -PI, PI)
		turn += shoulder_entry * .06
		if power_stroke() and not yielding and mobile() and Motion.supported(self):
			# Load towards the striking side, then turn the hip ahead of the fist.
			# Traction ends on contact. The torso can still follow the strike.
			var lead := hand == "R"
			var pivot := extension + minf(hip_drive, 1. - extension) - .65 * windup
			turn += (.104 if lead else -.158) * pivot
			if release_time < 0. and stagger <= 0.:
				var axis := pelvis.global_basis.x.slide(Vector3.UP).normalized()
				var pressure := (
					smoothstep(0., .09, strike_time) * (1. - smoothstep(.68, 1., extension))
				)
				if technique == Punch.OVERHAND:
					pressure *= smoothstep(.12, .28, strike_time)
				var room := clampf((B.BOXING_SPEED - chassis_velocity().dot(axis)) * 2., 0., 1.)
				var load := axis * total_mass * B.BOXING_THRUST * pressure * room
				var upper := 0. if technique == Punch.HOOK else .50
				pelvis.apply_central_force(load * (1. - upper))
				torso.apply_central_force(load * upper)
		# Large soles resist yaw. A pivot unloads alternating heels while the
		# drive budget scales with the weight supported by the remaining foot.
		var scale_turn := clampf(total_mass / 106., .87, 1.58)
		if feet.pivot and feet.swing != 0:
			scale_turn *= 1.55
		var turn_limit := B.TURN_LIMIT * (1.0 + relaxed + absf(feet.intent.y) * .58) * scale_turn
		torque.y = clampf(
			(
				(
					turn * B.TURN_GAIN * (1.0 + relaxed + .32 * smoothstep(.15, .55, absf(turn)))
					- pelvis.angular_velocity.y * B.TURN_DAMP
				)
				* scale_turn
			),
			-turn_limit,
			turn_limit
		)
	pelvis.apply_torque(torque)


# Tuck both legs and keep the lower arm braced until both soles carry weight.
func crouch() -> float:
	if phase != Phase.RISING:
		return 0.0
	if kit:
		# Fold the legs before loading the palms. Finish with a slow extension.
		return smoothstep(0., .54, brace_time) * (1. - smoothstep(.13, 1.26, standing_up))
	return 1.0 - smoothstep(0.1, 1.05, standing_up)


func lariat_carry(reach: float) -> float:
	if connected or release_time < 0.:
		return 0.
	return smoothstep(0., .13, strike_time - release_time) * reach


# Aim from the moving shoulder. The plan drives joints, never the glove transform.
func box_arm(side: String, reach: float) -> void:
	# The right foot is forward, so the right glove leads.
	var lead := side == "R"
	var sign_z := 1.0 if lead else -1.0
	var upper := 0.245 if lead else 0.06
	var lower := 2.46 if lead else 2.56
	var yaw := sign_z * (-0.09 if lead else -0.07)
	if guarding:
		# High cover leaves the ribs open. Tucking both elbows exposes the visor.
		upper = (1.34 if lead else 1.26) if high_guard else (0.09 if lead else -.045)
		lower = 3.268 if high_guard else 1.95
		yaw = sign_z * (.65 if high_guard else .585)
	elif running or (attacking and Punch.charge(technique)) or (entry_guard > 0. and not attacking):
		# Drive the elbow back opposite the lifted thigh. Keep the hinge in
		# the sagittal plane instead of twisting the wrist around the chest.
		var pump := sign_z * feet.pump if running and not short_entry else 0.
		# The rear elbow passes the ribs while the opposite fist rises to
		# the cheek. The elbow opens on the backswing and folds on the return.
		var pose := Punch.Clips.pose(Punch.Clips.ARM_SWING, .5 - .5 * pump)
		if lead:
			pose = pose.lerp(Vector3(-1.01, 1.42, .11), shoulder_entry)
		else:
			pose = pose.lerp(Vector3(.37, 2.85, -.84), shoulder_entry)
		if short_entry:
			# Tuck the gloves until the visor is in range for the sweep.
			pose = Vector3(-.24, 2.8, -.08)
		pose = pose.lerp(Vector3(-1.04, -.59, .06), head_sweep)
		var guard := smoothstep(0., 1., entry_guard)
		upper = lerpf(upper, pose.x, guard)
		lower = lerpf(lower, pose.y, guard)
		yaw = lerpf(yaw, sign_z * pose.z, guard)
	elif kicking and technique == Punch.KNEE:
		upper = -.32 if lead else .23
		lower = 1.22 if lead else 2.74
		yaw = sign_z * -.25
	elif kicking:
		upper = .91
		lower = 3.13
		yaw = sign_z * .42
	elif attacking and side == hand:
		var origin := torso.position + torso.basis * Vector3(0, .18, sign_z * kit.shoulder_span())
		var offset := pelvis.basis.inverse() * (punch_point - origin)
		var horizontal := Vector2(offset.x, offset.z).length()
		var pitch_bias := (
			B.VISOR_BIAS if high_target else (B.LEG_BIAS if low_target else B.RIB_BIAS)
		)
		if high_target and technique == Punch.STRAIGHT and not lead:
			pitch_bias += .022
		var aim_yaw := clampf(atan2(-offset.z, offset.x), -.98, .98)
		if technique == Punch.STRAIGHT and not high_target and not low_target:
			# The loaded shoulder rotates inwards. Aim under the guard
			# without crossing the line to the far elbow.
			pitch_bias -= .105
			aim_yaw -= sign_z * .10
		var angle := atan2(offset.y, horizontal) + pitch_bias
		if technique == Punch.CHECK_HOOK:
			aim_yaw += sign_z * maxf(0., kit.fist_width(int(lead)) - .167) * 3.5
		if technique == Punch.HOOK:
			# A wide glove needs an earlier turn inside the outside shoulder.
			aim_yaw += sign_z * maxf(0., kit.fist_width(int(lead)) - .167) * 7.5
		var pose := Punch.pose(
			technique,
			lead,
			high_target,
			low_target,
			angle,
			aim_yaw,
			reach,
			windup,
			release_time >= 0.,
			smoothstep(0., Punch.draw(technique, lead), strike_time),
			lariat_carry(reach) if technique == Punch.LARIAT else 0.
		)
		if release_time >= 0. and technique in Punch.CHAMBERED:
			# A block can occur halfway along the arc. Blend from the actual
			# last command instead of jumping to the fully extended return path.
			pose = release_pose.lerp(pose, smoothstep(0., .064, strike_time - release_time))
		upper = pose.x
		lower = pose.x + pose.y
		yaw = pose.z
		arm_roll = pose.w
	elif attacking:
		var cover := maxf(reach, windup)
		if technique in Punch.CHAMBERED and release_time < 0.:
			cover = smoothstep(0., Punch.draw(technique, hand == "R"), strike_time)
		if technique == Punch.RUSH:
			cover = maxf(cover, 1. - smoothstep(.0, .32, strike_time))
			upper = lerpf(upper, .53, cover)
			lower = lerpf(lower, 2.78, cover)
			yaw = lerpf(yaw, sign_z * .12, cover)
		elif low_target or technique in [Punch.HOOK, Punch.CHECK_HOOK]:
			upper += .34 * cover
			lower += .35 * cover
			yaw += sign_z * .36 * cover
		else:
			upper = lerpf(upper, .86, cover)
			lower = lerpf(lower, 3.08, cover)
			yaw = lerpf(yaw, sign_z * .42, cover)
	if attacking and technique == Punch.RUSH:
		var blend := smoothstep(0., .105 if side == hand else .16, strike_time)
		var entry: Vector3 = run_exit[side]
		upper = lerpf(entry.x, upper, blend)
		lower = lerpf(entry.y, lower, blend)
		yaw = lerpf(entry.z, yaw, blend)
	if motion.active and not attacking:
		var guard := sin(PI * motion.age / motion.duration)
		upper += .55 * guard
		lower += .46 * guard
		yaw += sign_z * .42 * guard
	if evading and not guarding:
		# Bring the trailing glove inside the rising shoulder as the visor slips.
		var tuck := maxf(0., -sign_z * feet.slip)
		upper -= .12 * tuck
		lower += .14 * tuck
		yaw += sign_z * .72 * tuck
	if not guarding and not attacking and not running and entry_guard <= 0.:
		upper -= sign_z * clampf(feet.pump, -.07, .07)
		lower -= sign_z * clampf(feet.pump, -.07, .07) * .57
	targets["Arm" + side] = upper
	targets["Fore" + side] = lower
	line[side] = yaw * (1.0 - relaxed) if not yielding else 0.0


func recoil_angle() -> float:
	return (
		shock
		* smoothstep(0., B.STAGGER_TIME, stagger)
		* smoothstep(0., .06, B.STAGGER_TIME - stagger)
	)


func aim(reach: float) -> void:
	var tuck := crouch()
	rebrace = Vector3.ZERO
	# If the first brace cannot roll the chassis onto its soles, clear
	# the shoulders and fold over the knees before planting again.
	if kit and phase == Phase.RISING and brace_time > 2.25 and on_back:
		var cycle := fposmod(brace_time - 2.25, 2.1)
		rebrace = Punch.Clips.pose(Punch.Clips.REBRACE, cycle / 1.45) * tuck
	var ram := Vector3.ZERO
	if attacking and technique == Punch.RAM:
		# A clean collision closes the hit window before the drive is
		# finished. Keep the legs and chest on their own time track.
		ram = Punch.Clips.pose(Punch.Clips.RAM, strike_time / .42)
		if outcome == Outcome.BLOCKED:
			ram *= 1. - smoothstep(0., .10, strike_time - release_time)
	if low_target and attacking:
		tuck = (
			smoothstep(0, 0.43 if kit else 0.34, strike_time)
			* (1 - smoothstep(0.56, 1.15, strike_time))
		)
	targets["Pelvis"] = 0.0
	targets["Torso"] = (
		-(0.18 if low_target else B.LEAN) * reach - 0.26 * tuck + 0.04 * windup - rebrace.z * .36
	)
	if kit and upright():
		targets["Torso"] += .12 * absf(feet.slip) - .058 * shoulder_drive
		targets["Torso"] -= (0.078 + 0.065 * reach) * (1. - relaxed)
		targets["Torso"] -= .032 * walk_load * (1. - feet.sprint)
		if power_stroke():
			targets["Torso"] -= .048 * reach + .056 * hip_drive
		if attacking and technique == Punch.UPPERCUT:
			targets["Torso"] += .09 * reach - .10 * windup
		elif attacking and not high_target and not low_target:
			# Carry the shoulder forward on a body shot as the knees load.
			targets["Torso"] -= .067 * reach
	targets["Head"] = 0.0
	if kit and upright():
		if running:
			targets["Torso"] -= .13 if short_entry else .355 * feet.sprint + .14 * shoulder_entry
			targets["Head"] = .20 * shoulder_entry
		elif attacking and technique == Punch.RAM:
			targets["Torso"] = -.08 - .40 * shoulder_entry - .09 * ram.x
			targets["Head"] = .20 * shoulder_entry + .07 * ram.x
		elif attacking and technique == Punch.HEADBUTT:
			targets["Torso"] = -.195 + .08 * windup - .478 * reach
			targets["Head"] = -.046 + .12 * windup - .92 * reach
		elif kicking:
			targets["Torso"] = -.08 - .065 * windup + .245 * reach
			if technique == Punch.KNEE:
				targets["Torso"] -= .23 * reach
			elif technique == Punch.LOW_KICK:
				targets["Torso"] -= .14 * reach
		elif attacking and technique == Punch.SUPERMAN:
			targets["Torso"] -= .15 * reach
		elif attacking and technique == Punch.LARIAT:
			targets["Torso"] -= .12 * windup + .075 * reach
		elif attacking and technique == Punch.RUSH:
			targets["Torso"] -= (
				.09 * reach + .29 * feet.sprint * (1. - smoothstep(0., .15, strike_time))
			)
		elif attacking and technique == Punch.RETREAT:
			targets["Torso"] += .12 * windup
	if motion.active:
		targets["Torso"] -= motion.lean()
	if stagger > 0:
		var kick := recoil_angle()
		targets["Torso"] += kick
		targets["Head"] += kick * 1.65

	var progress := clampf(step_clock / B.STEP_TIME, 0, 1)
	var advance := smoothstep(0, 1, progress) * step_length
	for side in ["L", "R"]:
		var front: bool = side == "R"
		var guard := 1.88 if heavy else 2.12
		if kit and upright():
			box_arm(side, reach)
		else:
			var stretch := reach if side == hand else 0.0
			var draw := windup if side == hand else 0.0
			var upper := 2.03 if high_target else 1.46
			var forearm := 2.07 if high_target else 1.68
			if low_target:
				upper = 0.82
				forearm = 0.89
			targets["Arm" + side] = upper * stretch - draw * 0.17
			var arc := (0.76 if high_target else 0.0) * sin(PI * stretch)
			targets["Fore" + side] = minf(
				lerpf(guard, forearm, stretch) + arc - draw * 0.17, targets["Arm" + side] + guard
			)
			if guarding:
				targets["Arm" + side] = 1.12
				targets["Fore" + side] = 2.94
		if faults.has("Arm" + side) and upright():
			# The unpowered arm hangs on its hinge. It stays attached and collidable.
			targets["Arm" + side] = -.12
			targets["Fore" + side] = .25
			line[side] = 0.
		elif yielding and upright():
			# Yield the elbow and shoulder when the glove carries chassis weight.
			targets["Arm" + side] = -0.48
			targets["Fore" + side] = 1.28
		if relaxed > 0 and upright():
			var swing := feet.offset.x * (-1. if front else 1.)
			targets["Arm" + side] = lerpf(targets["Arm" + side], -0.18 + swing, relaxed)
			targets["Fore" + side] = lerpf(targets["Fore" + side], 0.72 + swing, relaxed)
		if phase == Phase.RISING:
			var brace := tuck if kit else tuck * smoothstep(0, 0.42, phase_time)
			if rolling:
				# Bring the lower elbow to the ribs and reach across with the other.
				targets["Arm" + side] = .30 if side == brace_side else .91
				targets["Fore" + side] = 1.53 if side == brace_side else 2.14
			elif on_back:
				# Plant both hands behind the trunk until the soles take over.
				targets["Arm" + side] = -1.02 * brace + rebrace.y
				targets["Fore" + side] = lerpf(guard, -0.75, brace) + rebrace.y
			elif side == brace_side:
				targets["Arm" + side] = -0.36 * brace
				targets["Fore" + side] = lerpf(guard, 0.55, brace)
			else:
				targets["Arm" + side] = 0.72 * brace
				targets["Fore" + side] = lerpf(guard, 1.86, brace)
		if kit and phase == Phase.RISING and not on_back:
			# From a prone landing push on both forearms while the knees tuck.
			var prone := (
				smoothstep(.2, .72, -pelvis.basis.x.y) * smoothstep(.02, .42, brace_time) * tuck
			)
			targets["Arm" + side] = lerpf(targets["Arm" + side], .86, prone)
			targets["Fore" + side] = lerpf(targets["Fore" + side], 1.65, prone)
		if phase == Phase.RISING:
			var fold := rope_tuck(side)
			targets["Arm" + side] = lerpf(targets["Arm" + side], .94, fold)
			targets["Fore" + side] = lerpf(targets["Fore" + side], 2.96, fold)
		# Unstagger the boxing stance so the boots can pass one another.
		var stance := B.BOXING_STANCE * (1. - relaxed) if kit and upright() else B.STANCE
		var x := stance + advance if front else -stance
		var height := (
			B.HIP_HEIGHT
			- (0.34 if low_target else 0.26) * tuck
			- (B.LIFT * sin(PI * progress) if front else 0.0)
		)
		if rolling:
			height -= .12 * smoothstep(.0, .48, phase_time)
		if kit and attacking and technique == Punch.UPPERCUT:
			# Load the knees under the hip, then drive through the rising arc.
			height = maxf(
				height - .105 * windup, minf(height, pelvis.position.y - B.ANKLE_Y - .032)
			)
		elif power_stroke() and high_target:
			height -= .028 * knee_load
		elif kit and attacking and not low_target and not high_target:
			height -= .041 * (.5 * windup + reach) + .038 * knee_load
		if kit and upright() and low_target and attacking:
			# Let gravity lower the chassis first. The support leg must not tuck up to a
			# future hip position faster than the chassis can actually descend.
			var clearance := pelvis.position.y - B.ANKLE_Y
			height = maxf(height, minf(B.HIP_HEIGHT + 0.039, clearance - 0.045))
		sway[side] = 0.0
		if kit and phase == Phase.RISING and standing_up > 1.65:
			# Recover a split stance one boot at a time. Never lift both.
			var adjust := fposmod(standing_up - 1.65, 2.8) - (0. if front else .73)
			var step := smoothstep(0., .26, adjust) * smoothstep(0., .27, .64 - adjust)
			height -= .142 * step
			sway[side] = (-.18 if front else .18) * step
		if dueling and upright():
			var sign_z := 1 if front else -1
			x += feet.ankle_x(sign_z, relaxed) - stance * feet.sprint * sign_z
			x -= .047 * walk_load * (1. - feet.sprint)
			if evading:
				height = maxf(
					height - absf(feet.slip) * B.DODGE_DROP,
					minf(height, pelvis.position.y - B.ANKLE_Y - .032)
				)
			var lateral := feet.offset.y * sign_z + feet.transfer - feet.slip * B.DODGE_SHIFT
			if shoulder_entry > 0.:
				# Load both knees under the pad. Keep the rear boot back and
				# extend it into the drive without raising the head first.
				height -= .041 * shoulder_entry - .030 * ram.y
				x -= (.018 if front else .084) * shoulder_entry
				lateral -= .094 * shoulder_entry
			if attacking and technique == Punch.LARIAT:
				# Sink onto the rear leg. The regular gait controls sole contact.
				lateral += (.058 * reach - .04 * windup) * (1 if hand == "R" else -1)
				height -= .042 * knee_load
			if (
				attacking
				and technique in [Punch.HOOK, Punch.OVERHAND, Punch.UPPERCUT, Punch.CHECK_HOOK]
			):
				lateral += (.044 * reach - .036 * windup) * (1 if hand == "R" else -1)
			if feet.swing == sign_z:
				height -= feet.lift
			else:
				height -= feet.compression
			height += feet.landing(sign_z, relaxed)
			if attacking and technique == Punch.KNEE:
				# Make room for the boot behind the raised knee and land on
				# the rear sole before setting the attacking foot outside.
				var settle := (
					smoothstep(.32, .53, strike_time) * (1. - smoothstep(.67, .90, strike_time))
				)
				if front:
					x -= .216 * settle
					lateral += .138 * settle
					height -= .044 * settle
				else:
					height += .046 * settle
			if motion.active:
				var split := motion.leg(sign_z)
				if attacking and technique == Punch.SUPERMAN:
					# Feint a knee on the punching side, then kick that leg
					# back to counter the advancing shoulder in flight.
					var same := front == (hand == "R")
					var chamber := (
						smoothstep(.04, .125, motion.age)
						* (1. - smoothstep(.125, .225, motion.age))
					)
					var kickback := (
						smoothstep(.12, .254, motion.age) * (1. - smoothstep(.28, .44, motion.age))
					)
					if same:
						split.x += .14 * chamber - (.43 if front else .24) * kickback
						split.y += .10 * chamber
					else:
						split.x += (.23 if not front else .035) * kickback
				x += split.x
				height -= split.y
				lateral += split.z
			if unbalanced_air and airborne > .105:
				# A boot sitting on a rival isn't a floor contact. Unload it
				# while the free leg reaches for the canvas beneath the hip.
				var release := smoothstep(.105, .23, airborne)
				var boot := forward_foot if front else rear_foot
				if boot.get_contact_count() > 0:
					height -= .105 * release
					x -= (.15 if front else .04) * release
				else:
					height = lerpf(height, B.SEGMENT * 2., release)
					x = lerpf(x, B.HIP_X, release)
					lateral *= 1. - release
			sway[side] = -atan2(lateral, height)
			height = Vector2(lateral, height).length()
		var thrust := B.SHIFT
		if kicking:
			thrust = .096
		elif attacking and Punch.charge(technique):
			thrust = .126
		elif attacking and technique == Punch.LARIAT:
			thrust = .116
		elif attacking and technique == Punch.CHECK_HOOK:
			thrust = .105
		elif attacking and technique == Punch.RUSH:
			thrust = .094
		elif power_stroke():
			thrust = .103 if hand == "R" else .135
		var dx := (
			x
			- (
				B.HIP_X
				+ (0.03 if low_target else -0.12) * tuck
				+ thrust * (ram.z if technique == Punch.RAM else reach)
				+ .045 * hip_drive
				- .022 * knee_load
				+ advance * B.HIP_FOLLOW
			)
		)
		# Solve the two equal-length leg links for the desired ankle.
		var bend := acos(clampf(Vector2(dx, height).length() / (2 * B.SEGMENT), 0, 1))
		targets["Thigh" + side] = atan2(dx, height) + bend
		targets["Shin" + side] = atan2(dx, height) - bend
		targets["Foot" + side] = 0.0
		if faults.has("Leg" + side) and upright():
			# Emergency knee brace: weight bearing only, no active swing.
			targets["Thigh" + side] = .36
			targets["Shin" + side] = -.36
			sway[side] = 0.
		if attacking and technique == Punch.SUPERMAN and motion.active:
			# Chamber the same-side knee, then snap the leg behind the flying fist.
			var flight := sin(PI * motion.age / motion.duration)
			var lead: bool = side == hand
			var angle := lerpf(1.20, -.53, reach) if lead else .91
			targets["Thigh" + side] = lerpf(targets["Thigh" + side], angle, flight)
			targets["Shin" + side] = lerpf(
				targets["Shin" + side], angle - (1.15 if lead else 1.74), flight
			)
		if kicking and upright():
			# Load the support leg, chamber the knee, extend, then re-fold before touchdown.
			var raised := kick_lift()
			if side == hand:
				var thigh := 2.21 - .16 * reach
				var shin := .39 + 1.50 * reach
				match technique:
					Punch.KNEE:
						thigh = 1.24 + .66 * reach
						shin = thigh - 2.58
					Punch.LOW_KICK:
						thigh = 1.38 - .04 * reach
						shin = -.51 + 1.66 * reach
					Punch.FLYING_KICK:
						thigh = 1.79 + .03 * reach
						shin = -.17 + 1.85 * reach
				targets["Thigh" + side] = lerpf(targets["Thigh" + side], thigh, raised)
				targets["Shin" + side] = lerpf(targets["Shin" + side], shin, raised)
				sway[side] = 0.
			else:
				sway[side] = (.109 if front else -.109) * raised


func kick_lift() -> float:
	var lift := smoothstep(.012, Punch.draw(technique, true) * .80, strike_time)
	if Punch.jumping(technique):
		lift *= smoothstep(.095, .23, strike_time) * (1. - smoothstep(.39, .62, strike_time))
	if release_time >= 0.:
		lift *= 1. - smoothstep(.18, B.KICK_RETURN, strike_time - release_time)
	return lift


# Project only sole corners close to the floor, excluding the moving foot.
func support_polygon() -> PackedVector2Array:
	var points := PackedVector2Array()
	for foot: RigidBody3D in [forward_foot, rear_foot]:
		if foot not in bodies or foot.get_contact_count() == 0:
			continue
		var sole := kit.boot(int(foot == forward_foot)) if kit else 1.0
		for x in [-B.TOE * sole, B.TOE * sole]:
			for z in [-B.FOOT_HALF_WIDTH * sole, B.FOOT_HALF_WIDTH * sole]:
				var corner := foot.transform * Vector3(x, -B.ANKLE_Y / 2, z)
				if corner.y <= B.SOLE_TOLERANCE:
					points.append(Vector2(corner.x, corner.z))
	return Geometry2D.convex_hull(points) if points.size() >= 3 else points


func chassis_velocity() -> Vector3:
	# The filtered centre velocity survives the first solver tick of an impact.
	return global_basis * Vector3(speed_xz.x, 0., speed_xz.y)


func measure() -> void:
	var mass := 0.0
	var center := Vector3.ZERO
	var momentum := Vector2.ZERO
	for part in bodies:
		mass += part.mass
		center += part.mass * part.position
		var local_speed := global_basis.inverse() * part.linear_velocity
		momentum += part.mass * Vector2(local_speed.x, local_speed.z)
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
		and not disabled
		and Geometry2D.is_point_in_polygon(capture, support)
		and forward_foot.get_contact_count() > 0
		and rear_foot.get_contact_count() > 0
		and pelvis.basis.y.y > 0.995
		and pelvis.position.y > 0.98
		and torso.basis.y.y > 0.99
		and pelvis.linear_velocity.length() < 0.12
	)
	foot_x = forward_foot.position.x - start_x


func attack_cost(side: String) -> float:
	if kit:
		return modules.hand_cost(int(side == "R"))
	return B.HEAVY_COST if heavy else B.STRIKE_COST


func begin_attack(
	high: bool, low: bool, side := "R", mark: RigidBody3D = null, kind := Punch.STRAIGHT
) -> void:
	reset_drive()
	failure_time = -1.
	var draw := Punch.draw(kind, side == "R")
	if motion.active or (Punch.jumping(kind) and not motion.available(self, true)):
		return
	if Punch.uses_leg(kind):
		if not can_kick() or not use_drive("Leg" + side, draw):
			return
	elif not Punch.uses_head(kind) and not use_drive("Arm" + side, draw):
		return
	if Punch.jumping(kind):
		if not use_drive(&"LegL") or not motion.start(self, Motion.LEAP):
			return
	punch_node = mark
	technique = Punch.STRAIGHT if low else kind
	committed = false
	if Punch.uses_leg(technique):
		# The rear foot has taken the load. Suspend the walking cycle until landing.
		var remaining_cooldown := feet.cooldown
		feet = Footwork.new()
		feet.cooldown = remaining_cooldown
		if technique == Punch.KNEE:
			knees[side].joint.set_param(HingeJoint3D.PARAM_LIMIT_UPPER, knees[side].stop + .62)
			motion.knee = true
		leg_drives[side][0].set("angular_limit_y/upper_angle", .41)
		leg_drives[side][0].set("angular_limit_y/lower_angle", -.41)
		leg_drives[side][0].set("angular_limit_z/upper_angle", 2.22)
		leg_drives[side][0].set("angular_limit_z/lower_angle", -2.22)
	if kit:
		if technique == Punch.RUSH:
			# Capture the last commanded angles of both arms, including the
			# trailing elbow. Either leg can be in front at takeoff.
			for arm in ["L", "R"]:
				run_exit[arm] = Vector3(
					targets["Arm" + arm], targets["Fore" + arm], line.get(arm, 0.)
				)
		punch_point = (
			pelvis.position
			+ pelvis.basis * Vector3(1., .84 if high else (-.26 if low else .405), 0)
		)

	hand = side
	connected = false
	outcome = Outcome.NONE
	memory_time = 0.
	counter_window = 0.
	guarding = false
	high_target = high
	low_target = low
	attacking = true
	if live and turbo_active():
		cpu_heat += Rack.TURBO_HEAT
	spend(
		(
			leap_cost()
			if Punch.jumping(technique)
			else (
				kick_cost()
				if kicking
				else (B.HEAD_COST if Punch.charge(technique) else attack_cost(side))
			)
		)
	)
	strike_time = 0
	extension = 0.
	release_time = -1
	clock = 0


func can_hit() -> bool:
	# Leave a short contact window for the physical arm to catch up with its target.
	return (
		attacking
		and not connected
		and (
			not Punch.jumping(technique)
			or (motion.kind == Motion.LEAP and motion.released and not planted())
		)
		and extension > 0.0
		and (
			release_time < 0
			or (strike_time - release_time <= (.15 if Punch.charge(technique) else B.CONTACT_HOLD))
		)
	)


func release_contact() -> void:
	if is_instance_valid(braced_part):
		braced_part.physics_material_override = original_surface
		braced_part.angular_damp = original_damping
	braced_part = null
	original_surface = null
	grip_left = 0.


func brace_contact(part: RigidBody3D) -> void:
	if not kit or not upright() or yielding:
		return
	release_contact()
	braced_part = part
	original_surface = part.physics_material_override
	original_damping = part.angular_damp
	var grip := PhysicsMaterial.new()
	grip.friction = maxf(B.CONTACT_GRIP, original_surface.friction if original_surface else 1.)
	grip.rough = true
	part.physics_material_override = grip
	part.angular_damp = B.CONTACT_BRAKE
	grip_left = B.GRIP_HOLD


func brace_weight() -> float:
	# A sweeping or airborne leg still has to follow its arc.
	var strength := .25 if technique in [Punch.LOW_KICK, Punch.FLYING_KICK] else 1.
	return strength * smoothstep(0., B.LIMB_RECOVER - B.LIMB_BRACE, brace_time_left)


func reset_drive() -> void:
	brace_time_left = 0.
	release_contact()
	shoulder_drive = 0.
	hip_drive = 0.
	knee_load = 0.
	follow_time = -1.


func contact_response(blocked: bool, part: RigidBody3D) -> void:
	brace_contact(part)
	if kit and not Punch.charge(technique) and upright() and not yielding:
		# Brake at the real joint angles. Do not keep straightening the
		# elbow or knee through solid armour while the chassis follows.
		var upper: RigidBody3D = get_node(("Thigh" if kicking else "Arm") + hand)
		var lower: RigidBody3D = get_node(("Shin" if kicking else "Fore") + hand)
		brace_upper = upper.basis
		brace_bend = (upper.basis.inverse() * lower.basis).get_euler().z
		brace_time_left = B.LIMB_RECOVER
	# A real block stops the travel. A clean contact closes the hit window
	# immediately, but the hips and shoulder finish their stroke.
	if (
		kit
		and not blocked
		and not kicking
		and not Punch.charge(technique)
		and technique != Punch.SUPERMAN
	):
		follow_time = strike_time
	recoil()


func recoil() -> void:
	if release_time < 0:
		counter_window = B.COUNTER_WINDOW
		if kit and not kicking and not Punch.charge(technique):
			var upper: float = targets["Arm" + hand]
			release_pose = Vector4(
				upper, targets["Fore" + hand] - upper, line.get(hand, 0.), arm_roll
			)
		release_reach = extension
		release_time = strike_time


func attack_motion(dt: float) -> float:
	if not attacking:
		return 0.0
	var charge := Punch.charge(technique)
	strike_time += (
		dt
		* drive_rate(
			(
				&"Head"
				if Punch.uses_head(technique)
				else StringName(("Leg" if kicking else "Arm") + hand)
			)
		)
	)
	if live and failure_time >= 0. and strike_time >= failure_time and release_time < 0:
		faults[StringName(("Leg" if kicking else "Arm") + hand)] = true
		if kicking:
			end_kick()
		attacking = false
		reset_drive()
		windup = 0.
		low_target = false
		stride = 0.
		remember(Outcome.MISSED)
		return 0.
	var draw_time := Punch.draw(technique, hand == "R") if kit else B.DRAW
	# A head shot commits early in the wind-up. The neck can move
	# faster than a fully extending arm can correct its aim.
	var tracking := strike_time <= minf(draw_time, .100) if high_target else extension < .48
	if kit and is_instance_valid(punch_node) and tracking and release_time < 0:
		# Commit before contact. Moving off the line can make the punch miss.
		var lead := punch_node.linear_velocity.limit_length(1.3) * .06
		punch_point = to_local(punch_node.global_position + lead)
	if (
		technique == Punch.LARIAT
		and not committed
		and release_time < 0.
		and strike_time > .144
		and mobile()
		and not yielding
		and Motion.supported(self)
	):
		# Commit to the lane before the arm sweeps. Do not chase a sidestep.
		committed = true
		Motion.push(self, Vector2.RIGHT, .56 * step_rate, 0.)
	if technique == Punch.RAM and not committed and release_time < 0. and Motion.supported(self):
		committed = true
		Motion.push(self, Vector2.RIGHT, B.RAM_SPEED * maxf(1., step_rate), .14)
	var t := strike_time - draw_time - (0.24 if low_target else 0.0)
	var duration := B.HEAVY_EXTENSION if heavy else B.EXTENSION
	if kit:
		duration = kit.duration(int(hand == "R"))
		if not low_target:
			duration *= Punch.duration_scale(technique, hand == "R")
			# The descending hand has to clear the guard before the elbow
			# opens. Light drives still need time to rotate around the shoulder.
			if technique == Punch.OVERHAND:
				duration = maxf(duration, .218)
	if kicking:
		duration = .156 if Punch.jumping(technique) else B.KICK_EXTEND
	elif technique == Punch.SUPERMAN:
		duration = .148
	elif charge:
		duration = .21 if technique == Punch.HEADBUTT else .205
	windup = smoothstep(0, draw_time, strike_time) * (1 - smoothstep(0, duration * 0.6, t))
	extension = smoothstep(0, duration, t)
	if kicking and release_time < 0.:
		extension = Punch.Clips.pose(Punch.Clips.KICK, t / duration).x
	if kit and not kicking and not charge and release_time < 0.:
		var frame := Punch.sample(technique, t / duration)
		extension = clampf(frame.x, 0., 1.)
		var drive := .45 if high_target or low_target else 1.
		if technique == Punch.LARIAT or power_stroke():
			drive = 1.
		knee_load = frame.y * smoothstep(0., draw_time, strike_time) * drive
		hip_drive = (frame.z - extension) * drive
	if t >= duration:
		recoil()
	if release_time >= 0:
		var pull := strike_time - release_time
		var back := (B.JAB_RETURN if hand == "R" else B.CROSS_RETURN) if kit else B.RETURN
		if kit and technique in [Punch.HOOK, Punch.OVERHAND, Punch.UPPERCUT, Punch.CHECK_HOOK]:
			back = .34
		if technique == Punch.LARIAT:
			back = .405 if connected else .49
		if kicking:
			back = B.KICK_RETURN
		elif charge:
			back = .46
		extension = (
			release_reach
			* (
				1
				- smoothstep(
					.15 if charge or technique == Punch.LARIAT else B.CONTACT_HOLD, back, pull
				)
			)
		)
		if connected and technique == Punch.HEADBUTT:
			# Unload the visor after impact. Keep the original
			# recovery time so there is no faster follow-up for making contact.
			extension = release_reach * (1. - smoothstep(.015, .63 * back, pull))
		knee_load = 0.
		hip_drive = 0.
		if follow_time >= 0.:
			var elapsed := strike_time - follow_time
			var follow := Punch.Clips.pose(Punch.Clips.DRIVE, elapsed / back)
			var full := lerpf(release_reach, 1., clampf(follow.x, 0., 1.))
			extension = full * (1. - smoothstep(B.PUNCH_HOLD, back, elapsed))
			var weight := .44 if high_target else (.68 if low_target else 1.)
			if power_stroke():
				weight = .66 if high_target else .86
			shoulder_drive = follow.y * weight
			hip_drive = follow.z * weight
		if (
			pull > back + (0.10 if kit else B.RESET_DELAY)
			and (not low_target or strike_time > 1.15)
		):
			if kicking:
				end_kick()
			attacking = false
			reset_drive()
			if not connected:
				remember(Outcome.MISSED)
	return extension


func remember(result: Outcome) -> void:
	outcome = result
	memory_time = 2.5


func _physics_process(dt: float) -> void:
	counter_window = maxf(0., counter_window - dt) if upright() else 0.
	if live and guarding and not held_guard:
		use_drive(&"ArmL")
		use_drive(&"ArmR")
	held_guard = guarding
	if outcome != Outcome.NONE:
		memory_time -= dt
		if memory_time <= 0. or not upright():
			outcome = Outcome.NONE
	if regen_delay > 0:
		regen_delay -= dt
	elif not attacking and not guarding:
		stamina = minf(100, stamina + dt * B.REGEN_RATE)
	measure()
	if grip_left > 0.:
		grip_left -= dt
		if grip_left <= 0. or yielding:
			release_contact()
	brace_time_left = 0. if yielding else maxf(0., brace_time_left - dt)
	if kit and upright():
		airborne = airborne + dt if not planted() else 0.0
		release_guard = maxf(0, release_guard - dt)
		motion.tick(self, dt)
		if unbalanced_air:
			release_guard = 0.16
		yield_arms(release_guard > 0)
		if yielding:
			guarding = false
			if attacking:
				recoil()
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
	elif sparring:
		reach = attack_motion(dt)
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
	if dueling and upright():
		var turn := maxf(tracking_error, absf(angle_difference(pelvis.rotation.y, heading)))
		if attacking:
			turn = 0.
		var advancing := (
			clampf(stride, 0., 1.) if not attacking and not (running and bracing_entry) else 0.
		)
		walk_load = move_toward(walk_load, advancing, dt * 4.)
		var pressing := attacking and (release_time < 0. or strike_time - release_time < .08)
		var ram := (
			(running and bracing_entry and not short_entry)
			or (
				attacking
				and technique == Punch.RAM
				and (
					release_time < 0.
					or strike_time - release_time < (.055 if outcome == Outcome.BLOCKED else .15)
				)
			)
		)
		var butt := (
			(running and short_entry and bracing_entry)
			or (pressing and technique == Punch.HEADBUTT)
		)
		entry_guard = move_toward(entry_guard, 1. if running or ram or butt else 0., dt * 6.)
		head_sweep = move_toward(head_sweep, 1. if butt else 0., dt * 7.)
		var sideways := shoulder_entry > 0.
		shoulder_entry = move_toward(shoulder_entry, 1. if ram else 0., dt * 5.)
		if sideways != (shoulder_entry > 0.):
			ram_twist(ram)
		var old_swing := feet.swing
		feet.tick(
			dt,
			Vector2(stride, sidestep),
			turn,
			pelvis.basis.y.angle_to(Vector3.UP),
			step_rate * (B.RUN_SPEED if running and not short_entry else (1. if mobile() else .62)),
			relaxed,
			forward_foot.get_contact_count() > 0,
			rear_foot.get_contact_count() > 0,
			running and not short_entry,
			0. if attacking else angle_difference(pelvis.rotation.y, heading)
		)
		if (
			running
			and not short_entry
			and feet.swing != 0
			and feet.swing != old_swing
			and Motion.supported(self)
		):
			Motion.push(self, Vector2.RIGHT, 0., B.TOE_OFF / step_rate)
		if live and not kicking and feet.swing != 0 and feet.swing != old_swing:
			use_drive(&"LegR" if feet.swing == 1 else &"LegL")
	aim(reach)
	drive_waist(reach)
	drive_legs()
	if stagger > 0:
		stagger -= dt
	if dueling or stagger <= 0:
		stabilize()
	for motor in motors:
		var a: RigidBody3D = motor.get_node(motor.node_a)
		var b: RigidBody3D = motor.get_node(motor.node_b)
		if faults.has(zones[b.name]) and zones[b.name] in [&"ArmL", &"ArmR"]:
			motor.set_flag(HingeJoint3D.FLAG_ENABLE_MOTOR, false)
			continue
		var bend: float = targets[String(b.name)] - targets[String(a.name)]
		if brace_time_left > 0. and b.name == StringName(("Shin" if kicking else "Fore") + hand):
			bend = lerpf(bend, brace_bend, brace_weight())
		var error := bend - (a.basis.inverse() * b.basis).get_euler().z
		var gain := B.GUARD_GAIN if kit and upright() else B.DRIVE_GAIN
		if sparring and zones[b.name] == StringName("Arm" + hand):
			gain = B.STRIKE_GAIN if kit else B.PUNCH_GAIN
		if kit and upright() and zones[b.name] in [&"LegL", &"LegR"]:
			gain *= 1. + .38 * feet.sprint
		var efficiency := drive_rate(zones[b.name])
		var limit := B.DRIVE_LIMIT
		if kit:
			if zones[b.name] in [&"LegL", &"LegR"]:
				limit = total_mass * (0.16 if phase == Phase.RISING else 0.09)
			elif yielding and b.name in [&"ForeL", &"ForeR"]:
				limit = 0.64
			else:
				limit = 9.0
		motor.set_param(HingeJoint3D.PARAM_MOTOR_MAX_IMPULSE, limit * efficiency)
		var rate := -gain * efficiency * wrapf(error, -PI, PI)
		if kit and phase == Phase.RISING:
			rate = clampf(rate, -4.8, 4.8) * smoothstep(0., .32, phase_time)
		motor.set_param(HingeJoint3D.PARAM_MOTOR_TARGET_VELOCITY, rate)
