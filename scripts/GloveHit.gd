extends RefCounted

const Rig = preload("res://scripts/ActiveRig.gd")
const B = preload("res://scripts/BalanceConfig.gd")

var zone := &""
var impulse := 0.0
var contact_impulse := 0.0
var drive := Vector3.ZERO
var receiver: RigidBody3D
var glove: RigidBody3D
var resolved := false
var damage := 0
var recoil_damage := 0
var blocked := false
var impact := Vector3.ZERO
var striking_arm: StringName


# Select the strongest zone, and the strongest contact within it for the actuator.
func sample(attacker: Rig, defender: Rig) -> bool:
	if zone != &"" or not attacker.can_hit():
		return false
	var arm: RigidBody3D = attacker.get_node("Fore" + attacker.hand)
	var state := PhysicsServer3D.body_get_direct_state(arm.get_rid())
	var totals := {}
	var contacts := {}
	var strengths := {}
	for i in state.get_contact_count():
		var body := state.get_contact_collider_object(i) as RigidBody3D
		if not body or body.get_parent() != defender:
			continue
		var part := defender.hit_zone(body)
		if part == &"":
			continue
		var owner_id := arm.shape_find_owner(state.get_contact_local_shape(i))
		if arm.shape_owner_get_owner(owner_id).name != &"Glove":
			continue
		var normal := state.get_contact_local_normal(i)
		var strength := absf(state.get_contact_impulse(i).dot(normal))
		totals[part] = totals.get(part, 0.0) + strength
		if strength > strengths.get(part, 0.):
			contacts[part] = i
			strengths[part] = strength
	for part in totals:
		if totals[part] > impulse and totals[part] >= B.MIN_IMPULSE:
			zone = part
			impulse = totals[part]
	if zone == &"":
		return false
	var index: int = contacts[zone]
	impact = state.get_contact_local_position(index)
	receiver = state.get_contact_collider_object(index)
	glove = arm
	contact_impulse = impulse
	striking_arm = StringName("Arm" + attacker.hand)
	blocked = defender.guarding and zone in [&"ArmL", &"ArmR"]
	if attacker.dueling and attacker.kit and not attacker.yielding:
		var factor := B.JAB_DRIVE if attacker.hand == "R" else B.CROSS_DRIVE
		if attacker.technique in [Rig.Punch.HOOK, Rig.Punch.OVERHAND, Rig.Punch.UPPERCUT]:
			factor = B.ARC_DRIVE
		# Jolt reports the normal pointing into the glove. Push back along it.
		var limit := B.MAX_DRIVE_IMPULSE * attacker.drive_rate(striking_arm)
		drive = -state.get_contact_local_normal(index) * minf(limit, contact_impulse * factor)
		impulse += drive.length()
	return true


# Sample both gloves before resolving either side of a simultaneous exchange.
func resolve(attacker: Rig, defender: Rig) -> void:
	if resolved or zone == &"" or attacker.connected:
		return
	resolved = true
	# Jolt already delivered the collision. Only add the paired follow-through.
	if not drive.is_zero_approx():
		receiver.apply_impulse(drive, impact - receiver.global_position)
		glove.apply_impulse(-drive, impact - glove.global_position)
	attacker.connected = true
	attacker.remember(Rig.Outcome.BLOCKED if blocked else Rig.Outcome.LANDED)
	attacker.recoil()
	var raw := impulse * (B.MATCH_DAMAGE_FACTOR if attacker.dueling else B.DAMAGE_FACTOR)
	if blocked:
		defender.spend(B.BLOCK_COST)
	elif not defender.dueling or zone in [&"Head", &"Torso"]:
		defender.stagger = B.STAGGER_TIME
		if defender.dueling:
			defender.recoil_side = drive.normalized().dot(defender.pelvis.global_basis.z)
			defender.shock = minf(impulse * B.MATCH_SHOCK_PER_IMPULSE, B.MAX_MATCH_SHOCK)
		else:
			defender.shock = minf(impulse * B.SHOCK_PER_IMPULSE, B.MAX_SHOCK)
	damage = defender.apply_damage(zone, raw * (B.BLOCK_DAMAGE if blocked else 1.0))
	recoil_damage = attacker.apply_damage(
		striking_arm, raw * (B.BLOCK_RECOIL if blocked else B.ARMOR_RECOIL)
	)
