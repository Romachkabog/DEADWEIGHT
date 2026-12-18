extends RefCounted

const B = preload("res://scripts/BalanceConfig.gd")

enum { NONE, DASH, BACK, CUT, LEAP }
const LABELS := ["", "Рывок", "Отскок", "Уход вбок", "Прыжок"]

var kind := NONE
var age := 0.
var cooldown := 0.
var axis := Vector2.ZERO
var released := false
var knee := false
var duration := 0.
var active: bool:
	get:
		return kind != NONE


# Only a loaded sole can start a burst. Use a local fixed axis, so a miss
# carries the attacker past the target instead of steering in mid-air.
static func supported(rig) -> bool:
	for foot in [rig.forward_foot, rig.rear_foot]:
		if foot.global_position.y < .105:
			for surface in foot.get_colliding_bodies():
				if surface is StaticBody3D and surface.collision_layer & rig.FLOOR_LAYER:
					return true
	return false


static func world_axis(rig, direction: Vector2) -> Vector3:
	var front: Vector3 = rig.pelvis.global_basis.x.slide(Vector3.UP).normalized()
	return front * direction.x + front.cross(Vector3.UP) * direction.y


static func space(rig, direction: Vector2) -> bool:
	var end: Vector3 = (
		rig.pelvis.global_position + world_axis(rig, direction) * (.76 * rig.step_rate)
	)
	return absf(end.x) < B.RING_HALF_SIZE.x - .14 and absf(end.z) < B.RING_HALF_SIZE.y - .14


func available(rig, jump := false) -> bool:
	var cost: float = B.LEAP_COST if jump else B.PUSH_COST / rig.step_rate
	return (
		not active
		and cooldown <= 0.
		and rig.mobile()
		and rig.upright()
		and not rig.yielding
		and not rig.evading
		and not rig.attacking
		and rig.relaxed <= 0.
		and rig.stagger <= 0.
		and rig.pelvis.basis.y.y > .964
		and rig.stamina >= cost + B.OVERHEAT
		and supported(rig)
	)


func start(rig, move: int, side := 1.) -> bool:
	if not available(rig, move == LEAP):
		return false
	var direction := Vector2.RIGHT
	if move == CUT:
		direction = Vector2(-.20, signf(side)).normalized()
		if not space(rig, direction):
			direction.y *= -1.
	elif move == BACK:
		direction = Vector2.LEFT
	if not space(rig, direction):
		return false
	if move != LEAP:
		if not rig.use_drive(&"LegR" if move == BACK or direction.y < 0. else &"LegL"):
			return false
		rig.spend(B.PUSH_COST / rig.step_rate)
		rig.regen_delay = B.DEFENSE_REGEN_DELAY
	kind = move
	axis = direction
	age = 0.
	released = false
	knee = false
	duration = .60 if move == LEAP else .39
	cooldown = B.PUSH_RECOVERY / rig.step_rate
	rig.stride = 0.
	rig.sidestep = 0.
	rig.guarding = false
	rig.feet = rig.Footwork.new()
	return true


# Apply the same change in speed at each link's centre of mass, without
# rotating the pelvis by an impulse applied high above the support foot.
static func push(rig, direction: Vector2, speed: float, rise: float) -> void:
	var lane := world_axis(rig, direction)
	var velocity: Vector3 = rig.pelvis.linear_velocity
	var delta := lane * clampf(speed - velocity.dot(lane), 0., speed * 1.15)
	delta.y = maxf(0., rise - velocity.y)
	for link in rig.bodies:
		link.apply_central_impulse(delta * link.mass)


func tick(rig, dt: float) -> void:
	cooldown = maxf(0., cooldown - dt)
	if not active:
		return
	age += dt
	var jump := kind == LEAP
	var takeoff := .105 if jump else .058
	if not released and age >= takeoff:
		if (
			not rig.mobile()
			or rig.stagger > 0.
			or not supported(rig)
			or (jump and not rig.attacking)
		):
			kind = NONE
			if jump and rig.attacking:
				rig.recoil()
			return
		released = true
		var speed: float = B.LEAP_FORWARD if jump else B.PUSH_SPEED * rig.step_rate
		push(rig, axis, speed + (.78 if knee else 0.), B.LEAP_RISE if jump else B.PUSH_RISE)
	if age >= duration:
		kind = NONE


# Preload, separate the knees in flight and flex both legs to brake.
func leg(side: int) -> Vector3:
	var jump := kind == LEAP
	var time := age / duration
	var lift := smoothstep(.14, .37, time) * smoothstep(.26, .52, 1. - time)
	var load := sin(PI * clampf(time / .24, 0., 1.))
	var landing := sin(PI * clampf((time - .56) / .44, 0., 1.))
	var dx := .13 * side + .12 * axis.x
	var dy := (.20 if jump else .087) * (1. if side == 1 else .80)
	return Vector3(dx * lift, dy * lift + .043 * load + .068 * landing, .135 * axis.y * lift)


func lean() -> float:
	return sin(PI * age / duration) * (.09 * axis.x + .075)
