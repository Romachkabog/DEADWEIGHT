extends RefCounted

const Rig = preload("res://scripts/ActiveRig.gd")
const B = preload("res://scripts/BalanceConfig.gd")

var zone := &""
var impulse := 0.0
var damage := 0
var recoil_damage := 0
var blocked := false
var impact := Vector3.ZERO
var striking_arm: StringName


# Sum a single manifold on the first impacting tick. The solver already moves both robots.
func sample(attacker: Rig, defender: Rig) -> bool:
	var arm: RigidBody3D = attacker.get_node("Fore" + attacker.hand)
	var state := PhysicsServer3D.body_get_direct_state(arm.get_rid())
	var totals := {}
	var points := {}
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
		points[part] = state.get_contact_local_position(i)
	for part in totals:
		if totals[part] > impulse and totals[part] >= B.MIN_IMPULSE:
			zone = part
			impulse = totals[part]
	if zone == &"":
		return false
	impact = points[zone]
	striking_arm = StringName("Arm" + attacker.hand)
	blocked = defender.guarding and zone in [&"ArmL", &"ArmR"]
	return true


# Sample both gloves before resolving either side of a simultaneous exchange.
func resolve(attacker: Rig, defender: Rig) -> void:
	attacker.connected = true
	attacker.recoil()
	var raw := impulse * (B.MATCH_DAMAGE_FACTOR if attacker.dueling else B.DAMAGE_FACTOR)
	if blocked:
		defender.spend(B.BLOCK_COST)
	elif not defender.dueling or zone in [&"Head", &"Torso"]:
		defender.stagger = B.STAGGER_TIME
		defender.shock = minf(impulse * B.SHOCK_PER_IMPULSE, B.MAX_SHOCK)
	damage = defender.apply_damage(zone, raw * (B.BLOCK_DAMAGE if blocked else 1.0))
	recoil_damage = attacker.apply_damage(
		striking_arm, raw * (B.BLOCK_RECOIL if blocked else B.ARMOR_RECOIL)
	)
