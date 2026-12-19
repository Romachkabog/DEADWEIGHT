extends RefCounted

# Keys are phase, swing travel, toe clearance (m), support leg compression (m).
# Each clip owns a whole support change. The physics rig solves the joint
# angles and can miss the intended landing, e.g. after a collision.
const STEP := [
	Vector4(0., 0., 0., 0.),
	Vector4(.14, .02, .036, .002),
	Vector4(.39, .30, .121, .002),
	Vector4(.65, .78, .108, .006),
	Vector4(.86, .989, .034, .003),
	Vector4(1., 1., 0., 0.)
]
const CUT := [
	Vector4(0., 0., 0., 0.),
	Vector4(.16, .04, .055, .002),
	Vector4(.44, .39, .134, .002),
	Vector4(.72, .89, .091, .009),
	Vector4(.90, .99, .028, .003),
	Vector4(1., 1., 0., 0.)
]
const RUN := [
	Vector4(0., 0., 0., .016),
	Vector4(.14, -.042, .119, .041),
	Vector4(.34, .16, .374, .018),
	Vector4(.53, .63, .32, .002),
	Vector4(.74, .98, .125, .005),
	Vector4(.90, 1.04, .048, .044),
	Vector4(1., 1., 0., .070)
]
# Heel folds under the hip, then the foot reaches and sweeps back.
# Opposite shoulder and arm lead the knee. Endpoints meet on the next stride.
const SPRINT := [
	Vector4(0., -.19, .102, -1.),
	Vector4(.25, -.98, .081, -.74),
	Vector4(.49, -.48, -.039, .16),
	Vector4(.81, .16, -.133, .985),
	Vector4(1., 0., -.102, 1.)
]

# Phase from rear to front, upper arm pitch, absolute forearm pitch,
# shoulder bearing mirrored for each hand. A negative bearing opens the lane.
const ARM_SWING := [
	Vector4(0., -.82, .91, .075),
	Vector4(.24, -.24, 1.79, -.085),
	Vector4(.49, .57, 2.69, -.17),
	Vector4(.78, .97, 2.74, -.17),
	Vector4(1., 1.26, 2.81, -.165)
]

# Strike tracks: phase after the draw, reach, knee load, hip drive.
# The arm lags the weight transfer. A short piston and a rising arc
# have different acceleration profiles even on the same chassis.
const STRAIGHT := [
	Vector4(0., 0., 1., 0.),
	Vector4(.24, .112, .90, .23),
	Vector4(.57, .60, .39, .79),
	Vector4(.84, .95, .08, .98),
	Vector4(1., 1., 0., 1.)
]
# A longer shoulder-led arc. The boot takes load before the arm closes.
const LARIAT := [
	Vector4(0., 0., 1., .04),
	Vector4(.23, .067, .83, .32),
	Vector4(.48, .38, .38, .74),
	Vector4(.77, .855, .12, .97),
	Vector4(1., 1., 0., 1.)
]
const ARC := [
	Vector4(0., 0., 1., 0.),
	Vector4(.26, .143, .94, .18),
	Vector4(.56, .58, .47, .71),
	Vector4(.82, .93, .1, .97),
	Vector4(1., 1., 0., 1.)
]
const RISING := [
	Vector4(0., 0., 1., 0.),
	Vector4(.25, .124, .97, .18),
	Vector4(.5, .46, .51, .57),
	Vector4(.83, .932, .03, .94),
	Vector4(1., 1., 0., 1.)
]
const LUNGE := [
	Vector4(0., 0., 1., 0.),
	Vector4(.22, .15, .65, .36),
	Vector4(.56, .62, .09, .78),
	Vector4(.85, .96, 0., .99),
	Vector4(1., 1., 0., 1.)
]
# Foot extension after chamber. Knee and hip angles follow the same reach.
const KICK := [
	Vector4(0., 0., 0., 0.),
	Vector4(.25, .07, 0., 0.),
	Vector4(.58, .54, 0., 0.),
	Vector4(.90, .99, 0., 0.),
	Vector4(1., 1., 0., 0.)
]
# Shoulder charge: chest drive, rear knee extension, hip travel.
# Contact can occur before full extension. Finish over the leading sole.
const RAM := [
	Vector4(0., 0., 0., 0.),
	Vector4(.14, .26, .04, .25),
	Vector4(.34, .94, .61, .82),
	Vector4(.49, 1., 1., 1.),
	Vector4(.72, .50, .40, .67),
	Vector4(1., 0., 0., 0.)
]
# Phase after contact, extension, shoulder follow-through and hip follow-through.
const DRIVE := [
	Vector4(0., 0., 0., 0.),
	Vector4(.13, .75, .80, .62),
	Vector4(.29, 1., 1., 1.),
	Vector4(.51, .68, .67, .91),
	Vector4(.80, .12, .18, .26),
	Vector4(1., 0., 0., 0.)
]

# Reposition a trapped arm before trying the rise again. Values are
# shoulder abduction, forward reach and torso curl. Feet retain contact.
const REBRACE := [
	Vector4(0., 0., 0., 0.),
	Vector4(.18, .84, .27, .15),
	Vector4(.4, 1.08, 1.38, .67),
	Vector4(.62, .85, 1.68, 1.),
	Vector4(.83, .48, .52, .9),
	Vector4(1., 0., 0., 0.)
]


# Nonuniform cubic interpolation. End tangents are zero at fixed poses.
static func pose(keys: Array, t: float) -> Vector3:
	var i := 0
	while i < keys.size() - 2 and t > keys[i + 1].x:
		i += 1
	var a: Vector4 = keys[i]
	var b: Vector4 = keys[i + 1]
	var width := b.x - a.x
	var u := clampf((t - a.x) / width, 0., 1.)
	var p := a.lerp(b, u * u * (3. - 2. * u))
	if i > 0:
		var prev: Vector4 = keys[i - 1]
		p += (b - prev) * (width * u * (1. - u) * (1. - u) / (b.x - prev.x))
	if i + 2 < keys.size():
		var next: Vector4 = keys[i + 2]
		p -= (next - a) * (width * u * u * (1. - u) / (next.x - a.x))
	return Vector3(p.y, p.z, p.w)
