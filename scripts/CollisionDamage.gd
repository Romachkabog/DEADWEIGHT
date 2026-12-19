extends RefCounted

const Rig = preload("res://scripts/ActiveRig.gd")
const Hit = preload("res://scripts/GloveHit.gd")
const Ring = preload("res://scripts/RingPhysics.gd")
const B = Rig.B
enum Surface { MAT, ROPE, PAD, POST, ROBOT, DEBRIS }
const LABEL := ["Настил", "Канат", "Подушка", "Стойка", "Столкновение", "Обломок"]


class Crash:
	extends Hit
	var surface: int
	var closing := 0.
	var amount := 0.


# Contact velocities reported after a solver step can already point away from
# the surface. Keep incoming translation and spin for both sides of the pair.
class Motion:
	var center: Vector3
	var speed: Vector3
	var spin: Vector3

	func capture(part: RigidBody3D) -> void:
		center = part.global_position
		speed = part.linear_velocity
		spin = part.angular_velocity

	func at(point: Vector3) -> Vector3:
		return speed + spin.cross(point - center)


var incoming: Dictionary = {}
var touching: Dictionary = {}
var ready_at := [{}, {}]
var time := 0.
var exchange_until := 0.


func remember(part: RigidBody3D) -> void:
	var motion: Motion = incoming.get(part)
	if not motion:
		motion = Motion.new()
		incoming[part] = motion
	motion.capture(part)


func snapshot(bots: Array, ring: Ring) -> void:
	for bot: Rig in bots:
		# Severed links remain children of the rig and can hit either fighter.
		for child in bot.get_children():
			if child is RigidBody3D:
				remember(child)
	for pad in ring.pads:
		remember(pad)
	for line in ring.lines:
		if line.active or not line.ends[0].sleeping:
			for link in line.links:
				remember(link)


func velocity(body: PhysicsBody3D, point: Vector3) -> Vector3:
	var motion: Motion = incoming.get(body)
	return motion.at(point) if motion else Vector3.ZERO


static func material(other: PhysicsBody3D, ring: Ring) -> int:
	if other.collision_layer & B.RAIL_LAYER:
		if other is StaticBody3D:
			return Surface.POST
		return Surface.PAD if other in ring.pads else Surface.ROPE
	if other.collision_layer & Rig.FLOOR_LAYER:
		return Surface.MAT
	if other.collision_layer & Rig.DEBRIS_LAYER:
		return Surface.DEBRIS
	return Surface.ROBOT


static func loss(surface: int, speed: float, impulse: float, boot: bool) -> float:
	var limit := B.CRASH_SPEED
	if boot and surface == Surface.MAT:
		limit = B.BOOT_LANDING_SPEED
	if speed <= limit or impulse < B.CRASH_IMPULSE:
		return 0.
	# Normal work estimate above the compliant travel of the shell.
	var work := .5 * impulse * (speed - limit)
	var scale := 1.
	if surface == Surface.ROPE:
		scale = B.ROPE_WEAR
	if surface == Surface.PAD:
		scale = B.PAD_WEAR
	var amount := work * scale * B.CRASH_WEAR
	return minf(amount, B.CRASH_MAX) if amount >= .60 else 0.


func collect(
	part: RigidBody3D, bot: Rig, index: int, ring: Ring, current: Dictionary, best: Dictionary
) -> void:
	var state := PhysicsServer3D.body_get_direct_state(part.get_rid())
	var zone := bot.hit_zone(part)
	var groups: Dictionary = {}
	for i in state.get_contact_count():
		var other := state.get_contact_collider_object(i) as PhysicsBody3D
		if not other or other.collision_layer & part.collision_layer:
			continue
		var pair := [part.get_rid(), other.get_rid()]
		current[pair] = true
		if touching.has(pair) or time < ready_at[index].get(zone, 0.):
			continue
		var kind := material(other, ring)
		if kind == Surface.ROBOT and time < exchange_until:
			continue
		var point := state.get_contact_local_position(i)
		var normal := state.get_contact_local_normal(i)
		var speed: float = normal.dot(velocity(other, point) - velocity(part, point))
		var strength := absf(state.get_contact_impulse(i).dot(normal))
		if speed <= 0. or strength <= 0.:
			continue
		var crash: Crash = groups.get(other)
		if not crash:
			crash = Crash.new()
			crash.zone = zone
			crash.surface = kind
			crash.receiver = part
			groups[other] = crash
		crash.impulse += strength
		crash.closing += strength * speed
		if strength > crash.contact_impulse:
			crash.contact_impulse = strength
			crash.impact = point
	for crash: Crash in groups.values():
		crash.closing /= crash.impulse
		crash.amount = loss(
			crash.surface, crash.closing, crash.impulse, part.name.begins_with("Foot")
		)
		if crash.amount > 0 and (not best.has(zone) or crash.amount > best[zone].amount):
			best[zone] = crash


func sample(bots: Array, ring: Ring, dt: float, exchange: bool) -> Array:
	time += dt
	# A scored blow or a block owns the initial clash and its follow-through.
	# Simultaneous hits against the ring are still independent.
	if exchange:
		exchange_until = time + B.CRASH_FOLLOW
	var current: Dictionary = {}
	var result := [{}, {}]
	for i in 2:
		var bot: Rig = bots[i]
		if bot.disabled:
			continue
		for part in bot.bodies:
			if part.get_contact_count() > 0:
				collect(part, bot, i, ring, current, result[i])
		for zone in result[i]:
			ready_at[i][zone] = time + B.CRASH_REARM
	touching = current
	snapshot(bots, ring)
	return result


static func apply(bot: Rig, hit: Crash) -> void:
	var shock := (
		hit.zone == &"Head"
		and bot.upright()
		and hit.impulse >= B.HEAD_SHOCK * bot.shock_resistance(hit.zone)
		and hit.amount >= B.CRASH_HEAD_WEAR
	)
	hit.damage = bot.apply_damage(hit.zone, hit.amount)
	if hit.damage > 0 and shock and bot.upright():
		bot.knock_down()
