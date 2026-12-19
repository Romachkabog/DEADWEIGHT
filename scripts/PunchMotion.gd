extends RefCounted

const Clips = preload("res://scripts/MotionClips.gd")
const B = preload("res://scripts/BalanceConfig.gd")

enum {
	STRAIGHT,
	OVERHAND,
	HOOK,
	UPPERCUT,
	STEP_JAB,
	RUSH,
	RETREAT,
	HEADBUTT,
	RAM,
	KICK,
	LARIAT,
	SUPERMAN,
	KNEE,
	LOW_KICK,
	FLYING_KICK,
	CHECK_HOOK
}

# These strikes keep the loaded arm and the opposite guard in position
# until the shoulder starts the stroke. They can recoil partway along an arc.
const CHAMBERED := [LARIAT, HOOK, CHECK_HOOK, UPPERCUT, OVERHAND, SUPERMAN]


static func uses_leg(kind: int) -> bool:
	return kind in [KICK, KNEE, LOW_KICK, FLYING_KICK]


static func jumping(kind: int) -> bool:
	return kind in [SUPERMAN, KNEE, FLYING_KICK]


static func uses_head(kind: int) -> bool:
	return kind == HEADBUTT


static func charge(kind: int) -> bool:
	return kind in [HEADBUTT, RAM]


static func title(kind: int, side: String, low: bool) -> String:
	if low:
		return "По опорам"
	match kind:
		OVERHAND:
			return "Оверхенд"
		CHECK_HOOK:
			return "Чек-хук"
		HOOK:
			return "Хук"
		UPPERCUT:
			return "Апперкот"
		STEP_JAB:
			return "Джеб с шагом"
		RUSH:
			return "Удар с разбега"
		RETREAT:
			return "На отходе"
		HEADBUTT:
			return "Удар головой"
		RAM:
			return "Таран плечом"
		KICK:
			return "Удар ногой"
		LARIAT:
			return "Лариат"
		SUPERMAN:
			return "Супермен"
		KNEE:
			return "Колено в прыжке"
		LOW_KICK:
			return "Лоу-кик"
		FLYING_KICK:
			return "Прыжковый удар"
	return "Джеб" if side == "R" else "Кросс"


static func draw(kind: int, lead: bool) -> float:
	match kind:
		CHECK_HOOK:
			return .126
		HOOK:
			return .185
		UPPERCUT:
			return .21
		OVERHAND:
			return .195
		STEP_JAB:
			return .125
		RETREAT:
			return .045
		RUSH:
			return .095
		HEADBUTT:
			return .118
		RAM:
			return .024
		KICK:
			return B.KICK_DRAW
		LOW_KICK:
			return .208
		LARIAT:
			return .258
		SUPERMAN, KNEE, FLYING_KICK:
			return .153
	return B.JAB_DRAW if lead else B.CROSS_DRAW


static func duration_scale(kind: int, lead: bool) -> float:
	# The jab has a short path. Allow time for the elbow to get outside on an arc.
	match kind:
		RETREAT:
			return .88 if lead else .76
		RUSH:
			return .98 if lead else .86
		LARIAT:
			return 1.26 if lead else 1.08
		CHECK_HOOK:
			return 1.07 if lead else .92
		HOOK, OVERHAND:
			return 1.24 if lead else 1.05
		UPPERCUT:
			return 1.13 if lead else 1.
	return 1.


static func sample(kind: int, t: float) -> Vector3:
	match kind:
		LARIAT:
			return Clips.pose(Clips.LARIAT, t)
		OVERHAND, HOOK, CHECK_HOOK:
			return Clips.pose(Clips.ARC, t)
		UPPERCUT:
			return Clips.pose(Clips.RISING, t)
		STEP_JAB, RUSH, RETREAT:
			return Clips.pose(Clips.LUNGE, t)
	return Clips.pose(Clips.STRAIGHT, t)


static func twist(kind: int, lead: bool, reach: float, load: float) -> float:
	var drive := smoothstep(0., .75, reach)
	match kind:
		HEADBUTT, RAM, KICK, KNEE, FLYING_KICK:
			return 0.
		LOW_KICK:
			return -.26 * drive + .12 * load
		LARIAT:
			return .63 * drive - .31 * load
		CHECK_HOOK:
			return .56 * drive - .19 * load
		SUPERMAN:
			return .56 * drive - .32 * load
		RETREAT:
			return .48 * drive - .04 * load
		RUSH:
			return .54 * drive - .23 * load
		HOOK:
			return .59 * drive - .30 * load
		OVERHAND:
			return .53 * drive - .26 * load
		UPPERCUT:
			return .47 * drive - .19 * load
	return (.32 if lead else .44) * drive - (.08 if lead else .20) * load


