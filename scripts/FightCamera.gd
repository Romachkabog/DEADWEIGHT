extends RefCounted

enum { TV, RINGSIDE, LEFT, RIGHT, HIGH, DIRECTOR }
const LABELS := ["Трансляция", "У канатов", "Плечо 1", "Плечо 2", "Сверху", "Режиссёр"]
var mode := TV
var focus := Vector3.ZERO
var zoom := 1.08
var angle := 0.
var timer := 0.
var shot := TV
var next_cut := 5.
var cut := 0
var orbit := false
var pitch := 0.
var yaw := 0.
var radius := 5.
var pivot := Vector3.ZERO
var dirty := true


func reset() -> void:
	focus = Vector3.ZERO
	zoom = 1.08
	angle = 0.
	orbit = false
	reset_shot()


func reset_shot() -> void:
	dirty = true
	timer = 0.
	shot = TV
	cut = 0
	next_cut = 5.


func cycle(step: int) -> void:
	mode = wrapi(mode + step, 0, LABELS.size())
	orbit = false
	reset_shot()


func title(names: Array) -> String:
	if orbit:
		return "Обзор"
	if mode in [LEFT, RIGHT]:
		return "За плечом · " + str(names[mode - LEFT]).left(12)
	return LABELS[mode]


func inspect(cam: Camera3D, drag: Vector2, wheel: int) -> void:
	if not orbit:
		orbit = true
		pivot = focus + Vector3.UP
		var offset := cam.position - pivot
		yaw = atan2(offset.x, offset.z)
		pitch = asin(offset.normalized().y)
		radius = offset.length()
	yaw -= drag.x * .008
	pitch = clampf(pitch + drag.y * .006, -.04, 1.52)
	radius = clampf(
		radius * pow(1.12, wheel), 1.35, minf(8.8, 9. - maxf(absf(pivot.x), absf(pivot.z)))
	)
	dirty = true


func frame(
	cam: Camera3D,
	a: Vector3,
	b: Vector3,
	dt: float,
	paused: bool,
	fighting: bool,
	down: bool,
	returning: bool
) -> void:
	if paused and not dirty:
		return
	var span := (b - a).slide(Vector3.UP)
	var distance := span.length()
	var follow := 1. - exp(-4. * dt)
	var bearing := atan2(-span.z, span.x) if distance > .35 else angle
	if not paused:
		focus = focus.lerp((a + b) * Vector3(.5, 0, .5), follow)
		zoom = lerpf(zoom, clampf(.86 + distance * .1, 1., 1.55), follow)
		if fighting:
			angle = rotate_toward(
				angle, bearing, minf(dt * 1.52, absf(angle_difference(angle, bearing)) * follow)
			)
		else:
			angle = rotate_toward(angle, 0., dt * .84)
		if mode == DIRECTOR and fighting and not down:
			timer += dt
			if timer >= next_cut:
				var sequence := [TV, RINGSIDE, LEFT, HIGH, TV, RIGHT]
				cut = (cut + 1) % sequence.size()
				shot = sequence[cut]
				next_cut += 5. if shot == TV else 3.5
	dirty = false
	cam.h_offset = 0.
	cam.v_offset = 0.
	if orbit:
		cam.fov = 40.
		cam.position = pivot + Vector3(0, sin(pitch), cos(pitch)).rotated(Vector3.UP, yaw) * radius
		cam.look_at(pivot)
		return
	var active := shot if mode == DIRECTOR else mode
	if down and mode == DIRECTOR:
		active = HIGH
	if returning:
		active = TV
	var target := focus + Vector3.UP * (0.90 if down else 1.09)
	var along := Vector3.RIGHT.rotated(Vector3.UP, angle)
	var side := Vector3.BACK.rotated(Vector3.UP, angle)
	match active:
		RINGSIDE:
			cam.fov = 46.
			cam.position = target + (side * 3.6 + along * .92 + Vector3.UP * .12) * zoom
		LEFT, RIGHT:
			# Frame the actual opponent from outside the near shoulder,
			# including when both fighters have traded sides.
			var signum := 1. if active == LEFT else -1.
			var line := Vector3.RIGHT.rotated(Vector3.UP, bearing) * signum
			var shoulder := line.cross(Vector3.UP)
			var center := (a + b) * Vector3(.5, 0, .5)
			var back := maxf(.96, distance * .5)
			cam.fov = 54.
			cam.position = (
				center
				- line * (back + 1.18)
				+ shoulder * 1.63
				+ Vector3.UP * (1.87 if down else 2.14)
			)
			target = center + line * (distance * .16) + Vector3.UP * (.82 if down else 1.18)
		HIGH:
			cam.fov = 46.
			target = focus + Vector3.UP * .48
			cam.position = target + Vector3(0, 6.5, 1.65) * zoom
		_:
			cam.fov = 37.5
			cam.position = target + Vector3(-.74, 1.16, 5.07).rotated(Vector3.UP, angle) * zoom
	cam.look_at(target)
