extends Node3D
const B = preload("res://scripts/BalanceConfig.gd")
const ARMOR := Color("#467277")
const BRASS := Color("#d58845")
const IRON := Color("#263638")
const SIGNAL := Color("#68ffe2")

var heavy := false
var clock := -1.0
var step_clock := -1.0
var foot_x := 0.0
var step_length := 0.0
var stepped := false
var com_x := 0.0
var velocity := 0.0
var peak := 0.0
var pieces := {}

func part(id: String, size: Vector3, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	node.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = 0.35
	mat.roughness = 0.56
	node.material_override = mat
	add_child(node)
	pieces[id] = node
	return node

func _ready() -> void:
	part("body", Vector3(.51,.68,.78), ARMOR)
	part("head", Vector3(.43,.34,.48), IRON)
	part("visor", Vector3(.04,.09,.38), SIGNAL)
	for side in ["L","R"]:
		part("upper"+side,Vector3(.19,1,.22), IRON)
		part("fore"+side,Vector3(.23,1,.25), BRASS)
		part("glove"+side,Vector3(.3,.31,.32), BRASS)
		part("thigh"+side,Vector3(.23,1,.24), ARMOR)
		part("shin"+side,Vector3(.16,1,.17), IRON)
		part("foot"+side,Vector3(B.TOE*2,.14,.25), ARMOR)
	part("marker",Vector3(.045,.018,.95),SIGNAL)
	reset(false)

func reset(use_heavy: bool) -> void:
	heavy = use_heavy
	clock = -1
	step_clock = -1
	foot_x = 0
	stepped = false
	step_length = 0
	velocity = 0
	com_x = pose(0)
	peak = com_x

func strike() -> void:
	reset(heavy)
	clock = 0

func link(id: String, start: Vector3, end: Vector3, width: float = 1.0) -> void:
	var p: MeshInstance3D = pieces[id]
	var d := end-start
	p.position = (start+end)*.5
	p.rotation.z = atan2(-d.x,d.y)
	p.scale = Vector3(width,d.length(),width)

func pose(reach: float) -> float:
	var lift := 0.0
	if step_clock >= 0:
		lift = .14*sin(PI*clampf(step_clock/B.STEP_TIME,0,1))
	var hip := Vector3(.048*reach+.28*foot_x,1.05,0)
	var chest := hip+Vector3(.036*reach,.36,0)
	pieces.body.position = chest
	pieces.body.rotation.z = -.16*reach
	pieces.head.position = chest+Vector3(.07,.55,0)
	pieces.visor.position = pieces.head.position+Vector3(.22,.015,0)
	var weighted := chest*B.CORE_MASS
	var arm_mass := B.ARM_HEAVY if heavy else B.ARM_MEDIUM
	var leg_mass := B.LEG_LIGHT if heavy else B.LEG_MEDIUM
	for side in ["L","R"]:
		var near_side: bool = side == "R"
		var z := .48 if near_side else -.48
		var extension := reach if near_side else 0.0
		var shoulder := chest+Vector3(0,.24,z)
		var elbow := shoulder+Vector3(.02+.39*extension,-.39+.32*extension,0)
		var hand := elbow+Vector3(.27+.18*extension,.29-.22*extension,0)
		var width := 1.35 if heavy else 1.0
		link("upper"+side,shoulder,elbow,width)
		link("fore"+side,elbow,hand,width)
		pieces["glove"+side].position = hand
		pieces["glove"+side].scale = Vector3.ONE*width
		var ankle := Vector3(.09+foot_x if near_side else -.17,.14+lift if near_side else .14,z*.52)
		var joint := hip+Vector3(0,0,z*.52)
		var delta := ankle-joint
		var bend := sqrt(maxf(0,.51*.51-delta.length_squared()*.25))
		var knee := (joint+ankle)*.5+Vector3(-delta.y,delta.x,0).normalized()*bend
		var leg_width := .74 if heavy else 1.0
		link("thigh"+side,joint,knee,leg_width)
		link("shin"+side,knee,ankle,leg_width)
		pieces["foot"+side].position = ankle-Vector3(0,.07,0)
		weighted += (shoulder*.15+elbow*.35+hand*.5)*arm_mass
		weighted += (joint*.25+knee*.5+ankle*.25)*leg_mass
	var center := weighted/(B.CORE_MASS+2*(arm_mass+leg_mass))
	pieces.marker.position = Vector3(center.x,.017,0)
	return center.x

func _physics_process(dt: float) -> void:
	if clock < 0:
		return
	clock += dt
	var reach := smoothstep(0,B.STRIKE_TIME,clock)*(1-smoothstep(B.STRIKE_TIME,B.STRIKE_TIME+B.RETURN_TIME,clock))
	if step_clock >= 0:
		step_clock += dt
		foot_x = step_length*smoothstep(0,B.STEP_TIME,step_clock)
	var next := pose(reach)
	velocity = (next-com_x)/dt
	com_x = next
	peak = maxf(peak,com_x)
	# Capture point of a linear inverted pendulum at approximately 1 m.
	var predicted := com_x+velocity/sqrt(B.GRAVITY)
	if not stepped and predicted > .09+B.TOE:
		stepped = true
		step_clock = 0
		step_length = clampf(predicted-.09,.21,.49)
	if clock > 1.6:
		clock = -1
