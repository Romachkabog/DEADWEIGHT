extends RefCounted

const Clips = preload("res://scripts/MotionClips.gd")
const B = preload("res://scripts/BalanceConfig.gd")

# Right ankle offset in the pelvis frame (+x forward, +y to the right).
# The left has the opposite offset. Only change support after touchdown.
var offset := Vector2.ZERO
var intent := Vector2.ZERO
var start := Vector2.ZERO
var finish := Vector2.ZERO
var swing := 0
var next := 0
var phase := 0.0
var duration := 0.0
var lift := 0.0
var transfer := 0.0
var waiting := 0.0
var slip := 0.0
var dodge_time := 0.0
var dodge_side := 0.
var cooldown := 0.
var sprint := 0.
var compression := 0.
var heel := 0.
var twist := 0.
var pump := 0.
var yaw := 0.
var pivot := false
var clip: Array = Clips.STEP
var sprint_step := false


func ankle_x(side: int, relaxed: float) -> float:
	# The stance leg carries the pelvis at a steady speed. The swinging
	# ankle eases away from the floor and slows again before touchdown.
	if swing == 0 or swing == side:
		return offset.x * side
	var support := lerpf(start.x, finish.x, phase)
	return lerpf(offset.x, support, maxf(relaxed, .52)) * side


func landing(side: int, relaxed: float) -> float:
	if swing == 0:
		return 0.
	if relaxed <= 0.:
		# Transfer load on touchdown. If a heavy chassis left the swing ankle
		# hanging, extend that knee and soften the old support until contact.
		var settle := .029 * smoothstep(.085, .245, waiting)
		return settle if side == swing else -settle * .68
	var transfer_load := smoothstep(.72, 1., phase) * relaxed
	return transfer_load * (.012 if swing == side else -.009)


func evade(side: float) -> void:
	dodge_time = B.DODGE_TIME
	cooldown = B.DODGE_RECOVERY
	dodge_side = signf(side)


func tick(
	dt: float,
	request: Vector2,
	error: float,
	lean: float,
	rate: float,
	relaxed: float,
	right: bool,
	left: bool,
	running := false,
	turn := 0.
) -> void:
	sprint = move_toward(sprint, 1. if running else 0., dt * (5. if running else 4.))
	compression = 0.
	heel = 0.
	yaw = 0.
	pump = move_toward(pump, 0., dt * 2.)
	twist = move_toward(twist, 0., dt * 1.5)
	cooldown = maxf(0., cooldown - dt)
	dodge_time = maxf(0., dodge_time - dt)
	var elapsed := B.DODGE_TIME - dodge_time
	slip = dodge_side * smoothstep(0., .18, elapsed) * smoothstep(0., .25, dodge_time)
	var control := (1. - smoothstep(.15, .51, error)) * (1. - smoothstep(.14, .36, lean))
	var goal := request.limit_length(1.55) * control if dodge_time <= 0. else Vector2.ZERO
	var braking := goal.dot(intent) < intent.length_squared()
	intent = intent.move_toward(goal, dt * (6. if braking else 4.))
	if swing != 0 and phase >= 1.:
		waiting += dt
		# Do not restart the same leg because the landing ran late.
		# Shorten the reach until the sole can take the weight.
		if not (right if swing == 1 else left):
			if waiting < .14:
				return
			offset = offset.move_toward(Vector2.ZERO, dt * .45)
			finish = offset
			return
		next = -swing
		swing = 0
	if swing == 0:
		if dodge_time > 0.:
			return
		var moving := intent.length() >= .32 and goal.length() > .16 and intent.dot(goal) > 0.
		var pivoting := absf(turn) > .295 and lean < .31 and relaxed <= 0.
		if not moving and not pivoting and offset.is_zero_approx():
			next = 0
			return
		if not (left or right) or lean > .37:
			return
		var side := 1 if goal.dot(Vector2(B.BOXING_STANCE, B.HIP_SPAN)) >= 0. else -1
		if next != 0 and (relaxed > 0. or not offset.is_zero_approx() or not moving):
			side = next
		if not (left if side == 1 else right):
			side = -side
		pivot = pivoting and not moving
		sprint_step = running and moving
		if pivot and offset.is_zero_approx():
			side = 1 if turn > 0. else -1
		swing = side
		clip = (
			Clips.RUN if sprint_step else (Clips.CUT if pivot or absf(goal.y) > .54 else Clips.STEP)
		)
		start = offset
		finish = Vector2.ZERO
		if pivot and start.is_zero_approx():
			# Open the stance around the loaded foot and let the trailer
			# close it on the next beat. Never cross the two soles.
			finish = Vector2(.121 * signf(turn), .079)
		if moving:
			var pace := clampf(minf(goal.length(), intent.length() + .45), .71, 1.05)
			var travel := intent.normalized() * pace * swing
			finish = Vector2(
				(
					B.RUN_LENGTH * swing
					if running
					else travel.x * lerpf(B.STRIDE_LENGTH, B.RETURN_STRIDE, relaxed)
				),
				maxf(0., travel.y * lerpf(B.STEP_SIDE, .172, relaxed))
			)
			# Set the trailing foot down in stance before changing flanks.
			if (finish - start).length() < .07 and not start.is_zero_approx():
				finish = Vector2.ZERO
		duration = (
			(.46 if finish.is_zero_approx() else .5)
			* lerpf(B.GAIT_TIME, B.RETURN_GAIT, relaxed)
			/ lerpf(rate, 1., relaxed)
		)
		phase = 0.
		waiting = 0.
	# Compress the recovery phase on a stop, never skip contact.
	var braking_step := goal.length() <= .16 and not pivot and not sprint_step
	if braking_step and phase < .095 and start.is_zero_approx() and not finish.is_zero_approx():
		# Still in double support. Avoid launching a new stride at the bell.
		if left and right:
			swing = 0
			lift = 0.
			transfer = 0.
			return
	var tempo := 1. if not braking_step else 1.25
	phase = minf(1., phase + dt * tempo / duration)
	if relaxed > 0.:
		offset = start.lerp(finish, smoothstep(.095, .905, phase))
		var weight := smoothstep(0., .36, phase) * smoothstep(0., .36, 1. - phase)
		transfer = swing * weight * .026
		lift = weight * B.STRIDE_LIFT
		return
	var key := Clips.pose(clip, phase)
	offset = start.lerp(finish, key.x)
	lift = maxf(0., key.y)
	compression = key.z
	transfer = swing * lift * (.12 if sprint_step else .21)
	yaw = (
		clampf(turn * .88, -.28, .28) * smoothstep(.0, .46, phase) * smoothstep(0., .44, 1. - phase)
	)
	if sprint_step:
		var action := Clips.pose(Clips.SPRINT, phase)
		heel = action.x
		twist = action.y * swing
		pump = action.z * swing * sprint
	else:
		twist = .026 * swing * sin(phase * PI)
		pump = .063 * swing * sin(phase * PI)
