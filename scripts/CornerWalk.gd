extends RefCounted

const B = preload("res://scripts/BalanceConfig.gd")
const Rig = preload("res://scripts/ActiveRig.gd")

var elapsed := 0.0
var rest := 0.0
var parked := [false, false]
var direction := [0, 0]
var facing := [false, false]
var separated := [false, false]


static func destination(i: int) -> Vector3:
	var mark := B.CORNER_MARK
	if i == 0:
		mark.x = -mark.x
	return mark


func tick(bots: Array, dt: float) -> bool:
	elapsed += dt
	for i in 2:
		walk(bots[i], bots[1 - i], i, dt)
	# The corner UI pauses the whole scene. Finish the last step first.
	var settled: bool = parked[0] and parked[1]
	for bot in bots:
		if (
			bot.feet.swing != 0
			or not bot.forward_foot.get_contact_count()
			or not bot.rear_foot.get_contact_count()
		):
			settled = false
	rest = rest + dt if settled else 0.0
	# A broken limb or a jam at the ropes must not strand the match.
	return (rest >= .22 and facing[0] and facing[1]) or rest >= 1.65 or elapsed >= B.RETURN_LIMIT


func walk(bot: Rig, other: Rig, i: int, dt: float) -> void:
	bot.sidestep = 0.0
	# Leave the punch controller in charge through the end of the follow-through.
	if bot.attacking or not bot.upright():
		bot.stride = move_toward(bot.stride, 0.0, dt * 5.0)
		return

	var pos := bot.pelvis.global_position.slide(Vector3.UP)
	var delta := destination(i) - pos
	var distance := delta.length()
	var away := pos - other.pelvis.global_position.slide(Vector3.UP)
	if not separated[i]:
		# Take a step clear of the other guard before swinging arms down and turning.
		separated[i] = away.length() > 1.44 or elapsed >= 1.45
		if not separated[i]:
			bot.heading = bot.pelvis.rotation.y
			bot.stride = move_toward(bot.stride, -1.32, dt * 4.5)
			return
	bot.relaxed = move_toward(bot.relaxed, 1.0, dt * 2.2)
	if distance <= 0.30:
		parked[i] = true
	if parked[i]:
		bot.stride = move_toward(bot.stride, 0.0, dt * 5.0)
		var center := bot.global_basis.inverse() * -pos
		var goal := atan2(-center.z, center.x)
		bot.heading = rotate_toward(bot.heading, goal, dt * 2.2)
		facing[i] = absf(angle_difference(bot.pelvis.rotation.y, goal)) < 0.38
		return
	var route := delta.normalized()
	if away.length() < 1.45:
		# When fighters have traded sides, pass on opposite sides of the centre.
		var separation := 1.0 - smoothstep(0.7, 1.45, away.length())
		var dodge := Vector3.UP.cross(away.normalized())
		route += (away.normalized() + dodge * 1.2) * separation
	var local := bot.global_basis.inverse() * route
	var angle := atan2(-local.z, local.x)
	if direction[i] == 0:
		direction[i] = -1 if absf(angle_difference(bot.pelvis.rotation.y, angle)) > PI / 2 else 1
	if direction[i] < 0:
		angle = wrapf(angle + PI, -PI, PI)
	bot.heading = rotate_toward(bot.heading, angle, dt * 2.7)
	var alignment := cos(angle_difference(bot.pelvis.rotation.y, angle))
	var pace := 1.55 * smoothstep(0.12, 0.82, distance) * clampf(alignment, 0.48, 1.0)
	bot.stride = move_toward(bot.stride, direction[i] * pace, dt * 3.8)