# Extra waist rotation from a planted boxing stance. The rear shoulder
# travels further than a jab. The uppercut keeps its rising path.
static func transfer(kind: int, lead: bool, reach: float, load: float, hip: float) -> float:
	var turn := smoothstep(0., .74, reach + .6 * hip)
	if kind in [HOOK, OVERHAND, UPPERCUT]:
		return .085 * turn - .06 * load
	return (.15 if lead else .19) * turn - .095 * load


# Upper pitch, elbow bend, bearing and axial rotation of the upper arm.
# The last angle turns the elbow hinge out of the vertical plane for a hook.
static func pose(
	kind: int,
	lead: bool,
	high: bool,
	low: bool,
	angle: float,
	bearing: float,
	reach: float,
	load: float,
	returning: bool,
	chambered: float,
	carry: float
) -> Vector4:
	var side := 1. if lead else -1.
	var rest := .245 if lead else .06
	var yaw := side * (-.09 if lead else -.07)
	var guard := Vector4(rest, (2.46 if lead else 2.56) - rest, yaw, 0)
	var arc := sin(reach * PI)
	var lift := PI * .5 + angle
	if kind == LARIAT:
		# Unfold outside the shoulder, sweep through the collar and fold
		# below the line on the way back. Only a miss carries past the mark.
		var open := Vector4(1.75, .68, -.83 * side, .38 * side)
		var across := Vector4(lift - .17, .38, bearing + .31 * side, .79 * side)
		if returning:
			var fold := guard.lerp(across, reach)
			fold.z += side * .22 * carry
			fold.x -= .20 * arc + .12 * carry
			fold.y += .32 * arc + .30 * carry
			return fold
		var swing := guard.lerp(open, chambered)
		swing.y -= .33 * sin(chambered * PI)
		swing = swing.lerp(across, smoothstep(.03, 1., reach))
		swing.x += .22 * arc
		return swing
	if kind == SUPERMAN:
		var ready := Vector4(.19, 2.40, -.17 * side, .06 * side)
		var finish := Vector4(lift - .14, .11, bearing + .05 * side, .16 * side)
		if returning:
			return guard.lerp(finish, reach)
		var punch := guard.lerp(ready, chambered).lerp(finish, reach)
		punch.y += .17 * arc
		punch.x += .29 * arc
		return punch
	if kind == HOOK or kind == CHECK_HOOK:
		var chamber := Vector4(1.58, 1.68, -.94 * side, 1.07 * side)
		var sweep := Vector4(lift - .22, .89, bearing - .31 * side, 1.14 * side)
		if kind == CHECK_HOOK:
			chamber = Vector4(1.49, 1.63, -.88 * side, 1.04 * side)
			sweep = Vector4(lift - .22, .70, bearing - .30 * side, 1.15 * side)
		if returning:
			return guard.lerp(sweep, reach)
		var punch := guard.lerp(chamber, chambered).lerp(sweep, reach)
		punch.z -= side * (.33 if kind == CHECK_HOOK else .26) * arc
		punch.x += .24 * arc
		return punch
	if kind == UPPERCUT:
		var scoop := Vector4(.13, 1.84, .24 * side, .10 * side)
		var finish := Vector4(lift - .33, .85, bearing + .085 * side, 0.)
		if returning:
			return guard.lerp(finish, reach)
		var punch := guard.lerp(scoop, chambered).lerp(finish, reach)
		punch.x += arc * (.065 if high else -.075)
		punch.y += (.29 if high else .16) * arc
		return punch
	if kind == OVERHAND:
		var chamber := Vector4(.86, 2.18, -.47 * side, .48 * side)
		var finish := Vector4(
			lift - .275, .29, bearing + (.049 if lead else .12) * side, .24 * side
		)
		if returning:
			return guard.lerp(finish, reach)
		var punch := guard.lerp(chamber, chambered).lerp(finish, reach)
		punch.x += (.86 - .28 * reach) * arc
		punch.y -= .19 * arc
		punch.z -= side * .25 * arc
		return punch
	if kind == RETREAT:
		# Extend early and keep the shoulder behind the glove while the rear foot leaves.
		var screen := Vector4(lift - .075, .055, bearing + .045 * side, 0.)
		var punch := guard.lerp(screen, reach)
		if not returning:
			punch.x += .44 * arc
			punch.y -= .21 * arc
			punch.z += .065 * side * arc
		return punch
	# Lead with the upper arm. Unfold the elbow after the shoulder has moved.
	var flex := lerpf(guard.y, .105, smoothstep(.145, .97, reach))
	var pitch := lerpf(rest, lift - .055, reach)
	if low:
		# Preserve the clearance underneath the opponent's lowered elbow.
		flex = lerpf(2.42, .105, smoothstep(.04, 1., reach))
		pitch += load * .06
		pitch += arc * .02
	else:
		pitch += load * (.57 if kind == RUSH else .155)
		pitch += arc * (.53 if high else .115)
	yaw = lerpf(yaw, bearing + side * (.044 + .144 * arc), smoothstep(0., .40, reach + .235 * load))
	return Vector4(pitch, flex, yaw, 0.)
