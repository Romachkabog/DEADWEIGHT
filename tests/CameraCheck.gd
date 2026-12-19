# godot --headless --fixed-fps 120 --script tests/CameraCheck.gd
extends SceneTree

const Ref = preload("res://scripts/Referee.gd")
const Lens = preload("res://scripts/FightCamera.gd")
var failed := false


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failed = true


func press(key: Key, shift := false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.shift_pressed = shift
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)


func run() -> void:
	var s = load("res://scenes/Sparring.tscn").instantiate()
	s.save_path = "user://camera_%d.json" % Time.get_ticks_usec()
	root.add_child(s)
	current_scene = s
	await process_frame
	check(s.dock.visible and not s.original[0].visible, "Default venue")
	press(KEY_V)
	check(not s.dock.visible and s.original[0].visible, "Old ring unavailable")
	s.camera.position.z = -6.
	s.show_background()
	check(not s.backdrop.is_empty() and not s.backdrop[0].visible, "Rear wall blocks lens")
	press(KEY_V)
	s.ring_view.sightline(Vector3(0, 2, 5))
	check(not s.ring_view.rails[0].visible and s.ring_view.rails[2].visible, "Near ropes in frame")
	press(KEY_C)
	press(KEY_TAB)
	check(s.editor.visible and s.broadcast.mode == Lens.TV, "Editor lost its hotkeys")
	press(KEY_ESCAPE)
	press(KEY_SPACE)
	press(KEY_P)
	var intro: float = s.judge.intro
	for i in 12:
		await physics_frame
	check(paused and s.match_paused and s.judge.intro == intro, "Intro advanced")
	press(KEY_SPACE)
	s.judge.intro = .01
	for i in 20:
		await physics_frame
	check(s.judge.phase == Ref.Phase.FIGHT and not paused, "Did not resume into fight")
	s.rig.cpu_heat = 42.
	s.flash = .21
	press(KEY_SPACE)
	var remaining: float = s.judge.remaining
	var delay: float = s.brains[0].wait_time
	var pose: Transform3D = s.rig.pelvis.global_transform
	var still: Transform3D = s.camera.transform
	press(KEY_V)
	for i in 30:
		await physics_frame
	check(
		s.dock.visible and paused and s.judge.remaining == remaining, "Fight clock or venue changed"
	)
	check(
		s.camera.transform == still and s.rig.pelvis.global_transform == pose, "Motion while paused"
	)
	check(
		s.brains[0].wait_time == delay and s.rig.cpu_heat == 42. and s.flash == .21,
		"AI, cooling or FX advanced"
	)
	for mode in [Lens.RINGSIDE, Lens.LEFT, Lens.RIGHT, Lens.HIGH, Lens.DIRECTOR, Lens.TV]:
		if mode == Lens.LEFT:
			s.camera_button.pressed.emit()
		else:
			press(KEY_TAB)
		s._process(.016)
		check(
			s.broadcast.mode == mode and s.camera.transform.is_finite(), "Invalid angle %d" % mode
		)
		if mode != Lens.TV:
			check(still != s.camera.transform, "Camera did not change")
		still = s.camera.transform
	press(KEY_TAB, true)
	s._process(6.)
	check(
		s.broadcast.mode == Lens.DIRECTOR and s.broadcast.shot == Lens.TV,
		"Director cut during pause"
	)
	var drag := InputEventMouseMotion.new()
	drag.button_mask = MOUSE_BUTTON_MASK_RIGHT
	drag.relative = Vector2(82, 17)
	root.push_input(drag)
	s._process(.016)
	check(s.broadcast.orbit and still != s.camera.transform, "Drag did not orbit")
	var radius: float = s.broadcast.radius
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	root.push_input(wheel)
	check(s.broadcast.radius < radius, "Wheel did not zoom")
	press(KEY_H)
	check(not s.hud.visible, "Photo HUD did not hide")
	press(KEY_ESCAPE)
	check(s.hud.visible, "Resume lost HUD")
	s._process(5.1)
	check(
		not paused and not s.broadcast.orbit and s.broadcast.shot == Lens.RINGSIDE,
		"Director did not resume"
	)
	press(KEY_C)
	check(s.broadcast.mode == Lens.TV and not s.editor.visible, "C in fight")
	s.rig.head_impact()
	for i in 8:
		await physics_frame
	s.pause_button.pressed.emit()
	var elapsed: float = s.judge.elapsed
	for i in 24:
		await physics_frame
	check(
		paused and s.judge.phase == Ref.Phase.COUNT and s.judge.elapsed == elapsed, "Count advanced"
	)
	press(KEY_R)
	check(
		not paused and not s.match_paused and s.judge.phase == Ref.Phase.READY,
		"Pause leaked on reset"
	)
	quit(1 if failed else 0)
